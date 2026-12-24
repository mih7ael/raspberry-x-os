//! The custom Raspberry X taskbar and the desktop widgets are both turned off for now (anti-cheat
//! compatibility and bugs). The Windows taskbar is never hidden or replaced, and nothing starts at sign-in.
//! The code stays for a later version. RaspberryX-Taskbar.exe ends at once.
//! The saved look and the widgets are in Config\taskbar.json.

use crate::shell::{self, wide};
use crate::{app_root, arg_value, fail, ok, preview_mode, read_json, write_json};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::ptr::{null, null_mut};
use std::sync::atomic::{AtomicBool, AtomicI64, Ordering};
use std::sync::{Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};
use tauri::{AppHandle, Emitter, Manager, PhysicalPosition, PhysicalSize, WebviewUrl, WebviewWindow, WebviewWindowBuilder};
use windows::core::{Interface, HSTRING};
use windows::Win32::Foundation::{HWND as WinHwnd, SIZE};
use crate::{gadgets, tray};
use windows::Win32::Storage::EnhancedStorage::{PKEY_AppUserModel_ID, PKEY_Link_TargetParsingPath};
use windows::Win32::System::Com::{CoInitializeEx, CoTaskMemFree, COINIT_MULTITHREADED};
use windows::Win32::UI::Shell::PropertiesSystem::{IPropertyStore, SHGetPropertyStoreForWindow};
use windows::Win32::UI::Shell::{
    BHID_EnumItems, IEnumShellItems, IShellItem, IShellItem2, IShellItemImageFactory, SHCreateItemFromParsingName, SIGDN, SIGDN_NORMALDISPLAY,
    SIGDN_PARENTRELATIVEPARSING, SIIGBF_ICONONLY,
};
use windows_sys::Win32::Foundation::{CloseHandle, GetLastError, ERROR_ALREADY_EXISTS, FILETIME, HWND, LPARAM, POINT, RECT, WPARAM};
use windows_sys::Win32::Graphics::Dwm::{DwmGetWindowAttribute, DWMWA_CLOAKED};
use windows_sys::Win32::Graphics::Gdi::{
    CombineRgn, CreateCompatibleDC, CreateDIBSection, CreateRectRgn, DeleteDC, DeleteObject, GetDC, GetDIBits, GetMonitorInfoW, MonitorFromWindow, ReleaseDC, SelectObject, SetWindowRgn, RGN_OR,
    BITMAPINFO, BITMAPINFOHEADER, DIB_RGB_COLORS, MONITORINFO, MONITOR_DEFAULTTOPRIMARY,
};
use windows_sys::Win32::System::Power::{GetSystemPowerStatus, SetSuspendState, SYSTEM_POWER_STATUS};
use windows_sys::Win32::System::Shutdown::LockWorkStation;
use windows_sys::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};
use windows_sys::Win32::System::Threading::{
    CreateEventW, CreateMutexW, GetCurrentProcessId, GetSystemTimes, OpenEventW, OpenProcess, QueryFullProcessImageNameW, SetEvent, WaitForSingleObject,
    EVENT_MODIFY_STATE, PROCESS_QUERY_LIMITED_INFORMATION,
};
use windows_sys::Win32::System::Diagnostics::ToolHelp::{CreateToolhelp32Snapshot, Process32FirstW, Process32NextW, PROCESSENTRY32W, TH32CS_SNAPPROCESS};
use windows_sys::Win32::UI::Accessibility::{SetWinEventHook, HWINEVENTHOOK};
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{SendInput, INPUT, INPUT_KEYBOARD, KEYEVENTF_EXTENDEDKEY, KEYEVENTF_KEYUP};
use windows_sys::Win32::UI::WindowsAndMessaging::*;
use winreg::{enums::*, RegKey};

pub const LABEL: &str = "bar";
const RUN: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";
const RUN_NAME: &str = "RaspberryXTaskbar";
const MAX_CONFIG: usize = 4 * 1024 * 1024;

/* ---------- saved look, used by the app and by the bar ---------- */

/// In the preview the file is in the temp folder, so the app folder stays untouched.
fn config_path() -> PathBuf {
    if preview_mode() {
        std::env::temp_dir().join(format!("raspberry-x-taskbar-{}.json", std::process::id()))
    } else {
        app_root().join("Config").join("taskbar.json")
    }
}

pub fn load() -> Value {
    let mut config = read_json(&config_path()).unwrap_or_else(|| json!({ "enabled": false }));
    // Both are off for now. Old files may still say enabled.
    if config.is_object() {
        config["enabled"] = json!(false);
        if config["desk"].is_object() {
            config["desk"]["enabled"] = json!(false);
        }
    }
    config
}

pub fn save(config: &Value) -> Value {
    if !config.is_object() || config.to_string().len() > MAX_CONFIG {
        return fail("This taskbar is too large to save. Use smaller pictures.");
    }
    // The taskbar page and the widgets page save only their own part. Turning them on or off has its own command.
    let mut next = load();
    let desk_on = next["desk"]["enabled"].clone();
    for (key, value) in config.as_object().into_iter().flatten().filter(|(key, _)| *key != "enabled") {
        next[key] = value.clone();
    }
    if next["desk"].is_object() {
        next["desk"]["enabled"] = json!(desk_on == json!(true));
    }
    next["enabled"] = json!(false);
    match write_json(&config_path(), &next) {
        Ok(()) => ok(),
        Err(message) => fail(&message),
    }
}

/// Start the bar now and at every sign-in, or stop it. A running bar closes itself when it reads `enabled: false`.
pub const TASKBAR_EXE: &str = "RaspberryX-Taskbar.exe";
const SETTINGS_EXE: &str = "RaspberryX.exe";

/// The settings app and the taskbar are two programs in the same folder.
fn program(name: &str) -> Option<PathBuf> {
    std::env::current_exe().ok().map(|own| own.with_file_name(name))
}

/// Turned off for now. Set this to true to bring the desktop widgets back.
const WIDGETS: bool = false;

fn wanted(config: &Value) -> bool {
    WIDGETS && config["desk"]["enabled"] == json!(true)
}

/// Older versions could start the widgets at sign-in. Turns that off and ends a running copy.
pub fn turn_off() {
    if preview_mode() || WIDGETS {
        return;
    }
    if let Ok(run) = RegKey::predef(HKEY_CURRENT_USER).open_subkey_with_flags(RUN, KEY_SET_VALUE) {
        let _ = run.delete_value(RUN_NAME);
    }
    let on = |config: &Value| config["enabled"] == json!(true) || config["desk"]["enabled"] == json!(true);
    if read_json(&config_path()).is_some_and(|config| on(&config)) {
        let _ = write_json(&config_path(), &load());
    }
    quit();
}

/// The preview bar must not stay open without its app.
pub fn close_preview() {
    if preview_mode() {
        let _ = std::fs::remove_file(config_path());
    }
}

/* ---------- apps and icons ---------- */

fn com() {
    unsafe { let _ = CoInitializeEx(None, COINIT_MULTITHREADED); }
}

fn item_text(item: &IShellItem, kind: SIGDN) -> String {
    unsafe {
        let Ok(p) = item.GetDisplayName(kind) else { return String::new() };
        let out = p.to_string().unwrap_or_default();
        CoTaskMemFree(Some(p.0.cast()));
        out
    }
}

/// Every app of the Start menu. `exe` is empty for Store apps.
pub fn apps() -> Value {
    com();
    let read = || -> windows::core::Result<Vec<Value>> {
        let mut out = Vec::new();
        unsafe {
            let folder: IShellItem = SHCreateItemFromParsingName(&HSTRING::from("shell:AppsFolder"), None)?;
            let items: IEnumShellItems = folder.BindToHandler(None, &BHID_EnumItems)?;
            loop {
                let mut next = [None];
                if items.Next(&mut next, None).is_err() {
                    break;
                }
                let [Some(item)] = next else { break };
                let (name, id) = (item_text(&item, SIGDN_NORMALDISPLAY), item_text(&item, SIGDN_PARENTRELATIVEPARSING));
                let target = item.cast::<IShellItem2>().and_then(|i| i.GetString(&PKEY_Link_TargetParsingPath)).map(|p| {
                    let text = p.to_string().unwrap_or_default();
                    CoTaskMemFree(Some(p.0.cast()));
                    text
                });
                // Links to web pages and manuals are in the Start menu too.
                let target = target.unwrap_or_default();
                let file = target.to_lowercase();
                let manual = [".chm", ".htm", ".html", ".pdf", ".rtf", ".txt", ".url"].iter().any(|end| file.ends_with(end));
                if !name.is_empty() && !id.is_empty() && !id.starts_with("http") && !manual {
                    out.push(json!({ "id": id, "name": name, "exe": target }));
                }
            }
        }
        out.sort_by_key(|a| a["name"].as_str().unwrap_or("").to_lowercase());
        Ok(out)
    };
    json!({ "apps": read().unwrap_or_default() })
}

/// Games of Steam and other launchers are links. Their icon is only named in the link file.
fn link_icon(address: &str) -> Option<String> {
    fn search(folder: &Path, address: &str, depth: u32) -> Option<String> {
        for entry in std::fs::read_dir(folder).ok()?.flatten() {
            let path = entry.path();
            if path.is_dir() {
                if depth > 0 {
                    if let Some(found) = search(&path, address, depth - 1) {
                        return Some(found);
                    }
                }
            } else if path.extension().is_some_and(|e| e.eq_ignore_ascii_case("url")) {
                let text = String::from_utf8_lossy(&std::fs::read(&path).unwrap_or_default()).to_string();
                let value = |key: &str| text.lines().find_map(|l| l.trim().strip_prefix(key).map(str::to_string));
                if value("URL=").as_deref() == Some(address) {
                    return value("IconFile=").filter(|f| Path::new(f).is_absolute());
                }
            }
        }
        None
    }
    ["APPDATA", "ProgramData"].iter().filter_map(std::env::var_os).find_map(|base| search(&Path::new(&base).join(r"Microsoft\Windows\Start Menu\Programs"), address, 3))
}

/// Program that opens a link, for example Battle.net for "battlenet://game/auks".
fn launcher_of(address: &str) -> Option<String> {
    let scheme = address.split("://").next()?;
    let key = RegKey::predef(HKEY_CLASSES_ROOT).open_subkey(format!("{scheme}\\shell\\open\\command")).ok()?;
    let command: String = key.get_value("").ok()?;
    let program = if let Some(rest) = command.strip_prefix('"') { rest.split('"').next()? } else { command.split(" %").next()? };
    Path::new(program).is_absolute().then(|| program.to_string())
}

fn png_url(rgba: &[u8], width: u32, height: u32) -> Option<String> {
    let mut data = Vec::new();
    let mut encoder = png::Encoder::new(&mut data, width, height);
    encoder.set_color(png::ColorType::Rgba);
    encoder.set_depth(png::BitDepth::Eight);
    encoder.write_header().ok()?.write_image_data(rgba).ok()?;
    Some(format!("data:image/png;base64,{}", crate::base64(&data)))
}

fn draw_icon(source: &str) -> Option<String> {
    com();
    let link = source.contains("://").then(|| link_icon(source).or_else(|| launcher_of(source))).flatten();
    let path = if let Some(file) = link { file } else if Path::new(source).is_absolute() { source.to_string() } else { format!("shell:AppsFolder\\{source}") };
    unsafe {
        let item: IShellItemImageFactory = SHCreateItemFromParsingName(&HSTRING::from(path), None).ok()?;
        let side = 64i32;
        let bitmap = item.GetImage(SIZE { cx: side, cy: side }, SIIGBF_ICONONLY).ok()?;
        let mut info: BITMAPINFO = std::mem::zeroed();
        info.bmiHeader = BITMAPINFOHEADER { biSize: std::mem::size_of::<BITMAPINFOHEADER>() as u32, biWidth: side, biHeight: -side, biPlanes: 1, biBitCount: 32, ..std::mem::zeroed() };
        let mut pixels = vec![0u8; (side * side * 4) as usize];
        let screen = GetDC(null_mut());
        let lines = GetDIBits(screen, bitmap.0, 0, side as u32, pixels.as_mut_ptr().cast(), &mut info, DIB_RGB_COLORS);
        ReleaseDC(null_mut(), screen);
        DeleteObject(bitmap.0);
        if lines == 0 {
            return None;
        }
        let no_alpha = pixels.chunks_exact(4).all(|p| p[3] == 0);
        for p in pixels.chunks_exact_mut(4) {
            p.swap(0, 2);
            if no_alpha {
                p[3] = 255;
            } else if p[3] > 0 {
                // Windows stores colors multiplied with the transparency, PNG does not.
                for i in 0..3 {
                    p[i] = (p[i] as u32 * 255 / p[3] as u32).min(255) as u8;
                }
            }
        }
        png_url(&pixels, side as u32, side as u32)
    }
}

/// A picture of an icon that belongs to another program.
pub fn draw_icon_handle(icon: isize) -> Option<String> {
    if icon == 0 {
        return None;
    }
    let side = 32i32;
    let draw = |background: u8| -> Option<Vec<u8>> {
        unsafe {
            let mut info: BITMAPINFO = std::mem::zeroed();
            info.bmiHeader = BITMAPINFOHEADER { biSize: std::mem::size_of::<BITMAPINFOHEADER>() as u32, biWidth: side, biHeight: -side, biPlanes: 1, biBitCount: 32, ..std::mem::zeroed() };
            let mut bits = null_mut();
            let bitmap = CreateDIBSection(null_mut(), &info, DIB_RGB_COLORS, &mut bits, null_mut(), 0);
            if bitmap.is_null() || bits.is_null() {
                return None;
            }
            let size = (side * side * 4) as usize;
            std::ptr::write_bytes(bits.cast::<u8>(), background, size);
            let dc = CreateCompatibleDC(null_mut());
            let before = SelectObject(dc, bitmap);
            let done = DrawIconEx(dc, 0, 0, icon as HICON, side, side, 0, null_mut(), DI_NORMAL) != 0;
            let pixels = std::slice::from_raw_parts(bits.cast::<u8>(), size).to_vec();
            SelectObject(dc, before);
            DeleteDC(dc);
            DeleteObject(bitmap);
            done.then_some(pixels)
        }
    };
    let (dark, light) = (draw(0)?, draw(255)?);
    let mut out = vec![0u8; dark.len()];
    for ((d, l), p) in dark.chunks_exact(4).zip(light.chunks_exact(4)).zip(out.chunks_exact_mut(4)) {
        // What differs between a black and a white background is see-through.
        let alpha = 255 - (l[1] as i32 - d[1] as i32).clamp(0, 255);
        if alpha > 0 {
            for (to, from) in [(0, 2), (1, 1), (2, 0)] {
                p[to] = (d[from] as i32 * 255 / alpha).min(255) as u8;
            }
            p[3] = alpha as u8;
        }
    }
    png_url(&out, side as u32, side as u32)
}

static ICONS: Mutex<Option<HashMap<String, String>>> = Mutex::new(None);

/// The icon of a program file or of a Start menu app, as a picture for the page.
pub fn icon(source: &str) -> String {
    if source.is_empty() || source.contains('"') {
        return String::new();
    }
    if let Some(found) = ICONS.lock().unwrap_or_else(|e| e.into_inner()).get_or_insert_with(HashMap::new).get(source) {
        return found.clone();
    }
    let url = draw_icon(source).unwrap_or_default();
    if url.is_empty() {
        // Windows can be too busy to draw it. The page asks again.
        return url;
    }
    ICONS.lock().unwrap_or_else(|e| e.into_inner()).get_or_insert_with(HashMap::new).insert(source.into(), url.clone());
    url
}

/* ---------- open windows ---------- */

fn window_text(hwnd: HWND) -> String {
    let mut buf = [0u16; 256];
    let len = unsafe { GetWindowTextW(hwnd, buf.as_mut_ptr(), 256) };
    String::from_utf16_lossy(&buf[..len.max(0) as usize])
}

fn window_class(hwnd: HWND) -> String {
    let mut buf = [0u16; 128];
    let len = unsafe { GetClassNameW(hwnd, buf.as_mut_ptr(), 128) };
    String::from_utf16_lossy(&buf[..len.max(0) as usize])
}

fn window_exe(hwnd: HWND) -> String {
    let mut pid = 0;
    unsafe { GetWindowThreadProcessId(hwnd, &mut pid) };
    process_path(pid)
}

fn process_path(pid: u32) -> String {
    unsafe {
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if process.is_null() {
            return String::new();
        }
        let (mut buf, mut len) = ([0u16; 1024], 1024u32);
        let found = QueryFullProcessImageNameW(process, 0, buf.as_mut_ptr(), &mut len) != 0;
        CloseHandle(process);
        if found { String::from_utf16_lossy(&buf[..len as usize]) } else { String::new() }
    }
}

/// Brings a window of this program to the front. False when it has none.
pub fn find_window_of(exe: &str) -> bool {
    let found = open_windows().into_iter().find(|w| window_exe(*w).eq_ignore_ascii_case(exe));
    if let Some(hwnd) = found {
        bring_to_front(hwnd);
    }
    found.is_some()
}

/// Program files of everything that runs for this user.
pub fn process_paths() -> Vec<String> {
    let mut out = Vec::new();
    unsafe {
        let list = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        let mut entry = PROCESSENTRY32W { dwSize: std::mem::size_of::<PROCESSENTRY32W>() as u32, ..std::mem::zeroed() };
        let mut more = Process32FirstW(list, &mut entry) != 0;
        while more {
            let path = process_path(entry.th32ProcessID);
            if !path.is_empty() && !out.contains(&path) {
                out.push(path);
            }
            more = Process32NextW(list, &mut entry) != 0;
        }
        CloseHandle(list);
    }
    out
}

fn window_app_id(hwnd: HWND) -> String {
    unsafe {
        let store: windows::core::Result<IPropertyStore> = SHGetPropertyStoreForWindow(WinHwnd(hwnd));
        store.and_then(|s| s.GetValue(&PKEY_AppUserModel_ID)).map(|v| v.to_string()).unwrap_or_default()
    }
}

/// Start menu id of a Store app, found through its folder: "Name_1.0_x64__key" belongs to "Name_key".
fn store_app_id(exe: &str) -> Option<String> {
    let lower = exe.to_lowercase();
    let start = lower.find("\\windowsapps\\")? + "\\windowsapps\\".len();
    let folder = exe[start..].split('\\').next()?;
    let family = format!("{}_{}!", folder.split('_').next()?, folder.rsplit('_').next()?);
    apps()["apps"].as_array()?.iter().filter_map(|a| a["id"].as_str()).find(|id| id.starts_with(&family)).map(str::to_string)
}

/// The same rules as the Windows taskbar: visible main windows, no tool windows, no hidden Store apps.
fn is_app_window(hwnd: HWND) -> bool {
    unsafe {
        // The bar and its menu are not apps.
        let mut pid = 0;
        GetWindowThreadProcessId(hwnd, &mut pid);
        if pid == GetCurrentProcessId() {
            return false;
        }
        if IsWindowVisible(hwnd) == 0 || GetWindowTextLengthW(hwnd) == 0 {
            return false;
        }
        let style = GetWindowLongW(hwnd, GWL_EXSTYLE) as u32;
        let wanted = style & WS_EX_APPWINDOW != 0 || (style & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE) == 0 && GetWindow(hwnd, GW_OWNER).is_null());
        let mut cloaked = 0u32;
        DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED as u32, (&mut cloaked as *mut u32).cast(), 4);
        wanted && cloaked == 0 && !matches!(window_class(hwnd).as_str(), "Progman" | "WorkerW" | "Windows.UI.Core.CoreWindow")
    }
}

unsafe extern "system" fn collect(hwnd: HWND, list: LPARAM) -> i32 {
    if is_app_window(hwnd) {
        (*(list as *mut Vec<HWND>)).push(hwnd);
    }
    1
}

fn open_windows() -> Vec<HWND> {
    let mut list: Vec<HWND> = Vec::new();
    unsafe { EnumWindows(Some(collect), (&mut list as *mut Vec<HWND>) as LPARAM) };
    list
}

// Program path and app id of a window never change, so they are read once.
static KNOWN: Mutex<Option<HashMap<isize, (String, String)>>> = Mutex::new(None);

fn windows_list() -> Vec<Value> {
    com();
    let front = unsafe { GetForegroundWindow() };
    let open = open_windows();
    let mut slot = KNOWN.lock().unwrap_or_else(|e| e.into_inner());
    let known = slot.get_or_insert_with(HashMap::new);
    known.retain(|h, _| open.iter().any(|o| *o as isize == *h));
    let mut out: Vec<Value> = open
        .iter()
        .map(|h| {
            let (exe, app) = known.entry(*h as isize).or_insert_with(|| {
                let exe = window_exe(*h);
                let app = window_app_id(*h);
                let app = store_app_id(&exe).unwrap_or(app);
                (exe, app)
            }).clone();
            // All Store apps share one host program, so their icon comes from the app id.
            let lower = exe.to_lowercase();
            let store = lower.ends_with("applicationframehost.exe") || lower.contains("\\windowsapps\\");
            let icon = if (store && !app.is_empty()) || exe.is_empty() { app.clone() } else { exe.clone() };
            json!({ "id": *h as i64, "title": window_text(*h), "exe": exe, "app": app, "icon": icon, "active": *h == front, "minimized": unsafe { IsIconic(*h) } != 0 })
        })
        .collect();
    // EnumWindows starts with the front window. A fixed order keeps the buttons in place.
    out.sort_by_key(|w| w["id"].as_i64());
    out
}

fn is_own_app(hwnd: HWND) -> bool {
    window_exe(hwnd).to_lowercase().ends_with(&format!("\\{}", SETTINGS_EXE.to_lowercase()))
}

fn bring_to_front(hwnd: HWND) {
    unsafe {
        if IsIconic(hwnd) != 0 {
            // Unlike ShowWindow, this message also reaches Raspberry X while it has administrator rights.
            PostMessageW(hwnd, WM_SYSCOMMAND, SC_RESTORE as WPARAM, 0);
        }
        SetForegroundWindow(hwnd);
    }
}

/// Lets the bar, which has no administrator rights, restore the app window.
pub fn allow_restore(hwnd: isize) {
    unsafe { ChangeWindowMessageFilterEx(hwnd as HWND, WM_SYSCOMMAND, MSGFLT_ALLOW, null_mut()) };
}

/// Click on a window button: bring it to the front, or minimize it when it is there already.
/// Raspberry X itself always opens.
pub fn use_window(id: i64, close: bool) -> Value {
    // The list of open windows stays while windows are closed in it.
    if !close {
        hide_menu();
    }
    let hwnd = id as isize as HWND;
    if !open_windows().contains(&hwnd) {
        return fail("This window is closed.");
    }
    unsafe {
        if close {
            PostMessageW(hwnd, WM_CLOSE, 0 as WPARAM, 0);
        } else if hwnd == GetForegroundWindow() && !is_own_app(hwnd) {
            ShowWindowAsync(hwnd, SW_MINIMIZE);
        } else {
            bring_to_front(hwnd);
        }
    }
    ok()
}

/* ---------- widgets ---------- */

static CPU: Mutex<(u64, u64, Option<Instant>, u32)> = Mutex::new((0, 0, None, 0));

/// The taskbar and the widgets ask at different times and share one value a second.
fn cpu_percent() -> u32 {
    let mut last = CPU.lock().unwrap_or_else(|e| e.into_inner());
    if last.2.is_some_and(|t| t.elapsed() < Duration::from_millis(900)) {
        return last.3;
    }
    let mut times: [FILETIME; 3] = unsafe { std::mem::zeroed() };
    let [idle, kernel, user] = &mut times;
    if unsafe { GetSystemTimes(idle, kernel, user) } == 0 {
        return 0;
    }
    let value = |t: &FILETIME| (t.dwHighDateTime as u64) << 32 | t.dwLowDateTime as u64;
    // Kernel time includes the idle time.
    let now = (value(idle), value(kernel) + value(user));
    let (idle, total) = (now.0.saturating_sub(last.0), now.1.saturating_sub(last.1));
    let busy = if total == 0 { 0 } else { (100 - (idle * 100 / total).min(100)) as u32 };
    *last = (now.0, now.1, Some(Instant::now()), busy);
    busy
}

fn stats() -> Value {
    let mut memory = MEMORYSTATUSEX { dwLength: std::mem::size_of::<MEMORYSTATUSEX>() as u32, ..unsafe { std::mem::zeroed() } };
    let mut power: SYSTEM_POWER_STATUS = unsafe { std::mem::zeroed() };
    unsafe {
        GlobalMemoryStatusEx(&mut memory);
        GetSystemPowerStatus(&mut power);
    }
    let output = crate::system::sound(false, None, None);
    json!({
        "cpu": cpu_percent(), "ram": memory.dwMemoryLoad, "ramGb": (memory.ullTotalPhys - memory.ullAvailPhys.min(memory.ullTotalPhys)) as f64 / 1_073_741_824.0,
        // 255 and flag 128 mean: this PC has no battery.
        "battery": if power.BatteryLifePercent > 100 || power.BatteryFlag & 128 != 0 { Value::Null } else { json!(power.BatteryLifePercent) },
        "charging": power.ACLineStatus == 1, "volume": output["volume"], "muted": output["muted"], "output": output["name"]
    })
}

/// Everything a page needs about every two seconds. `parts` names what it shows, so nothing is read for nothing.
pub fn live(parts: &[String]) -> Value {
    let mut out = json!({ "config": CONFIG_CHANGED.load(Ordering::Relaxed) });
    for part in parts {
        let value = match part.as_str() {
            "windows" => json!(windows_list()),
            "stats" => stats(),
            "devices" => json!(gadgets::devices()),
            "tray" => json!(tray::list()),
            "song" => gadgets::song(),
            _ => continue,
        };
        out[part] = value;
    }
    out
}

fn press(keys: &[u16]) {
    let input = |key: u16, up: bool| {
        let mut i: INPUT = unsafe { std::mem::zeroed() };
        i.r#type = INPUT_KEYBOARD;
        i.Anonymous.ki.wVk = key;
        let extended = matches!(key, 0x5B | 0xAD..=0xB3);
        i.Anonymous.ki.dwFlags = if extended { KEYEVENTF_EXTENDEDKEY } else { 0 } | if up { KEYEVENTF_KEYUP } else { 0 };
        i
    };
    let all: Vec<INPUT> = keys.iter().map(|k| input(*k, false)).chain(keys.iter().rev().map(|k| input(*k, true))).collect();
    unsafe { SendInput(all.len() as u32, all.as_ptr(), std::mem::size_of::<INPUT>() as i32) };
}

const WIN: u16 = 0x5B;

/// Buttons that open a part of Windows use its own shortcuts.
pub fn action(name: &str, value: &str) -> Value {
    let own_start = matches!(name, "start" | "search") && running_config()["menu"]["own"] != json!(false);
    if own_start || PANELS.iter().any(|p| p.0 == name) {
        // "middle of the button,how long it was pressed"
        let mut numbers = value.split(',').map(|n| n.parse::<f64>().ok());
        toggle_menu(name, numbers.next().flatten(), numbers.next().flatten().unwrap_or(0.0));
        return ok();
    }
    if let Some(kind) = match name { "trayLeft" => Some("left"), "trayRight" => Some("right"), "trayDouble" => Some("double"), _ => None } {
        // The program gets the right to open its window first. After that the panel can go.
        let done = tray::click(value, kind);
        std::thread::sleep(Duration::from_millis(120));
        hide_menu();
        return if done { ok() } else { fail("This app does not answer.") };
    }
    if !matches!(name, "mute" | "volumeUp" | "volumeDown" | "setVolume" | "play" | "next" | "previous") {
        hide_menu();
    }
    match name {
        "closeMenu" => {}
        "focusWindow" => {
            let Some(hwnd) = value.parse::<i64>().ok().map(|id| id as isize as HWND).filter(|h| open_windows().contains(h)) else { return fail("This window is closed.") };
            bring_to_front(hwnd);
        }
        "start" => press(&[WIN]),
        "search" => press(&[WIN, b'S' as u16]),
        "lock" | "sleep" | "restart" | "shutdown" | "signout" if preview_mode() => {}
        "lock" => unsafe { LockWorkStation(); },
        "sleep" => unsafe { SetSuspendState(false, false, false); },
        "restart" | "shutdown" | "signout" => {
            let args: &[&str] = match name { "restart" => &["/r", "/t", "0"], "shutdown" => &["/s", "/t", "0"], _ => &["/l"] };
            if crate::hidden_command("shutdown.exe", &args.iter().map(|a| a.to_string()).collect::<Vec<_>>()).spawn().is_err() {
                return fail("Windows did not accept this.");
            }
        }
        // The page sends the words percent-encoded, so nothing else can be added to the address.
        "web" | "files" => {
            if value.is_empty() || !value.bytes().all(|b| b.is_ascii_alphanumeric() || b"%-_.~!*'()".contains(&b)) {
                return fail("This search has invalid characters.");
            }
            shell::open_with_explorer(&if name == "web" { format!("https://www.google.com/search?q={value}") } else { format!("search-ms:query={value}&") });
        }
        "desktop" => press(&[WIN, b'D' as u16]),
        "mute" => press(&[0xAD]),
        "setVolume" => {
            let Ok(level) = value.parse::<u32>() else { return fail("This volume is not a number.") };
            // Like in Windows, moving the slider turns the sound on again.
            if crate::system::sound(false, Some(level), (level > 0).then_some(false)).is_null() {
                return fail("Windows has no sound device to change.");
            }
            if let Some(app) = APP.get() {
                let _ = app.emit_to(LABEL, "bar-changed", ());
            }
        }
        "volumeDown" => press(&[0xAE]),
        "volumeUp" => press(&[0xAF]),
        "next" => press(&[0xB0]),
        "previous" => press(&[0xB1]),
        "play" => press(&[0xB3]),
        "raspberry" => {
            if let Some(open) = open_windows().into_iter().find(|w| is_own_app(*w)) {
                bring_to_front(open);
                return ok();
            }
            let Some(exe) = program(SETTINGS_EXE) else { return fail("The app file was not found.") };
            if preview_mode() {
                return ok();
            }
            if std::process::Command::new(exe).spawn().is_err() {
                return fail("Raspberry X could not be opened.");
            }
        }
        "launch" => {
            if value.is_empty() || value.contains('"') || !shell::open_with_explorer(&if value.contains("://") { value.to_string() } else { format!("shell:AppsFolder\\{value}") }) {
                return fail("This app could not be opened.");
            }
        }
        _ => return fail("Unknown button."),
    }
    ok()
}

/* ---------- own Start menu and search ---------- */

pub const MENU: &str = "menu";
static APP: OnceLock<AppHandle> = OnceLock::new();
static MENU_OPENED: Mutex<Option<Instant>> = Mutex::new(None);
/// What the menu window shows: "start", "search" or one of PANELS.
static MENU_MODE: Mutex<String> = Mutex::new(String::new());
/// What was closed by a click somewhere else, and when.
static MENU_CLOSED: Mutex<Option<(String, Instant)>> = Mutex::new(None);
/// Panels above the taskbar with their width and largest height. The page cuts the window to the real size.
const PANELS: [(&str, f64, f64); 5] = [("volume", 340.0, 160.0), ("quick", 380.0, 640.0), ("notifications", 400.0, 760.0), ("tray", 320.0, 480.0), ("taskview", 460.0, 640.0)];

fn menu_window() -> Option<WebviewWindow> {
    APP.get()?.get_webview_window(MENU)
}

fn hide_menu() {
    if MENU_OPENED.lock().unwrap_or_else(|e| e.into_inner()).take().is_some() {
        if let Some(menu) = menu_window() {
            let _ = menu.hide();
            // The page forgets what it showed, so the next panel does not flash the old one.
            let _ = menu.emit_to(MENU, "menu-close", ());
        }
    }
}

/// `x`: middle of the clicked button, in pixels of the bar. `held`: how long the button was pressed.
/// Pressing the button takes the focus from the menu, which closes it before the click arrives.
/// Such a click was meant to close the menu and must not open it again.
fn toggle_menu(mode: &str, x: Option<f64>, held: f64) {
    let closed = MENU_CLOSED.lock().unwrap_or_else(|e| e.into_inner()).take();
    if closed_by_this_click(closed.map(|(m, at)| (m, at.elapsed())), mode, held) {
        return;
    }
    let is_open = MENU_OPENED.lock().unwrap_or_else(|e| e.into_inner()).is_some();
    let before = std::mem::replace(&mut *MENU_MODE.lock().unwrap_or_else(|e| e.into_inner()), mode.to_string());
    if is_open && before == mode {
        return hide_menu();
    }
    let (Some(menu), Some(bar)) = (menu_window(), APP.get().and_then(|a| a.get_webview_window(LABEL))) else { return };
    let (Ok(at), Ok(size)) = (bar.outer_position(), bar.outer_size()) else { return };
    let scale = bar.scale_factor().unwrap_or(1.0);
    let config = running_config();
    let (width, height) = PANELS.iter().find(|p| p.0 == mode).map_or_else(|| menu_size(&config), |p| (p.1, p.2));
    let screen = monitor(null_mut()).rcMonitor;
    let gap = (10.0 * scale) as i32;
    let width = ((width * scale) as i32).min(screen.right - screen.left - 2 * gap);
    let height = ((height * scale) as i32).min(screen.bottom - screen.top - size.height as i32 - 3 * gap);
    let middle = x.map_or((screen.left + screen.right) / 2, |x| at.x + (x * scale) as i32);
    let left = (middle - width / 2).clamp(screen.left + gap, (screen.right - width - gap).max(screen.left + gap));
    let top = if bar_size(&config).1 { at.y + size.height as i32 + gap } else { at.y - height - gap };
    let _ = menu.set_size(PhysicalSize::new(width as u32, height as u32));
    let _ = menu.set_position(PhysicalPosition::new(left, top));
    let _ = menu.emit_to(MENU, "menu-open", mode);
    *MENU_OPENED.lock().unwrap_or_else(|e| e.into_inner()) = Some(Instant::now());
    let _ = menu.show();
    let _ = menu.set_focus();
}

fn closed_by_this_click(closed: Option<(String, Duration)>, mode: &str, held: f64) -> bool {
    closed.is_some_and(|(before, ago)| before == mode && ago.as_secs_f64() * 1000.0 < held.clamp(0.0, 60_000.0) + 250.0)
}

fn menu_size(config: &Value) -> (f64, f64) {
    let number = |key: &str, default: f64, min: f64, max: f64| config["menu"][key].as_f64().unwrap_or(default).clamp(min, max);
    (number("columns", 6.0, 3.0, 10.0) * 96.0 + 48.0, number("height", 600.0, 320.0, 1000.0))
}

/// A click anywhere else closes the menu.
fn close_menu_without_focus() {
    let opened = *MENU_OPENED.lock().unwrap_or_else(|e| e.into_inner());
    if opened.is_some_and(|t| t.elapsed() > Duration::from_millis(350)) {
        let front = unsafe { GetForegroundWindow() };
        if menu_window().and_then(|m| m.hwnd().ok()).is_none_or(|m| m.0 as HWND != front) {
            let mode = MENU_MODE.lock().unwrap_or_else(|e| e.into_inner()).clone();
            *MENU_CLOSED.lock().unwrap_or_else(|e| e.into_inner()) = Some((mode, Instant::now()));
            hide_menu();
        }
    }
}

fn wait_until(limit: Duration, done: impl Fn() -> bool) -> bool {
    let start = Instant::now();
    while !done() {
        if start.elapsed() > limit {
            return false;
        }
        std::thread::sleep(Duration::from_millis(30));
    }
    true
}

/* ---------- window changes ---------- */

// Windows reports opened, closed and activated windows, so the bar reacts at once and rests otherwise.
static CHANGED: (Mutex<bool>, Condvar) = (Mutex::new(false), Condvar::new());

unsafe extern "system" fn on_window_event(_: HWINEVENTHOOK, event: u32, hwnd: HWND, object: i32, child: i32, _: u32, _: u32) {
    if hwnd.is_null() || object != 0 || child != 0 || (event >= EVENT_OBJECT_CREATE && GetAncestor(hwnd, GA_ROOT) != hwnd) {
        return;
    }
    *CHANGED.0.lock().unwrap_or_else(|e| e.into_inner()) = true;
    CHANGED.1.notify_one();
}

fn watch_windows() {
    std::thread::spawn(|| unsafe {
        for (first, last) in [(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND), (EVENT_SYSTEM_MINIMIZESTART, EVENT_SYSTEM_MINIMIZEEND), (EVENT_OBJECT_DESTROY, EVENT_OBJECT_HIDE)] {
            SetWinEventHook(first, last, null_mut(), Some(on_window_event), 0, 0, WINEVENT_OUTOFCONTEXT);
        }
        let mut message: MSG = std::mem::zeroed();
        while GetMessageW(&mut message, null_mut(), 0, 0) > 0 {
            DispatchMessageW(&message);
        }
    });
}

/// Waits for the next change, but not longer than `limit`. Many changes in a row count as one.
fn wait_for_change(limit: Duration) {
    let guard = CHANGED.0.lock().unwrap_or_else(|e| e.into_inner());
    let (guard, _) = CHANGED.1.wait_timeout_while(guard, limit, |changed| !*changed).unwrap_or_else(|e| e.into_inner());
    let changed = *guard;
    drop(guard);
    if changed {
        std::thread::sleep(Duration::from_millis(25));
        *CHANGED.0.lock().unwrap_or_else(|e| e.into_inner()) = false;
        if let Some(app) = APP.get() {
            let _ = app.emit_to(LABEL, "bar-changed", ());
        }
    }
}

/* ---------- the bar window ---------- */

static CONFIG_CHANGED: AtomicI64 = AtomicI64::new(0);
static BAR_HIDES_WINDOWS: AtomicBool = AtomicBool::new(false);

use tray::windows_taskbar;

fn monitor(hwnd: HWND) -> MONITORINFO {
    let mut info = MONITORINFO { cbSize: std::mem::size_of::<MONITORINFO>() as u32, ..unsafe { std::mem::zeroed() } };
    unsafe { GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTOPRIMARY), &mut info) };
    info
}

fn set_work_area(mut area: RECT) {
    unsafe { SystemParametersInfoW(SPI_SETWORKAREA, 0, (&mut area as *mut RECT).cast(), SPIF_SENDCHANGE) };
}

/// Show the Windows taskbar again and give it its space back.
pub fn restore_windows_taskbar() {
    let bar = windows_taskbar();
    if bar.is_null() {
        return;
    }
    let screen = monitor(null_mut()).rcMonitor;
    let mut rect: RECT = unsafe { std::mem::zeroed() };
    unsafe {
        ShowWindow(bar, SW_SHOWNA);
        GetWindowRect(bar, &mut rect);
    }
    let mut area = screen;
    let height = rect.bottom - rect.top;
    // A taskbar that hides by itself is mostly outside of the screen and needs no space.
    if rect.bottom <= screen.bottom && rect.top >= screen.top && height < (screen.bottom - screen.top) / 3 {
        if rect.top == screen.top { area.top += height } else { area.bottom -= height }
    }
    set_work_area(area);
}

fn covers_screen(front: HWND, own: HWND) -> bool {
    if front.is_null() || front == own || matches!(window_class(front).as_str(), "Progman" | "WorkerW" | "Shell_TrayWnd" | "Windows.UI.Core.CoreWindow" | "XamlExplorerHostIslandWindow") {
        return false;
    }
    let mut rect: RECT = unsafe { std::mem::zeroed() };
    unsafe { GetWindowRect(front, &mut rect) };
    let screen = monitor(front).rcMonitor;
    let primary = monitor(null_mut()).rcMonitor;
    screen.left == primary.left && screen.top == primary.top && rect.left <= screen.left && rect.top <= screen.top && rect.right >= screen.right && rect.bottom >= screen.bottom
}

/// Height of the window in pixels at 100 percent scaling, and if it is at the top.
fn bar_size(config: &Value) -> (f64, bool) {
    let number = |key: &str, default: f64, min: f64, max: f64| config["look"][key].as_f64().unwrap_or(default).clamp(min, max);
    (number("height", 48.0, 32.0, 96.0) + 2.0 * number("margin", 0.0, 0.0, 24.0), config["look"]["position"] == json!("top"))
}

fn stamp(path: &Path) -> i64 {
    std::fs::metadata(path).and_then(|m| m.modified()).ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map_or(0, |d| d.as_millis() as i64)
}

/// Hides the Windows taskbar from now on and collects the icons of background apps.
fn start_bar() {
    if BAR_HIDES_WINDOWS.load(Ordering::SeqCst) {
        return;
    }
    // A second copy of this program brings the Windows taskbar back, even when this one is killed.
    static GUARD: OnceLock<bool> = OnceLock::new();
    let guarded = *GUARD.get_or_init(|| {
        let args = ["--restore-taskbar-after".to_string(), std::process::id().to_string()];
        std::env::current_exe().is_ok_and(|exe| crate::hidden_command(&exe.to_string_lossy(), &args).spawn().is_ok())
    });
    if !guarded {
        std::process::exit(1);
    }
    BAR_HIDES_WINDOWS.store(true, Ordering::SeqCst);
    tray::start();
}

/// For a taskbar that hides itself: the pointer is on it, or touches the edge of the screen where it waits.
fn pointer_calls(area: &RECT, top: bool, shown: bool) -> bool {
    let mut at = POINT { x: 0, y: 0 };
    unsafe { GetCursorPos(&mut at) };
    let reach = if shown { area.bottom - area.top + 8 } else { 2 };
    at.x >= area.left && at.x < area.right && if top { at.y >= area.top - 1 && at.y < area.top + reach } else { at.y >= area.bottom - reach && at.y <= area.bottom }
}

/* ---------- widgets on the desktop ---------- */

pub const DESK: &str = "desk";

/// One see-through window over the whole screen. The page cuts it to its widgets, so clicks between them reach the desktop.
fn desk_window() -> Option<HWND> {
    let app = APP.get()?;
    let window = app.get_webview_window(DESK).or_else(|| {
        page_window(app, DESK, "Raspberry X widgets").always_on_top(false).focusable(false).visible(false).inner_size(800.0, 600.0).build().ok()
    })?;
    window.hwnd().ok().map(|h| h.0 as HWND)
}

/// Directly above the desktop icons and below every other window, also after "Show desktop".
fn put_on_desktop(desk: HWND, screen: &RECT) {
    let Some(icons) = shell::desktop_view() else { return };
    unsafe {
        let desktop = GetAncestor(icons, GA_ROOT);
        let above = GetWindow(desktop, GW_HWNDPREV);
        let mut now: RECT = std::mem::zeroed();
        GetWindowRect(desk, &mut now);
        let moved = (now.left, now.top, now.right, now.bottom) != (screen.left, screen.top, screen.right, screen.bottom);
        if above != desk || moved {
            let topmost = above.is_null() || GetWindowLongW(above, GWL_EXSTYLE) as u32 & WS_EX_TOPMOST != 0;
            SetWindowPos(desk, if topmost || above == desk { HWND_TOP } else { above }, screen.left, screen.top, screen.right - screen.left, screen.bottom - screen.top, SWP_NOACTIVATE);
        }
    }
}

/// Cuts a window to the given parts (left, top, width, height in pixels of the page). Without parts it is whole again.
pub fn cut_window(window: &WebviewWindow, parts: &[[f64; 4]]) -> Value {
    let (Ok(hwnd), scale) = (window.hwnd(), window.scale_factor().unwrap_or(1.0)) else { return fail("The window is closed.") };
    unsafe {
        if parts.is_empty() {
            SetWindowRgn(hwnd.0 as HWND, null_mut(), 1);
            return ok();
        }
        let all = CreateRectRgn(0, 0, 0, 0);
        for [x, y, width, height] in parts.iter().take(200) {
            let one = CreateRectRgn((x * scale).floor() as i32, (y * scale).floor() as i32, ((x + width) * scale).ceil() as i32, ((y + height) * scale).ceil() as i32);
            CombineRgn(all, all, one, RGN_OR);
            DeleteObject(one);
        }
        // Windows owns the region from now on.
        SetWindowRgn(hwnd.0 as HWND, all, 1);
    }
    ok()
}

/// Runs until the bar is turned off. Keeps the window in place and the Windows taskbar hidden.
fn look_after(own: HWND, path: &Path, parent: Option<u32>) {
    let mut config = read_json(path).unwrap_or_default();
    if config.is_object() {
        config["enabled"] = json!(false);
    }
    let mut read_at = stamp(path);
    CONFIG_CHANGED.store(read_at, Ordering::Relaxed);
    let preview = preview_mode();
    let mut hidden = true;
    let mut desk_hidden = true;
    let quit = unsafe { CreateEventW(null(), 1, 0, wide(QUIT_EVENT).as_ptr()) };
    loop {
        let now = stamp(path);
        if now != read_at {
            match read_json(path) {
                Some(mut next) => {
                    if next.is_object() {
                        next["enabled"] = json!(false);
                    }
                    config = next;
                    read_at = now;
                    CONFIG_CHANGED.store(now, Ordering::Relaxed);
                    if let Some(app) = APP.get() {
                        let _ = app.emit_to(LABEL, "bar-changed", ());
                        let _ = app.emit_to(MENU, "menu-config", ());
                        let _ = app.emit_to(DESK, "desk-config", ());
                    }
                }
                // The preview deletes its file when the app closes. A half-written file is read again.
                None if now == 0 && preview => break,
                None => {}
            }
        }
        if unsafe { WaitForSingleObject(quit, 0) } == 0 || !wanted(&config) || parent.is_some_and(|pid| !shell::is_running(pid)) {
            break;
        }
        let info = monitor(null_mut());
        let screen = info.rcMonitor;
        let (height, top) = bar_size(&config);
        let scale = unsafe { windows_sys::Win32::UI::HiDpi::GetDpiForWindow(own) }.max(96) as f64 / 96.0;
        let height = (height * scale).round() as i32;
        // The custom taskbar was removed for now. Only the desktop widgets run.
        let bar_on = false;
        // A taskbar that hides itself gives its space to the other windows.
        let shy = config["look"]["autohide"] == json!(true);

        // The preview sits next to the Windows taskbar and takes no space from other windows.
        let mut area = if preview { info.rcWork } else { screen };
        if !preview && bar_on {
            start_bar();
            let mut work = screen;
            if !shy {
                if top { work.top += height } else { work.bottom -= height }
            }
            if work.top != info.rcWork.top || work.bottom != info.rcWork.bottom {
                set_work_area(work);
            }
            let windows_bar = windows_taskbar();
            unsafe {
                if !windows_bar.is_null() && IsWindowVisible(windows_bar) != 0 {
                    ShowWindow(windows_bar, SW_HIDE);
                }
            }
        } else if BAR_HIDES_WINDOWS.swap(false, Ordering::SeqCst) {
            // Only the widgets stay on.
            tray::stop();
            restore_windows_taskbar();
        }
        if top { area.bottom = area.top + height } else { area.top = area.bottom - height }

        let covered = covers_screen(unsafe { GetForegroundWindow() }, own);
        let menu_open = MENU_OPENED.lock().unwrap_or_else(|e| e.into_inner()).is_some();
        let hide = covered || !bar_on || (shy && !menu_open && !pointer_calls(&area, top, !hidden));
        unsafe {
            if hide != hidden {
                ShowWindow(own, if hide { SW_HIDE } else { SW_SHOWNA });
                hidden = hide;
            }
            if !hide {
                SetWindowPos(own, HWND_TOPMOST, area.left, area.top, area.right - area.left, area.bottom - area.top, SWP_NOACTIVATE);
            }
        }
        let desk_on = config["desk"]["enabled"] == json!(true);
        if let Some(desk) = if desk_on { desk_window() } else { APP.get().and_then(|a| a.get_webview_window(DESK)).and_then(|w| w.hwnd().ok()).map(|h| h.0 as HWND) } {
            let hide = covered || !desk_on;
            if hide != desk_hidden {
                unsafe { ShowWindow(desk, if hide { SW_HIDE } else { SW_SHOWNA }) };
                desk_hidden = hide;
            }
            if !hide {
                put_on_desktop(desk, &screen);
            }
        }
        close_menu_without_focus();
        wait_for_change(Duration::from_millis(if shy && bar_on { 90 } else { 400 }));
    }
    tray::stop();
    if BAR_HIDES_WINDOWS.swap(false, Ordering::SeqCst) {
        restore_windows_taskbar();
    }
    std::process::exit(0);
}

/// Entry point of RaspberryX-Taskbar.exe.
/// The first part is the default of Tauri. The bar and its menu share one page process to save memory.
const BROWSER_ARGS: &str = "--disable-features=msWebOOUI,msPdfOOUI,msSmartScreenProtection --renderer-process-limit=1";
const QUIT_EVENT: &str = "RaspberryXTaskbarQuit";

/// Asks every running taskbar to end and waits for it, so an update can replace the file.
/// The taskbar brings the Windows taskbar back first.
pub fn quit() {
    unsafe {
        let event = OpenEventW(EVENT_MODIFY_STATE, 0, wide(QUIT_EVENT).as_ptr());
        if event.is_null() {
            return;
        }
        SetEvent(event);
        wait_until(Duration::from_secs(8), || !other_copies_run());
        CloseHandle(event);
    }
}

fn other_copies_run() -> bool {
    unsafe {
        let list = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        let mut entry = PROCESSENTRY32W { dwSize: std::mem::size_of::<PROCESSENTRY32W>() as u32, ..std::mem::zeroed() };
        let mut found = false;
        let mut more = Process32FirstW(list, &mut entry) != 0;
        while more && !found {
            let end = entry.szExeFile.iter().position(|c| *c == 0).unwrap_or(0);
            found = entry.th32ProcessID != GetCurrentProcessId() && String::from_utf16_lossy(&entry.szExeFile[..end]).eq_ignore_ascii_case(TASKBAR_EXE);
            more = Process32NextW(list, &mut entry) != 0;
        }
        CloseHandle(list);
        found
    }
}

pub fn run(args: &[String]) {
    // Only one bar at a time. Windows frees the name when the program ends.
    unsafe {
        CreateMutexW(null(), 0, wide(if preview_mode() { "RaspberryXTaskbarPreview" } else { "RaspberryXTaskbar" }).as_ptr());
        if GetLastError() == ERROR_ALREADY_EXISTS {
            return;
        }
    }
    let path = arg_value(args, "--config").map(PathBuf::from).unwrap_or_else(config_path);
    let parent = arg_value(args, "--parent").and_then(|p| p.parse().ok());
    if read_json(&path).is_none_or(|c| !wanted(&c)) {
        return;
    }
    BAR_CONFIG.lock().unwrap_or_else(|e| e.into_inner()).replace(path.clone());
    let built = crate::taskbar_builder()
        .setup(move |app| {
            // The custom taskbar is removed for now. This small hidden window is only the owner handle for the widget loop; its page renders nothing.
            let window = page_window(app, LABEL, "Raspberry X").focusable(false).visible(false).inner_size(64.0, 64.0).build()?;
            let _ = APP.set(app.handle().clone());
            watch_windows();
            let own = window.hwnd()?.0 as isize;
            std::thread::spawn(move || look_after(own as HWND, &path, parent));
            Ok(())
        })
        .build(crate::context());
    if let Ok(app) = built {
        app.run(|_, _| {});
    }
    if BAR_HIDES_WINDOWS.load(Ordering::SeqCst) {
        restore_windows_taskbar();
    }
}

/// A see-through window without a frame. All of them share the browser data of the taskbar program.
fn page_window<'a, M: Manager<tauri::Wry>>(app: &'a M, label: &str, title: &str) -> WebviewWindowBuilder<'a, tauri::Wry, M> {
    // The app runs with administrator rights and the bar without, so they cannot share browser data.
    let data = std::env::temp_dir().join(if preview_mode() { "raspberry-x-bar-preview" } else { "raspberry-x-bar" });
    WebviewWindowBuilder::new(app, label, WebviewUrl::App("bar.html".into()))
        .title(title)
        .data_directory(data)
        .additional_browser_args(BROWSER_ARGS)
        .transparent(true)
        .decorations(false)
        .shadow(false)
        .resizable(false)
        .skip_taskbar(true)
        .always_on_top(true)
        .focused(false)
}

static BAR_CONFIG: Mutex<Option<PathBuf>> = Mutex::new(None);

/// The saved look, for the page inside the bar window.
pub fn running_config() -> Value {
    let mut config = BAR_CONFIG.lock().unwrap_or_else(|e| e.into_inner()).as_ref().and_then(|p| read_json(p)).unwrap_or(Value::Null);
    if config.is_object() {
        config["enabled"] = json!(false);
    }
    config
}

/// Read-only checks for --self-test.
pub fn self_test() -> Result<(), String> {
    let list = apps();
    let Some(first) = list["apps"].as_array().and_then(|l| l.first()) else { return Err("No Start menu apps were found".into()) };
    if !icon(first["id"].as_str().unwrap_or("")).starts_with("data:image/png;base64,") {
        return Err(format!("The icon of {} could not be read", first["name"]));
    }
    let explorer = std::env::var("SystemRoot").unwrap_or_else(|_| r"C:\Windows".into()) + r"\explorer.exe";
    if !icon(&explorer).starts_with("data:image/png;base64,") {
        return Err("The icon of a program file could not be read".into());
    }
    if bar_size(&json!({ "look": { "height": 40, "margin": 500, "position": "top" } })) != (88.0, true) || bar_size(&json!({})) != (48.0, false) {
        return Err("Taskbar size is wrong".into());
    }
    if menu_size(&json!({ "menu": { "columns": 4, "height": 5000 } })) != (432.0, 1000.0) {
        return Err("Start menu size is wrong".into());
    }
    if action("setVolume", "loud")["ok"] == json!(true) {
        return Err("The volume is not checked".into());
    }
    if action("web", "a&b")["ok"] == json!(true) || action("files", "")["ok"] == json!(true) {
        return Err("Search words are not checked".into());
    }
    let click = |mode: &str, ago: u64, held: f64| closed_by_this_click(Some((mode.into(), Duration::from_millis(ago))), "start", held);
    if !click("start", 150, 90.0) || !click("start", 2100, 2000.0) || click("search", 100, 90.0) || click("start", 900, 90.0) || closed_by_this_click(None, "start", 0.0) {
        return Err("A second click does not close the menu".into());
    }
    if wanted(&json!({ "enabled": true, "desk": { "enabled": true } })) != WIDGETS {
        return Err("The taskbar or the widgets would start".into());
    }
    tray::self_test()?;
    gadgets::self_test()?;
    let now = live(&["windows".to_string(), "stats".to_string(), "tray".to_string()]);
    if !now["windows"].is_array() || now["stats"]["ram"].as_u64().is_none_or(|r| r == 0 || r > 100) {
        return Err("Taskbar widgets have no values".into());
    }
    Ok(())
}
