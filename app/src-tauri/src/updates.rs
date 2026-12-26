//! What Windows Update says (Windows.Management.Update, the same list as in Settings). `updatework.rs` installs.

use crate::{fail, preview_mode, updatework};
use serde_json::{json, Value};
use std::sync::atomic::{AtomicBool, AtomicI64, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use windows::core::HSTRING;
use windows::Foundation::DateTime;
use windows::Management::Update::{WindowsUpdateAttentionRequiredReason as Reason, WindowsUpdateManager};
use windows::Win32::System::Com::{CoInitializeEx, COINIT_MULTITHREADED};
use windows_sys::Win32::System::SystemInformation::GetTickCount64;
use winreg::enums::HKEY_LOCAL_MACHINE;
use winreg::RegKey;

/// The page of Settings that starts a search at once.
pub const SEARCH_PAGE: &str = "windowsupdate-action";

/// The preview has an update until a moment after its Settings page was opened.
static PREVIEW_OPENED: Mutex<Option<Instant>> = Mutex::new(None);

pub fn reset_preview() {
    pause_in_preview(false);
    *PREVIEW_OPENED.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

pub fn opened_in_preview(page: &str) {
    if page == SEARCH_PAGE {
        PREVIEW_OPENED.lock().unwrap_or_else(|e| e.into_inner()).get_or_insert_with(Instant::now);
    }
}

pub fn init_com() -> windows::core::HRESULT {
    unsafe { CoInitializeEx(None, COINIT_MULTITHREADED) }
}

/// The same search as the button in Settings. Windows then downloads and installs what it finds.
pub fn start_search() -> windows::core::Result<()> {
    manager()?.StartScan(true)
}

fn manager() -> windows::core::Result<WindowsUpdateManager> {
    let _ = init_com();
    WindowsUpdateManager::CreateInstance(&HSTRING::from("Raspberry X Manager"))
}

/// Seconds since 1970. Windows counts 100 ns steps since 1601.
fn unix(time: DateTime) -> i64 {
    time.UniversalTime / 10_000_000 - 11_644_473_600
}

fn booted_at() -> i64 {
    let now = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default();
    now.saturating_sub(Duration::from_millis(unsafe { GetTickCount64() })).as_secs() as i64
}

fn restart_needed() -> bool {
    RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(r"SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired").is_ok()
}

/// How long Windows Update gets to start its own restart.
const OWN_RESTART_SECONDS: u64 = 60;

/// Updates that are in and only wait for the restart.
fn updates_wait() -> bool {
    restart_needed() || status()["waiting"].as_array().is_some_and(|list| list.iter().any(|u| u["state"] == "restart"))
}

/// Restarts Windows. When updates wait, Windows Update does it, like "Restart now" in Settings. Only it finishes every
/// update: after other restarts, also with SHUTDOWN_INSTALL_UPDATES, drivers waited again and again (seen on real PCs).
/// When it did not restart after a minute, the app finishes the updates and restarts itself.
pub fn restart_windows(seconds: u32, message: &str) -> Result<(), String> {
    static STARTED: AtomicBool = AtomicBool::new(false);
    // Own thread: the window can have another COM mode than Windows Update needs.
    if !std::thread::spawn(updates_wait).join().unwrap_or(false) {
        return restart_now(seconds, message);
    }
    if STARTED.swap(true, Ordering::SeqCst) {
        return Ok(());
    }
    let message = message.to_string();
    std::thread::spawn(move || {
        std::thread::sleep(Duration::from_secs(seconds.into()));
        crate::setuplock::note("Windows Update is asked to restart.");
        let (code, _, _) = crate::run_process("UsoClient.exe", &["UpdateAndRestartDevice".to_string()]);
        std::thread::sleep(Duration::from_secs(OWN_RESTART_SECONDS));
        let finished = updatework::commit().map_or_else(|e| e.message(), |_| "ok".into());
        let end = restart_now(0, &message);
        crate::setuplock::note(&format!("Windows Update did not restart (code {code}). Updates finished by the app: {finished}. Restart: {end:?}."));
        STARTED.store(false, Ordering::SeqCst);
    });
    Ok(())
}

fn restart_now(seconds: u32, message: &str) -> Result<(), String> {
    use windows_sys::Win32::System::Shutdown::*;
    const IN_PROGRESS: u32 = 1115;
    const ALREADY_PLANNED: u32 = 1190;
    // The same reason that Windows Update writes into the event log.
    let reason = SHTDN_REASON_MAJOR_OPERATINGSYSTEM | SHTDN_REASON_MINOR_SERVICEPACK | SHTDN_REASON_FLAG_PLANNED;
    let flags = SHUTDOWN_RESTART | SHUTDOWN_INSTALL_UPDATES | SHUTDOWN_FORCE_SELF | SHUTDOWN_FORCE_OTHERS;
    allow_shutdown();
    match unsafe { InitiateShutdownW(std::ptr::null(), crate::shell::wide(message).as_ptr(), seconds, flags, reason) } {
        0 | IN_PROGRESS | ALREADY_PLANNED => Ok(()),
        // Better a normal restart than none.
        _ => {
            let args = ["/r", "/t", &seconds.to_string(), "/c", message].map(String::from);
            let (code, _, err) = crate::run_process("shutdown.exe", &args);
            if code == 0 { Ok(()) } else { Err(crate::tail(err.trim(), 200)) }
        }
    }
}

/// Windows lets a program restart the PC only after it turned this right on for itself.
fn allow_shutdown() -> bool {
    use windows_sys::Win32::Foundation::{CloseHandle, GetLastError};
    use windows_sys::Win32::Security::{AdjustTokenPrivileges, LookupPrivilegeValueW, SE_PRIVILEGE_ENABLED, TOKEN_ADJUST_PRIVILEGES, TOKEN_PRIVILEGES, TOKEN_QUERY};
    use windows_sys::Win32::System::Threading::{GetCurrentProcess, OpenProcessToken};
    unsafe {
        let mut token = std::ptr::null_mut();
        if OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &mut token) == 0 {
            return false;
        }
        let mut right: TOKEN_PRIVILEGES = std::mem::zeroed();
        right.PrivilegeCount = 1;
        right.Privileges[0].Attributes = SE_PRIVILEGE_ENABLED;
        let done = LookupPrivilegeValueW(std::ptr::null(), crate::shell::wide("SeShutdownPrivilege").as_ptr(), &mut right.Privileges[0].Luid) != 0
            && AdjustTokenPrivileges(token, 0, &right, 0, std::ptr::null_mut(), std::ptr::null_mut()) != 0
            // It also answers with success when the right was not given.
            && GetLastError() == 0;
        CloseHandle(token);
        done
    }
}

/// Seconds since 1970 of a time as Windows saves it here: 2026-12-24T02:00:00Z.
pub fn parse_utc(text: &str) -> Option<i64> {
    let part = |from: usize, to: usize| text.get(from..to)?.parse::<i64>().ok();
    let (year, month, day) = (part(0, 4)?, part(5, 7)?, part(8, 10)?);
    let (hour, minute, second) = (part(11, 13)?, part(14, 16)?, part(17, 19)?);
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) {
        return None;
    }
    // Days since 1970, with years that start in March so that the leap day is the last one.
    let (y, m) = if month > 2 { (year, month - 3) } else { (year - 1, month + 9) };
    let days = y * 365 + y.div_euclid(4) - y.div_euclid(100) + y.div_euclid(400) + (153 * m + 2) / 5 + day - 719_469;
    Some(days * 86_400 + hour * 3_600 + minute * 60 + second)
}

/// The other way round.
pub fn format_utc(time: i64) -> String {
    let (days, second) = (time.div_euclid(86_400) + 719_468, time.rem_euclid(86_400));
    let era = days.div_euclid(146_097);
    let day = days.rem_euclid(146_097);
    let year = (day - day / 1_460 + day / 36_524 - day / 146_096) / 365;
    let left = day - (365 * year + year / 4 - year / 100);
    let m = (5 * left + 2) / 153;
    let (date, month) = (left - (153 * m + 2) / 5 + 1, if m < 10 { m + 3 } else { m - 9 });
    let year = year + era * 400 + i64::from(month <= 2);
    format!("{year:04}-{month:02}-{date:02}T{:02}:{:02}:{:02}Z", second / 3_600, second / 60 % 60, second % 60)
}

const PAUSE_DAYS: i64 = 7;
static PREVIEW_PAUSED: AtomicBool = AtomicBool::new(false);

pub fn pause_in_preview(on: bool) {
    PREVIEW_PAUSED.store(on, Ordering::Relaxed);
}

/// The same values as "Pause for 1 week" and "Resume updates" in Settings.
pub fn set_pause(on: bool) -> std::io::Result<()> {
    let (key, _) = RegKey::predef(HKEY_LOCAL_MACHINE).create_subkey(r"SOFTWARE\Microsoft\WindowsUpdate\UX\Settings")?;
    let (start, end) = (format_utc(unix_now()), format_utc(unix_now() + PAUSE_DAYS * 86_400));
    for (name, value) in [
        ("PauseUpdatesStartTime", &start), ("PauseFeatureUpdatesStartTime", &start), ("PauseQualityUpdatesStartTime", &start),
        ("PauseUpdatesExpiryTime", &end), ("PauseFeatureUpdatesEndTime", &end), ("PauseQualityUpdatesEndTime", &end),
    ] {
        if on {
            key.set_value(name, value)?;
        } else if key.get_raw_value(name).is_ok() {
            key.delete_value(name)?;
        }
    }
    Ok(())
}

/// The end of the pause that was set in Settings or in the app. Windows keeps the value after the pause is over.
fn paused_until() -> Option<i64> {
    let key = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(r"SOFTWARE\Microsoft\WindowsUpdate\UX\Settings").ok()?;
    parse_utc(&key.get_value::<String, _>("PauseUpdatesExpiryTime").ok()?)
}

/// Windows gave up on this update. It must not hold the setup back forever.
fn given_up(reason: Reason) -> bool {
    [Reason::BlockedByTooManyAttempts, Reason::BlockedByPostRebootFailure, Reason::CompatibilityError].contains(&reason)
}

struct Found {
    title: String,
    optional: bool,
    reason: Reason,
    /// What Windows does with it now, for example "Download", and how far it is (0 to 1).
    running: Option<(String, f64)>,
}

/// What Windows Update as a whole does. Times are seconds since 1970.
struct Now {
    searching: bool,
    /// Windows downloads or installs something, also an optional update.
    working: bool,
    searched: Option<i64>,
    booted: i64,
    time: i64,
    restart: bool,
    paused: Option<i64>,
}

/// Right after a search the list can still be empty for a moment.
const SETTLE_SECONDS: i64 = 15;

/// Windows takes finished updates out of its list, so every update in it still needs something.
/// `reboot`: every update is ready and only the restart is missing. While one is still downloading or installing it is false.
/// `upToDate`: Windows searched since the last start of the PC, and nothing is left to install or to restart for.
/// `paused`: until when updates are paused. Windows then hides the waiting updates, so an empty list means nothing.
fn verdict(found: &[Found], now: &Now) -> Value {
    let titles = |keep: &dyn Fn(&Found) -> bool| found.iter().filter(|u| keep(u)).map(|u| u.title.as_str()).collect::<Vec<_>>();
    let ready = |u: &Found| u.reason == Reason::ReadyToReboot;
    let open = |u: &Found| !u.optional && !given_up(u.reason);
    let busy = now.searching || now.working || found.iter().any(|u| open(u) && !ready(u));
    let restart = now.restart || found.iter().any(ready);
    let settled = now.searched.is_some_and(|s| s >= now.booted && now.time - s >= SETTLE_SECONDS);
    let paused = now.paused.filter(|until| *until > now.time);
    let waiting: Vec<Value> = found
        .iter()
        .filter(|u| open(u) || (u.optional && ready(u)))
        .map(|u| {
            let state = match &u.running {
                _ if ready(u) => "restart",
                Some((action, _)) if action.eq_ignore_ascii_case("download") => "downloading",
                Some((action, _)) if action.eq_ignore_ascii_case("install") => "installing",
                _ => "waiting",
            };
            let percent = u.running.as_ref().filter(|_| state.ends_with("ing") && state != "waiting").map(|(_, p)| (p.clamp(0.0, 1.0) * 100.0).floor() as u32);
            json!({ "title": u.title, "state": state, "percent": percent })
        })
        .collect();
    json!({
        "ok": true,
        "upToDate": settled && !busy && !restart && paused.is_none(),
        "paused": paused,
        "searching": now.searching,
        "working": now.working,
        "searched": now.searched,
        "reboot": restart && !busy,
        "waiting": waiting,
        "failed": titles(&|u| !u.optional && given_up(u.reason)),
        "optional": titles(&|u| u.optional && !ready(u))
    })
}

pub fn unix_now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs() as i64
}

/// Windows can say "working" forever although every update only waits for the restart (seen in a VM).
/// When nothing in the list moved for this time, the restart is offered anyway.
const STUCK_SECONDS: u64 = 90;
/// Only optional updates are left. Windows blocks them during the first setup ("BlockedByOobe") and says "working" for minutes.
const OPTIONAL_SECONDS: u64 = 20;
/// The same with an empty list: Windows searched since the start of the PC, found nothing and still says "working".
const EMPTY_SECONDS: u64 = 180;
/// After this time without any change the app searches itself (updatework.rs).
pub const HELP_SECONDS: u64 = 300;
/// When the Windows Update Agent last answered the app that nothing is left.
pub static OWN_SEARCH: AtomicI64 = AtomicI64::new(0);
static STILL: Mutex<Option<(String, Instant)>> = Mutex::new(None);

/// Every update that is needed is ready, and there is at least one.
fn only_restart_left(found: &[Found]) -> bool {
    let ready = |u: &Found| u.reason == Reason::ReadyToReboot;
    found.iter().any(ready) && found.iter().all(|u| u.optional || given_up(u.reason) || ready(u))
}

/// Windows only repeats that it works. `searched`: a search has ended since the start of the PC.
fn is_stuck(found: &[Found], still: u64, searched: bool) -> bool {
    let empty = found.iter().all(|u| u.optional || given_up(u.reason)) && !found.iter().any(|u| u.reason == Reason::ReadyToReboot);
    (still >= STUCK_SECONDS && only_restart_left(found)) || (still >= if found.is_empty() { EMPTY_SECONDS } else { OPTIONAL_SECONDS } && empty && searched)
}

/// How long nothing changed. Progress of any update, also an optional one, starts the time again.
fn still_for(found: &[Found]) -> u64 {
    let text = format!("{:?}", found.iter().map(|u| (&u.title, u.reason.0, &u.running)).collect::<Vec<_>>());
    let mut last = STILL.lock().unwrap_or_else(|e| e.into_inner());
    match &*last {
        Some((old, since)) if *old == text => since.elapsed().as_secs(),
        _ => {
            *last = Some((text, Instant::now()));
            0
        }
    }
}

fn read_status() -> windows::core::Result<Value> {
    let manager = manager()?;
    // First what Windows does, then the list: an update that ends in between is still in one of them.
    let (searching, working) = (manager.IsScanning()?, manager.IsWorking()?);
    let mut found = Vec::new();
    for update in manager.GetApplicableUpdates()? {
        let running = update.ActionProgress().and_then(|p| Ok((p.Action()?.to_string(), p.Progress()?))).ok().filter(|(action, _)| !action.is_empty());
        found.push(Found {
            title: update.Title()?.to_string(),
            optional: update.IsSeeker().unwrap_or(false),
            reason: update.AttentionRequiredInfo().and_then(|i| i.Reason()).unwrap_or(Reason::None),
            running,
        });
    }
    let own = updatework::work();
    let working = working || own.step.is_some();
    add_own_work(&mut found, &own);
    let problem = own.problem.clone();
    drop(own);
    let own_search = Some(OWN_SEARCH.load(Ordering::Relaxed)).filter(|t| *t > 0);
    let searched = manager.LastSuccessfulScanTimestamp().and_then(|t| t.Value()).ok().map(unix).max(own_search);
    let restart = restart_needed() || found.iter().any(|u| u.reason == Reason::ReadyToReboot);
    let still = still_for(&found);
    let stuck = is_stuck(&found, still, searched.is_some_and(|s| s >= booted_at()));
    let (searching, working) = (searching && !stuck, working && !stuck);
    let mut answer = verdict(&found, &Now { searching, working, searched, booted: booted_at(), time: unix_now(), restart, paused: paused_until() });
    answer["still"] = json!(still);
    answer["running"] = json!(updatework::running());
    // An update that does not go in can need the restart of the others first.
    if problem.is_some() && restart && !searching && !working {
        answer["reboot"] = json!(true);
    }
    answer["problem"] = json!(problem);
    Ok(answer)
}

/// Adds what the app itself installs. Windows does not always show that in its list.
fn add_own_work(found: &mut Vec<Found>, own: &updatework::Work) {
    found.retain(|u| !own.finished.iter().any(|(title, restart)| *title == u.title && !restart));
    for (title, _) in own.finished.iter().filter(|(_, restart)| *restart) {
        match found.iter_mut().find(|u| u.title == *title) {
            Some(u) => u.reason = Reason::ReadyToReboot,
            None => found.push(Found { title: title.clone(), optional: false, reason: Reason::ReadyToReboot, running: None }),
        }
    }
    if let Some((title, action, part)) = &own.step {
        let running = Some((action.to_string(), *part));
        match found.iter_mut().find(|u| u.title == *title) {
            Some(u) => u.running = running,
            None => found.push(Found { title: title.clone(), optional: false, reason: Reason::None, running }),
        }
    }
}

pub fn status() -> Value {
    if preview_mode() {
        let since = PREVIEW_OPENED.lock().unwrap_or_else(|e| e.into_inner()).map(|t| t.elapsed().as_secs());
        let update = |title: &str, optional: bool, running| Found { title: title.into(), optional, reason: Reason::None, running };
        let mut found = vec![update("Raspberry X Audio driver update", true, None)];
        if since.is_none_or(|s| s < 6) {
            let running = since.filter(|s| *s >= 2).map(|s| ("Download".to_string(), s as f64 / 6.0));
            found.push(update("2026-12 Security Update (KB5099001)", false, running));
        }
        let now = Now { searching: since.is_some_and(|s| s < 2), working: false, searched: Some(unix_now() - 60), booted: 0, time: unix_now(), restart: false, paused: PREVIEW_PAUSED.load(Ordering::Relaxed).then(|| unix_now() + PAUSE_DAYS * 86_400) };
        return verdict(&found, &now);
    }
    read_status().unwrap_or_else(|e| fail(&format!("Windows Update did not answer. {}", e.message())))
}

fn read_history() -> windows::core::Result<Value> {
    let mut list = Vec::new();
    for item in manager()?.GetMostRecentCompletedUpdates(40)? {
        list.push(json!({
            "title": item.Title()?.to_string(),
            "date": unix(item.Timestamp()?),
            "removed": item.Operation().is_ok_and(|o| o.to_string().eq_ignore_ascii_case("uninstall"))
        }));
    }
    Ok(json!({ "ok": true, "history": list }))
}

pub fn history() -> Value {
    if preview_mode() {
        return json!({ "ok": true, "history": [
            { "title": "Update for Windows Security platform (KB5007651)", "date": 1_797_580_000, "removed": false },
            { "title": "2026-12 Security Update (KB5098122)", "date": 1_796_800_000, "removed": false }
        ] });
    }
    read_history().unwrap_or_else(|e| fail(&format!("The history could not be read. {}", e.message())))
}

/// For the self-test: reads only.
pub fn self_test() -> Result<(), String> {
    if !allow_shutdown() {
        return Err("The app may not restart Windows".into());
    }
    let one = |optional, reason| Found { title: "a".into(), optional, reason, running: None };
    let base = || Now { searching: false, working: false, searched: Some(150), booted: 100, time: 200, restart: false, paused: None };
    let done = |found: &[Found], now: Now| verdict(found, &now)["upToDate"] == json!(true);
    let restart = |found: &[Found], now: Now| verdict(found, &now)["reboot"] == json!(true);
    let ready = || one(false, Reason::ReadyToReboot);
    if !done(&[], base())
        || !done(&[one(true, Reason::SeekerUpdate)], base())
        || !done(&[one(false, Reason::BlockedByTooManyAttempts)], base())
        || done(&[one(false, Reason::None)], base())
        || done(&[ready()], base())
        || done(&[], Now { searching: true, ..base() })
        || done(&[], Now { working: true, ..base() })
        || done(&[], Now { searched: Some(50), ..base() })
        || done(&[], Now { searched: Some(195), ..base() })
        || done(&[], Now { searched: None, ..base() })
        || done(&[], Now { restart: true, ..base() })
        || done(&[], Now { paused: Some(300), ..base() })
        || !done(&[], Now { paused: Some(150), ..base() })
        || parse_utc("1970-01-01T00:00:00Z") != Some(0)
        || parse_utc("2024-02-29T12:30:05Z") != Some(1_709_209_805)
        || parse_utc("2026-12-24T02:00:00Z") != Some(1_798_077_600)
        || parse_utc("").is_some()
        // Only when everything is ready the app asks for the restart.
        || !restart(&[ready()], base())
        || !restart(&[ready(), one(true, Reason::SeekerUpdate)], base())
        || !restart(&[], Now { restart: true, ..base() })
        || restart(&[ready(), one(false, Reason::None)], base())
        || restart(&[ready()], Now { working: true, ..base() })
        || restart(&[], base())
        || !only_restart_left(&[ready(), one(true, Reason::SeekerUpdate)])
        || only_restart_left(&[ready(), one(false, Reason::None)])
        || only_restart_left(&[one(true, Reason::SeekerUpdate)])
        || only_restart_left(&[])
        || !is_stuck(&[ready()], 90, false)
        || !is_stuck(&[], 180, true)
        || !is_stuck(&[one(true, Reason::BlockedByOobe)], 20, true)
        || is_stuck(&[one(true, Reason::BlockedByOobe)], 10, true)
        || is_stuck(&[], 180, false)
        || is_stuck(&[], 100, true)
        || is_stuck(&[one(false, Reason::None)], 9_999, true)
    {
        return Err("The check for Windows updates is wrong".into());
    }
    let mut list = vec![one(false, Reason::None)];
    let own = |finished: Vec<(String, bool)>, step| updatework::Work { finished, step, problem: None };
    add_own_work(&mut list, &own(vec![], Some(("a".into(), "Install", 0.5))));
    let shown = verdict(&list, &base())["waiting"][0].clone();
    add_own_work(&mut list, &own(vec![("a".into(), true)], None));
    let waits = restart(&list, base());
    add_own_work(&mut list, &own(vec![("a".into(), false)], None));
    if shown["state"] != "installing" || shown["percent"] != 50 || !waits || !list.is_empty() {
        return Err("The app's own update work is shown wrong".into());
    }
    for answer in [read_status(), read_history()] {
        answer.map_err(|e| format!("Windows Update could not be read: {}", e.message()))?;
    }
    if system_page_missing() {
        return Err("The Windows Update pages are not allowed".into());
    }
    Ok(())
}

fn system_page_missing() -> bool {
    crate::system::settings_page_uri(SEARCH_PAGE).is_none()
}
