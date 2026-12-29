//! Windows shell helpers: setup focus mode, telling Windows that a setting changed,
//! and starting other programs. Nothing here writes to the registry.

use serde_json::Value;
use std::path::Path;
use std::ptr::{null, null_mut};
use std::sync::atomic::{AtomicBool, AtomicIsize, Ordering};
use windows_sys::Win32::Foundation::{CloseHandle, HWND, LPARAM, RECT, WPARAM};
use windows_sys::Win32::Security::{
    DuplicateTokenEx, SecurityImpersonation, TokenPrimary, TOKEN_ADJUST_DEFAULT, TOKEN_ADJUST_SESSIONID,
    TOKEN_ASSIGN_PRIMARY, TOKEN_DUPLICATE, TOKEN_QUERY,
};
use windows_sys::Win32::System::Threading::{
    CreateProcessWithTokenW, GetExitCodeProcess, OpenProcess, OpenProcessToken, QueryFullProcessImageNameW, WaitForSingleObject, CREATE_NO_WINDOW, INFINITE,
    PROCESS_INFORMATION, PROCESS_QUERY_LIMITED_INFORMATION, PROCESS_SYNCHRONIZE, PROCESS_TERMINATE, STARTUPINFOW, TerminateProcess,
};
use windows_sys::Win32::UI::Accessibility::{SOUNDSENTRYW, SSF_AVAILABLE, SSF_SOUNDSENTRYON};
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{SendInput, INPUT, INPUT_KEYBOARD, KEYEVENTF_KEYUP, VK_ESCAPE};
use windows_sys::Win32::UI::Shell::{SHChangeNotify, ShellExecuteW, SHCNE_ASSOCCHANGED, SHCNF_IDLIST};
use windows_sys::Win32::UI::WindowsAndMessaging::*;

/// The window of the app, for `fit_window`.
pub static MAIN_WINDOW: AtomicIsize = AtomicIsize::new(0);

/// Moves the window of the app into the free part of the screen. The taskbar can be on any side, and on a small
/// screen it would cover the close button.
pub fn fit_window() {
    use windows_sys::Win32::Graphics::Gdi::{GetMonitorInfoW, MonitorFromWindow, MONITORINFO, MONITOR_DEFAULTTONEAREST};
    let hwnd = MAIN_WINDOW.load(Ordering::SeqCst) as HWND;
    unsafe {
        if hwnd.is_null() || IsZoomed(hwnd) != 0 || IsIconic(hwnd) != 0 {
            return;
        }
        let mut info: MONITORINFO = std::mem::zeroed();
        info.cbSize = std::mem::size_of::<MONITORINFO>() as u32;
        let mut now: RECT = std::mem::zeroed();
        if GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &mut info) == 0 || GetWindowRect(hwnd, &mut now) == 0 {
            return;
        }
        let area = info.rcWork;
        let width = (now.right - now.left).min(area.right - area.left);
        let height = (now.bottom - now.top).min(area.bottom - area.top);
        let left = now.left.min(area.right - width).max(area.left);
        let top = now.top.min(area.bottom - height).max(area.top);
        if (left, top, left + width, top + height) != (now.left, now.top, now.right, now.bottom) {
            SetWindowPos(hwnd, null_mut(), left, top, width, height, SWP_NOZORDER | SWP_NOACTIVATE);
        }
    }
}

pub fn wide(text: &str) -> Vec<u16> {
    text.encode_utf16().chain(std::iter::once(0)).collect()
}

/* ---------- setup focus mode ---------- */

// The taskbar and the desktop icons are hidden only while the setup screen is open. Only the
// windows are hidden, no setting is written, so an Explorer restart always brings them back too.
static SHELL_HIDDEN: AtomicBool = AtomicBool::new(false);

fn find_all(class: &str) -> Vec<HWND> {
    let class = wide(class);
    let mut out = Vec::new();
    let mut last: HWND = null_mut();
    loop {
        last = unsafe { FindWindowExW(null_mut(), last, class.as_ptr(), null()) };
        if last.is_null() {
            return out;
        }
        // The hidden window that collects app icons for the Raspberry X taskbar is not a taskbar.
        if !crate::tray::is_ours(last) {
            out.push(last);
        }
    }
}

/// The window that holds the desktop icons. It is a child of Progman or of a WorkerW window.
pub fn desktop_view() -> Option<HWND> {
    let class = wide("SHELLDLL_DefView");
    for parent in find_all("Progman").into_iter().chain(find_all("WorkerW")) {
        let view = unsafe { FindWindowExW(parent, null_mut(), class.as_ptr(), null()) };
        if !view.is_null() {
            return Some(view);
        }
    }
    None
}

fn desktop_icons() -> Option<HWND> {
    let class = wide("SysListView32");
    let list = unsafe { FindWindowExW(desktop_view()?, null_mut(), class.as_ptr(), null()) };
    (!list.is_null()).then_some(list)
}

fn show_shell(visible: bool) {
    let cmd = if visible { SW_SHOWNA } else { SW_HIDE };
    for bar in find_all("Shell_TrayWnd").into_iter().chain(find_all("Shell_SecondaryTrayWnd")) {
        unsafe { ShowWindow(bar, cmd) };
    }
    if let Some(view) = desktop_view() {
        unsafe { ShowWindow(view, cmd) };
    }
}

static GUARDED: AtomicBool = AtomicBool::new(false);

/// A second copy of this program waits for this one. It shows the taskbar again, even when this process is killed,
/// and opens a setup again that is not finished. The first setup starts it before anything else can fail.
pub fn start_guard(tries: u32) -> bool {
    if GUARDED.swap(true, Ordering::SeqCst) {
        return true;
    }
    let args = ["--restore-shell-after".to_string(), std::process::id().to_string(), "--try".into(), tries.to_string()];
    let started = std::env::current_exe().is_ok_and(|exe| crate::hidden_command(&exe.to_string_lossy(), &args).spawn().is_ok());
    GUARDED.store(started, Ordering::SeqCst);
    started
}

pub fn hide_shell() {
    if SHELL_HIDDEN.swap(true, Ordering::SeqCst) {
        return;
    }
    if !start_guard(crate::setuplock::tries()) {
        SHELL_HIDDEN.store(false, Ordering::SeqCst);
        return;
    }
    show_shell(false);
    // Explorer can restart while the setup is open. Its new taskbar and desktop icons are hidden too.
    std::thread::spawn(|| {
        while SHELL_HIDDEN.load(Ordering::SeqCst) {
            if shell_visible() {
                show_shell(false);
                if !SHELL_HIDDEN.load(Ordering::SeqCst) {
                    show_shell(true);
                }
            }
            std::thread::sleep(std::time::Duration::from_millis(200));
        }
    });
}

/// Windows draws its own title bar over a window that is still loading and does not answer yet. Not over ours.
pub fn no_ghost_window() {
    unsafe { DisableProcessWindowsGhosting() };
}

static COVERED: AtomicBool = AtomicBool::new(false);

/// A black window over everything while the setup starts. Making the browser part blocks our own window for about a
/// second and Windows draws a white title bar on it then. The guard uses it between two tries, so the desktop never shows.
/// It goes when `done` says so and after `seconds` at the latest, so it can never hide a problem for long.
pub fn cover(seconds: u64, done: fn() -> bool) {
    if COVERED.swap(true, Ordering::SeqCst) {
        return;
    }
    std::thread::spawn(move || unsafe {
        let name = wide("RaspberryXCover");
        let class = WNDCLASSW {
            lpfnWndProc: Some(DefWindowProcW),
            lpszClassName: name.as_ptr(),
            hbrBackground: windows_sys::Win32::Graphics::Gdi::CreateSolidBrush(0),
            ..std::mem::zeroed()
        };
        RegisterClassW(&class);
        let [x, y, width, height] = [SM_XVIRTUALSCREEN, SM_YVIRTUALSCREEN, SM_CXVIRTUALSCREEN, SM_CYVIRTUALSCREEN].map(|m| GetSystemMetrics(m));
        let style = WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE;
        let window = CreateWindowExW(style, name.as_ptr(), null(), WS_POPUP, x, y, width, height, null_mut(), null_mut(), null_mut(), null());
        if !window.is_null() {
            ShowWindow(window, SW_SHOWNOACTIVATE);
            let begin = std::time::Instant::now();
            while begin.elapsed().as_secs() < seconds && !done() {
                let mut message = std::mem::zeroed();
                while PeekMessageW(&mut message, null_mut(), 0, 0, PM_REMOVE) != 0 {
                    DispatchMessageW(&message);
                }
                std::thread::sleep(std::time::Duration::from_millis(15));
            }
            DestroyWindow(window);
        }
        COVERED.store(false, Ordering::SeqCst);
    });
}

/// Windows opens the Start menu by itself at the first sign-in, on top of the setup. Closes it once.
pub fn close_first_start_menu() {
    std::thread::spawn(|| {
        let begin = std::time::Instant::now();
        while begin.elapsed().as_secs() < 90 {
            if start_menu_in_front() {
                // The key can come too early while the menu still opens.
                for _ in 0..5 {
                    press_escape();
                    std::thread::sleep(std::time::Duration::from_millis(300));
                    if !start_menu_in_front() {
                        break;
                    }
                }
                return;
            }
            std::thread::sleep(std::time::Duration::from_millis(50));
        }
    });
}

pub fn close_start_menu() {
    if start_menu_in_front() {
        press_escape();
    }
}

fn start_menu_in_front() -> bool {
    let mut pid = 0;
    let mut path = [0u16; 1024];
    let mut len = path.len() as u32;
    unsafe {
        GetWindowThreadProcessId(GetForegroundWindow(), &mut pid);
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if process.is_null() {
            return false;
        }
        let found = QueryFullProcessImageNameW(process, 0, path.as_mut_ptr(), &mut len) != 0;
        CloseHandle(process);
        let name = String::from_utf16_lossy(&path[..len as usize]).to_lowercase();
        found && (name.ends_with("\\startmenuexperiencehost.exe") || name.ends_with("\\searchhost.exe"))
    }
}

fn press_escape() {
    let key = |flags| {
        let mut input: INPUT = unsafe { std::mem::zeroed() };
        input.r#type = INPUT_KEYBOARD;
        input.Anonymous.ki.wVk = VK_ESCAPE;
        input.Anonymous.ki.dwFlags = flags;
        input
    };
    let keys = [key(0), key(KEYEVENTF_KEYUP)];
    unsafe { SendInput(2, keys.as_ptr(), std::mem::size_of::<INPUT>() as i32) };
}

fn shell_visible() -> bool {
    find_all("Shell_TrayWnd").into_iter().chain(desktop_view()).any(|w| unsafe { IsWindowVisible(w) != 0 })
}

pub fn restore_shell() {
    if SHELL_HIDDEN.swap(false, Ordering::SeqCst) {
        show_shell(true);
    }
}

/// Returns the exit code when the program with this id has ended. 0 when it could not be read.
pub fn wait_for_end(pid: u32) -> u32 {
    let mut code = 0;
    unsafe {
        let process = OpenProcess(PROCESS_SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if !process.is_null() {
            WaitForSingleObject(process, INFINITE);
            GetExitCodeProcess(process, &mut code);
            CloseHandle(process);
        }
    }
    code
}

pub fn is_running(pid: u32) -> bool {
    unsafe {
        let process = OpenProcess(PROCESS_SYNCHRONIZE, 0, pid);
        let running = !process.is_null() && WaitForSingleObject(process, 0) != 0;
        CloseHandle(process);
        running
    }
}

/// Ends a program that this app started.
pub fn stop(pid: u32) -> bool {
    unsafe {
        let process = OpenProcess(PROCESS_TERMINATE, 0, pid);
        let done = !process.is_null() && TerminateProcess(process, 1) != 0;
        CloseHandle(process);
        done
    }
}

/// Entry point of the guard process.
pub fn restore_after(pid: u32) {
    let begin = std::time::Instant::now();
    let code = wait_for_end(pid);
    show_shell(true);
    crate::setuplock::reopen(code, begin.elapsed());
}

/* ---------- tell Windows about a changed option ---------- */

pub fn broadcast(area: &str) {
    let text = wide(area);
    let mut result = 0usize;
    unsafe {
        SendMessageTimeoutW(HWND_BROADCAST, WM_SETTINGCHANGE, 0 as WPARAM, text.as_ptr() as LPARAM, SMTO_ABORTIFHUNG, 400, &mut result);
    }
}

fn spi(action: u32, param: u32, data: *mut core::ffi::c_void) {
    unsafe { SystemParametersInfoW(action, param, data, SPIF_SENDCHANGE) };
}

/// Sticky Keys, Toggle Keys, Filter Keys and Mouse Keys. Windows has the flags of the registry in its memory too.
fn accessibility_flags(entries: &[Value]) {
    // All four start with the size and the flags, so one buffer is enough. The numbers are the sizes of STICKYKEYS,
    // TOGGLEKEYS, FILTERKEYS and MOUSEKEYS.
    let kinds = [
        ("StickyKeys", SPI_GETSTICKYKEYS, SPI_SETSTICKYKEYS, 2),
        ("ToggleKeys", SPI_GETTOGGLEKEYS, SPI_SETTOGGLEKEYS, 2),
        ("Keyboard Response", SPI_GETFILTERKEYS, SPI_SETFILTERKEYS, 6),
        ("MouseKeys", SPI_GETMOUSEKEYS, SPI_SETMOUSEKEYS, 7),
    ];
    for (folder, get, set, count) in kinds {
        let mut data = [0u32; 7];
        let size = count * 4;
        data[0] = size;
        let changes: Vec<(u32, bool)> = entries
            .iter()
            .filter(|e| e["Name"] == "Flags" && e["Path"].as_str().is_some_and(|p| p.ends_with(&format!("Accessibility\\{folder}"))))
            .filter_map(|e| Some((e["Bit"].as_u64().filter(|b| *b != 0)? as u32, e["Value"] == "1")))
            .collect();
        if changes.is_empty() || unsafe { SystemParametersInfoW(get, size, data.as_mut_ptr().cast(), 0) } == 0 {
            continue;
        }
        for (bit, on) in changes {
            data[1] = if on { data[1] | bit } else { data[1] & !bit };
        }
        spi(set, size, data.as_mut_ptr().cast());
    }
}

/// Make the registry values that Tweaker.ps1 just wrote visible without a sign-out.
pub fn announce(keys: &[String], entries: &[Value]) {
    let value = |name: &str| -> Option<i32> {
        let v = entries.iter().find(|e| e.get("Name").and_then(|n| n.as_str()) == Some(name))?.get("Value")?;
        v.as_i64().map(|n| n as i32).or_else(|| v.as_str()?.trim().parse().ok())
    };
    let has = |key: &str| keys.iter().any(|k| k == key);

    if has("win|showDesktopIcons") {
        let wanted = value("HideIcons") == Some(0);
        if let (Some(view), Some(list)) = (desktop_view(), desktop_icons()) {
            let shown = unsafe { GetWindowLongW(list, GWL_STYLE) as u32 & WS_VISIBLE != 0 };
            if shown != wanted {
                // The same command as "View > Show desktop icons" in the desktop menu.
                unsafe { SendMessageTimeoutW(view, WM_COMMAND, 0x7402, 0, SMTO_ABORTIFHUNG, 400, null_mut()) };
            }
        }
    }
    if let (Some(speed), Some(t1), Some(t2)) = (value("MouseSpeed"), value("MouseThreshold1"), value("MouseThreshold2")) {
        let mut data = [t1, t2, speed];
        spi(SPI_SETMOUSE, 0, data.as_mut_ptr().cast());
    }
    if let Some(speed) = value("MouseSensitivity") {
        spi(SPI_SETMOUSESPEED, 0, speed as usize as *mut _);
    }
    if let Some(lines) = value("WheelScrollLines") {
        spi(SPI_SETWHEELSCROLLLINES, lines as u32, null_mut());
    }
    if let Some(swap) = value("SwapMouseButtons") {
        spi(SPI_SETMOUSEBUTTONSWAP, swap as u32, null_mut());
    }
    if let Some(speed) = value("KeyboardSpeed") {
        spi(SPI_SETKEYBOARDSPEED, speed as u32, null_mut());
    }
    if let Some(time) = value("DoubleClickSpeed") {
        spi(SPI_SETDOUBLECLICKTIME, time as u32, null_mut());
    }
    if let Some(trails) = value("MouseTrails") {
        spi(SPI_SETMOUSETRAILS, trails as u32, null_mut());
    }
    if let Some(on) = value("SnapToDefaultButton") {
        spi(SPI_SETSNAPTODEFBUTTON, on as u32, null_mut());
    }
    if let Some(delay) = value("KeyboardDelay") {
        spi(SPI_SETKEYBOARDDELAY, delay as u32, null_mut());
    }
    if let Some(kind) = value("FontSmoothing") {
        spi(SPI_SETFONTSMOOTHING, (kind != 0) as u32, null_mut());
    }
    if let Some(on) = value("MinAnimate") {
        let mut info = ANIMATIONINFO { cbSize: std::mem::size_of::<ANIMATIONINFO>() as u32, iMinAnimate: on };
        let size = info.cbSize;
        spi(SPI_SETANIMATION, size, (&mut info as *mut ANIMATIONINFO).cast());
        // The effects that Windows keeps together in UserPreferencesMask, the same list as Set-VisualEffects in Tweaker.ps1.
        for effect in [
            SPI_SETMENUANIMATION, SPI_SETCOMBOBOXANIMATION, SPI_SETLISTBOXSMOOTHSCROLLING, SPI_SETSELECTIONFADE,
            SPI_SETTOOLTIPANIMATION, SPI_SETCURSORSHADOW, SPI_SETDROPSHADOW, SPI_SETCLIENTAREAANIMATION,
        ] {
            unsafe { SystemParametersInfoW(effect, 0, on as usize as *mut _, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE) };
        }
    }
    if let Some(on) = value("WindowArrangementActive") {
        spi(SPI_SETWINARRANGING, on as u32, null_mut());
    }
    if let Some(on) = value("DragFullWindows") {
        spi(SPI_SETDRAGFULLWINDOWS, on as u32, null_mut());
    }
    if let Some(time) = value("CursorBlinkRate") {
        // -1 stands for "does not blink" here and in the registry.
        unsafe { SetCaretBlinkTime(time as u32) };
    }
    if let Some(width) = value("CaretWidth") {
        spi(SPI_SETCARETWIDTH, 0, width as usize as *mut _);
    }
    if let Some(mode) = value("MouseWheelRouting") {
        spi(SPI_SETMOUSEWHEELROUTING, 0, mode as usize as *mut _);
    }
    if let Some(time) = value("MouseHoverTime") {
        spi(SPI_SETMOUSEHOVERTIME, time as u32, null_mut());
    }
    if has("win|clickLock") {
        spi(SPI_SETMOUSECLICKLOCK, 0, value("UserPreferencesMask").unwrap_or(0) as usize as *mut _);
    }
    if let (Some(wait), Some(hung)) = (value("WaitToKillAppTimeout"), value("HungAppTimeout")) {
        spi(SPI_SETWAITTOKILLTIMEOUT, wait as u32, null_mut());
        spi(SPI_SETHUNGAPPTIMEOUT, hung as u32, null_mut());
    } else if has("win|fastShutdown") {
        // The values of Windows.
        spi(SPI_SETWAITTOKILLTIMEOUT, 20000, null_mut());
        spi(SPI_SETHUNGAPPTIMEOUT, 5000, null_mut());
    }
    if let Some(on) = value("ScreenSaveActive") {
        spi(SPI_SETSCREENSAVEACTIVE, on as u32, null_mut());
    }
    if has("win|beep") {
        let on = entries.iter().any(|e| e["Name"] == "Beep" && e["Value"].as_str().is_some_and(|v| v.eq_ignore_ascii_case("yes")));
        spi(SPI_SETBEEP, on as u32, null_mut());
    }
    if has("win|layoutShortcut") {
        spi(SPI_SETLANGTOGGLE, 0, null_mut());
    }
    if let (Some(contact), Some(gesture)) = (value("ContactVisualization"), value("GestureVisualization")) {
        spi(SPI_SETCONTACTVISUALIZATION, 0, contact as usize as *mut _);
        spi(SPI_SETGESTUREVISUALIZATION, 0, gesture as usize as *mut _);
    }
    if has("win|wallpaperQuality") {
        // Windows makes its small copy of the picture again.
        let picture = winreg::RegKey::predef(winreg::enums::HKEY_CURRENT_USER).open_subkey(r"Control Panel\Desktop").and_then(|k| k.get_value::<String, _>("Wallpaper")).unwrap_or_default();
        if !picture.is_empty() {
            unsafe { SystemParametersInfoW(SPI_SETDESKWALLPAPER, 0, wide(&picture).as_mut_ptr().cast(), SPIF_SENDCHANGE) };
        }
    }
    if has("win|soundWarnings") {
        // "Off" writes only the flag.
        let kind = value("WindowsEffect").unwrap_or(0);
        let mut info: SOUNDSENTRYW = unsafe { std::mem::zeroed() };
        info.cbSize = std::mem::size_of::<SOUNDSENTRYW>() as u32;
        info.iWindowsEffect = kind as u32;
        info.dwFlags = SSF_AVAILABLE | if kind != 0 { SSF_SOUNDSENTRYON } else { 0 };
        let size = info.cbSize;
        unsafe { SystemParametersInfoW(SPI_SETSOUNDSENTRY, size, (&mut info as *mut SOUNDSENTRYW).cast(), SPIF_UPDATEINIFILE | SPIF_SENDCHANGE) };
    }
    accessibility_flags(entries);
    if has("win|accessKeys") {
        spi(SPI_SETKEYBOARDCUES, 0, value("On").unwrap_or(0) as usize as *mut _);
    }
    let paths: Vec<&str> = entries.iter().filter_map(|e| e.get("Path").and_then(|p| p.as_str())).collect();
    if paths.iter().any(|p| p.contains("Themes\\Personalize") || p.contains("Windows\\DWM")) {
        broadcast("ImmersiveColorSet");
    }
    if paths.iter().any(|p| p.contains("Explorer") || p.contains("CurrentVersion\\Search")) {
        broadcast("TraySettings");
        if has("win|taskbarPosition") {
            std::thread::sleep(std::time::Duration::from_millis(900));
            fit_window();
        }
        unsafe { SHChangeNotify(SHCNE_ASSOCCHANGED as i32, SHCNF_IDLIST, null(), null()) };
    }
    if paths.iter().any(|p| p.contains("International")) {
        broadcast("intl");
    }
}

/* ---------- start other programs ---------- */

/// Open a web page, a ms-settings page or a folder. Explorer starts it without administrator rights.
pub fn open_with_explorer(target: &str) -> bool {
    std::process::Command::new("explorer.exe").arg(target).spawn().is_ok()
}

/// Ask Windows (UAC) to start this program again with administrator rights.
pub fn run_elevated(exe: &Path, args: &str) -> bool {
    let (verb, file, params) = (wide("runas"), wide(&exe.to_string_lossy()), wide(args));
    let code = unsafe { ShellExecuteW(null_mut(), verb.as_ptr(), file.as_ptr(), params.as_ptr(), null(), SW_SHOWNORMAL) };
    code as usize > 32
}

/// Run a command line as the signed-in user, without this app's administrator rights.
/// Uninstallers that need more rights ask for them themselves.
pub fn run_as_user(command_line: &str) -> bool {
    start_as_user(command_line, false, |_| ()).is_some()
}

/// The same, but waits for the end and returns the exit code. `started` gets the id of the process.
pub fn run_as_user_and_wait(command_line: &str, started: impl FnOnce(u32)) -> Option<u32> {
    start_as_user(command_line, true, started)
}

fn start_as_user(command_line: &str, wait: bool, started: impl FnOnce(u32)) -> Option<u32> {
    unsafe {
        let mut pid = 0u32;
        GetWindowThreadProcessId(GetShellWindow(), &mut pid);
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if process.is_null() {
            return None;
        }
        let mut token = null_mut();
        let opened = OpenProcessToken(process, TOKEN_DUPLICATE | TOKEN_QUERY, &mut token) != 0;
        CloseHandle(process);
        if !opened {
            return None;
        }
        let access = TOKEN_QUERY | TOKEN_ASSIGN_PRIMARY | TOKEN_DUPLICATE | TOKEN_ADJUST_DEFAULT | TOKEN_ADJUST_SESSIONID;
        let mut primary = null_mut();
        let copied = DuplicateTokenEx(token, access, null(), SecurityImpersonation, TokenPrimary, &mut primary) != 0;
        CloseHandle(token);
        if !copied {
            return None;
        }
        let mut line = wide(command_line);
        let startup = STARTUPINFOW { cb: std::mem::size_of::<STARTUPINFOW>() as u32, ..std::mem::zeroed() };
        let mut info: PROCESS_INFORMATION = std::mem::zeroed();
        let ok = CreateProcessWithTokenW(primary, 0, null(), line.as_mut_ptr(), CREATE_NO_WINDOW, null(), null(), &startup, &mut info) != 0;
        CloseHandle(primary);
        if !ok {
            return None;
        }
        started(info.dwProcessId);
        let mut code = 0;
        if wait {
            WaitForSingleObject(info.hProcess, INFINITE);
            GetExitCodeProcess(info.hProcess, &mut code);
        }
        CloseHandle(info.hThread);
        CloseHandle(info.hProcess);
        Some(code)
    }
}

/// True when the point area of the primary screen is covered by the taskbar. Used by the self-test.
pub fn taskbar_visible() -> bool {
    find_all("Shell_TrayWnd").iter().any(|h| {
        let mut rect: RECT = unsafe { std::mem::zeroed() };
        unsafe { IsWindowVisible(*h) != 0 && GetWindowRect(*h, &mut rect) != 0 }
    })
}
