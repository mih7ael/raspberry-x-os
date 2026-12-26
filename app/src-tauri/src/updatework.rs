//! Installs the Windows updates without the Settings app (user decision). First Windows does it itself, like the button in
//! Settings. What it leaves waiting is installed here through the Windows Update Agent. Optional updates stay out.

use crate::updates::{self, SEARCH_PAGE};
use crate::{fail, is_admin, ok, preview_mode, rx_os};
use serde_json::{json, Value};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Mutex, MutexGuard};
use std::time::Duration;
use windows::core::{implement, Interface, Ref, Result as WinResult, BSTR};
use windows::Win32::System::Com::{CoCreateInstance, CLSCTX_INPROC_SERVER};
use windows::Win32::System::UpdateAgent::*;
use windows::Win32::System::Variant::VARIANT;

static RUNNING: AtomicBool = AtomicBool::new(false);
static WORK: Mutex<Work> = Mutex::new(Work { step: None, finished: Vec::new(), problem: None });

/// How often the updates are tried before the page shows the problem.
const ROUNDS: u32 = 3;

#[derive(Default)]
pub struct Work {
    /// The update that is worked on here: title, "Download" or "Install", and how far it is (0 to 1).
    pub step: Option<(String, &'static str, f64)>,
    /// Installed here: title, and whether it needs a restart. Windows can still list them for a while.
    pub finished: Vec<(String, bool)>,
    pub problem: Option<String>,
}

pub fn work() -> MutexGuard<'static, Work> {
    WORK.lock().unwrap_or_else(|e| e.into_inner())
}

pub fn running() -> bool {
    RUNNING.load(Ordering::SeqCst)
}

/// Returns at once. The page follows the work with `windows_update_status`.
pub fn start() -> Value {
    if preview_mode() {
        updates::opened_in_preview(SEARCH_PAGE);
        return ok();
    }
    if !rx_os() {
        return fail("Windows updates are only installed on Raspberry X OS.");
    }
    if !is_admin() {
        return fail("Administrator rights are required to install updates.");
    }
    if !RUNNING.swap(true, Ordering::SeqCst) {
        work().problem = None;
        std::thread::spawn(|| {
            // A crash in here must not look like work that never ends.
            let end = std::panic::catch_unwind(run).unwrap_or_else(|_| Err("The update stopped.".into()));
            let mut now = work();
            now.step = None;
            now.problem = end.err();
            RUNNING.store(false, Ordering::SeqCst);
        });
    }
    ok()
}

/// What the loop does after a look at Windows Update.
#[derive(PartialEq, Debug)]
enum Next {
    Done,
    Wait,
    Idle,
}

fn next(now: &Value) -> Next {
    let yes = |key: &str| now[key] == json!(true);
    if yes("upToDate") || yes("reboot") || now["paused"].is_i64() {
        return Next::Done;
    }
    let moving = now["waiting"].as_array().is_some_and(|w| w.iter().any(|u| u["state"] == "downloading" || u["state"] == "installing"));
    let help = now["still"].as_u64().is_some_and(|s| s >= updates::HELP_SECONDS);
    if moving || (!help && (yes("searching") || yes("working"))) {
        Next::Wait
    } else {
        Next::Idle
    }
}

fn run() -> Result<(), String> {
    let mut problem = "Windows did not finish the updates.".to_string();
    for _ in 0..ROUNDS {
        let begin = updates::unix_now();
        let started = updates::start_search();
        if let Err(e) = &started {
            problem = format!("Windows Update did not start. {}", e.message());
        }
        let mut idle = 0;
        loop {
            std::thread::sleep(Duration::from_secs(3));
            let now = updates::status();
            match next(&now) {
                Next::Done => return Ok(()),
                Next::Wait => idle = 0,
                Next::Idle => idle += 3,
            }
            // Windows needs a moment between two steps. Without an answer to the search it gets more time.
            let searched = now["searched"].as_i64().is_some_and(|s| s >= begin);
            if idle >= if started.is_err() || searched { 30 } else { 120 } {
                break;
            }
        }
        let end = install_waiting();
        work().step = None;
        if let Err(message) = end {
            problem = message;
        }
    }
    match next(&updates::status()) {
        Next::Done => Ok(()),
        _ => Err(problem),
    }
}

/// Windows wants callbacks. The loop asks for the progress itself, so they do nothing.
#[implement(IDownloadProgressChangedCallback, IDownloadCompletedCallback, IInstallationProgressChangedCallback, IInstallationCompletedCallback)]
struct Quiet;

impl IDownloadProgressChangedCallback_Impl for Quiet_Impl {
    fn Invoke(&self, _: Ref<IDownloadJob>, _: Ref<IDownloadProgressChangedCallbackArgs>) -> WinResult<()> {
        Ok(())
    }
}
impl IDownloadCompletedCallback_Impl for Quiet_Impl {
    fn Invoke(&self, _: Ref<IDownloadJob>, _: Ref<IDownloadCompletedCallbackArgs>) -> WinResult<()> {
        Ok(())
    }
}
impl IInstallationProgressChangedCallback_Impl for Quiet_Impl {
    fn Invoke(&self, _: Ref<IInstallationJob>, _: Ref<IInstallationProgressChangedCallbackArgs>) -> WinResult<()> {
        Ok(())
    }
}
impl IInstallationCompletedCallback_Impl for Quiet_Impl {
    fn Invoke(&self, _: Ref<IInstallationJob>, _: Ref<IInstallationCompletedCallbackArgs>) -> WinResult<()> {
        Ok(())
    }
}

fn worked(code: OperationResultCode) -> bool {
    code == orcSucceeded || code == orcSucceededWithErrors
}

/// The percentage belongs to the update that Windows works on now.
unsafe fn show(list: &IUpdateCollection, action: &'static str, index: i32, percent: i32) {
    let title = list.get_Item(index).and_then(|u| u.Title()).map(|t| t.to_string()).unwrap_or_default();
    work().step = Some((title, action, f64::from(percent.clamp(0, 100)) / 100.0));
}

unsafe fn session() -> WinResult<IUpdateSession> {
    let session: IUpdateSession = CoCreateInstance(&UpdateSession, None, CLSCTX_INPROC_SERVER)?;
    session.SetClientApplicationID(&BSTR::from("Raspberry X Manager"))?;
    Ok(session)
}

/// Finishes updates that are in and wait for the restart. Microsoft wants it once, right before the restart.
pub fn commit() -> WinResult<()> {
    let _ = updates::init_com();
    unsafe { session()?.CreateUpdateInstaller()?.cast::<IUpdateInstaller4>()?.Commit(0) }
}

/// Everything that is not optional and not installed.
unsafe fn search(session: &IUpdateSession) -> WinResult<IUpdateCollection> {
    session.CreateUpdateSearcher()?.Search(&BSTR::from("IsInstalled=0 and IsHidden=0 and BrowseOnly=0"))?.Updates()
}

fn install_waiting() -> Result<(), String> {
    unsafe { install_found() }.map_err(|e| format!("Windows could not install an update. {} (0x{:08X})", e.message(), e.code().0))
}

unsafe fn install_found() -> WinResult<()> {
    let _ = updates::init_com();
    let session = session()?;
    let found = search(&session)?;
    if found.Count()? == 0 {
        updates::OWN_SEARCH.store(updates::unix_now(), Ordering::Relaxed);
        return Ok(());
    }
    for i in 0..found.Count()? {
        let update = found.get_Item(i)?;
        if !update.EulaAccepted()?.as_bool() {
            update.AcceptEula()?;
        }
    }
    let quiet: windows::core::IUnknown = Quiet.into();

    let loader = session.CreateUpdateDownloader()?;
    loader.SetUpdates(&found)?;
    show(&found, "Download", 0, 0);
    let job = loader.BeginDownload(&quiet, &quiet, &VARIANT::default())?;
    while !job.IsCompleted()?.as_bool() {
        if let Ok(p) = job.GetProgress() {
            show(&found, "Download", p.CurrentUpdateIndex()?, p.CurrentUpdatePercentComplete()?);
        }
        std::thread::sleep(Duration::from_secs(1));
    }
    let loaded = loader.EndDownload(&job);
    let _ = job.CleanUp();
    let loaded = loaded?;

    // One bad download must not hold back the others.
    let ready: IUpdateCollection = CoCreateInstance(&UpdateCollection, None, CLSCTX_INPROC_SERVER)?;
    let mut error = None;
    for i in 0..found.Count()? {
        let update = found.get_Item(i)?;
        if update.IsDownloaded()?.as_bool() {
            ready.Add(&update)?;
        } else {
            error = Some(windows::core::HRESULT(loaded.GetUpdateResult(i)?.HResult()?));
        }
    }
    if ready.Count()? > 0 {
        let installer = session.CreateUpdateInstaller()?;
        installer.SetUpdates(&ready)?;
        let _ = installer.SetAllowSourcePrompts(false.into());
        if let Ok(silent) = installer.cast::<IUpdateInstaller2>() {
            let _ = silent.SetForceQuiet(true.into());
        }
        show(&ready, "Install", 0, 0);
        let job = installer.BeginInstall(&quiet, &quiet, &VARIANT::default())?;
        while !job.IsCompleted()?.as_bool() {
            if let Ok(p) = job.GetProgress() {
                show(&ready, "Install", p.CurrentUpdateIndex()?, p.CurrentUpdatePercentComplete()?);
            }
            std::thread::sleep(Duration::from_secs(1));
        }
        let done = installer.EndInstall(&job);
        let _ = job.CleanUp();
        let done = done?;
        for i in 0..ready.Count()? {
            let result = done.GetUpdateResult(i)?;
            if worked(result.ResultCode()?) {
                work().finished.push((ready.get_Item(i)?.Title()?.to_string(), result.RebootRequired()?.as_bool()));
            } else {
                error = Some(windows::core::HRESULT(result.HResult()?));
            }
        }
    }
    match error {
        Some(code) if code.is_err() => Err(code.into()),
        Some(_) => Err(windows::Win32::Foundation::E_FAIL.into()),
        None => Ok(()),
    }
}

/// For the self-test: starts no search, download or install.
pub fn self_test() -> Result<(), String> {
    let right = next(&json!({ "upToDate": true })) == Next::Done
        && next(&json!({ "reboot": true })) == Next::Done
        && next(&json!({ "paused": 5 })) == Next::Done
        && next(&json!({ "searching": true, "paused": null })) == Next::Wait
        && next(&json!({ "waiting": [{ "state": "downloading" }], "still": 9_999 })) == Next::Wait
        && next(&json!({ "working": true, "still": 100 })) == Next::Wait
        && next(&json!({ "working": true, "still": 300 })) == Next::Idle
        && next(&json!({ "waiting": [{ "state": "waiting" }] })) == Next::Idle
        && next(&json!({ "ok": false })) == Next::Idle;
    if !right {
        return Err("The steps of the Windows updates are wrong".into());
    }
    let _ = updates::init_com();
    unsafe { session().and_then(|s| s.CreateUpdateInstaller()?.cast::<IUpdateInstaller4>()) }.map(drop).map_err(|e| format!("The Windows Update Agent did not answer: {}", e.message()))
}
