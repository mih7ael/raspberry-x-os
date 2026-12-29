//! Windows settings that the app shows itself, so nobody has to open the Settings app (user decision).
//! `read` only looks. `act` changes one thing, only on Raspberry X OS and with administrator rights.
//! What has no Windows API runs `parts.ps1`, which is part of this program.

use crate::launch::program_runs;
use crate::shell::{run_as_user, wide};
use crate::updates::{self, format_utc, unix_now};
use crate::{fail, hidden_command, is_admin, ok, preview_mode, run_process, rx_os};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::fs;
use std::net::{IpAddr, Ipv4Addr};
use std::os::windows::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::ptr::{null, null_mut};
use std::sync::{Mutex, TryLockError};
use std::time::{Duration, SystemTime};
use tauri::{Manager, WebviewWindow, Wry};
use tauri_plugin_dialog::{DialogExt, FileDialogBuilder};
use windows::core::{Interface, Result as WinResult, HSTRING};
use windows::Foundation::Uri;
use windows::Networking::Connectivity::NetworkInformation;
use windows::Networking::NetworkOperators::{NetworkOperatorTetheringManager, TetheringCapability, TetheringOperationStatus, TetheringOperationalState};
use windows::Storage::StorageFile;
use windows::Media::Audio::{SetDefaultSpatialAudioFormatStatus, SpatialAudioDeviceConfiguration, SpatialAudioFormatSubtype};
use windows::Media::Devices::{AudioDeviceRole, MediaDevice};
use windows::System::UserProfile::LockScreen;
use windows::Win32::Media::Audio::{eConsole, eRender, AudioSessionStateExpired, IAudioSessionControl2, IAudioSessionManager2, IMMDeviceEnumerator, ISimpleAudioVolume, MMDeviceEnumerator};
use windows::Win32::System::Com::{CoCreateInstance, CLSCTX_ALL};
use windows_sys::Win32::Devices::Display::*;
use windows_sys::Win32::Foundation::CloseHandle;
use windows_sys::Win32::Graphics::Gdi::{AddFontResourceW, RemoveFontResourceW};
use windows_sys::Win32::Networking::WinInet::{InternetSetOptionW, INTERNET_OPTION_REFRESH, INTERNET_OPTION_SETTINGS_CHANGED};
use windows_sys::Win32::System::Threading::{OpenProcess, QueryFullProcessImageNameW, PROCESS_QUERY_LIMITED_INFORMATION};
use windows_sys::Win32::UI::Shell::{SHEmptyRecycleBinW, SHQueryRecycleBinW, SHERB_NOCONFIRMATION, SHERB_NOPROGRESSUI, SHERB_NOSOUND, SHQUERYRBINFO};
use windows_sys::Win32::UI::WindowsAndMessaging::{SendNotifyMessageW, SystemParametersInfoW, HWND_BROADCAST, SPIF_SENDCHANGE, SPIF_UPDATEINIFILE, SPI_SETCURSORS, WM_FONTCHANGE};
use winreg::enums::*;
use winreg::{RegKey, RegValue};

/// Bigger jobs that must not run twice, for example a repair.
static LONG: Mutex<()> = Mutex::new(());
static PREVIEW: Mutex<Option<Value>> = Mutex::new(None);

fn user() -> RegKey {
    RegKey::predef(HKEY_CURRENT_USER)
}

fn machine() -> RegKey {
    RegKey::predef(HKEY_LOCAL_MACHINE)
}

fn str_of<'a>(data: &'a Value, name: &str) -> &'a str {
    data[name].as_str().unwrap_or("").trim()
}

fn has_id(list: &[Value], id: &str) -> bool {
    !id.is_empty() && list.iter().any(|x| x["id"] == json!(id))
}

/// Ends an action. Windows errors are shown in one sentence.
fn done(result: WinResult<()>, message: &str) -> Value {
    match result {
        Ok(()) => ok(),
        Err(e) => fail(&format!("{message} {}", e.message())),
    }
}

fn saved(result: std::io::Result<()>) -> Value {
    result.map_or_else(|e| fail(&format!("Windows did not save this. {e}")), |_| ok())
}

/// Runs a part of parts.ps1. The values go through the environment, never into the command line.
fn script(part: &str, data: &Value) -> Value {
    let args = ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", include_str!("parts.ps1")].map(String::from);
    match hidden_command("powershell.exe", &args).env("RX_PART", part).env("RX_DATA", data.to_string()).output() {
        Ok(out) => {
            let text = String::from_utf8_lossy(&out.stdout);
            text.lines().rev().find_map(|l| serde_json::from_str::<Value>(l.trim_start_matches('\u{feff}').trim()).ok().filter(Value::is_object)).unwrap_or_else(|| fail("Windows did not answer."))
        }
        Err(e) => fail(&format!("PowerShell did not start. {e}")),
    }
}

/* ---------- preview: a simulated PC that lives only in memory ---------- */

fn fixture() -> Value {
    json!({
        "removable": { "list": [
            { "id": "u1", "name": "Windows cumulative update (KB5098122)", "date": 1_796_800_000 },
            { "id": "u2", "name": ".NET Framework update (KB5098001)", "date": 1_796_700_000 }
        ] },
        "ip": { "list": [
            { "id": "Ethernet", "connected": true, "dhcp": true, "servers": [], "ip": "192.168.0.20", "mask": "255.255.255.0", "gateway": "192.168.0.1" },
            { "id": "Wi-Fi", "connected": true, "dhcp": true, "servers": ["1.1.1.1", "1.0.0.1"], "ip": "192.168.0.21", "mask": "255.255.255.0", "gateway": "192.168.0.1" }
        ] },
        "eee": { "list": [{ "id": "Ethernet", "on": true }] },
        "proxy": { "on": false, "address": "", "bypass": "" },
        "vpn": { "list": [{ "id": "Home", "server": "vpn.example.com", "connected": false }] },
        "hotspot": { "available": true, "on": false, "name": "RASPBERRY-X", "password": "raspberry" },
        "features": { "list": FEATURES.map(|id| json!({ "id": id, "on": id == "WindowsMediaPlayer" })) },
        "languages": { "list": [{ "id": "en-US", "display": true }, { "id": "de-DE", "display": false }] },
        "keyboards": { "list": [{ "id": "0409:00000409" }, { "id": "0407:00000407" }] },
        "license": { "active": true, "key": "3V66T" },
        "cleanup": { "list": [{ "id": "temp", "bytes": 1_840_000_000u64 }, { "id": "bin", "bytes": 620_000_000 }, { "id": "crashes", "bytes": 96_000_000 }] },
        "accent": { "color": "#e3114b" },
        "lock": { "kind": "raspberry", "picture": "" },
        "fonts": { "list": [{ "id": "Raspberry Sans" }] },
        "mixer": { "sounds": true, "list": [{ "id": "Discord", "volume": 80, "muted": false }, { "id": "Spotify", "volume": 55, "muted": false }] },
        "pointer": { "size": 1, "black": false },
        "touchpad": { "tap": true, "reverse": true, "speed": 10, "sensitivity": 2 },
        "tools": { "magnifier": false, "narrator": false },
        "account": { "local": true, "name": "Raspberry", "login": "Raspberry" },
        "undo": { "saved": true, "late": false, "at": "2026-12-21T12:00:00Z" },
        "compact": { "on": false },
        "spatial": { "available": true, "on": false },
        "scale": { "list": [{ "id": "preview", "scale": 100, "scales": [100, 125, 150, 175, 200], "hdr": false }] }
    })
}

fn preview<T>(f: impl FnOnce(&mut Value) -> T) -> T {
    let mut slot = PREVIEW.lock().unwrap_or_else(|e| e.into_inner());
    f(slot.get_or_insert_with(fixture))
}

pub fn reset_preview() {
    *PREVIEW.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

/// `set` changes values, `add` and `remove` change the list. Everything else only looks finished.
fn preview_act(part: &str, action: &str, data: &Value) -> Value {
    std::thread::sleep(Duration::from_millis(400));
    preview(|p| {
        let part = &mut p[part];
        let same = |x: &Value| x["id"] == data["id"];
        let list = part["list"].as_array_mut();
        match (action, list) {
            ("add", Some(list)) if data["id"].is_string() => list.push(data.clone()),
            ("remove", Some(list)) => list.retain(|x| !same(x)),
            ("use", Some(list)) => list.iter_mut().for_each(|x| x["display"] = json!(same(x))),
            ("clean", Some(list)) => list.iter_mut().filter(|x| data["ids"].as_array().is_some_and(|ids| ids.contains(&x["id"]))).for_each(|x| x["bytes"] = json!(0)),
            ("connect" | "disconnect", Some(list)) => list.iter_mut().filter(|x| same(x)).for_each(|x| x["connected"] = json!(action == "connect")),
            ("dns" | "static" | "dhcp" | "set", list) => {
                let target = match list {
                    Some(list) if data["id"].is_string() => list.iter_mut().find(|x| same(x)),
                    _ => Some(part),
                };
                if let (Some(target), Some(values)) = (target, data.as_object()) {
                    for (name, value) in values {
                        target[name.as_str()] = value.clone();
                    }
                    if action != "dns" && action != "set" {
                        target["dhcp"] = json!(action == "dhcp");
                    }
                }
            }
            _ => {}
        }
    });
    json!({ "ok": true, "restart": matches!((part, action), ("removable", _) | ("features", _)) })
}

/* ---------- entry points ---------- */

pub fn read(part: &str) -> Result<Value, String> {
    if preview_mode() {
        return preview(|p| p.get(part).cloned()).ok_or_else(|| "Unknown setting.".into());
    }
    let list = |items: Vec<Value>| json!({ "list": items });
    let from_script = |part: &str, data: Value| {
        let answer = script(part, &data);
        if answer["ok"] == json!(true) { Ok(answer) } else { Err(answer["message"].as_str().unwrap_or("Windows did not answer.").to_string()) }
    };
    Ok(match part {
        "removable" => list(removable()),
        "ip" => list(addresses()),
        "eee" => list(energy_saving()),
        "proxy" => proxy(),
        "vpn" => from_script("vpn/read", json!({}))?,
        "hotspot" => hotspot().unwrap_or_else(|_| json!({ "available": false, "on": false, "name": "", "password": "" })),
        "features" => from_script("features/read", json!({ "names": FEATURES }))?,
        "languages" => list(languages()),
        "keyboards" => from_script("keyboards/read", json!({}))?,
        "license" => from_script("license/read", json!({}))?,
        "cleanup" => list(cleanup_sizes()),
        "accent" => json!({ "color": accent() }),
        "lock" => lock_picture(),
        "fonts" => list(fonts().into_iter().map(|(name, _)| json!({ "id": name })).collect()),
        "mixer" => json!({ "sounds": sounds_on(), "list": mixer(None).unwrap_or_default() }),
        "pointer" => pointer(),
        "touchpad" => touchpad(),
        "tools" => json!({ "magnifier": program_runs("magnify.exe"), "narrator": program_runs("narrator.exe") }),
        "scale" => list(scales()),
        "account" => from_script("account/read", json!({}))?,
        "undo" => undo_state(),
        "compact" => json!({ "on": windows_is_compact() }),
        "spatial" => spatial_sound().map_or_else(|_| json!({ "available": false, "on": false }), |on| json!({ "available": on.is_some(), "on": on == Some(true) })),
        _ => return Err("Unknown setting.".into()),
    })
}

pub fn act(window: &WebviewWindow, part: &str, action: &str, data: &Value) -> Value {
    // The file dialogs also open in the preview, but there nothing is done with the file.
    let picked = match (part, action) {
        ("fonts", "add") => pick(window, "Choose a font", "Fonts", &["ttf", "otf", "ttc"]),
        ("lock", "pick") => pick(window, "Choose a picture for the lock screen", "Pictures", &["png", "jpg", "jpeg", "bmp"]),
        _ => Some(PathBuf::new()),
    };
    let Some(file) = picked else { return json!({ "ok": true, "canceled": true }) };
    if preview_mode() {
        let mut data = data.clone();
        if file.is_absolute() {
            data = json!({ "id": file.file_stem().unwrap_or_default().to_string_lossy() });
        }
        if part == "lock" {
            let picture = if action == "pick" { crate::picture_url(&file) } else { String::new() };
            preview(|p| p["lock"] = json!({ "kind": if action == "pick" { "custom" } else { action }, "picture": picture }));
            return ok();
        }
        if part == "updates" || data["pause"] == json!(true) {
            updates::pause_in_preview(action != "resume");
        }
        return preview_act(part, action, &data);
    }
    if !rx_os() {
        return fail(crate::NOT_RX_OS);
    }
    if !is_admin() {
        return fail("Administrator rights are required for this change.");
    }
    let id = str_of(data, "id");
    let long = |work: &dyn Fn() -> Value| match LONG.try_lock() {
        Err(TryLockError::WouldBlock) => fail("Windows is still busy with the last step. Wait until it is finished."),
        _guard => work(),
    };
    match (part, action) {
        ("removable", "remove") => long(&|| remove_update(id, data["pause"] == json!(true))),
        ("updates", "pause") => saved(updates::set_pause(true)),
        ("updates", "resume") => saved(updates::set_pause(false)),
        ("ip", "dns" | "static" | "dhcp") => change_address(action, id, data),
        ("eee", "set") => long(&|| set_energy_saving(id, data["on"].as_bool())),
        ("proxy", "set") => set_proxy(data),
        ("vpn", "add") => add_vpn(data),
        ("vpn", "remove" | "disconnect") if valid_vpn_name(id) => script(&format!("vpn/{action}"), data),
        // Windows asks for the name and password itself. The app never sees them.
        ("vpn", "connect") if valid_vpn_name(id) => if run_as_user(&format!("rasphone.exe -d \"{id}\"")) { ok() } else { fail("Windows did not open the VPN.") },
        ("hotspot", "set") => done(set_hotspot(data), "The hotspot could not be changed."),
        ("features", "set") if FEATURES.contains(&id) => long(&|| script("features/set", data)),
        ("languages", "add" | "use" | "remove") if valid_language(id) => long(&|| script(&format!("languages/{action}"), data)),
        ("keyboards", "add" | "remove") if valid_keyboard(id) => script(&format!("keyboards/{action}"), data),
        ("license", "key") if valid_key(str_of(data, "key")) => long(&|| script("license/key", data)),
        ("license", "key") => fail("A product key has 25 letters and numbers, in five groups."),
        ("license", "activate") => long(&|| script("license/activate", &json!({}))),
        ("repair", "run") => long(&|| script("repair/run", &json!({}))),
        ("cleanup", "clean") => long(&|| clean(data)),
        ("scan", "quick" | "update") => long(&|| script(&format!("scan/{action}"), &json!({}))),
        ("accent", "set") => set_accent(str_of(data, "color")),
        ("lock", "pick" | "raspberry" | "black") => choose_lock_picture(action, &file),
        ("fonts", "add") => add_font(&file),
        ("fonts", "remove") => remove_font(id),
        ("mixer", "set") if data["sounds"].is_boolean() => saved(set_sounds(data["sounds"] == json!(true))),
        ("mixer", "set") => done(mixer(Some(data)).map(drop), "The volume could not be changed."),
        ("pointer", "set") => saved(set_pointer(data)),
        ("touchpad", "set") => saved(set_touchpad(data)),
        ("tools", "set") => set_tool(data),
        ("scale", "set") => set_scale(id, data),
        ("account", "set") if valid_account_name(str_of(data, "name")) => script("account/set", &json!({ "name": str_of(data, "name") })),
        ("account", "set") => fail("Use up to 64 letters."),
        ("undo", "point") => long(&|| crate::thispc::restore_point().map_or_else(|message| fail(&message), |_| ok())),
        ("undo", "revert") => long(&|| crate::revert_changes(&crate::app_root())),
        ("compact", "set") => long(&|| set_compact(data["on"] == json!(true))),
        ("spatial", "set") => done(set_spatial_sound(data["on"] == json!(true)), "Windows did not change the spatial sound."),
        ("repair", "counters") => long(&|| script("repair/counters", &json!({}))),
        ("repair", "allSettings") => script("repair/allSettings", &json!({})),
        ("recovery", "reset") => if run_as_user("systemreset.exe -factoryreset") { ok() } else { fail("Windows did not open the reset.") },
        ("recovery", "start") => if run_process("shutdown.exe", &["/r", "/o", "/t", "0"].map(String::from)).0 == 0 { ok() } else { fail("Windows did not restart.") },
        _ => fail("Unknown setting."),
    }
}

/// Without a folder Windows opens System32, because the start task runs there.
pub fn start_in(dialog: FileDialogBuilder<Wry>, folder: Option<PathBuf>) -> FileDialogBuilder<Wry> {
    match folder.filter(|f| f.is_dir()) {
        Some(folder) => dialog.set_directory(folder),
        None => dialog,
    }
}

fn pick(window: &WebviewWindow, title: &str, kind: &str, types: &[&str]) -> Option<PathBuf> {
    let paths = window.app_handle().path();
    let start = match kind {
        "Pictures" => paths.picture_dir().ok(),
        _ => paths.download_dir().ok(),
    };
    start_in(window.dialog().file(), start).set_parent(window).set_title(title).add_filter(kind, types).blocking_pick_file().and_then(|f| f.into_path().ok())
}

/* ---------- account, undo, Compact OS, spatial sound ---------- */

fn valid_account_name(name: &str) -> bool {
    !name.is_empty() && name.chars().count() <= 64 && !name.chars().any(char::is_control)
}

/// The values from before that Tweaker.ps1 saved. `late`: they were saved after the first apply, so they are not the old ones.
fn undo_state() -> Value {
    let file = crate::read_json(&crate::app_root().join("Config").join("before.json"));
    json!({ "saved": file.is_some(), "late": file.as_ref().is_some_and(|f| f["Late"] == json!(true)), "at": file.map_or(Value::Null, |f| f["At"].clone()) })
}

/// Windows says this only in words of its language. A compressed system file needs less room than it is long.
fn windows_is_compact() -> bool {
    use windows_sys::Win32::Storage::FileSystem::GetCompressedFileSizeW;
    let file = PathBuf::from(std::env::var_os("SystemRoot").unwrap_or_else(|| r"C:\Windows".into())).join(r"System32\shell32.dll");
    let mut high = 0u32;
    let low = unsafe { GetCompressedFileSizeW(crate::shell::wide(&file.to_string_lossy()).as_ptr(), &mut high) };
    let used = (high as u64) << 32 | low as u64;
    low != u32::MAX && fs::metadata(&file).is_ok_and(|m| used < m.len())
}

fn set_compact(on: bool) -> Value {
    let (code, _, _) = run_process("compact.exe", &[format!("/CompactOS:{}", if on { "always" } else { "never" })]);
    if code == 0 && windows_is_compact() == on { ok() } else { fail("Windows did not change this. Check that the drive has some free space and try again.") }
}

fn spatial_device() -> WinResult<SpatialAudioDeviceConfiguration> {
    SpatialAudioDeviceConfiguration::GetForDeviceId(&MediaDevice::GetDefaultAudioRenderId(AudioDeviceRole::Default)?)
}

/// Windows Sonic for the active output. Nothing when this device cannot do it.
fn spatial_sound() -> WinResult<Option<bool>> {
    let device = spatial_device()?;
    if !device.IsSpatialAudioSupported()? {
        return Ok(None);
    }
    Ok(Some(device.DefaultSpatialAudioFormat()? == SpatialAudioFormatSubtype::WindowsSonic()?))
}

fn set_spatial_sound(on: bool) -> WinResult<()> {
    let device = spatial_device()?;
    let format = if on { SpatialAudioFormatSubtype::WindowsSonic()? } else { Default::default() };
    let answer = device.SetDefaultSpatialAudioFormatAsync(&format)?.join()?;
    if answer.Status()? == SetDefaultSpatialAudioFormatStatus::Succeeded || spatial_sound()? == Some(on) {
        return Ok(());
    }
    Err(windows::core::Error::new(windows::Win32::Foundation::E_FAIL, format!("({})", answer.Status()?.0)))
}

/* ---------- remove a Windows update ---------- */

const PACKAGES: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Packages";
/// Windows writes this state for a package that is installed and not replaced by a newer one.
const INSTALLED: u32 = 112;

fn attribute(text: &str, name: &str) -> String {
    text.split_once(&format!(" {name}=\"")).and_then(|(_, rest)| rest.split_once('"')).map(|(value, _)| value.to_string()).unwrap_or_default()
}

/// The name for the list, or nothing when Windows never lets this package go.
fn update_name(package: &str, manifest: &str) -> Option<String> {
    let rest = package.strip_prefix("Package_for_")?;
    if rest.starts_with("ServicingStack") || attribute(manifest, "permanence") == "permanent" {
        return None;
    }
    let digits = |text: &str| text.chars().rev().take_while(char::is_ascii_digit).collect::<Vec<_>>().into_iter().rev().collect::<String>();
    let own: String = rest.strip_prefix("KB").map(|t| t.chars().take_while(char::is_ascii_digit).collect()).unwrap_or_default();
    let number = if own.is_empty() { digits(&attribute(manifest, "supportInformation")) } else { own };
    let title = attribute(manifest, "displayName");
    let kind = if rest.starts_with("RollupFix") {
        "Windows cumulative update"
    } else if rest.starts_with("DotNet") {
        ".NET Framework update"
    } else if title.is_empty() || title == "default" {
        "Windows update"
    } else {
        &title
    };
    Some(match (number.is_empty(), kind.contains(&number)) {
        (true, _) => format!("{kind} {}", package.rsplit('~').next().unwrap_or_default()),
        (_, true) => kind.to_string(),
        _ => format!("{kind} (KB{number})"),
    })
}

fn removable() -> Vec<Value> {
    let Ok(base) = machine().open_subkey(PACKAGES) else { return Vec::new() };
    let folder = PathBuf::from(std::env::var_os("SystemRoot").unwrap_or_else(|| r"C:\Windows".into())).join(r"servicing\Packages");
    let mut list: Vec<(i64, Value)> = base
        .enum_keys()
        .flatten()
        .filter(|id| id.starts_with("Package_for_"))
        .filter_map(|id| {
            let key = base.open_subkey(&id).ok()?;
            let number = |name: &str| key.get_value::<u32, _>(name).unwrap_or(0);
            if number("CurrentState") != INSTALLED || number("Visibility") != 1 {
                return None;
            }
            let manifest = String::from_utf8_lossy(&fs::read(folder.join(format!("{id}.mum"))).ok()?).into_owned();
            let name = update_name(&id, &manifest)?;
            let date = ((number("InstallTimeHigh") as i64) << 32 | number("InstallTimeLow") as i64) / 10_000_000 - 11_644_473_600;
            Some((date, json!({ "id": id, "name": name, "date": date })))
        })
        .collect();
    list.sort_by_key(|(date, _)| -date);
    list.into_iter().map(|(_, item)| item).collect()
}

fn remove_update(id: &str, pause: bool) -> Value {
    if !has_id(&removable(), id) {
        return fail("This update is not installed any more.");
    }
    // Before the removal, so Windows does not bring it back at once.
    if pause && updates::set_pause(true).is_err() {
        return fail("Windows updates could not be paused, so nothing was removed.");
    }
    let args = ["/Online", "/Remove-Package", &format!("/PackageName:{id}"), "/Quiet", "/NoRestart"].map(String::from);
    match run_process("dism.exe", &args).0 as u32 {
        code @ (0 | 3010) => json!({ "ok": true, "restart": code == 3010 }),
        0x800F_0825 => fail("Windows does not allow removing this update."),
        code => fail(&format!("Windows could not remove this update. (0x{code:08X})")),
    }
}

/* ---------- network ---------- */

fn adapter_key(id: &str) -> Option<RegKey> {
    machine().open_subkey(format!(r"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{id}")).ok()
}

/// Names like "Ethernet" and the settings behind them.
fn addresses() -> Vec<Value> {
    crate::net::adapters()
        .into_iter()
        .map(|a| {
            let key = adapter_key(str_of(&a, "guid"));
            let text = |name: &str| key.as_ref().and_then(|k| k.get_value::<String, _>(name).ok()).unwrap_or_default();
            let dhcp = key.as_ref().and_then(|k| k.get_value::<u32, _>("EnableDHCP").ok()) != Some(0);
            let mask = if dhcp { text("DhcpSubnetMask") } else { key.as_ref().and_then(|k| k.get_value::<Vec<String>, _>("SubnetMask").ok()).and_then(|m| m.into_iter().next()).unwrap_or_default() };
            let servers: Vec<String> = text("NameServer").split([',', ' ']).filter(|s| !s.is_empty()).map(String::from).collect();
            json!({ "id": a["name"], "connected": a["connected"], "dhcp": dhcp, "servers": servers, "ip": a["ip"], "mask": if mask.is_empty() { "255.255.255.0".into() } else { mask }, "gateway": a["gateway"] })
        })
        .collect()
}

fn valid_mask(mask: Ipv4Addr) -> bool {
    let bits = u32::from(mask);
    bits != 0 && bits != u32::MAX && bits.leading_ones() + bits.trailing_zeros() == 32
}

fn change_address(action: &str, id: &str, data: &Value) -> Value {
    let all = addresses();
    let Some(now) = all.iter().find(|a| a["id"] == json!(id)) else { return fail("This network adapter was not found.") };
    let v4 = |name: &str| str_of(data, name).parse::<Ipv4Addr>().ok();
    match action {
        "dns" => {
            let servers = data["servers"].as_array().cloned().unwrap_or_default();
            if servers.len() > 4 || !servers.iter().all(|s| s.as_str().is_some_and(|s| s.parse::<IpAddr>().is_ok())) {
                return fail("This is not a DNS server address. Example: 1.1.1.1");
            }
            script("ip/dns", &json!({ "id": id, "servers": servers }))
        }
        "static" => {
            let (Some(ip), Some(mask), Some(gateway)) = (v4("ip"), v4("mask"), v4("gateway")) else { return fail("Check the addresses. Example: 192.168.0.20") };
            let net = |a: Ipv4Addr| u32::from(a) & u32::from(mask);
            if !valid_mask(mask) || net(ip) != net(gateway) || ip == gateway {
                return fail("The address, the mask and the router do not fit together.");
            }
            let own_dns = now["servers"].as_array().is_some_and(|s| !s.is_empty());
            script("ip/static", &json!({ "id": id, "ip": ip.to_string(), "mask": mask.to_string(), "gateway": gateway.to_string(), "ownDns": own_dns }))
        }
        _ => script("ip/dhcp", &json!({ "id": id })),
    }
}

const NETWORK_CARDS: &str = r"SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}";
/// Energy Efficient Ethernet. The star is part of the name that Windows gives this driver setting.
const EEE: &str = "*EEE";

/// The driver settings of a network card, only when its driver has *EEE.
fn eee_key(guid: &str) -> Option<RegKey> {
    let cards = machine().open_subkey(NETWORK_CARDS).ok()?;
    let key = cards.enum_keys().flatten().filter_map(|name| cards.open_subkey(name).ok()).find(|k| {
        !guid.is_empty() && k.get_value::<String, _>("NetCfgInstanceId").is_ok_and(|id| id.eq_ignore_ascii_case(guid))
    })?;
    key.open_subkey(format!(r"Ndi\Params\{EEE}")).ok()?;
    Some(key)
}

/// The value of *EEE now. A driver that has not written it uses its default.
fn eee_value(key: &RegKey) -> String {
    key.get_value::<String, _>(EEE).unwrap_or_else(|_| eee_default(key))
}

fn eee_default(key: &RegKey) -> String {
    key.open_subkey(format!(r"Ndi\Params\{EEE}")).and_then(|k| k.get_value::<String, _>("default")).unwrap_or_default()
}

/// The value that "on" writes: the one from before, else the default of the driver, else 1.
fn eee_on_value(before: &str, default: &str) -> String {
    let good = |v: &&str| v.len() <= 3 && v.parse::<u32>().is_ok_and(|n| n != 0);
    [before, default].into_iter().find(good).unwrap_or("1").to_string()
}

/// Wired network cards that can save power. Read only, starts no program.
fn energy_saving() -> Vec<Value> {
    crate::net::adapters()
        .into_iter()
        .filter(|a| a["kind"] == json!("Ethernet"))
        .filter_map(|a| eee_key(str_of(&a, "guid")).map(|key| json!({ "id": a["name"], "guid": a["guid"], "on": eee_value(&key) != "0" })))
        .collect()
}

/// Turns *EEE off or puts the old value back. Windows restarts the card, so the internet is gone for a few seconds.
fn set_energy_saving(id: &str, on: Option<bool>) -> Value {
    let Some(on) = on else { return fail("Unknown setting.") };
    let cards = energy_saving();
    let Some(card) = cards.iter().find(|a| a["id"] == json!(id)) else { return fail("This network adapter was not found.") };
    let guid = str_of(card, "guid");
    let Some(key) = eee_key(guid) else { return fail("This network adapter was not found.") };
    if card["on"] == json!(on) {
        return ok();
    }
    let file = crate::app_root().join("Config").join("network-cards.json");
    let mut before = crate::read_json(&file).filter(Value::is_object).unwrap_or_else(|| json!({}));
    let value = if on {
        eee_on_value(str_of(&before, guid), &eee_default(&key))
    } else {
        before[guid] = json!(eee_value(&key));
        if let Err(e) = crate::write_json(&file, &before) {
            return fail(&format!("The old value could not be saved, so nothing was changed. {e}"));
        }
        "0".into()
    };
    let answer = script("eee/set", &json!({ "guid": guid, "value": value }));
    if answer["ok"] == json!(true) && eee_value(&key) != value {
        return fail("The driver of the network card did not take this change.");
    }
    answer
}

const INTERNET: &str = r"Software\Microsoft\Windows\CurrentVersion\Internet Settings";

fn proxy() -> Value {
    let key = user().open_subkey(INTERNET).ok();
    let text = |name: &str| key.as_ref().and_then(|k| k.get_value::<String, _>(name).ok()).unwrap_or_default();
    json!({ "on": key.as_ref().and_then(|k| k.get_value::<u32, _>("ProxyEnable").ok()) == Some(1), "address": text("ProxyServer"), "bypass": text("ProxyOverride") })
}

/// host:port. No spaces or quotes, so the value cannot change its meaning.
fn valid_proxy(address: &str) -> bool {
    address.rsplit_once(':').is_some_and(|(host, port)| {
        !host.is_empty() && host.len() <= 200 && host.chars().all(|c| c.is_ascii_alphanumeric() || ".-_".contains(c)) && port.parse::<u16>().is_ok_and(|p| p > 0)
    })
}

fn set_proxy(data: &Value) -> Value {
    let (on, address, bypass) = (data["on"] == json!(true), str_of(data, "address"), str_of(data, "bypass"));
    if (on || !address.is_empty()) && !valid_proxy(address) {
        return fail("Enter the address and the port. Example: 192.168.0.5:8080");
    }
    let save = || -> std::io::Result<()> {
        let (key, _) = user().create_subkey(INTERNET)?;
        key.set_value("ProxyServer", &address)?;
        key.set_value("ProxyOverride", &bypass)?;
        key.set_value("ProxyEnable", &(on as u32))
    };
    let result = saved(save());
    unsafe {
        InternetSetOptionW(null(), INTERNET_OPTION_SETTINGS_CHANGED, null(), 0);
        InternetSetOptionW(null(), INTERNET_OPTION_REFRESH, null(), 0);
    }
    result
}

fn valid_vpn_name(name: &str) -> bool {
    !name.is_empty() && name.chars().count() <= 60 && name.chars().all(|c| c.is_alphanumeric() || " -_.()".contains(c))
}

fn add_vpn(data: &Value) -> Value {
    let (id, server, kind, secret) = (str_of(data, "id"), str_of(data, "server"), str_of(data, "kind"), str_of(data, "secret"));
    if !valid_vpn_name(id) {
        return fail("Use letters, numbers and spaces for the name.");
    }
    if server.is_empty() || server.len() > 200 || !server.chars().all(|c| c.is_ascii_alphanumeric() || ".-:".contains(c)) {
        return fail("Enter the server that your VPN provider gave you. Example: vpn.example.com");
    }
    if !["Automatic", "Ikev2", "L2tp", "Sstp"].contains(&kind) {
        return fail("Unknown kind of VPN.");
    }
    script("vpn/add", &json!({ "id": id, "server": server, "kind": kind, "secret": if kind == "L2tp" { secret } else { "" } }))
}

fn tethering() -> WinResult<NetworkOperatorTetheringManager> {
    let _ = updates::init_com();
    NetworkOperatorTetheringManager::CreateFromConnectionProfile(&NetworkInformation::GetInternetConnectionProfile()?)
}

fn hotspot() -> WinResult<Value> {
    let manager = tethering()?;
    let able = NetworkOperatorTetheringManager::GetTetheringCapabilityFromConnectionProfile(&NetworkInformation::GetInternetConnectionProfile()?)? == TetheringCapability::Enabled;
    let config = manager.GetCurrentAccessPointConfiguration()?;
    Ok(json!({ "available": able, "on": manager.TetheringOperationalState()? == TetheringOperationalState::On, "name": config.Ssid()?.to_string(), "password": config.Passphrase()?.to_string() }))
}

fn set_hotspot(data: &Value) -> WinResult<()> {
    let refuse = |text: &str| Err(windows::core::Error::new(windows::Win32::Foundation::E_INVALIDARG, text));
    let manager = tethering()?;
    if data["name"].is_string() {
        let (name, password) = (str_of(data, "name"), data["password"].as_str().unwrap_or(""));
        if name.is_empty() || name.len() > 32 || !(8..=63).contains(&password.len()) || !password.is_ascii() {
            return refuse("The name can have 32 letters. The password needs 8 to 63.");
        }
        let config = manager.GetCurrentAccessPointConfiguration()?;
        config.SetSsid(&HSTRING::from(name))?;
        config.SetPassphrase(&HSTRING::from(password))?;
        manager.ConfigureAccessPointAsync(&config)?.join()?;
    }
    if let Some(on) = data["on"].as_bool() {
        let result = if on { manager.StartTetheringAsync()? } else { manager.StopTetheringAsync()? }.join()?;
        if result.Status()? != TetheringOperationStatus::Success {
            return refuse("Windows did not switch it. The hotspot needs Wi-Fi to be on.");
        }
    }
    Ok(())
}

/* ---------- optional features, languages, license ---------- */

/// Only features that people use. The page has the names.
const FEATURES: [&str; 7] = ["NetFx3", "Microsoft-Windows-Subsystem-Linux", "VirtualMachinePlatform", "Containers-DisposableClientVM", "Microsoft-Hyper-V-All", "DirectPlay", "WindowsMediaPlayer"];

fn valid_language(id: &str) -> bool {
    (2..=20).contains(&id.len()) && id.starts_with(|c: char| c.is_ascii_alphabetic()) && id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
}

fn valid_keyboard(id: &str) -> bool {
    id.len() == 13 && id.as_bytes()[4] == b':' && id.chars().enumerate().all(|(i, c)| i == 4 || c.is_ascii_hexdigit())
}

fn valid_key(key: &str) -> bool {
    let groups: Vec<&str> = key.split('-').collect();
    groups.len() == 5 && groups.iter().all(|g| g.len() == 5 && g.chars().all(|c| c.is_ascii_alphanumeric()))
}

fn languages() -> Vec<Value> {
    let installed: Vec<String> = machine().open_subkey(r"SYSTEM\CurrentControlSet\Control\MUI\UILanguages").map(|k| k.enum_keys().flatten().collect()).unwrap_or_default();
    let desktop = user().open_subkey(r"Control Panel\Desktop").ok();
    let chosen = ["PreferredUILanguagesPending", "PreferredUILanguages", "MachinePreferredUILanguages"]
        .iter()
        .find_map(|name| desktop.as_ref()?.get_value::<Vec<String>, _>(name).ok()?.into_iter().find(|l| installed.iter().any(|i| i.eq_ignore_ascii_case(l))))
        .or_else(|| installed.first().cloned())
        .unwrap_or_default();
    installed.iter().map(|l| json!({ "id": l, "display": l.eq_ignore_ascii_case(&chosen) })).collect()
}

/* ---------- clean up ---------- */

const OLD: Duration = Duration::from_secs(24 * 60 * 60);

/// Bytes of the files that nobody touched for a day. Links are never followed, so nothing outside of the folder is reached.
fn sweep(folder: &Path, now: SystemTime, delete: bool) -> u64 {
    let mut bytes = 0;
    for entry in fs::read_dir(folder).into_iter().flatten().flatten() {
        let path = entry.path();
        let Ok(meta) = fs::symlink_metadata(&path) else { continue };
        if meta.file_attributes() & 0x400 != 0 {
            continue;
        }
        if meta.is_dir() {
            bytes += sweep(&path, now, delete);
            if delete && old(&meta, now) {
                let _ = fs::remove_dir(&path); // only works when it is empty
            }
        } else if old(&meta, now) && (!delete || fs::remove_file(&path).is_ok()) {
            bytes += meta.len();
        }
    }
    bytes
}

fn old(meta: &fs::Metadata, now: SystemTime) -> bool {
    [meta.modified(), meta.created()].into_iter().all(|t| t.is_ok_and(|t| now.duration_since(t).is_ok_and(|age| age > OLD)))
}

/// Fixed folders. The Temp folder of the user must really be one.
fn trash_folders(id: &str) -> Vec<PathBuf> {
    let env = |name: &str| std::env::var_os(name).map(PathBuf::from).filter(|p| p.is_absolute());
    let (windows, local) = (env("SystemRoot"), env("LOCALAPPDATA"));
    let list = match id {
        "temp" => vec![local.map(|p| p.join("Temp")), windows.map(|p| p.join("Temp"))],
        "crashes" => vec![local.map(|p| p.join("CrashDumps")), windows.map(|p| p.join("Minidump"))],
        _ => Vec::new(),
    };
    list.into_iter().flatten().collect()
}

fn cleanup_sizes() -> Vec<Value> {
    let now = SystemTime::now();
    let mut bin = SHQUERYRBINFO { cbSize: std::mem::size_of::<SHQUERYRBINFO>() as u32, ..Default::default() };
    unsafe { SHQueryRecycleBinW(null(), &mut bin) };
    let size = |id: &str| trash_folders(id).iter().map(|f| sweep(f, now, false)).sum::<u64>();
    vec![json!({ "id": "temp", "bytes": size("temp") }), json!({ "id": "bin", "bytes": bin.i64Size }), json!({ "id": "crashes", "bytes": size("crashes") })]
}

fn clean(data: &Value) -> Value {
    let now = SystemTime::now();
    for id in data["ids"].as_array().into_iter().flatten().filter_map(Value::as_str) {
        match id {
            "bin" => {
                unsafe { SHEmptyRecycleBinW(null_mut(), null(), SHERB_NOCONFIRMATION | SHERB_NOPROGRESSUI | SHERB_NOSOUND) };
            }
            "updates" => {
                let answer = script("cleanup/updates", &json!({}));
                if answer["ok"] != json!(true) {
                    return answer;
                }
            }
            _ => trash_folders(id).iter().for_each(|f| {
                sweep(f, now, true);
            }),
        }
    }
    ok()
}

/* ---------- accent color, lock screen, fonts ---------- */

const ACCENT: &str = r"Software\Microsoft\Windows\CurrentVersion\Explorer\Accent";
const DWM: &str = r"Software\Microsoft\Windows\DWM";

fn accent() -> String {
    let color: u32 = user().open_subkey(DWM).and_then(|k| k.get_value("AccentColor")).unwrap_or(0xffd4_7800);
    format!("#{:02x}{:02x}{:02x}", color & 0xff, color >> 8 & 0xff, color >> 16 & 0xff)
}

/// The eight colors that Windows keeps: three lighter ones, the color, three darker ones and one that is not used.
fn palette([r, g, b]: [u8; 3]) -> [u8; 32] {
    let mix = |to: f32, part: f32| [r, g, b].map(|c| (c as f32 + (to - c as f32) * part).round() as u8);
    let colors = [mix(255.0, 0.62), mix(255.0, 0.4), mix(255.0, 0.18), [r, g, b], mix(0.0, 0.16), mix(0.0, 0.4), mix(0.0, 0.6), [0xf7, 0x63, 0x0c]];
    let mut out = [0u8; 32];
    for (i, c) in colors.iter().enumerate() {
        out[i * 4..i * 4 + 3].copy_from_slice(c);
    }
    out
}

fn set_accent(color: &str) -> Value {
    let Some(rgb) = color.strip_prefix('#').filter(|c| c.len() == 6).and_then(|c| u32::from_str_radix(c, 16).ok()) else { return fail("Unknown color.") };
    let [_, r, g, b] = rgb.to_be_bytes();
    let colors = palette([r, g, b]);
    // Windows keeps these numbers as blue, green, red.
    let number = |i: usize| u32::from_le_bytes([colors[i * 4], colors[i * 4 + 1], colors[i * 4 + 2], 0xff]);
    let save = || -> std::io::Result<()> {
        let (key, _) = user().create_subkey(ACCENT)?;
        key.set_raw_value("AccentPalette", &RegValue { bytes: colors.to_vec().into(), vtype: REG_BINARY })?;
        key.set_value("AccentColorMenu", &number(3))?;
        key.set_value("StartColorMenu", &number(4))?;
        let (key, _) = user().create_subkey(DWM)?;
        key.set_value("AccentColor", &number(3))?;
        key.set_value("ColorizationColor", &(0xc400_0000 | rgb))?;
        key.set_value("ColorizationAfterglow", &(0xc400_0000 | rgb))?;
        // Otherwise the next wallpaper would choose the color again.
        user().create_subkey(r"Control Panel\Desktop")?.0.set_value("AutoColorization", &0u32)
    };
    let result = saved(save());
    crate::shell::broadcast("ImmersiveColorSet");
    result
}

/// The app keeps its own copies here, so the picture stays when the user moves the file.
fn lock_folder() -> PathBuf {
    PathBuf::from(std::env::var_os("PUBLIC").unwrap_or_else(|| r"C:\Users\Public".into())).join(r"Pictures\RaspberryX")
}

fn lock_picture() -> Value {
    let file = LockScreen::OriginalImageFile().and_then(|u| u.AbsoluteUri()).and_then(|u| Uri::UnescapeComponent(&u)).map(|u| u.to_string()).unwrap_or_default();
    let file = PathBuf::from(file.trim_start_matches("file:///").replace('/', "\\"));
    let kind = match file.file_name().map(|n| n.to_string_lossy().to_lowercase()).unwrap_or_default().as_str() {
        "raspberry-x-lock-screen.png" | "raspberry-x-wallpaper.png" => "raspberry",
        "lock-black.png" => "black",
        _ => "custom",
    };
    let picture = if kind == "custom" { crate::picture_url(&file) } else { String::new() };
    json!({ "kind": if kind == "custom" && picture.is_empty() { "other" } else { kind }, "picture": picture })
}

fn choose_lock_picture(action: &str, file: &Path) -> Value {
    let folder = lock_folder();
    let copied = fs::create_dir_all(&folder).and_then(|_| match action {
        "black" => {
            let target = folder.join("lock-black.png");
            fs::write(&target, include_bytes!("black.png")).map(|_| target)
        }
        "raspberry" => {
            let target = folder.join("raspberry-x-lock-screen.png");
            fs::copy(crate::app_root().join("raspberry-x-wallpaper.png"), &target).map(|_| target)
        }
        _ => {
            let target = folder.join(format!("lock-picture.{}", file.extension().unwrap_or_default().to_string_lossy().to_lowercase()));
            fs::copy(file, &target).map(|_| target)
        }
    });
    match copied {
        Ok(target) => done(set_lock_picture(&target), "The picture could not be used."),
        Err(e) => fail(&format!("The picture could not be copied. {e}")),
    }
}

fn set_lock_picture(file: &Path) -> WinResult<()> {
    let _ = updates::init_com();
    let picture = StorageFile::GetFileFromPathAsync(&HSTRING::from(file.as_os_str()))?.join()?;
    // Windows spotlight would put its own picture back.
    if let Ok((key, _)) = user().create_subkey(r"Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager") {
        let _ = key.set_value("RotatingLockScreenEnabled", &0u32);
    }
    LockScreen::SetImageFileAsync(&picture)?.join()
}

const FONTS: &str = r"Software\Microsoft\Windows NT\CurrentVersion\Fonts";

/// Fonts that were installed only for this user, as Settings does it. The ones of Windows are not in this list.
fn fonts() -> Vec<(String, PathBuf)> {
    let Ok(key) = user().open_subkey(FONTS) else { return Vec::new() };
    let mut list: Vec<(String, PathBuf)> = key.enum_values().flatten().filter_map(|(name, _)| Some((name.clone(), PathBuf::from(key.get_value::<String, _>(&name).ok()?)))).collect();
    list.sort();
    list
}

fn font_folder() -> Option<PathBuf> {
    std::env::var_os("LOCALAPPDATA").map(|p| PathBuf::from(p).join(r"Microsoft\Windows\Fonts"))
}

fn tell_fonts_changed() {
    unsafe { SendNotifyMessageW(HWND_BROADCAST, WM_FONTCHANGE, 0, 0) };
}

fn add_font(file: &Path) -> Value {
    let (Some(folder), Some(name), Some(stem)) = (font_folder(), file.file_name(), file.file_stem()) else { return fail("This font cannot be used.") };
    let target = folder.join(name);
    if target.exists() {
        return fail("This font is already installed.");
    }
    if let Err(e) = fs::create_dir_all(&folder).and_then(|_| fs::copy(file, &target)) {
        return fail(&format!("The font could not be copied. {e}"));
    }
    let path = target.to_string_lossy().into_owned();
    // Windows says how many fonts it found in the file.
    if unsafe { AddFontResourceW(wide(&path).as_ptr()) } == 0 {
        let _ = fs::remove_file(&target);
        return fail("Windows cannot read this font.");
    }
    let kind = if path.to_ascii_lowercase().ends_with(".otf") { "OpenType" } else { "TrueType" };
    let result = saved(user().create_subkey(FONTS).and_then(|(k, _)| k.set_value(format!("{} ({kind})", stem.to_string_lossy()), &path)));
    tell_fonts_changed();
    result
}

fn remove_font(id: &str) -> Value {
    let Some((name, path)) = fonts().into_iter().find(|(name, _)| name == id) else { return fail("This font is not installed any more.") };
    unsafe { RemoveFontResourceW(wide(&path.to_string_lossy()).as_ptr()) };
    let result = saved(user().open_subkey_with_flags(FONTS, KEY_SET_VALUE).and_then(|k| k.delete_value(name)));
    // A program can still use the file. Without its entry Windows does not load it again. Only files in the font folder are ours.
    if font_folder().is_some_and(|f| path.parent() == Some(f.as_path())) {
        let _ = fs::remove_file(&path);
    }
    tell_fonts_changed();
    result
}

/* ---------- volume per app, Windows sounds ---------- */

fn process_name(pid: u32) -> String {
    let mut buf = [0u16; 1024];
    let mut len = buf.len() as u32;
    unsafe {
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if process.is_null() {
            return String::new();
        }
        let found = QueryFullProcessImageNameW(process, 0, buf.as_mut_ptr(), &mut len);
        CloseHandle(process);
        if found == 0 {
            return String::new();
        }
    }
    let stem = Path::new(&String::from_utf16_lossy(&buf[..len as usize])).file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default();
    let mut letters = stem.chars();
    letters.next().map(|c| c.to_uppercase().chain(letters).collect()).unwrap_or_default()
}

/// Every app that plays sound on the main device. `change` sets the volume of one of them. An app can have more than one stream.
fn mixer(change: Option<&Value>) -> WinResult<Vec<Value>> {
    let _ = updates::init_com();
    let mut apps: BTreeMap<String, (u32, bool)> = BTreeMap::new();
    unsafe {
        let all: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
        let manager: IAudioSessionManager2 = all.GetDefaultAudioEndpoint(eRender, eConsole)?.Activate(CLSCTX_ALL, None)?;
        let sessions = manager.GetSessionEnumerator()?;
        for i in 0..sessions.GetCount()? {
            let session = sessions.GetSession(i)?;
            let pid = session.cast::<IAudioSessionControl2>()?.GetProcessId().unwrap_or(0);
            if session.GetState()? == AudioSessionStateExpired {
                continue;
            }
            let name = if pid == 0 { "Windows sounds".to_string() } else { process_name(pid) };
            if name.is_empty() {
                continue;
            }
            let sound: ISimpleAudioVolume = session.cast()?;
            if let Some(change) = change.filter(|c| c["id"] == json!(name)) {
                if let Some(volume) = change["volume"].as_u64() {
                    sound.SetMasterVolume(volume.min(100) as f32 / 100.0, std::ptr::null())?;
                }
                if let Some(muted) = change["muted"].as_bool() {
                    sound.SetMute(muted, std::ptr::null())?;
                }
            }
            apps.insert(name, ((sound.GetMasterVolume()? * 100.0).round() as u32, sound.GetMute()?.as_bool()));
        }
    }
    Ok(apps.into_iter().map(|(name, (volume, muted))| json!({ "id": name, "volume": volume, "muted": muted })).collect())
}

const SCHEMES: &str = r"AppEvents\Schemes";

fn sounds_on() -> bool {
    user().open_subkey(SCHEMES).and_then(|k| k.get_value::<String, _>("")).map_or(true, |s| s != ".None")
}

/// The same as the sound scheme "No Sounds" or "Windows Default".
fn set_sounds(on: bool) -> std::io::Result<()> {
    let base = user().open_subkey_with_flags(SCHEMES, KEY_READ | KEY_SET_VALUE)?;
    let apps = base.open_subkey("Apps")?;
    for app in apps.enum_keys().flatten() {
        let events = apps.open_subkey(&app)?;
        for event in events.enum_keys().flatten() {
            let sound: String = if on { events.open_subkey(format!(r"{event}\.Default")).and_then(|k| k.get_value("")).unwrap_or_default() } else { String::new() };
            if let Ok(key) = events.open_subkey_with_flags(format!(r"{event}\.Current"), KEY_SET_VALUE) {
                key.set_value("", &sound)?;
            }
        }
    }
    base.set_value("", &if on { ".Default" } else { ".None" })
}

/* ---------- pointer, touchpad, Magnifier and Narrator ---------- */

const CURSORS: &str = r"Control Panel\Cursors";
/// Name of the pointer, white file, black file. Windows has a built-in text pointer and cross in white.
const POINTERS: [(&str, &str, &str); 17] = [
    ("Arrow", "aero_arrow.cur", "arrow_r.cur"), ("Help", "aero_helpsel.cur", "help_r.cur"), ("AppStarting", "aero_working.ani", "wait_r.cur"),
    ("Wait", "aero_busy.ani", "busy_r.cur"), ("Crosshair", "", "cross_r.cur"), ("IBeam", "", "beam_r.cur"), ("NWPen", "aero_pen.cur", "pen_r.cur"),
    ("No", "aero_unavail.cur", "no_r.cur"), ("SizeNS", "aero_ns.cur", "size4_r.cur"), ("SizeWE", "aero_ew.cur", "size3_r.cur"),
    ("SizeNWSE", "aero_nwse.cur", "size2_r.cur"), ("SizeNESW", "aero_nesw.cur", "size1_r.cur"), ("SizeAll", "aero_move.cur", "move_r.cur"),
    ("UpArrow", "aero_up.cur", "up_r.cur"), ("Hand", "aero_link.cur", ""), ("Pin", "aero_pin.cur", "pin_r.cur"), ("Person", "aero_person.cur", "person_r.cur"),
];
/// The call of the Settings app for the pointer size. Windows has no documented one.
const SPI_SETCURSORSIZE: u32 = 0x2029;

fn pointer() -> Value {
    let key = user().open_subkey(CURSORS).ok();
    let size = key.as_ref().and_then(|k| k.get_value::<u32, _>("CursorBaseSize").ok()).unwrap_or(32).clamp(32, 256);
    let arrow = key.and_then(|k| k.get_value::<String, _>("Arrow").ok()).unwrap_or_default().to_ascii_lowercase();
    json!({ "size": (size - 32) / 16 + 1, "black": arrow.ends_with(r"\arrow_r.cur") })
}

fn set_pointer(data: &Value) -> std::io::Result<()> {
    let (key, _) = user().create_subkey(CURSORS)?;
    if let Some(black) = data["black"].as_bool() {
        for (name, white, dark) in POINTERS {
            let file = if black { dark } else { white };
            let path = if file.is_empty() { String::new() } else { format!(r"%SystemRoot%\cursors\{file}") };
            let bytes: Vec<u8> = wide(&path).iter().flat_map(|c| c.to_le_bytes()).collect();
            key.set_raw_value(name, &RegValue { bytes: bytes.into(), vtype: REG_EXPAND_SZ })?;
        }
        key.set_value("", &if black { "Windows Black" } else { "Windows Default" })?;
        key.set_value("Scheme Source", &2u32)?;
        unsafe { SystemParametersInfoW(SPI_SETCURSORS, 0, null_mut(), SPIF_SENDCHANGE) };
    }
    let size = data["size"].as_u64().map(|s| s.clamp(1, 15) as u32);
    let size = size.unwrap_or_else(|| pointer()["size"].as_u64().unwrap_or(1) as u32);
    key.set_value("CursorBaseSize", &(32 + (size - 1) * 16))?;
    user().create_subkey(r"Software\Microsoft\Accessibility")?.0.set_value("CursorSize", &size)?;
    unsafe { SystemParametersInfoW(SPI_SETCURSORSIZE, 0, (32 + (size as usize - 1) * 16) as *mut _, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE) };
    Ok(())
}

const TOUCHPAD: &str = r"Software\Microsoft\Windows\CurrentVersion\PrecisionTouchPad";

fn touchpad() -> Value {
    let key = user().open_subkey(TOUCHPAD).ok();
    let number = |name: &str, normal: u32| key.as_ref().and_then(|k| k.get_value::<u32, _>(name).ok()).unwrap_or(normal);
    json!({ "tap": number("TapsEnabled", 1) != 0, "reverse": number("ScrollDirection", 1) != 0, "speed": number("CursorSpeed", 10).min(20), "sensitivity": number("AAPThreshold", 2).min(3) })
}

fn set_touchpad(data: &Value) -> std::io::Result<()> {
    let (key, _) = user().create_subkey(TOUCHPAD)?;
    // Windows writes "on" as all bits set.
    let switch = |on: bool| if on { u32::MAX } else { 0 };
    if let Some(on) = data["tap"].as_bool() {
        key.set_value("TapsEnabled", &switch(on))?;
    }
    if let Some(on) = data["reverse"].as_bool() {
        key.set_value("ScrollDirection", &switch(on))?;
    }
    if let Some(speed) = data["speed"].as_u64() {
        key.set_value("CursorSpeed", &(speed.clamp(1, 20) as u32))?;
    }
    if let Some(level) = data["sensitivity"].as_u64() {
        key.set_value("AAPThreshold", &(level.min(3) as u32))?;
    }
    Ok(())
}

fn set_tool(data: &Value) -> Value {
    let (program, on) = match (data["magnifier"].as_bool(), data["narrator"].as_bool()) {
        (Some(on), _) => ("Magnify.exe", on),
        (_, Some(on)) => ("Narrator.exe", on),
        _ => return fail("Unknown setting."),
    };
    let worked = if on { run_as_user(program) } else { run_process("taskkill.exe", &["/f", "/im", program].map(String::from)).0 == 0 };
    std::thread::sleep(Duration::from_millis(700));
    if worked { ok() } else { fail("Windows did not switch it.") }
}

/* ---------- size of everything and HDR ---------- */

const SCALES: [i32; 12] = [100, 125, 150, 175, 200, 225, 250, 300, 350, 400, 450, 500];

// Windows has no documented call for the scaling of one screen. These two are the ones that the Settings app uses:
// steps from the recommended value of the screen.
#[repr(C)]
struct ScaleGet {
    header: DISPLAYCONFIG_DEVICE_INFO_HEADER,
    lowest: i32,
    current: i32,
    highest: i32,
}
#[repr(C)]
struct ScaleSet {
    header: DISPLAYCONFIG_DEVICE_INFO_HEADER,
    steps: i32,
}

fn screens() -> Vec<(String, DISPLAYCONFIG_PATH_INFO)> {
    let (mut paths, mut modes) = (0, 0);
    unsafe {
        if GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, &mut paths, &mut modes) != 0 {
            return Vec::new();
        }
        let mut list: Vec<DISPLAYCONFIG_PATH_INFO> = vec![std::mem::zeroed(); paths as usize];
        let mut info: Vec<DISPLAYCONFIG_MODE_INFO> = vec![std::mem::zeroed(); modes as usize];
        if QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, &mut paths, list.as_mut_ptr(), &mut modes, info.as_mut_ptr(), null_mut()) != 0 {
            return Vec::new();
        }
        list.truncate(paths as usize);
        list.into_iter()
            .filter_map(|p| {
                let mut name: DISPLAYCONFIG_SOURCE_DEVICE_NAME = std::mem::zeroed();
                name.header = header(DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME, std::mem::size_of_val(&name), &p, true);
                (DisplayConfigGetDeviceInfo(&mut name.header) == 0).then(|| (String::from_utf16_lossy(&name.viewGdiDeviceName).trim_end_matches('\0').to_string(), p))
            })
            .collect()
    }
}

fn header(kind: i32, size: usize, path: &DISPLAYCONFIG_PATH_INFO, source: bool) -> DISPLAYCONFIG_DEVICE_INFO_HEADER {
    let (adapter, id) = if source { (path.sourceInfo.adapterId, path.sourceInfo.id) } else { (path.targetInfo.adapterId, path.targetInfo.id) };
    DISPLAYCONFIG_DEVICE_INFO_HEADER { r#type: kind, size: size as u32, adapterId: adapter, id }
}

fn scale_of(path: &DISPLAYCONFIG_PATH_INFO) -> Option<(i32, i32, i32)> {
    let mut get = ScaleGet { header: header(-3, std::mem::size_of::<ScaleGet>(), path, true), lowest: 0, current: 0, highest: 0 };
    let read = unsafe { DisplayConfigGetDeviceInfo(&mut get.header) } == 0;
    (read && get.lowest <= 0 && get.highest >= 0 && ((get.highest - get.lowest) as usize) < SCALES.len()).then(|| (get.lowest, get.current.clamp(get.lowest, get.highest), get.highest))
}

fn hdr_of(path: &DISPLAYCONFIG_PATH_INFO) -> Option<bool> {
    unsafe {
        let mut get: DISPLAYCONFIG_GET_ADVANCED_COLOR_INFO = std::mem::zeroed();
        get.header = header(DISPLAYCONFIG_DEVICE_INFO_GET_ADVANCED_COLOR_INFO, std::mem::size_of_val(&get), path, false);
        let bits = if DisplayConfigGetDeviceInfo(&mut get.header) == 0 { get.Anonymous.value } else { 0 };
        (bits & 1 != 0).then_some(bits & 2 != 0)
    }
}

fn scales() -> Vec<Value> {
    screens()
        .iter()
        .map(|(id, path)| {
            let scale = scale_of(path);
            let list: Vec<i32> = scale.map(|(low, _, high)| SCALES[..=(high - low) as usize].to_vec()).unwrap_or_default();
            json!({ "id": id, "scale": scale.map(|(low, now, _)| SCALES[(now - low) as usize]), "scales": list, "hdr": hdr_of(path) })
        })
        .collect()
}

fn set_scale(id: &str, data: &Value) -> Value {
    let screens = screens();
    let Some((_, path)) = screens.iter().find(|(name, _)| name == id) else { return fail("This screen is not connected any more.") };
    let code = if let Some(on) = data["hdr"].as_bool() {
        if hdr_of(path).is_none() {
            return fail("This screen has no HDR.");
        }
        unsafe {
            let mut set: DISPLAYCONFIG_SET_ADVANCED_COLOR_STATE = std::mem::zeroed();
            set.header = header(DISPLAYCONFIG_DEVICE_INFO_SET_ADVANCED_COLOR_STATE, std::mem::size_of_val(&set), path, false);
            set.Anonymous.value = on as u32;
            DisplayConfigSetDeviceInfo(&set.header)
        }
    } else {
        let Some((low, _, high)) = scale_of(path) else { return fail("Windows does not say which sizes fit this screen.") };
        let wanted = data["scale"].as_i64().and_then(|s| SCALES[..=(high - low) as usize].iter().position(|x| *x as i64 == s));
        let Some(step) = wanted else { return fail("This size does not fit the screen.") };
        let set = ScaleSet { header: header(-4, std::mem::size_of::<ScaleSet>(), path, true), steps: low + step as i32 };
        unsafe { DisplayConfigSetDeviceInfo(&set.header) }
    };
    if code == 0 { ok() } else { fail("Windows did not accept this display setting.") }
}

/// Reads and checks only. Nothing on this PC is changed.
pub fn self_test() -> Result<(), String> {
    let checks = [
        ("update names", update_name("Package_for_RollupFix~31bf~amd64~~26100.1.1.1", r#"<package supportInformation="https://support.microsoft.com/help/5043080""#).as_deref() == Some("Windows cumulative update (KB5043080)")
            && update_name("Package_for_KB5054156~31bf~amd64~~1.1", r#"<a displayName="Feature Update (KB5054156)""#).as_deref() == Some("Feature Update (KB5054156)")
            && update_name("Package_for_RollupFix~31bf~amd64~~26100.7.1.1", "").as_deref() == Some("Windows cumulative update 26100.7.1.1")
            && update_name("Package_for_ServicingStack_1~31bf~amd64~~1.1", "").is_none()
            && update_name("Package_for_KB1~31bf~amd64~~1.1", r#"<package permanence="permanent""#).is_none()),
        ("network values", valid_mask(Ipv4Addr::new(255, 255, 255, 0)) && !valid_mask(Ipv4Addr::new(255, 0, 255, 0)) && !valid_mask(Ipv4Addr::UNSPECIFIED) && valid_proxy("10.0.0.1:8080") && !valid_proxy("10.0.0.1") && !valid_proxy("a b:80")),
        ("names", valid_vpn_name("Home (1)") && !valid_vpn_name("a\" b") && valid_language("de-DE") && !valid_language("-Force") && valid_keyboard("0407:00000407") && !valid_keyboard("0407-00000407") && valid_key("ABCDE-12345-ABCDE-12345-ABCDE") && !valid_key("ABCDE")),
        ("network card values", eee_on_value("2", "1") == "2" && eee_on_value("", "3") == "3" && eee_on_value("0", "0") == "1" && eee_on_value("x'; y", "") == "1" && eee_key("").is_none()),
        ("accent colors", palette([0, 0x78, 0xd4])[12..15] == [0, 0x78, 0xd4]),
        ("pause", updates::parse_utc(&format_utc(1_798_077_600)) == Some(1_798_077_600) && format_utc(1_709_209_805) == "2024-02-29T12:30:05Z" && updates::parse_utc(&format_utc(unix_now())).is_some()),
        ("clean up folders", trash_folders("temp").iter().all(|f| f.ends_with("Temp")) && trash_folders("..").is_empty()),
    ];
    if let Some((name, _)) = checks.iter().find(|(_, good)| !good) {
        return Err(format!("Windows settings: {name} are wrong"));
    }
    crate::manager::step_test()?;
    // Clean up: new files, links and everything else stay.
    let folder = crate::unique_temp_dir("clean");
    fs::create_dir_all(folder.join("sub")).map_err(|e| e.to_string())?;
    fs::write(folder.join("sub").join("a.tmp"), [0u8; 10]).map_err(|e| e.to_string())?;
    let (today, later) = (SystemTime::now(), SystemTime::now() + 2 * OLD);
    let result = (sweep(&folder, today, true), sweep(&folder, later, false), sweep(&folder, later, true), folder.join("sub").exists());
    let _ = fs::remove_dir_all(&folder);
    if result != (0, 10, 10, false) {
        return Err(format!("Clean up is wrong: {result:?}"));
    }
    for part in ["removable", "ip", "eee", "proxy", "languages", "accent", "lock", "fonts", "mixer", "pointer", "touchpad", "tools", "scale", "keyboards", "vpn", "account", "undo", "compact", "spatial"] {
        read(part).map_err(|e| format!("Windows setting {part} could not be read: {e}"))?;
    }
    if read("ip")?["list"].as_array().is_some_and(|l| l.iter().any(|a| a["id"] == json!(""))) || script("nothing", &json!({}))["ok"] != json!(false) {
        return Err("Windows settings give wrong answers".into());
    }
    Ok(())
}
