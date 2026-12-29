//! System pages of the app: display, sound, power timeouts, apps, startup apps, time zone,
//! drives and the PC name. These use the documented Windows APIs. Registry tweaks and
//! Windows options do not belong here; they go through Tweaker.ps1.

use crate::shell::{run_as_user, wide};
use crate::{fail, is_admin, ok, preview_mode, run_process, tail};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::ptr::{null, null_mut};
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::Mutex;
use windows::Win32::Devices::FunctionDiscovery::PKEY_Device_FriendlyName;
use windows::Win32::Media::Audio::Endpoints::IAudioEndpointVolume;
use windows::Win32::Media::Audio::{eCapture, eConsole, eRender, IMMDeviceEnumerator, MMDeviceEnumerator, DEVICE_STATE_ACTIVE};
use windows::Win32::System::Com::{CoCreateInstance, CoInitializeEx, CLSCTX_ALL, COINIT_MULTITHREADED, STGM_READ};
use windows_sys::core::GUID;
use windows_sys::Win32::Foundation::LocalFree;
use windows_sys::Win32::Graphics::Gdi::*;
use windows_sys::Win32::Storage::FileSystem::{GetDiskFreeSpaceExW, GetDriveTypeW, GetLogicalDrives, GetVolumeInformationW};
use windows_sys::Win32::System::Power::{PowerGetActiveScheme, PowerReadACValueIndex, PowerReadDCValueIndex};
use windows_sys::Win32::System::SystemInformation::{ComputerNamePhysicalDnsHostname, SetComputerNameExW};
use winreg::enums::*;
use winreg::{RegKey, RegValue, HKEY};

const ADMIN_NEEDED: &str = "Administrator rights are required for this change.";
const UNINSTALL: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall";
const RUN: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\Run";
const RUN32: &str = r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run";
const APPROVED: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved";
const ZONES: &str = r"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Time Zones";
const KEYBOARDS: &str = r"SYSTEM\CurrentControlSet\Control\Keyboard Layouts";

/// Windows settings pages the app links to because it has no own page for them.
const SETTINGS_PAGES: [&str; 19] = [
    "taskbar",
    "windowsdefender", "nightlight", "defaultapps", "pen", "windowsupdate-action", "display", "printers", "camera", "notifications", "yourinfo", "signinoptions", "otherusers", "remotedesktop",
    "regionformatting", "network-airplanemode", "easeofaccess-highcontrast", "easeofaccess-closedcaptioning", "videoplayback",
];

pub fn settings_page_uri(page: &str) -> Option<String> {
    SETTINGS_PAGES.contains(&page).then(|| format!("ms-settings:{page}"))
}

fn text(buf: &[u16]) -> String {
    String::from_utf16_lossy(&buf[..buf.iter().position(|c| *c == 0).unwrap_or(buf.len())]).trim().to_string()
}

/* ---------- preview: a simulated PC that lives only in memory ---------- */

static PREVIEW: Mutex<Option<Value>> = Mutex::new(None);

fn preview_fixture() -> Value {
    let modes: Vec<Value> = [(2560, 1440), (1920, 1080), (1600, 900), (1280, 720)]
        .iter()
        .flat_map(|(w, h)| [165, 144, 120, 60].map(|hz| json!({ "width": w, "height": h, "hz": hz })))
        .collect();
    let app = |id: &str, name: &str, publisher: &str, version: &str, mb: u32| json!({ "id": id, "name": name, "publisher": publisher, "version": version, "sizeMb": mb });
    let start = |id: &str, name: &str, command: &str, enabled: bool| json!({ "id": id, "name": name, "command": command, "enabled": enabled });
    json!({
        "display": { "displays": [{ "device": "preview", "name": "Raspberry X Monitor", "primary": true, "width": 2560, "height": 1440, "hz": 165, "modes": modes }] },
        "sound": {
            "outputs": [{ "id": "o1", "name": "Headphones (Raspberry X Audio)", "active": true }, { "id": "o2", "name": "Speakers (Raspberry X Audio)", "active": false }],
            "inputs": [{ "id": "i1", "name": "Microphone (Raspberry X Audio)", "active": true }],
            "output": { "name": "Headphones (Raspberry X Audio)", "volume": 60, "muted": false },
            "input": { "name": "Microphone (Raspberry X Audio)", "volume": 85, "muted": false }
        },
        "power": { "monitorAc": 15, "monitorDc": 5, "sleepAc": 0, "sleepDc": 15, "button": 3, "lid": 1, "sleepButton": 1, "mode": 1, "modeWorks": true },
        "apps": { "apps": [
            app("a1", "7-Zip", "Igor Pavlov", "26.00", 6), app("a2", "Discord", "Discord Inc.", "1.0.9200", 412),
            app("a3", "OBS Studio", "OBS Project", "32.0.1", 480),
            app("a5", "Spotify", "Spotify AB", "1.2.80", 350), app("a6", "Steam", "Valve Corporation", "2.10", 980)
        ] },
        "startup": { "apps": [
            start("s1", "Discord", "Update.exe --processStart Discord.exe", true), start("s2", "Spotify", "Spotify.exe --autostart", false),
            start("s3", "Steam", "steam.exe -silent", true)
        ] },
        "time": { "current": "W. Europe Standard Time", "zones": [
            { "id": "GMT Standard Time", "name": "(UTC+00:00) Dublin, Edinburgh, Lisbon, London" },
            { "id": "W. Europe Standard Time", "name": "(UTC+01:00) Amsterdam, Berlin, Bern, Rome, Stockholm, Vienna" },
            { "id": "Central European Standard Time", "name": "(UTC+01:00) Sarajevo, Skopje, Warsaw, Zagreb" },
            { "id": "Eastern Standard Time", "name": "(UTC-05:00) Eastern Time (US & Canada)" }
        ] },
        "about": { "pcName": "RASPBERRY-X", "pendingName": "", "drives": [
            { "letter": "C:", "label": "Windows", "totalGb": 953.0, "freeGb": 612.0 }, { "letter": "D:", "label": "Games", "totalGb": 1863.0, "freeGb": 540.0 }
        ] }
    })
}

fn preview<T>(f: impl FnOnce(&mut Value) -> T) -> T {
    let mut slot = PREVIEW.lock().unwrap_or_else(|e| e.into_inner());
    f(slot.get_or_insert_with(preview_fixture))
}

pub fn reset_preview() {
    *PREVIEW.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

/* ---------- read ---------- */

pub fn read(section: &str) -> Result<Value, String> {
    if preview_mode() {
        return preview(|p| p.get(section).cloned()).ok_or_else(|| "Unknown section.".into());
    }
    match section {
        "display" => Ok(json!({ "displays": displays() })),
        "sound" => Ok(json!({ "output": sound(false, None, None), "input": sound(true, None, None), "outputs": sound_devices(false), "inputs": sound_devices(true) })),
        "power" => Ok(power_timeouts()),
        "apps" => Ok(json!({ "apps": installed_apps().iter().map(|a| a.view.clone()).collect::<Vec<_>>() })),
        "startup" => Ok(json!({ "apps": startup_apps().iter().map(|a| a.view()).collect::<Vec<_>>() })),
        "time" => Ok(json!({ "current": current_zone(), "zones": zones() })),
        "about" => Ok(json!({ "pcName": pc_name("ActiveComputerName"), "pendingName": pending_name(), "drives": drives() })),
        _ => Err("Unknown section.".into()),
    }
}

/* ---------- display ---------- */

fn devmode() -> DEVMODEW {
    let mut mode: DEVMODEW = unsafe { std::mem::zeroed() };
    mode.dmSize = std::mem::size_of::<DEVMODEW>() as u16;
    mode
}

fn display_device(parent: Option<&str>, index: u32) -> Option<DISPLAY_DEVICEW> {
    let parent = parent.map(wide);
    let mut device: DISPLAY_DEVICEW = unsafe { std::mem::zeroed() };
    device.cb = std::mem::size_of::<DISPLAY_DEVICEW>() as u32;
    let found = unsafe { EnumDisplayDevicesW(parent.as_ref().map_or(null(), |p| p.as_ptr()), index, &mut device, 0) };
    (found != 0).then_some(device)
}

fn display_modes(device: &str) -> Vec<(u32, u32, u32)> {
    let name = wide(device);
    let mut out = Vec::new();
    for index in 0.. {
        let mut mode = devmode();
        if unsafe { EnumDisplaySettingsW(name.as_ptr(), index, &mut mode) } == 0 {
            break;
        }
        if mode.dmBitsPerPel == 32 && mode.dmPelsWidth >= 800 {
            out.push((mode.dmPelsWidth, mode.dmPelsHeight, mode.dmDisplayFrequency));
        }
    }
    out.sort_unstable_by(|a, b| b.cmp(a));
    out.dedup();
    out
}

fn displays() -> Vec<Value> {
    let mut out = Vec::new();
    for index in 0.. {
        let Some(adapter) = display_device(None, index) else { break };
        if adapter.StateFlags & DISPLAY_DEVICE_ATTACHED_TO_DESKTOP == 0 {
            continue;
        }
        let device = text(&adapter.DeviceName);
        let mut mode = devmode();
        if unsafe { EnumDisplaySettingsW(wide(&device).as_ptr(), ENUM_CURRENT_SETTINGS, &mut mode) } == 0 {
            continue;
        }
        let name = display_device(Some(&device), 0).map(|m| text(&m.DeviceString)).filter(|n| !n.is_empty());
        out.push(json!({
            "device": device,
            "name": name.unwrap_or_else(|| "Monitor".into()),
            "primary": adapter.StateFlags & DISPLAY_DEVICE_PRIMARY_DEVICE != 0,
            "width": mode.dmPelsWidth, "height": mode.dmPelsHeight, "hz": mode.dmDisplayFrequency,
            "modes": display_modes(&device).iter().map(|(w, h, hz)| json!({ "width": w, "height": h, "hz": hz })).collect::<Vec<_>>()
        }));
    }
    out
}

// Counts mode changes. A change that is not confirmed in time is undone, even if the window froze.
static MODE_CHANGE: AtomicU32 = AtomicU32::new(0);

pub fn set_display_mode(device: &str, width: u32, height: u32, hz: u32, keep: bool) -> Value {
    if preview_mode() {
        return preview(|p| {
            let d = &mut p["display"]["displays"][0];
            d["width"] = json!(width);
            d["height"] = json!(height);
            d["hz"] = json!(hz);
            ok()
        });
    }
    if !display_modes(device).contains(&(width, height, hz)) {
        return fail("This monitor does not support that mode.");
    }
    let name = wide(device);
    let mut mode = devmode();
    mode.dmPelsWidth = width;
    mode.dmPelsHeight = height;
    mode.dmDisplayFrequency = hz;
    mode.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT | DM_DISPLAYFREQUENCY;
    let flags = if keep { CDS_UPDATEREGISTRY } else { 0 };
    let turn = MODE_CHANGE.fetch_add(1, Ordering::SeqCst) + 1;
    if unsafe { ChangeDisplaySettingsExW(name.as_ptr(), &mode, null_mut(), flags, null()) } != DISP_CHANGE_SUCCESSFUL {
        return fail("Windows did not accept that display mode.");
    }
    if !keep {
        let device = device.to_string();
        std::thread::spawn(move || {
            std::thread::sleep(std::time::Duration::from_secs(16));
            if MODE_CHANGE.load(Ordering::SeqCst) == turn {
                revert_display_mode(&device);
            }
        });
    }
    ok()
}

/// Go back to the mode that Windows has saved.
pub fn revert_display_mode(device: &str) -> Value {
    if preview_mode() {
        return ok();
    }
    MODE_CHANGE.fetch_add(1, Ordering::SeqCst);
    let code = unsafe { ChangeDisplaySettingsExW(wide(device).as_ptr(), null(), null_mut(), 0, null()) };
    if code == DISP_CHANGE_SUCCESSFUL { ok() } else { fail("Windows could not go back to the old display mode.") }
}

/// The same choices as Windows+P.
pub fn project(mode: &str) -> Value {
    use windows_sys::Win32::Devices::Display::*;
    let topology = match mode {
        "first" => SDC_TOPOLOGY_INTERNAL,
        "duplicate" => SDC_TOPOLOGY_CLONE,
        "extend" => SDC_TOPOLOGY_EXTEND,
        _ => return fail("Unknown display mode."),
    };
    if preview_mode() {
        return ok();
    }
    if unsafe { SetDisplayConfig(0, null(), 0, null(), SDC_APPLY | topology) } == 0 { ok() } else { fail("Windows found no second screen.") }
}

/* ---------- sound ---------- */

fn sound_device(input: bool, volume: Option<u32>, muted: Option<bool>) -> windows::core::Result<Value> {
    unsafe {
        let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
        let devices: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
        let device = devices.GetDefaultAudioEndpoint(if input { eCapture } else { eRender }, eConsole)?;
        let control: IAudioEndpointVolume = device.Activate(CLSCTX_ALL, None)?;
        if let Some(level) = volume {
            control.SetMasterVolumeLevelScalar(level.min(100) as f32 / 100.0, std::ptr::null())?;
        }
        if let Some(mute) = muted {
            control.SetMute(mute, std::ptr::null())?;
        }
        let name = device.OpenPropertyStore(STGM_READ)?.GetValue(&PKEY_Device_FriendlyName)?.to_string();
        Ok(json!({
            "name": name,
            "volume": (control.GetMasterVolumeLevelScalar()? * 100.0).round() as u32,
            "muted": control.GetMute()?.as_bool()
        }))
    }
}

/// The default device, or null when there is none.
pub fn sound(input: bool, volume: Option<u32>, muted: Option<bool>) -> Value {
    sound_device(input, volume, muted).unwrap_or(Value::Null)
}

/// Every connected device of one direction.
fn sound_devices(input: bool) -> Vec<Value> {
    let read = || -> windows::core::Result<Vec<Value>> {
        unsafe {
            let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
            let all: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
            let flow = if input { eCapture } else { eRender };
            let current = all.GetDefaultAudioEndpoint(flow, eConsole).and_then(|d| d.GetId()).map(|id| id.to_string().unwrap_or_default()).unwrap_or_default();
            let list = all.EnumAudioEndpoints(flow, DEVICE_STATE_ACTIVE)?;
            let mut out = Vec::new();
            for i in 0..list.GetCount()? {
                let device = list.Item(i)?;
                let id = device.GetId()?.to_string().unwrap_or_default();
                let name = device.OpenPropertyStore(STGM_READ)?.GetValue(&PKEY_Device_FriendlyName)?.to_string();
                out.push(json!({ "active": id == current, "id": id, "name": name }));
            }
            Ok(out)
        }
    };
    read().unwrap_or_default()
}

// Windows has no documented call to choose the default device. This is the interface that the
// Windows sound settings and tools such as EarTrumpet use. Only one of its functions is called.
#[windows_core::interface("f8679f50-850a-41cf-9c72-430f290290c8")]
unsafe trait IPolicyConfig: windows_core::IUnknown {
    fn unused_1(&self) -> windows_core::HRESULT;
    fn unused_2(&self) -> windows_core::HRESULT;
    fn unused_3(&self) -> windows_core::HRESULT;
    fn unused_4(&self) -> windows_core::HRESULT;
    fn unused_5(&self) -> windows_core::HRESULT;
    fn unused_6(&self) -> windows_core::HRESULT;
    fn unused_7(&self) -> windows_core::HRESULT;
    fn unused_8(&self) -> windows_core::HRESULT;
    fn unused_9(&self) -> windows_core::HRESULT;
    fn unused_10(&self) -> windows_core::HRESULT;
    fn set_default_endpoint(&self, id: windows_core::PCWSTR, role: i32) -> windows_core::HRESULT;
}
const POLICY_CONFIG: windows_core::GUID = windows_core::GUID::from_u128(0x870af99c_171d_4f9e_af0d_e63df40c2bc9);

pub fn set_sound_device(input: bool, id: &str) -> Value {
    if preview_mode() {
        return preview(|p| {
            let mut name = Value::Null;
            for d in p["sound"][if input { "inputs" } else { "outputs" }].as_array_mut().into_iter().flatten() {
                d["active"] = json!(d["id"] == json!(id));
                if d["id"] == json!(id) { name = d["name"].clone(); }
            }
            p["sound"][if input { "input" } else { "output" }]["name"] = name;
            ok()
        });
    }
    if !sound_devices(input).iter().any(|d| d["id"] == json!(id)) {
        return fail("This device is not connected.");
    }
    let set = || -> windows::core::Result<()> {
        unsafe {
            let config: IPolicyConfig = CoCreateInstance(&POLICY_CONFIG, None, CLSCTX_ALL)?;
            let id = wide(id);
            // Console, multimedia and communication: everything moves to the new device.
            for role in 0..3 {
                config.set_default_endpoint(windows_core::PCWSTR(id.as_ptr()), role).ok()?;
            }
            Ok(())
        }
    };
    if set().is_ok() { ok() } else { fail("Windows did not switch to this device.") }
}

pub fn set_sound(input: bool, volume: Option<u32>, muted: Option<bool>) -> Value {
    if preview_mode() {
        return preview(|p| {
            let d = &mut p["sound"][if input { "input" } else { "output" }];
            if let Some(v) = volume { d["volume"] = json!(v.min(100)); }
            if let Some(m) = muted { d["muted"] = json!(m); }
            ok()
        });
    }
    if sound(input, volume, muted).is_null() { fail("Windows has no sound device to change.") } else { ok() }
}

/* ---------- power timeouts ---------- */

const VIDEO: GUID = GUID::from_u128(0x7516b95f_f776_4464_8c53_06167f40cc99);
const VIDEO_OFF: GUID = GUID::from_u128(0x3c0bc021_c8a8_4e07_a973_6b14cbcb2b7e);
const SLEEP: GUID = GUID::from_u128(0x238c9fa8_0aad_41ed_83f4_97be242c8f20);
const SLEEP_AFTER: GUID = GUID::from_u128(0x29f6c1db_86da_48c5_9fdb_f2b67b1f44da);

const BUTTONS: GUID = GUID::from_u128(0x4f971e89_eebd_4455_a8de_9e59040e7347);
const POWER_BUTTON: GUID = GUID::from_u128(0x7648efa3_dd9c_4e3e_b566_50f929386280);
const SLEEP_BUTTON: GUID = GUID::from_u128(0x96996bc0_ad50_47ec_923b_6f41874dd9eb);
/// What kind of plan it is. Windows uses the power mode only with a balanced one (2).
const NO_GROUP: GUID = GUID::from_u128(0xfea3413e_7e05_4911_9a71_700331f1c294);
const PERSONALITY: GUID = GUID::from_u128(0x245d8541_3943_4422_b025_13a784f679b7);
/// "Power mode" of Windows Settings: best efficiency, balanced, best performance.
const POWER_MODES: [GUID; 3] = [
    GUID::from_u128(0x961cc777_2547_4f9d_8174_7d86181b8a7a),
    GUID::from_u128(0),
    GUID::from_u128(0xded574b5_45a0_4f42_8737_46345c09c238),
];

/// The two functions are in no header, but every Windows 10 and 11 has them.
fn overlay_function(name: &[u8]) -> Option<unsafe extern "system" fn() -> isize> {
    use windows_sys::Win32::System::LibraryLoader::{GetProcAddress, LoadLibraryExW, LOAD_LIBRARY_SEARCH_SYSTEM32};
    unsafe {
        let library = LoadLibraryExW(wide("powrprof.dll").as_ptr(), null_mut(), LOAD_LIBRARY_SEARCH_SYSTEM32);
        if library.is_null() { None } else { GetProcAddress(library, name.as_ptr()) }
    }
}

fn power_mode() -> Option<usize> {
    let read: unsafe extern "system" fn(*mut GUID) -> u32 = unsafe { std::mem::transmute(overlay_function(b"PowerGetActualOverlayScheme\0")?) };
    let mut now = POWER_MODES[1];
    if unsafe { read(&mut now) } != 0 {
        return None;
    }
    let same = |a: &GUID, b: &GUID| (a.data1, a.data2, a.data3, a.data4) == (b.data1, b.data2, b.data3, b.data4);
    POWER_MODES.iter().position(|m| same(m, &now))
}

fn set_power_mode(mode: usize) -> Value {
    let Some(guid) = POWER_MODES.get(mode) else { return fail("Unknown power setting.") };
    let Some(function) = overlay_function(b"PowerSetActiveOverlayScheme\0") else { return fail("This Windows has no power mode.") };
    let set: unsafe extern "system" fn(GUID) -> u32 = unsafe { std::mem::transmute(function) };
    if unsafe { set(*guid) } != 0 || power_mode() != Some(mode) { fail("Windows did not change the power mode.") } else { ok() }
}

const LID: GUID = GUID::from_u128(0x5ca83367_6e45_459f_a27b_476b1d01c936);

/// Timers of the active power plan in minutes, and what the power button and the lid do (0 nothing, 1 sleep, 2 hibernate, 3 shut down). The page reads them often, so no program is started for it.
fn power_timeouts() -> Value {
    let mut out = [0u32; 4];
    let mut keys = [3u32, 1, 1];
    let mut kind = 0;
    unsafe {
        let mut plan: *mut GUID = null_mut();
        if PowerGetActiveScheme(null_mut(), &mut plan) == 0 {
            for (i, (group, setting)) in [(VIDEO, VIDEO_OFF), (SLEEP, SLEEP_AFTER)].iter().enumerate() {
                PowerReadACValueIndex(null_mut(), plan, group, setting, &mut out[i * 2]);
                PowerReadDCValueIndex(null_mut(), plan, group, setting, &mut out[i * 2 + 1]);
            }
            PowerReadACValueIndex(null_mut(), plan, &BUTTONS, &POWER_BUTTON, &mut keys[0]);
            PowerReadACValueIndex(null_mut(), plan, &BUTTONS, &LID, &mut keys[1]);
            PowerReadACValueIndex(null_mut(), plan, &BUTTONS, &SLEEP_BUTTON, &mut keys[2]);
            PowerReadACValueIndex(null_mut(), plan, &NO_GROUP, &PERSONALITY, &mut kind);
            LocalFree(plan.cast());
        }
    }
    let [monitor_ac, monitor_dc, sleep_ac, sleep_dc] = out.map(|seconds| seconds / 60);
    json!({ "monitorAc": monitor_ac, "monitorDc": monitor_dc, "sleepAc": sleep_ac, "sleepDc": sleep_dc, "button": keys[0], "lid": keys[1], "sleepButton": keys[2], "mode": power_mode(), "modeWorks": kind == 2 })
}

fn set_power_key(id: &str, action: u32) -> Value {
    if action > 3 {
        return fail("Unknown power setting.");
    }
    // On battery and plugged in do the same.
    for args in [vec!["/setacvalueindex", "SCHEME_CURRENT", "SUB_BUTTONS", id], vec!["/setdcvalueindex", "SCHEME_CURRENT", "SUB_BUTTONS", id], vec!["/setactive", "SCHEME_CURRENT"]] {
        let mut args: Vec<String> = args.into_iter().map(String::from).collect();
        if args.len() == 4 {
            args.push(action.to_string());
        }
        let (code, out, err) = run_process("powercfg.exe", &args);
        if code != 0 {
            return fail(&tail(&format!("{out} {err}"), 200));
        }
    }
    ok()
}

pub fn set_power_timeout(name: &str, minutes: u32) -> Value {
    let setting = match name {
        "monitorAc" => "monitor-timeout-ac",
        "monitorDc" => "monitor-timeout-dc",
        "sleepAc" => "standby-timeout-ac",
        "sleepDc" => "standby-timeout-dc",
        "button" => "PBUTTONACTION",
        "lid" => "LIDACTION",
        "sleepButton" => "SBUTTONACTION",
        "mode" => "",
        _ => return fail("Unknown power setting."),
    };
    if minutes > 600 {
        return fail("Choose 10 hours or less.");
    }
    if preview_mode() {
        return preview(|p| { p["power"][name] = json!(minutes); ok() });
    }
    if !is_admin() {
        return fail(ADMIN_NEEDED);
    }
    if name == "mode" {
        return set_power_mode(minutes as usize);
    }
    if ["button", "lid", "sleepButton"].contains(&name) {
        return set_power_key(setting, minutes);
    }
    let (code, out, err) = run_process("powercfg.exe", &["/change".into(), setting.into(), minutes.to_string()]);
    if code == 0 { ok() } else { fail(&tail(&format!("{out} {err}"), 200)) }
}

/* ---------- installed apps ---------- */

struct InstalledApp {
    id: String,
    uninstall: String,
    view: Value,
}

fn installed_apps() -> Vec<InstalledApp> {
    let mut out: Vec<InstalledApp> = Vec::new();
    let places: [(HKEY, u32, &str); 3] =
        [(HKEY_LOCAL_MACHINE, KEY_WOW64_64KEY, "m64"), (HKEY_LOCAL_MACHINE, KEY_WOW64_32KEY, "m32"), (HKEY_CURRENT_USER, 0, "u")];
    for (root, view, tag) in places {
        let Ok(base) = RegKey::predef(root).open_subkey_with_flags(UNINSTALL, KEY_READ | view) else { continue };
        for key in base.enum_keys().flatten() {
            let Ok(app) = base.open_subkey_with_flags(&key, KEY_READ | view) else { continue };
            let get = |name: &str| app.get_value::<String, _>(name).unwrap_or_default().trim().to_string();
            // Some parts of Windows, such as Remote Desktop, have only a name for every language.
            let name = Some(get("DisplayName")).filter(|n| !n.is_empty()).unwrap_or_else(|| localized(&get("DisplayName_Localized")));
            let uninstall = get("UninstallString");
            let hidden = app.get_value::<u32, _>("SystemComponent").unwrap_or(0) == 1 || !get("ParentKeyName").is_empty();
            if name.is_empty() || uninstall.is_empty() || hidden {
                continue;
            }
            let version = get("DisplayVersion");
            if out.iter().any(|a| a.view["name"] == json!(name) && a.view["version"] == json!(version)) {
                continue;
            }
            let id = format!("{tag}|{key}");
            let size = app.get_value::<u32, _>("EstimatedSize").unwrap_or(0) / 1024;
            let view = json!({ "id": id, "name": name, "publisher": get("Publisher"), "version": version, "sizeMb": size });
            out.push(InstalledApp { id, uninstall, view });
        }
    }
    out.extend(store_packages());
    out.sort_by_key(|a| a.view["name"].as_str().unwrap_or("").to_lowercase());
    out
}

/// Text such as "@C:\\Windows\\System32\\mstsc.exe,-4000" in the language of Windows.
fn localized(text: &str) -> String {
    if !text.starts_with('@') {
        return String::new();
    }
    let mut out = [0u16; 260];
    let done = unsafe { windows_sys::Win32::UI::Shell::SHLoadIndirectString(wide(text).as_ptr(), out.as_mut_ptr(), out.len() as u32, null_mut()) };
    if done != 0 {
        return String::new();
    }
    String::from_utf16_lossy(&out[..out.iter().position(|c| *c == 0).unwrap_or(0)]).trim().to_string()
}

/// Windows, winget, the Xbox sign-in (Minecraft) and the Store need these, so the list does not offer them.
const NEEDED_PACKAGES: [&str; 5] =
    ["Microsoft.SecHealthUI", "Microsoft.DesktopAppInstaller", "Microsoft.XboxIdentityProvider", "Microsoft.StorePurchaseApp", "Microsoft.ApplicationCompatibilityEnhancements"];

/// Apps from the Store of this user. The page reads the list often, so names are kept: Windows needs longer for them.
fn store_packages() -> Vec<InstalledApp> {
    use windows::ApplicationModel::{Package, PackageSignatureKind};
    static NAMES: Mutex<BTreeMap<String, (String, String)>> = Mutex::new(BTreeMap::new());
    let _ = crate::updates::init_com();
    let Ok(found) = windows::Management::Deployment::PackageManager::new().and_then(|m| m.FindPackagesByUserSecurityId(&windows_core::HSTRING::new())) else { return Vec::new() };
    let mut names = NAMES.lock().unwrap_or_else(|e| e.into_inner());
    let mut read = |package: &Package| -> windows::core::Result<Option<InstalledApp>> {
        let id = package.Id()?;
        let (short, full) = (id.Name()?.to_string(), id.FullName()?.to_string());
        if package.IsFramework()? || package.IsResourcePackage()? || package.SignatureKind()? == PackageSignatureKind::System || NEEDED_PACKAGES.contains(&short.as_str()) {
            return Ok(None);
        }
        if !names.contains_key(&full) {
            let name = package.DisplayName().map(|n| n.to_string()).unwrap_or_default();
            let maker = package.PublisherDisplayName().map(|n| n.to_string()).unwrap_or_default();
            names.insert(full.clone(), (if name.is_empty() || name.starts_with("ms-resource") { short } else { name }, maker));
        }
        let (name, maker) = names[&full].clone();
        let v = id.Version()?;
        let version = format!("{}.{}.{}.{}", v.Major, v.Minor, v.Build, v.Revision);
        let view = json!({ "id": format!("s|{full}"), "name": name, "publisher": maker, "version": version, "sizeMb": 0 });
        Ok(Some(InstalledApp { id: format!("s|{full}"), uninstall: String::new(), view }))
    };
    found.into_iter().filter_map(|p| read(&p).ok().flatten()).collect()
}

/// Removes a Store app of this user, as Settings does.
fn remove_package(full: &str) -> Value {
    let _ = crate::updates::init_com();
    let work = || -> windows::core::Result<String> {
        let result = windows::Management::Deployment::PackageManager::new()?.RemovePackageAsync(&windows_core::HSTRING::from(full))?.join()?;
        result.ErrorText().map(|t| t.to_string())
    };
    match work() {
        Ok(text) if text.is_empty() => ok(),
        Ok(text) => fail(&tail(&text, 200)),
        Err(e) => fail(&format!("Windows did not remove this app. {}", tail(&e.message(), 200))),
    }
}

/// Names of the installed apps in lower case, for the app list. Store apps are included.
pub fn installed_names() -> Vec<String> {
    let lower = |v: &Value| v["name"].as_str().unwrap_or("").to_lowercase();
    if preview_mode() {
        return preview(|p| p["apps"]["apps"].as_array().map(|l| l.iter().map(lower).collect()).unwrap_or_default());
    }
    installed_apps().iter().map(|a| lower(&a.view)).chain(crate::bar::apps()["apps"].as_array().into_iter().flatten().map(lower)).collect()
}

/// Put quotes around the program path when the uninstaller entry has none.
fn quoted_command(command: &str) -> String {
    let lower = command.to_ascii_lowercase();
    match lower.find(".exe") {
        Some(end) if !command.starts_with('"') && command[..end].contains(' ') => {
            format!("\"{}\"{}", &command[..end + 4], &command[end + 4..])
        }
        _ => command.to_string(),
    }
}

/// Opens the app's own uninstaller. The command comes from the registry, never from the page.
pub fn uninstall_app(id: &str) -> Value {
    if preview_mode() {
        return preview(|p| {
            if let Some(list) = p["apps"]["apps"].as_array_mut() {
                list.retain(|a| a["id"] != json!(id));
            }
            ok()
        });
    }
    let Some(app) = installed_apps().into_iter().find(|a| a.id == id) else { return fail("This app is no longer installed.") };
    if let Some(full) = app.id.strip_prefix("s|") {
        return remove_package(full);
    }
    let command = quoted_command(&app.uninstall).replace("MsiExec.exe /I", "MsiExec.exe /X");
    if run_as_user(&format!("cmd.exe /d /c start \"\" {command}")) { ok() } else { fail("The uninstaller could not be started.") }
}

/* ---------- startup apps ---------- */

struct StartupApp {
    id: String,
    name: String,
    shown: String,
    command: String,
    root: HKEY,
    approved: String,
    enabled: bool,
}

impl StartupApp {
    fn view(&self) -> Value {
        json!({ "id": self.id, "name": self.shown.trim_end_matches(".lnk"), "command": self.command, "enabled": self.enabled })
    }
}

fn startup_apps() -> Vec<StartupApp> {
    let mut out = Vec::new();
    let mut add = |tag: &str, root: HKEY, approved: &str, name: String, command: String| {
        let approved = format!("{APPROVED}\\{approved}");
        let state = RegKey::predef(root).open_subkey(&approved).and_then(|k| k.get_raw_value(&name));
        // Windows sets the lowest bit of the first byte when an entry is turned off.
        let enabled = state.map(|v| v.bytes.first().is_none_or(|b| b & 1 == 0)).unwrap_or(true);
        // Firefox adds an id to its name: Mozilla-Firefox-308046B0AF4A39CB.
        let shown = match name.rsplit_once('-') {
            Some((start, id)) if id.len() == 16 && id.chars().all(|c| c.is_ascii_hexdigit()) => start.replace('-', " "),
            _ => name.clone(),
        };
        out.push(StartupApp { id: format!("{tag}|{name}"), shown, name, command, root, approved, enabled });
    };
    for (tag, root, path, approved) in [
        ("user", HKEY_CURRENT_USER, RUN, "Run"),
        ("pc", HKEY_LOCAL_MACHINE, RUN, "Run"),
        ("pc32", HKEY_LOCAL_MACHINE, RUN32, "Run32"),
    ] {
        let Ok(key) = RegKey::predef(root).open_subkey(path) else { continue };
        for (name, _) in key.enum_values().flatten() {
            let command = key.get_value::<String, _>(&name).unwrap_or_default();
            if !name.is_empty() && !command.is_empty() {
                add(tag, root, approved, name, command);
            }
        }
    }
    for (tag, root, base) in [("folder", HKEY_CURRENT_USER, "APPDATA"), ("pcfolder", HKEY_LOCAL_MACHINE, "ProgramData")] {
        let Some(base) = std::env::var_os(base) else { continue };
        let folder = std::path::Path::new(&base).join(r"Microsoft\Windows\Start Menu\Programs\Startup");
        for file in std::fs::read_dir(folder).into_iter().flatten().flatten() {
            let name = file.file_name().to_string_lossy().to_string();
            if !name.eq_ignore_ascii_case("desktop.ini") {
                add(tag, root, "StartupFolder", name, file.path().to_string_lossy().to_string());
            }
        }
    }
    out.sort_by_key(|a| a.name.to_lowercase());
    out
}

pub fn set_startup_app(id: &str, enabled: bool) -> Value {
    if preview_mode() {
        return preview(|p| {
            for app in p["startup"]["apps"].as_array_mut().into_iter().flatten() {
                if app["id"] == json!(id) { app["enabled"] = json!(enabled); }
            }
            ok()
        });
    }
    let Some(app) = startup_apps().into_iter().find(|a| a.id == id) else { return fail("This startup app no longer exists.") };
    // The same value that Task Manager writes: a state byte, then the time it was turned off.
    let mut bytes = vec![if enabled { 2u8 } else { 3 }, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    if !enabled {
        let since_1970 = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_nanos() as u64 / 100).unwrap_or(0);
        bytes[4..].copy_from_slice(&(since_1970 + 116_444_736_000_000_000).to_le_bytes());
    }
    let saved = RegKey::predef(app.root)
        .create_subkey(&app.approved)
        .and_then(|(key, _)| key.set_raw_value(&app.name, &RegValue { vtype: REG_BINARY, bytes: bytes.into() }));
    match saved {
        Ok(()) => ok(),
        Err(e) => fail(&format!("Windows did not save this change. {e}")),
    }
}

/* ---------- time zone ---------- */

fn zones() -> Vec<Value> {
    let mut list: Vec<(i32, String, String)> = Vec::new();
    if let Ok(base) = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(ZONES) {
        for id in base.enum_keys().flatten() {
            let Ok(zone) = base.open_subkey(&id) else { continue };
            let name: String = zone.get_value("Display").unwrap_or_else(|_| id.clone());
            // The first field of TZI is the offset from UTC in minutes, with the opposite sign.
            let bias = zone.get_raw_value("TZI").ok().and_then(|v| Some(i32::from_le_bytes(v.bytes.get(..4)?.try_into().ok()?)));
            list.push((-bias.unwrap_or(0), name, id));
        }
    }
    list.sort();
    list.into_iter().map(|(_, name, id)| json!({ "id": id, "name": name })).collect()
}

/// Keyboards of Windows as the answer file wants them: language and layout, for example 0407:00000407.
fn keyboards() -> Vec<Value> {
    let mut list: Vec<(String, String)> = Vec::new();
    if let Ok(base) = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(KEYBOARDS) {
        for id in base.enum_keys().flatten().filter(|id| id.len() == 8 && id.chars().all(|c| c.is_ascii_hexdigit())) {
            // Layouts that start with a, d or e belong to other programs or need an own input program.
            if !id.starts_with('0') {
                continue;
            }
            if let Ok(name) = base.open_subkey(&id).and_then(|k| k.get_value::<String, _>("Layout Text")) {
                list.push((name, format!("{}:{}", &id[4..], id).to_lowercase()));
            }
        }
    }
    list.sort();
    list.into_iter().map(|(name, id)| json!({ "id": id, "name": name })).collect()
}

/// The first keyboard of the signed-in user.
fn current_keyboard() -> String {
    let user = RegKey::predef(HKEY_CURRENT_USER);
    let read = |path: &str, name: &str| user.open_subkey(path).and_then(|k| k.get_value::<String, _>(name)).ok();
    let first = read(r"Keyboard Layout\Preload", "1").unwrap_or_default();
    let layout = read(r"Keyboard Layout\Substitutes", &first).unwrap_or_else(|| first.clone());
    if first.len() != 8 || layout.len() != 8 || !first.is_ascii() || !layout.is_ascii() {
        return String::new();
    }
    format!("{}:{}", &first[4..], layout).to_lowercase()
}

pub fn iso_defaults() -> Value {
    if preview_mode() {
        return json!({ "timeZone": "W. Europe Standard Time", "zones": zones(), "keyboard": "0407:00000407", "keyboards": keyboards(), "browsers": crate::store::browsers() });
    }
    json!({ "timeZone": current_zone(), "zones": zones(), "keyboard": current_keyboard(), "keyboards": keyboards(), "browsers": crate::store::browsers() })
}

fn current_zone() -> String {
    RegKey::predef(HKEY_LOCAL_MACHINE)
        .open_subkey(r"SYSTEM\CurrentControlSet\Control\TimeZoneInformation")
        .and_then(|k| k.get_value::<String, _>("TimeZoneKeyName"))
        .map(|s| s.trim_end_matches('\0').to_string())
        .unwrap_or_default()
}

pub fn set_time_zone(id: &str) -> Value {
    if preview_mode() {
        return preview(|p| { p["time"]["current"] = json!(id); ok() });
    }
    if !zones().iter().any(|z| z["id"] == json!(id)) {
        return fail("Unknown time zone.");
    }
    let (code, out, err) = run_process("tzutil.exe", &["/s".into(), id.to_string()]);
    if code == 0 { ok() } else { fail(&tail(&format!("{out} {err}"), 200)) }
}

/* ---------- this PC ---------- */

fn pc_name(kind: &str) -> String {
    RegKey::predef(HKEY_LOCAL_MACHINE)
        .open_subkey(format!(r"SYSTEM\CurrentControlSet\Control\ComputerName\{kind}"))
        .and_then(|k| k.get_value("ComputerName"))
        .unwrap_or_default()
}

fn pending_name() -> String {
    let next = pc_name("ComputerName");
    if next.eq_ignore_ascii_case(&pc_name("ActiveComputerName")) { String::new() } else { next }
}

fn drives() -> Vec<Value> {
    let mask = unsafe { GetLogicalDrives() };
    let mut out = Vec::new();
    for i in 0..26u8 {
        let letter = format!("{}:", (b'A' + i) as char);
        let root = wide(&format!("{letter}\\"));
        // 3 = fixed disk
        if mask & (1 << i) == 0 || unsafe { GetDriveTypeW(root.as_ptr()) } != 3 {
            continue;
        }
        let (mut total, mut free, mut label) = (0u64, 0u64, [0u16; 64]);
        unsafe {
            if GetDiskFreeSpaceExW(root.as_ptr(), null_mut(), &mut total, &mut free) == 0 {
                continue;
            }
            GetVolumeInformationW(root.as_ptr(), label.as_mut_ptr(), 64, null_mut(), null_mut(), null_mut(), null_mut(), 0);
        }
        let gb = |bytes: u64| (bytes as f64 / 1_073_741_824.0 * 10.0).round() / 10.0;
        out.push(json!({ "letter": letter, "label": text(&label), "totalGb": gb(total), "freeGb": gb(free) }));
    }
    out
}

fn valid_pc_name(name: &str) -> bool {
    (1..=15).contains(&name.len())
        && name.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
        && !name.starts_with('-')
        && !name.ends_with('-')
        && !name.chars().all(|c| c.is_ascii_digit())
}

pub fn rename_pc(name: &str) -> Value {
    let name = name.trim();
    if !valid_pc_name(name) {
        return fail("Use 1 to 15 letters, numbers or hyphens. A name cannot be only numbers.");
    }
    if preview_mode() {
        return preview(|p| { p["about"]["pendingName"] = json!(name); ok() });
    }
    if !is_admin() {
        return fail(ADMIN_NEEDED);
    }
    if unsafe { SetComputerNameExW(ComputerNamePhysicalDnsHostname, wide(name).as_ptr()) } != 0 { ok() } else { fail("Windows did not accept this name.") }
}

/// Read-only checks of the helpers above, for --self-test.
pub fn self_test() -> Result<(), String> {
    let unquoted = quoted_command(r"C:\Program Files\App\unins000.exe /S");
    if unquoted != r#""C:\Program Files\App\unins000.exe" /S"# || quoted_command("MsiExec.exe /X{1}") != "MsiExec.exe /X{1}" {
        return Err(format!("Uninstall command quoting is wrong: {unquoted}"));
    }
    for (name, good) in [("GAMING-PC", true), ("", false), ("-pc", false), ("12345", false), ("a b", false), ("ABCDEFGHIJKLMNOP", false)] {
        if valid_pc_name(name) != good {
            return Err(format!("PC name check is wrong for [{name}]"));
        }
    }
    if settings_page_uri("pen").is_none() || settings_page_uri("../evil").is_some() {
        return Err("Settings page list is wrong".into());
    }
    let zone = read("time")?;
    if zone["zones"].as_array().map_or(0, |z| z.len()) < 50 || !zone["zones"].as_array().is_some_and(|z| z.iter().any(|z| z["id"] == zone["current"])) {
        return Err("Time zones could not be read".into());
    }
    if read("about")?["drives"].as_array().is_none_or(|d| d.is_empty()) {
        return Err("No drive was found".into());
    }
    for section in ["display", "sound", "power", "apps", "startup"] {
        read(section)?;
    }
    Ok(())
}
