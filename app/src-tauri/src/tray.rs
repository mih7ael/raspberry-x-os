//! The small icons of background apps. Programs send them to the window class "Shell_TrayWnd".
//! While the Raspberry X taskbar is on, a hidden window of that class stands in front of the one of
//! Windows: it reads every message, passes it on unchanged and remembers the icon. Windows knows all
//! icons at any time, so nothing has to be repaired when this program ends.

use crate::shell::{self, wide};
use crate::bar::{draw_icon_handle, find_window_of, process_paths};
use crate::preview_mode;
use serde_json::{json, Value};
use std::path::Path;
use std::ptr::null_mut;
use std::sync::atomic::{AtomicIsize, Ordering};
use std::sync::Mutex;
use windows_sys::Win32::Foundation::{HWND, LPARAM, LRESULT, POINT, WPARAM};
use windows_sys::Win32::System::DataExchange::COPYDATASTRUCT;
use windows_sys::Win32::System::LibraryLoader::GetModuleHandleW;
use windows_sys::Win32::UI::WindowsAndMessaging::*;
use winreg::{enums::*, RegKey};

const CLASS: &str = "Shell_TrayWnd";
/// The title tells our window apart from the one of Windows.
pub const TITLE: &str = "RaspberryXTray";
const SIGNATURE: u32 = 0x3475_3423;

#[derive(Clone, Default)]
struct Icon {
    hwnd: u32,
    uid: u32,
    guid: Option<[u8; 16]>,
    callback: u32,
    version: u32,
    tip: String,
    hidden: bool,
    picture: String,
}

static ICONS: Mutex<Vec<Icon>> = Mutex::new(Vec::new());
static HOST: AtomicIsize = AtomicIsize::new(0);

fn number(data: &[u8], at: usize) -> u32 {
    data.get(at..at + 4).map_or(0, |b| u32::from_le_bytes([b[0], b[1], b[2], b[3]]))
}

fn text(data: &[u8], at: usize, bytes: usize) -> String {
    let units: Vec<u16> = data.get(at..(at + bytes).min(data.len())).unwrap_or_default().chunks_exact(2).map(|b| u16::from_le_bytes([b[0], b[1]])).take_while(|c| *c != 0).collect();
    String::from_utf16_lossy(&units)
}

/// One Shell_NotifyIcon call. The data has the 32-bit layout of NOTIFYICONDATAW for every program.
fn remember(data: &[u8]) -> bool {
    if data.len() < 8 + 24 || number(data, 0) != SIGNATURE {
        return false;
    }
    let (message, d) = (number(data, 4), &data[8..]);
    let flags = number(d, 12);
    let guid = (flags & 0x20 != 0).then(|| d.get(936..952).and_then(|g| <[u8; 16]>::try_from(g).ok())).flatten();
    // Volume, network, power and the action center of Windows have their own buttons here.
    if guid.is_some_and(|g| (0x7820_AE73..=0x7820_AE78).contains(&u32::from_le_bytes([g[0], g[1], g[2], g[3]]))) {
        return false;
    }
    let (hwnd, uid) = (number(d, 4), number(d, 8));
    let mut list = ICONS.lock().unwrap_or_else(|e| e.into_inner());
    let at = list.iter().position(|i| if guid.is_some() { i.guid == guid } else { i.guid.is_none() && i.hwnd == hwnd && i.uid == uid });
    match message {
        // Add and change. A change of an unknown icon happens when the taskbar was started later.
        0 | 1 => {
            let mut icon = at.map(|i| list[i].clone()).unwrap_or_default();
            icon.hwnd = hwnd;
            icon.uid = uid;
            icon.guid = guid;
            if flags & 1 != 0 { icon.callback = number(d, 16); }
            if flags & 2 != 0 { icon.picture = draw_icon_handle(number(d, 20) as i32 as isize).unwrap_or_default(); }
            if flags & 4 != 0 { icon.tip = text(d, 24, 256); }
            if flags & 8 != 0 && number(d, 284) & 1 != 0 { icon.hidden = number(d, 280) & 1 != 0; }
            match at {
                Some(i) => list[i] = icon,
                None => list.push(icon),
            }
        }
        2 => if let Some(i) = at { list.remove(i); },
        4 => if let Some(i) = at { list[i].version = number(d, 800); },
        _ => return false,
    }
    true
}

/// The taskbar window of Windows, never ours.
pub fn windows_taskbar() -> HWND {
    let class = wide(CLASS);
    let mut found = null_mut();
    unsafe {
        loop {
            found = FindWindowExW(null_mut(), found, class.as_ptr(), std::ptr::null());
            if found.is_null() || !is_ours(found) {
                return found;
            }
        }
    }
}

pub fn is_ours(hwnd: HWND) -> bool {
    let mut title = [0u16; 32];
    let len = unsafe { InternalGetWindowText(hwnd, title.as_mut_ptr(), 32) };
    String::from_utf16_lossy(&title[..len.max(0) as usize]) == TITLE
}

unsafe extern "system" fn on_message(hwnd: HWND, message: u32, w: WPARAM, l: LPARAM) -> LRESULT {
    match message {
        WM_COPYDATA | WM_USER.. => {
            let mut known = false;
            if message == WM_COPYDATA {
                if let Some(copy) = (l as *const COPYDATASTRUCT).as_ref() {
                    if copy.dwData == 1 && !copy.lpData.is_null() {
                        known = remember(std::slice::from_raw_parts(copy.lpData.cast(), copy.cbData as usize));
                    }
                }
            }
            let real = windows_taskbar();
            let mut result = 0usize;
            if !real.is_null() {
                SendMessageTimeoutW(real, message, w, l, SMTO_ABORTIFHUNG, 2000, &mut result);
            }
            // Windows says "no" to an icon it has already. The program must not think that it failed.
            if known { 1 } else { result as LRESULT }
        }
        // Stay the first window of this class, also when Windows Explorer starts again.
        WM_TIMER => {
            if FindWindowW(wide(CLASS).as_ptr(), std::ptr::null()) != hwnd {
                SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            }
            0
        }
        WM_CLOSE => {
            DestroyWindow(hwnd);
            0
        }
        WM_DESTROY => {
            PostQuitMessage(0);
            0
        }
        _ => DefWindowProcW(hwnd, message, w, l),
    }
}

fn register(procedure: WNDPROC, module: *mut core::ffi::c_void, class: &str) {
    let name = wide(class);
    let class = WNDCLASSW { lpfnWndProc: procedure, hInstance: module, lpszClassName: name.as_ptr(), ..unsafe { std::mem::zeroed() } };
    unsafe { RegisterClassW(&class) };
}

/// Runs until `stop`. `ready` is called when the window can take icons.
fn host(ready: impl FnOnce()) {
    unsafe {
        let module = GetModuleHandleW(std::ptr::null());
        register(Some(on_message), module, CLASS);
        let hwnd = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST | WS_EX_NOACTIVATE, wide(CLASS).as_ptr(), wide(TITLE).as_ptr(), WS_POPUP, 0, 0, 0, 0, null_mut(), null_mut(), module, std::ptr::null());
        if hwnd.is_null() {
            return ready();
        }
        // Programs with fewer rights than the taskbar may send their icon too.
        ChangeWindowMessageFilterEx(hwnd, WM_COPYDATA, MSGFLT_ALLOW, null_mut());
        SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
        SetTimer(hwnd, 1, 200, None);
        HOST.store(hwnd as isize, Ordering::SeqCst);
        ready();
        let mut message: MSG = std::mem::zeroed();
        while GetMessageW(&mut message, null_mut(), 0, 0) > 0 {
            DispatchMessageW(&message);
        }
        HOST.store(0, Ordering::SeqCst);
        ICONS.lock().unwrap_or_else(|e| e.into_inner()).clear();
    }
}

pub fn start() {
    if HOST.load(Ordering::SeqCst) != 0 {
        return;
    }
    // Not zero while it starts, so it is never started twice.
    HOST.store(-1, Ordering::SeqCst);
    std::thread::spawn(|| host(|| unsafe {
        // Documented by Microsoft: every program adds its icon again after this message.
        SendNotifyMessageW(HWND_BROADCAST, RegisterWindowMessageW(wide("TaskbarCreated").as_ptr()), 0, 0);
    }));
}

pub fn stop() {
    let hwnd = HOST.load(Ordering::SeqCst);
    if hwnd > 0 {
        unsafe { PostMessageW(hwnd as HWND, WM_CLOSE, 0, 0) };
    }
}

/// The preview does not touch how icons are sent. It shows what Windows saved about them.
fn saved_icons() -> Vec<Value> {
    let Ok(all) = RegKey::predef(HKEY_CURRENT_USER).open_subkey(r"Control Panel\NotifyIconSettings") else { return Vec::new() };
    let running = process_paths();
    let mut out: Vec<Value> = Vec::new();
    for key in all.enum_keys().flatten().filter_map(|k| all.open_subkey(k).ok()) {
        let saved: String = key.get_value("ExecutablePath").unwrap_or_default();
        let name = saved.rsplit('\\').next().unwrap_or("").to_lowercase();
        let Some(path) = running.iter().find(|p| p.to_lowercase().ends_with(&format!("\\{name}"))) else { continue };
        if name.is_empty() || name == "explorer.exe" || name.starts_with("raspberryx") || out.iter().any(|o| o["id"] == json!(path)) {
            continue;
        }
        let picture = key.get_raw_value("IconSnapshot").map(|v| format!("data:image/png;base64,{}", crate::base64(&v.bytes))).unwrap_or_default();
        let tip: String = key.get_value("InitialTooltip").unwrap_or_default();
        let tip = if tip.trim().is_empty() { Path::new(path).file_stem().map(|s| s.to_string_lossy().to_string()).unwrap_or_default() } else { tip };
        out.push(json!({ "id": path, "tip": tip, "picture": picture }));
    }
    out
}

pub fn list() -> Vec<Value> {
    if preview_mode() {
        return saved_icons();
    }
    let mut icons = ICONS.lock().unwrap_or_else(|e| e.into_inner());
    // Programs that crash do not take their icon away.
    icons.retain(|i| unsafe { IsWindow(i.hwnd as i32 as isize as HWND) } != 0);
    icons.iter().filter(|i| !i.hidden && !i.picture.is_empty()).map(|i| json!({ "id": key_of(i), "tip": i.tip, "picture": i.picture })).collect()
}

fn key_of(icon: &Icon) -> String {
    icon.guid.map_or_else(|| format!("{}-{}", icon.hwnd, icon.uid), |g| g.iter().map(|b| format!("{b:02x}")).collect())
}

/// Tells the program about the click, the same way as the Windows taskbar. `kind`: left, right or double.
pub fn click(id: &str, kind: &str) -> bool {
    if preview_mode() {
        let Some(path) = saved_icons().iter().find_map(|i| i["id"].as_str().filter(|p| *p == id).map(str::to_string)) else { return false };
        return find_window_of(&path) || shell::open_with_explorer(&path);
    }
    let Some(icon) = ICONS.lock().unwrap_or_else(|e| e.into_inner()).iter().find(|i| key_of(i) == id).cloned() else { return false };
    let hwnd = icon.hwnd as i32 as isize as HWND;
    let mut at = POINT { x: 0, y: 0 };
    let events: &[u32] = match (kind, icon.version >= 3) {
        ("right", false) => &[WM_RBUTTONDOWN, WM_RBUTTONUP],
        ("right", true) => &[WM_RBUTTONDOWN, WM_RBUTTONUP, WM_CONTEXTMENU],
        ("double", _) => &[WM_LBUTTONDBLCLK, WM_LBUTTONUP],
        (_, false) => &[WM_LBUTTONDOWN, WM_LBUTTONUP],
        // The last one is NIN_SELECT.
        (_, true) => &[WM_LBUTTONDOWN, WM_LBUTTONUP, WM_USER],
    };
    unsafe {
        GetCursorPos(&mut at);
        let mut pid = 0;
        GetWindowThreadProcessId(hwnd, &mut pid);
        // The program may now open its window or menu in front.
        AllowSetForegroundWindow(pid);
        for event in events {
            let (w, l) = if icon.version >= 4 {
                ((at.x as u16 as usize) | (at.y as u16 as usize) << 16, (*event as isize) | (icon.uid as u16 as isize) << 16)
            } else {
                (icon.uid as usize, *event as isize)
            };
            if PostMessageW(hwnd, icon.callback, w, l) == 0 {
                return false;
            }
        }
    }
    true
}

/* ---------- self-test on a desktop of its own, so the real taskbar is not involved ---------- */

static SEEN: Mutex<Vec<(u32, usize, isize)>> = Mutex::new(Vec::new());
const TEST_CALLBACK: u32 = WM_USER + 77;

unsafe extern "system" fn on_test(hwnd: HWND, message: u32, w: WPARAM, l: LPARAM) -> LRESULT {
    if message == TEST_CALLBACK || message == WM_COPYDATA {
        SEEN.lock().unwrap_or_else(|e| e.into_inner()).push((message, w, l));
        return 1;
    }
    DefWindowProcW(hwnd, message, w, l)
}

pub fn self_test() -> Result<(), String> {
    std::thread::spawn(|| unsafe {
        use windows_sys::Win32::System::StationsAndDesktops::{CloseDesktop, CreateDesktopW, SetThreadDesktop};
        use windows_sys::Win32::UI::Shell::{Shell_NotifyIconW, NIF_ICON, NIF_MESSAGE, NIF_TIP, NIM_ADD, NIM_DELETE, NIM_SETVERSION, NOTIFYICONDATAW};
        let desktop = CreateDesktopW(wide("RaspberryXTest").as_ptr(), std::ptr::null(), std::ptr::null(), 0, 0x01FF, std::ptr::null());
        if desktop.is_null() || SetThreadDesktop(desktop) == 0 {
            return Err("The test desktop could not be made".to_string());
        }
        let desk = desktop as isize;
        // Stands for the taskbar of Windows. It must get every message too.
        // The class belongs to another module, because this program has one of the same name. Windows does not allow user32.dll here.
        let other = GetModuleHandleW(wide("shell32.dll").as_ptr());
        register(Some(on_test), other, CLASS);
        let windows = CreateWindowExW(0, wide(CLASS).as_ptr(), std::ptr::null(), WS_POPUP, 0, 0, 0, 0, null_mut(), null_mut(), other, std::ptr::null());
        register(Some(on_test), GetModuleHandleW(std::ptr::null()), "RaspberryXTestApp");
        let app = CreateWindowExW(0, wide("RaspberryXTestApp").as_ptr(), std::ptr::null(), WS_POPUP, 0, 0, 0, 0, null_mut(), null_mut(), GetModuleHandleW(std::ptr::null()), std::ptr::null());
        let (sender, ready) = std::sync::mpsc::channel();
        let running = std::thread::spawn(move || {
            SetThreadDesktop(desk as _);
            host(move || { let _ = sender.send(()); });
        });
        let _ = ready.recv_timeout(std::time::Duration::from_secs(5));
        let check = || -> Result<(), String> {
            if windows.is_null() || windows_taskbar() != windows {
                return Err("The taskbar of Windows is mixed up with ours".into());
            }
            let mut data: NOTIFYICONDATAW = std::mem::zeroed();
            data.cbSize = std::mem::size_of::<NOTIFYICONDATAW>() as u32;
            data.hWnd = app;
            data.uID = 5;
            data.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
            data.uCallbackMessage = TEST_CALLBACK;
            data.hIcon = LoadIconW(null_mut(), IDI_APPLICATION);
            for (i, c) in "Test app".encode_utf16().enumerate() { data.szTip[i] = c; }
            // The fake taskbar belongs to this thread, so the call comes from another one while this one answers.
            let call = |what: u32, data: NOTIFYICONDATAW| {
                struct Send_(NOTIFYICONDATAW);
                unsafe impl Send for Send_ {}
                let packed = Send_(data);
                let work = std::thread::spawn(move || { let packed = packed; SetThreadDesktop(desk as _); Shell_NotifyIconW(what, &packed.0) != 0 });
                let mut m: MSG = std::mem::zeroed();
                while !work.is_finished() { while PeekMessageW(&mut m, null_mut(), 0, 0, PM_REMOVE) != 0 { DispatchMessageW(&m); } std::thread::yield_now(); }
                work.join().unwrap_or(false)
            };
            let find = || ICONS.lock().unwrap_or_else(|e| e.into_inner()).iter().find(|i| i.uid == 5).cloned();
            if !call(NIM_ADD, data) { return Err("An app icon was refused".into()); }
            let icon = find().ok_or("An app icon was not found")?;
            if icon.tip != "Test app" || !icon.picture.starts_with("data:image/png") || icon.callback != TEST_CALLBACK {
                return Err("An app icon was read wrong".into());
            }
            if !SEEN.lock().unwrap_or_else(|e| e.into_inner()).iter().any(|s| s.0 == WM_COPYDATA) {
                return Err("Windows did not get the app icon".into());
            }
            data.Anonymous.uVersion = 4;
            call(NIM_SETVERSION, data);
            SEEN.lock().unwrap_or_else(|e| e.into_inner()).clear();
            if !click(&key_of(&icon), "right") { return Err("A click on an app icon was not sent".into()); }
            let mut m: MSG = std::mem::zeroed();
            while PeekMessageW(&mut m, app, 0, 0, PM_REMOVE) != 0 { DispatchMessageW(&m); }
            let got: Vec<u32> = SEEN.lock().unwrap_or_else(|e| e.into_inner()).iter().filter(|s| s.0 == TEST_CALLBACK && s.2 >> 16 == 5).map(|s| s.2 as u32 & 0xFFFF).collect();
            if got != [WM_RBUTTONDOWN, WM_RBUTTONUP, WM_CONTEXTMENU] { return Err(format!("An app got the wrong clicks: {got:?}")); }
            call(NIM_DELETE, data);
            if find().is_some() { return Err("A removed app icon is still there".into()); }
            Ok(())
        };
        let result = check();
        stop();
        let _ = running.join();
        DestroyWindow(app);
        DestroyWindow(windows);
        CloseDesktop(desktop);
        result
    })
    .join()
    .unwrap_or_else(|_| Err("The app icon test crashed".into()))
}
