//! Updates of Raspberry X Manager itself. The new exe comes from the GitHub release, must have the SHA-256
//! number that GitHub names, and keeps the choices of the user. What it does then is in single-exe.nsi.

use crate::{fail, preview_mode};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};
use std::time::Duration;

static RUNNING: AtomicBool = AtomicBool::new(false);
/// `--preview-update`: 0 = off, 1 = a new version is out, 2 = it is installed, 3 = its tweaks are applied.
pub static PREVIEW: AtomicU8 = AtomicU8::new(0);
pub const PREVIEW_VERSION: &str = "1.1.0";
/// The file of every release. The same name each time, so an update can replace the file of the user.
const ASSET: &str = "RaspberryX-Manager.exe";

/// Downloads one file of the newest release. A file with another SHA-256 number is deleted.
/// Prints the path of the file, or the problem with exit code 1.
fn release_script(repo: &str, asset: &str, folder: &str) -> String {
    format!(
        "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; try {{ $r=Invoke-RestMethod 'https://api.github.com/repos/{repo}/releases/latest' -Headers @{{'User-Agent'='RaspberryX'}} -TimeoutSec 20; $a=@($r.assets | Where-Object {{ $_.name -like {} }})[0]; if (-not $a -or $a.browser_download_url -notlike 'https://github.com/{repo}/releases/download/*' -or $a.digest -notmatch '^sha256:[0-9a-f]{{64}}$') {{ throw 'The release has no file for this app.' }}; $f=Join-Path {} 'Setup.exe'; Invoke-WebRequest $a.browser_download_url -OutFile $f -UseBasicParsing -TimeoutSec 300; if ((Get-FileHash $f -Algorithm SHA256).Hash -ne $a.digest.Substring(7)) {{ Remove-Item $f -Force; throw 'The downloaded file is damaged.' }}; Write-Output $f }} catch {{ Write-Output $_.Exception.Message; exit 1 }}",
        crate::ps_quote(asset),
        crate::ps_quote(folder)
    )
}

pub fn download_release(repo: &str, asset: &str, folder: &Path, started: impl FnOnce(u32)) -> Result<String, String> {
    let script = release_script(repo, asset, &folder.to_string_lossy());
    let (code, out, _) = crate::run_process_known("powershell.exe", &["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", &script].map(String::from), started);
    if code == 0 { Ok(out.trim().to_string()) } else { Err(crate::tail(out.trim(), 200)) }
}

/// Inside the app folder and not in Temp: other programs must not be able to swap a file that runs with administrator rights.
fn folder(root: &Path) -> PathBuf {
    root.join("Update")
}

/// Downloads the new exe. The app closes, and the new version opens.
pub fn install(app: &tauri::AppHandle, root: &Path) -> Value {
    if RUNNING.swap(true, Ordering::SeqCst) {
        return fail("The update is already running.");
    }
    let done = start(app, root);
    if done["ok"] != json!(true) || preview_mode() {
        RUNNING.store(false, Ordering::SeqCst);
    }
    done
}

fn start(app: &tauri::AppHandle, root: &Path) -> Value {
    if crate::manager::busy() {
        return fail("Wait until the ISO or the USB stick is finished.");
    }
    if preview_mode() {
        std::thread::sleep(Duration::from_millis(1800));
        PREVIEW.store(2, Ordering::Relaxed);
        crate::reload_page(app);
        return crate::ok();
    }
    if !crate::is_admin() {
        return fail("Administrator rights are required to update the app.");
    }
    if !crate::launch::in_safe_place() || !(crate::rx_os() || crate::launch::is_unpacked()) {
        return fail("This copy cannot update itself. Download the new version from GitHub.");
    }
    let info = match crate::check_update_patient(root, true, 15) {
        Ok(info) => info,
        Err(message) => return fail(&message),
    };
    let (Some(latest), Some(repo)) = (info["latest"].as_str(), info["repo"].as_str()) else {
        return fail(info["message"].as_str().filter(|m| !m.is_empty()).unwrap_or("There is no newer version."));
    };
    if !latest.bytes().all(|b| b.is_ascii_alphanumeric() || b".-+".contains(&b)) {
        return fail("The release has no valid version.");
    }
    let folder = folder(root);
    let _ = std::fs::remove_dir_all(&folder);
    if let Err(e) = std::fs::create_dir_all(&folder) {
        return fail(&format!("The update could not be saved. {e}"));
    }
    let file = match download_release(repo, ASSET, &folder, |_| ()) {
        Ok(file) => file,
        Err(message) => {
            let _ = std::fs::remove_dir_all(&folder);
            return fail(&format!("The update could not be downloaded. {message}"));
        }
    };
    // Only a checked file gets this name. RaspberryX-Manager.exe waits for the end of the app and then starts it.
    let ready = folder.join("Ready.exe");
    if let Err(e) = std::fs::rename(file, &ready) {
        return fail(&format!("The update could not be saved. {e}"));
    }
    if crate::rx_os() {
        if let Err(e) = std::process::Command::new(ready).arg("/OS").current_dir(root).spawn() {
            return fail(&format!("The update could not be started. {e}"));
        }
    }
    let app = app.clone();
    std::thread::spawn(move || {
        std::thread::sleep(Duration::from_millis(700));
        // Not a crash: the setup must not open again while its files are replaced.
        crate::setuplock::unlock();
        app.exit(0);
    });
    crate::ok()
}

/// Removes the update file on Raspberry X OS. It can still be closing when the new version opens.
pub fn clean_up(root: &Path) {
    let folder = folder(root);
    if preview_mode() || !crate::rx_os() || !crate::is_admin() || !crate::launch::in_safe_place() {
        return;
    }
    for _ in 0..10 {
        if RUNNING.load(Ordering::SeqCst) || !folder.exists() || std::fs::remove_dir_all(&folder).is_ok() {
            return;
        }
        std::thread::sleep(Duration::from_secs(3));
    }
}

/// A number for the tweak files. It is saved with every apply, so the app knows after an update whether the tweaks changed.
pub fn tweaks_id(root: &Path) -> String {
    let mut files = Vec::new();
    let mut folders = vec![root.join("Tweaks")];
    while let Some(folder) = folders.pop() {
        for path in std::fs::read_dir(folder).into_iter().flatten().flatten().map(|e| e.path()) {
            if path.is_dir() {
                folders.push(path);
            } else if path.extension().is_some_and(|e| e == "psd1" || e == "txt" || e == "pow") {
                files.push(path);
            }
        }
    }
    files.sort();
    // FNV-1a: the same number with every compiler.
    let mut id = 0xcbf2_9ce4_8422_2325u64;
    for file in files {
        let name = file.strip_prefix(root).unwrap_or(&file).to_string_lossy().to_lowercase();
        for byte in name.into_bytes().into_iter().chain(std::fs::read(&file).unwrap_or_default()) {
            id = (id ^ u64::from(byte)).wrapping_mul(0x0000_0100_0000_01b3);
        }
    }
    format!("{id:016x}")
}
