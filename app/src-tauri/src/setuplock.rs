//! Keeps the first setup open until a profile is applied (user decision). The window cannot be closed, the Windows key
//! does nothing, and the setup opens again after a crash or a restart. Never in preview and never after the setup.
//! The keyboard hook exists only while the setup is open. It ends with this process, so a crash gives the key back.

use crate::{app_root, is_admin, manager, preview_mode, rx_os, saved_setup};
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};
use windows_sys::Win32::Foundation::{LPARAM, LRESULT, WPARAM};
use windows_sys::Win32::System::LibraryLoader::GetModuleHandleW;
use windows_sys::Win32::System::Power::{SetThreadExecutionState, ES_CONTINUOUS, ES_DISPLAY_REQUIRED, ES_SYSTEM_REQUIRED};
use windows_sys::Win32::System::Threading::{GetCurrentThread, SetThreadPriority, THREAD_PRIORITY_TIME_CRITICAL};
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{GetAsyncKeyState, VK_CONTROL, VK_ESCAPE, VK_LWIN, VK_RWIN, VK_SHIFT};
use windows_sys::Win32::UI::WindowsAndMessaging::*;

static LOCKED: AtomicBool = AtomicBool::new(false);
static HOOKED: AtomicBool = AtomicBool::new(false);

pub fn is_locked() -> bool {
    LOCKED.load(Ordering::SeqCst)
}

/// Raspberry X OS without an applied profile. On a PC that was in use before ("Install on this PC") the setup is a normal window.
pub fn unfinished() -> bool {
    !preview_mode() && rx_os() && saved_setup(&app_root()).profile.is_none() && !crate::own_pc()
}

/// "Install on this PC" while it waits for the Windows updates and their restart. It stays a normal window that can be
/// closed, but it has to open again after the restart and after a crash.
pub fn comes_back() -> bool {
    !preview_mode() && crate::own_pc() && saved_setup(&app_root()).profile.is_none() && manager::resume_round(&app_root()) > 0
}

/// Does nothing when the setup is finished or this copy has no administrator rights: then it could not finish it.
pub fn lock() {
    if !unfinished() || !is_admin() {
        return;
    }
    LOCKED.store(true, Ordering::SeqCst);
    // Windows forgets this entry at every sign-in, so every start writes it again.
    let _ = manager::open_after_restart();
    if !HOOKED.swap(true, Ordering::SeqCst) {
        std::thread::spawn(|| loop {
            let hooked = unsafe { hook_loop() };
            HOOKED.store(false, Ordering::SeqCst);
            // Locked again while the loop was ending.
            if !hooked || !is_locked() || HOOKED.swap(true, Ordering::SeqCst) {
                break;
            }
        });
    }
}

pub fn unlock() {
    LOCKED.store(false, Ordering::SeqCst);
}

/// So old may the hook get before it is set again.
const HOOK_AGE: Duration = Duration::from_secs(1);

/// The second net: a Start menu that opened anyway, for example with a touch, closes at once.
fn close_start() {
    // The updates take longer than the screen stays on, and a dark screen looks like a crash. Windows drops this
    // request by itself when the thread ends.
    unsafe { SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED | ES_SYSTEM_REQUIRED) };
    while is_locked() {
        crate::shell::close_start_menu();
        std::thread::sleep(Duration::from_millis(100));
    }
}

/// False when Windows did not allow the hook.
unsafe fn hook_loop() -> bool {
    // A busy PC, for example while it installs updates, must still answer every key in time.
    SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_TIME_CRITICAL);
    let set = || SetWindowsHookExW(WH_KEYBOARD_LL, Some(on_key), GetModuleHandleW(std::ptr::null()), 0);
    let mut hook = set();
    if hook.is_null() {
        return false;
    }
    std::thread::spawn(close_start);
    // The timer wakes the loop, so it sees the end of the setup.
    let timer = SetTimer(std::ptr::null_mut(), 0, 250, None);
    let mut message: MSG = std::mem::zeroed();
    let mut fresh = Instant::now();
    while is_locked() && GetMessageW(&mut message, std::ptr::null_mut(), 0, 0) > 0 {
        // Windows takes a slow hook away and tells nobody. A new one goes in before the old one is removed.
        if fresh.elapsed() >= HOOK_AGE {
            fresh = Instant::now();
            let next = set();
            if !next.is_null() {
                UnhookWindowsHookEx(hook);
                hook = next;
            }
        }
    }
    KillTimer(std::ptr::null_mut(), timer);
    UnhookWindowsHookEx(hook);
    true
}

/// Windows key and Ctrl+Esc open the Start menu. Ctrl+Shift+Esc and Ctrl+Alt+Del keep working.
fn opens_start(key: u16, ctrl: bool, shift: bool) -> bool {
    key == VK_LWIN || key == VK_RWIN || (key == VK_ESCAPE && ctrl && !shift)
}

unsafe extern "system" fn on_key(code: i32, wparam: WPARAM, lparam: LPARAM) -> LRESULT {
    if code == HC_ACTION as i32 && is_locked() {
        let key = (*(lparam as *const KBDLLHOOKSTRUCT)).vkCode as u16;
        let down = |k: u16| GetAsyncKeyState(k as i32) < 0;
        if opens_start(key, down(VK_CONTROL), down(VK_SHIFT)) {
            return 1;
        }
    }
    CallNextHookEx(std::ptr::null_mut(), code, wparam, lparam)
}

/// A planned end: the setup was unlocked before, for example by Apply or by an update of the app.
pub const PLANNED: u32 = 10;
/// The page did not load. A new start of the browser part usually helps.
pub const NO_PAGE: u32 = 11;
const MAX_TRIES: u32 = 20;
/// Restarts because of a missing page, before the app opens as a normal window.
const PAGE_TRIES: u32 = 5;
pub const PAGE_SECONDS: u64 = 40;

/// How often in a row the setup ended right after its start.
pub fn tries() -> u32 {
    let args: Vec<String> = std::env::args().collect();
    crate::arg_value(&args, "--try").and_then(|t| t.parse().ok()).unwrap_or(0)
}

/// Prepares the way back before the window is made: at that point the app can still fail, for example right after a
/// big Windows update (seen in a VM: it ended after 4 seconds and nothing opened it again).
pub fn prepare() {
    let locks = unfinished();
    if !(locks || comes_back()) || !is_admin() {
        return;
    }
    if locks {
        crate::shell::cover(15, || crate::PAGE_READY.load(Ordering::SeqCst));
    }
    let _ = manager::open_after_restart();
    if !crate::shell::start_guard(tries()) || tries() >= PAGE_TRIES {
        return;
    }
    // The browser part can hang while the window is made, so the timer must already run then.
    std::thread::spawn(|| {
        std::thread::sleep(Duration::from_secs(PAGE_SECONDS));
        if !crate::PAGE_READY.load(Ordering::SeqCst) {
            std::process::exit(NO_PAGE as i32);
        }
    });
}

/// Why the setup ended. Without this nobody can find the reason later.
pub fn note(text: &str) {
    use std::io::Write;
    let folder = app_root().join("Logs");
    let _ = std::fs::create_dir_all(&folder);
    if let Ok(mut file) = std::fs::OpenOptions::new().create(true).append(true).open(folder.join("setup-start.log")) {
        let _ = writeln!(file, "{} {}", crate::updates::format_utc(crate::updates::unix_now()), text.replace(['\r', '\n'], " "));
    }
}

/// The guard process calls this after the setup has ended, whatever the reason was.
pub fn reopen(code: u32, lived: Duration) {
    let locks = unfinished();
    if !opens_again(locks, comes_back(), code) {
        return;
    }
    let Some(next) = next_try(code, lived.as_secs(), tries()) else { return };
    note(&format!("The setup ended with code {code} after {} s. Try {next}.", lived.as_secs()));
    if locks && next <= PAGE_TRIES {
        crate::shell::cover(15, || false);
    }
    // Longer every time, so Windows can finish what it is doing. When the PC shuts down, this process ends here.
    std::thread::sleep(Duration::from_secs(u64::from(next * 2).min(10)));
    if unsafe { GetSystemMetrics(SM_SHUTTINGDOWN) } != 0 {
        return;
    }
    if let Ok(exe) = std::env::current_exe() {
        let _ = std::process::Command::new(exe).args(["--first-run", "--try", &next.to_string()]).spawn();
        // Until the new copy has its own cover.
        std::thread::sleep(Duration::from_millis(1500));
    }
}

/// The normal window of "Install on this PC" was closed by the user when it ended without an error.
fn opens_again(locks: bool, comes_back: bool, code: u32) -> bool {
    locks || (comes_back && code != 0)
}

/// None: planned, or the app does not work at all and must not loop forever.
fn next_try(code: u32, seconds: u64, tries: u32) -> Option<u32> {
    let next = if seconds >= 20 && code != NO_PAGE { 1 } else { tries + 1 };
    (code != PLANNED && next <= MAX_TRIES).then_some(next)
}

/// For the self-test. Never call lock() here: the test runs on the PC of the developer.
pub fn self_test() -> Result<(), String> {
    let keys = opens_start(VK_LWIN, false, false) && opens_start(VK_RWIN, true, true) && opens_start(VK_ESCAPE, true, false);
    let free = opens_start(VK_ESCAPE, false, false) || opens_start(VK_ESCAPE, true, true) || opens_start(0x41, true, false);
    let again = next_try(1, 60, 7) == Some(1) && next_try(0, 4, 0) == Some(1) && next_try(101, 4, 3) == Some(4) && next_try(1, 4, 20).is_none() && next_try(PLANNED, 60, 0).is_none() && next_try(NO_PAGE, 60, 1) == Some(2);
    let closed = opens_again(false, true, 0) || opens_again(false, false, 101) || !opens_again(false, true, 101) || !opens_again(true, false, 0);
    if !keys || free || !again || closed {
        return Err("The lock of the first setup is wrong".into());
    }
    Ok(())
}
