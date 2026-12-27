//! Bigger jobs of the app: the "Get ready" step of the setup, the state of Defender and the ISO builder.

use crate::{app_root, fail, hidden_command, is_admin, ok, preview_mode, run_process, tail, write_json};
use serde_json::{json, Value};
use std::io::{BufRead, BufReader};
use std::os::windows::fs::OpenOptionsExt;
use std::path::{Path, PathBuf};
use std::process::Stdio;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use tauri::{AppHandle, Emitter};
use winreg::enums::HKEY_LOCAL_MACHINE;
use winreg::RegKey;

const RUN_ONCE: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce";
const RUN_ONCE_NAME: &str = "RaspberryXSetup";

fn powershell(script: &str) -> Vec<String> {
    ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", script].map(String::from).to_vec()
}

fn last_json(text: &str) -> Option<Value> {
    text.lines().rev().find_map(|l| serde_json::from_str::<Value>(l.trim().trim_start_matches('\u{feff}')).ok())
}

/* ---------- BIOS ---------- */

/// What Windows knows about the board and the memory. Read only: no code here may ever write to the BIOS.
pub fn bios() -> Result<Value, String> {
    if preview_mode() {
        return Ok(json!({ "board": "Raspberry X Board", "version": "F19", "date": "2024-09-02", "memoryType": "DDR4", "memorySpeed": 2666, "memoryRated": 3200, "virtualization": true }));
    }
    let script = r#"$b = Get-CimInstance Win32_BaseBoard; $f = Get-CimInstance Win32_BIOS; $m = @(Get-CimInstance Win32_PhysicalMemory); $c = @(Get-CimInstance Win32_Processor)[0]; $s = Get-CimInstance Win32_ComputerSystem
$t = switch ([int]($m | Select-Object -First 1).SMBIOSMemoryType) { 24 { 'DDR3' } 26 { 'DDR4' } 34 { 'DDR5' } default { '' } }
[pscustomobject]@{ board = ("$($b.Manufacturer) $($b.Product)").Trim(); version = "$($f.SMBIOSBIOSVersion)"; date = $(if ($f.ReleaseDate) { $f.ReleaseDate.ToString('yyyy-MM-dd') } else { '' }); memoryType = "$t"; memorySpeed = [int]($m | Measure-Object ConfiguredClockSpeed -Minimum).Minimum; memoryRated = [int]($m | Measure-Object Speed -Minimum).Minimum; virtualization = [bool]($c.VirtualizationFirmwareEnabled -or $s.HypervisorPresent) } | ConvertTo-Json -Compress"#;
    let (_, out, _) = run_process("powershell.exe", &powershell(script));
    last_json(&out).ok_or_else(|| "Windows did not answer.".into())
}

/* ---------- Defender ---------- */

static PREVIEW_PROTECTED: AtomicBool = AtomicBool::new(true);

pub fn reset_preview() {
    PREVIEW_PROTECTED.store(true, Ordering::Relaxed);
}

/// Only reads. These switches can be turned off by nobody but the user, in Windows Security.
/// `active` is false when Defender does not run, for example next to another antivirus app.
pub fn protection() -> Value {
    if preview_mode() {
        let on = PREVIEW_PROTECTED.load(Ordering::Relaxed);
        return json!({ "ok": true, "active": true, "tamper": on, "realtime": on, "cloud": on, "samples": on });
    }
    // Windows writes the switches to the registry at once. Only PowerShell knows whether another antivirus app has taken over,
    // and what is really on while a policy is set, but it needs a second or more.
    static LAST: Mutex<Option<(Instant, bool)>> = Mutex::new(None);
    let mut last = LAST.lock().unwrap_or_else(|e| e.into_inner());
    if let (Some((when, active)), Some(now)) = (*last, protection_switches()) {
        if when.elapsed() < Duration::from_secs(60) {
            return json!({ "ok": true, "active": active, "tamper": now[0], "realtime": now[1], "cloud": now[2], "samples": now[3] });
        }
    }
    let exact = exact_protection();
    *last = (exact["ok"] == json!(true)).then(|| (Instant::now(), exact["active"] == json!(true)));
    exact
}

/// Tamper Protection, real-time protection, cloud protection and samples. None while a policy decides or the key cannot be read.
fn protection_switches() -> Option<[bool; 4]> {
    let machine = RegKey::predef(HKEY_LOCAL_MACHINE);
    if machine.open_subkey(r"SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection").is_ok_and(|k| k.get_value::<u32, _>("DisableRealtimeMonitoring").is_ok()) {
        return None;
    }
    let read = |path: &str, name: &str, missing: u32| machine.open_subkey(format!(r"SOFTWARE\Microsoft\Windows Defender\{path}")).ok().map(|k| k.get_value::<u32, _>(name).unwrap_or(missing));
    // 1 and 5 are on, 0 and 4 are off.
    Some([
        read("Features", "TamperProtection", 0)? % 2 == 1,
        read("Real-Time Protection", "DisableRealtimeMonitoring", 0)? != 1,
        read("Spynet", "SpyNetReporting", 2)? != 0,
        matches!(read("Spynet", "SubmitSamplesConsent", 1)?, 1 | 3),
    ])
}

fn exact_protection() -> Value {
    let script = "$ErrorActionPreference='Stop'; try { $s=Get-MpComputerStatus; $p=Get-MpPreference; $r=@{ ok=$true; active=($s.AMServiceEnabled -and $s.AMRunningMode -notmatch 'Passive|Not running'); tamper=[bool]$s.IsTamperProtected; realtime=[bool]$s.RealTimeProtectionEnabled; cloud=([int]$p.MAPSReporting -ne 0); samples=([int]$p.SubmitSamplesConsent -in 1,3) } } catch { $r=@{ ok=$false; active=((Get-Service WinDefend -ErrorAction SilentlyContinue).Status -eq 'Running'); tamper=$false; realtime=$false; cloud=$false; samples=$false } }; [pscustomobject]$r | ConvertTo-Json -Compress";
    let (_, out, _) = run_process("powershell.exe", &powershell(script));
    // No answer at all: the user has to check the switches.
    last_json(&out).unwrap_or_else(|| json!({ "ok": false, "active": true, "tamper": false, "realtime": false, "cloud": false, "samples": false }))
}

/// Opens "Virus & threat protection settings", where the switch of Tamper Protection is.
pub fn open_windows_security() -> Value {
    if preview_mode() {
        // The preview has no Windows Security. The switches change a moment later.
        // A second click in that time must not change them back.
        static WAITING: AtomicBool = AtomicBool::new(false);
        if WAITING.swap(true, Ordering::Relaxed) {
            return ok();
        }
        std::thread::spawn(|| {
            std::thread::sleep(Duration::from_secs(3));
            PREVIEW_PROTECTED.fetch_xor(true, Ordering::Relaxed);
            WAITING.store(false, Ordering::Relaxed);
        });
        return ok();
    }
    crate::open_target("windowsdefender://threatsettings")
}

/* ---------- Get ready ---------- */

fn resume_file(root: &Path) -> PathBuf {
    root.join("Config").join("setup-resume.json")
}

/// How often the setup has restarted the PC for updates. 0: not waiting for a restart.
pub fn resume_round(root: &Path) -> u64 {
    if preview_mode() {
        return 0;
    }
    std::fs::read_to_string(resume_file(root)).ok().and_then(|t| serde_json::from_str::<Value>(t.trim_start_matches('\u{feff}')).ok()).and_then(|v| v["round"].as_u64()).unwrap_or(0)
}

fn step_file(root: &Path) -> PathBuf {
    root.join("Config").join("setup-step.json")
}

/// Only steps and profiles that exist. Everything else starts the setup from the beginning.
fn clean_step(step: &str, profile: Option<&str>) -> Option<Value> {
    let profile = profile.filter(|p| ["Low", "Balanced", "High"].contains(p));
    ["ready", "profile", "security", "applying"].contains(&step).then(|| json!({ "step": step, "profile": profile }))
}

/// Where the first setup was when the PC restarted. Null: at the beginning.
pub fn setup_step(root: &Path) -> Value {
    if preview_mode() {
        return Value::Null;
    }
    let saved = std::fs::read_to_string(step_file(root)).ok().and_then(|t| serde_json::from_str::<Value>(t.trim_start_matches('\u{feff}')).ok());
    saved.and_then(|v| clean_step(v["step"].as_str()?, v["profile"].as_str())).unwrap_or(Value::Null)
}

pub fn save_setup_step(root: &Path, step: &str, profile: Option<&str>) -> Value {
    if !crate::setuplock::unfinished() && !(crate::own_pc() && !preview_mode() && crate::saved_setup(root).profile.is_none()) {
        return ok();
    }
    match clean_step(step, profile) {
        Some(value) => write_json(&step_file(root), &value).map_or_else(|message| fail(&message), |_| ok()),
        None => {
            forget_setup_step(root);
            ok()
        }
    }
}

pub fn forget_setup_step(root: &Path) {
    if !preview_mode() {
        let _ = std::fs::remove_file(step_file(root));
    }
}

/// The updates are done or skipped.
pub fn forget_resume(root: &Path) {
    if preview_mode() {
        return;
    }
    let _ = std::fs::remove_file(resume_file(root));
    if let Ok(key) = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey_with_flags(RUN_ONCE, winreg::enums::KEY_SET_VALUE) {
        let _ = key.delete_value(RUN_ONCE_NAME);
    }
    if crate::own_pc() {
        // The task no longer starts at the sign-in.
        std::thread::spawn(crate::launch::keep_ready);
    }
}

/// Opens the app once after the next sign-in. It gets its administrator rights from its own task, like from the desktop shortcut.
pub fn open_after_restart() -> Result<(), String> {
    let exe = std::env::current_exe().map_err(|_| "The app folder was not found.".to_string())?;
    let (key, _) = RegKey::predef(HKEY_LOCAL_MACHINE).create_subkey(RUN_ONCE).map_err(|e| e.to_string())?;
    key.set_value(RUN_ONCE_NAME, &format!("\"{}\" --first-run", exe.to_string_lossy())).map_err(|e| e.to_string())
}

/// Prepares the way back into the setup, without a restart.
pub fn resume_later(root: &Path) -> Value {
    if preview_mode() {
        return ok();
    }
    let saved = write_json(&resume_file(root), &json!({ "round": resume_round(root).max(1) })).and_then(|_| open_after_restart());
    if crate::own_pc() {
        // RunOnce alone did not always open the setup after Windows updates.
        std::thread::spawn(crate::launch::keep_ready);
    }
    saved.map_or_else(|message| fail(&message), |_| ok())
}

/// Restarts the PC and opens the setup again after the sign-in.
pub fn restart_and_resume(root: &Path) -> Value {
    if preview_mode() {
        return ok();
    }
    if !is_admin() {
        return fail("Administrator rights are required to restart the setup.");
    }
    let saved = write_json(&resume_file(root), &json!({ "round": resume_round(root) + 1 })).and_then(|_| open_after_restart());
    if let Err(message) = saved {
        return fail(&message);
    }
    match crate::updates::restart_windows(2, "Raspberry X Manager continues after the restart.") {
        Ok(()) => ok(),
        Err(message) => {
            forget_resume(root);
            fail(&message)
        }
    }
}

/// Asks the Microsoft Store to update its apps. Windows does that in the background and reports nothing.
pub fn update_store_apps() -> Value {
    if preview_mode() {
        std::thread::sleep(Duration::from_millis(900));
        return ok();
    }
    let script = "$ErrorActionPreference='Stop'; try { $r=Get-CimInstance -Namespace 'root\\cimv2\\mdm\\dmmap' -ClassName 'MDM_EnterpriseModernAppManagement_AppManagement01' | Invoke-CimMethod -MethodName UpdateScanMethod; if ($r.ReturnValue -ne 0) { exit 1 } } catch { Write-Output $_.Exception.Message; exit 1 }";
    let (code, out, _) = run_process("powershell.exe", &powershell(script));
    if code == 0 { ok() } else { fail(&tail(out.trim(), 200)) }
}

/* ---------- ISO builder ---------- */

/// Process id of the running build. 0: no build.
static BUILD: AtomicU32 = AtomicU32::new(0);
static BUSY: AtomicBool = AtomicBool::new(false);

pub fn busy() -> bool {
    BUSY.load(Ordering::SeqCst)
}
static STOPPED: AtomicBool = AtomicBool::new(false);
static MADE: Mutex<Option<PathBuf>> = Mutex::new(None);

fn script_args(script: &str, rest: &[&str]) -> Vec<String> {
    let script = app_root().join("Iso").join(script).to_string_lossy().into_owned();
    ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", &script].iter().chain(rest).map(|a| a.to_string()).collect()
}

fn ask_script(script: &str, rest: &[&str], problem: &str) -> Value {
    let (_, out, err) = run_process("powershell.exe", &script_args(script, rest));
    last_json(&out).unwrap_or_else(|| fail(&tail(&format!("{problem} {err}"), 300)))
}

/// Runs one long job, sends its steps to the page and returns its last answer.
fn job(app: &AppHandle, script: &str, args: &[&str], cleanup: &[&str], preview: &[(&str, i32)], done: Value) -> Value {
    if BUSY.swap(true, Ordering::SeqCst) {
        return fail("Wait until the ISO or the USB stick is finished.");
    }
    STOPPED.store(false, Ordering::SeqCst);
    let mut result = fail("The job stopped without an answer.");
    if preview_mode() {
        for (stage, percent) in preview {
            if STOPPED.load(Ordering::SeqCst) {
                break;
            }
            let _ = app.emit("iso-step", json!({ "stage": stage, "percent": percent }));
            std::thread::sleep(Duration::from_millis(500));
        }
        result = done;
    } else {
        match hidden_command("powershell.exe", &script_args(script, args)).stdout(Stdio::piped()).stderr(Stdio::null()).spawn() {
            Ok(mut child) => {
                BUILD.store(child.id(), Ordering::SeqCst);
                for line in child.stdout.take().into_iter().flat_map(|o| BufReader::new(o).lines()).map_while(Result::ok) {
                    if let Ok(step) = serde_json::from_str::<Value>(line.trim().trim_start_matches('\u{feff}')) {
                        if step.get("ok").is_some() { result = step } else { let _ = app.emit("iso-step", step); }
                    }
                }
                let _ = child.wait();
            }
            Err(e) => result = fail(&format!("The job could not be started. {e}")),
        }
        BUILD.store(0, Ordering::SeqCst);
        if STOPPED.load(Ordering::SeqCst) {
            let _ = ask_script(script, cleanup, "");
        }
    }
    let stopped = STOPPED.load(Ordering::SeqCst);
    BUSY.store(false, Ordering::SeqCst);
    if stopped { json!({ "ok": false, "stopped": true, "message": "Stopped." }) } else { result }
}

fn is_iso(path: &Path) -> bool {
    path.is_absolute() && path.extension().is_some_and(|e| e.eq_ignore_ascii_case("iso"))
}

pub fn inspect_iso(path: &Path) -> Value {
    if !is_iso(path) || !path.is_file() {
        return fail("Choose an ISO file.");
    }
    let source = path.to_string_lossy().into_owned();
    let mut info = ask_script("IsoBuilder.ps1", &["-SourceIso", &source, "-Inspect"], "The ISO could not be read.");
    info["path"] = json!(source);
    add_apps(&mut info);
    info
}

/// The newest finished Windows 11 ISO in a folder, with an id that changes when the file changes. Read only.
/// Browsers use another name (.crdownload, .part) or an empty file until a download is finished.
pub fn newest_iso(folder: &Path, least: u64, seen: &[String]) -> Option<(PathBuf, String)> {
    let mut found: Vec<_> = std::fs::read_dir(folder)
        .ok()?
        .flatten()
        .filter_map(|entry| {
            let name = entry.file_name().to_string_lossy().to_lowercase();
            // The names of Microsoft: Win11_25H2_English_x64.iso and Windows11_Client_x64_en-us_26300.iso.
            if !(name.starts_with("win11") || name.starts_with("windows11")) || !name.ends_with(".iso") || name.contains("arm64") {
                return None;
            }
            let meta = entry.metadata().ok().filter(|m| m.is_file() && m.len() >= least)?;
            let time = meta.modified().ok()?;
            let id = format!("{name}|{}|{}", meta.len(), time.duration_since(std::time::UNIX_EPOCH).ok()?.as_secs());
            (!seen.contains(&id)).then_some((time, entry.path(), id))
        })
        .collect();
    found.sort_by_key(|(time, ..)| std::cmp::Reverse(*time));
    // A program that still writes the file does not allow this.
    found.into_iter().find(|(_, path, _)| std::fs::OpenOptions::new().read(true).share_mode(1).open(path).is_ok()).map(|(_, path, id)| (path, id))
}

/// Looks for the ISO that the user downloaded and checks it. An empty path: nothing new there.
pub fn find_iso(downloads: Option<PathBuf>, seen: &[String], checking: impl Fn(&str)) -> Value {
    let found = if preview_mode() {
        // The preview "downloads" one after a while.
        static LOOKS: AtomicU32 = AtomicU32::new(0);
        (seen.is_empty() && LOOKS.fetch_add(1, Ordering::SeqCst) >= 5).then(|| (PathBuf::from("Win11_English_x64.iso"), "preview".to_string()))
    } else {
        downloads.and_then(|folder| newest_iso(&folder, 3 << 30, seen))
    };
    let Some((path, id)) = found else { return json!({ "ok": true, "path": "" }) };
    checking(&path.file_name().unwrap_or_default().to_string_lossy());
    let mut info = if preview_mode() { preview_iso() } else { inspect_iso(&path) };
    info["id"] = json!(id);
    info
}

/// The apps that can be removed, in the groups of remove-apps.txt, and whether this Windows has them.
pub fn add_apps(info: &mut Value) {
    let text = std::fs::read_to_string(app_root().join(r"Tweaks\Overall\remove-apps.txt")).unwrap_or_default();
    let packages: Vec<String> = info["packages"].as_array().into_iter().flatten().filter_map(Value::as_str).map(str::to_lowercase).collect();
    let mut group = "";
    let mut apps = Vec::new();
    for line in text.lines().map(|l| l.trim().trim_start_matches('\u{feff}')) {
        if let Some(name) = line.strip_prefix('#') {
            group = name.split('(').next().unwrap_or("").trim();
        } else if !line.is_empty() {
            apps.push(json!({ "id": line, "group": group, "here": packages.contains(&line.to_lowercase()) }));
        }
    }
    info["apps"] = json!(apps);
    if let Some(all) = info.as_object_mut() {
        all.remove("packages");
    }
}

/// The builder checks the folder again. More than 4 GB would not fit on a 16 GB stick.
pub fn check_files(path: &Path) -> Value {
    const MOST: u64 = 4 << 30;
    if path.file_name().is_none() {
        return fail("Choose a folder, not a whole drive.");
    }
    let mut size = 0u64;
    let mut open = vec![path.to_path_buf()];
    while let Some(folder) = open.pop() {
        let Ok(entries) = std::fs::read_dir(&folder) else { return fail("Windows does not let the app read this folder. Choose another one.") };
        for entry in entries.flatten() {
            let Ok(kind) = entry.file_type() else { continue };
            if kind.is_dir() {
                open.push(entry.path());
            } else if kind.is_file() {
                size += entry.metadata().map(|m| m.len()).unwrap_or(0);
            }
            if size > MOST {
                return fail("This folder is bigger than 4 GB. Choose a smaller one.");
            }
        }
    }
    json!({ "ok": true, "path": path.to_string_lossy(), "sizeMb": size.div_ceil(1 << 20) })
}

pub const PREVIEW_PACKAGES: &[&str] = &["Clipchamp.Clipchamp", "MSTeams", "Microsoft.BingNews", "Microsoft.BingSearch", "Microsoft.BingWeather", "Microsoft.GamingApp", "Microsoft.GetHelp", "Microsoft.MicrosoftOfficeHub", "Microsoft.MicrosoftSolitaireCollection", "Microsoft.MicrosoftStickyNotes", "Microsoft.OneDriveSync", "Microsoft.OutlookForWindows", "Microsoft.PowerAutomateDesktop", "Microsoft.ScreenSketch", "Microsoft.StorePurchaseApp", "Microsoft.Todos", "Microsoft.Windows.DevHome", "Microsoft.Windows.Photos", "Microsoft.WindowsAlarms", "Microsoft.WindowsCalculator", "Microsoft.WindowsCamera", "Microsoft.WindowsFeedbackHub", "Microsoft.WindowsNotepad", "Microsoft.WindowsSoundRecorder", "Microsoft.WindowsStore", "Microsoft.WindowsTerminal", "Microsoft.XboxGamingOverlay", "Microsoft.XboxSpeechToTextOverlay", "Microsoft.YourPhone", "Microsoft.ZuneMusic", "MicrosoftCorporationII.QuickAssist", "MicrosoftWindows.Client.WebExperience", "MicrosoftWindows.CrossDevice"];

pub fn preview_iso() -> Value {
    std::thread::sleep(Duration::from_millis(700));
    let mut info = json!({ "ok": true, "path": r"C:\Users\Preview\Downloads\Win11_English_x64.iso", "name": "Windows 11 Pro", "build": "26300.9457", "language": "en-US", "sizeGb": 8.4, "packages": PREVIEW_PACKAGES });
    add_apps(&mut info);
    info
}

pub fn make_iso(app: &AppHandle, source: &str, drivers: bool, choices: &Value, output: &Path) -> Value {
    if !preview_mode() {
        if !is_admin() {
            return fail("Administrator rights are required to make an ISO.");
        }
        if !is_iso(Path::new(source)) || !Path::new(source).is_file() || !is_iso(output) {
            return fail("Choose a Windows 11 ISO first.");
        }
    }
    let target = output.to_string_lossy().into_owned();
    let mut args = vec!["-SourceIso", source, "-OutputIso", &target];
    let cleanup: Vec<&str> = args.iter().copied().chain(["-Cleanup"]).collect();
    if drivers {
        args.push("-NetworkDrivers");
    }
    // Base64, so a name can never be read as a parameter. The script checks every value.
    let choices = crate::base64(choices.to_string().as_bytes());
    args.extend(["-Choices", &choices]);
    let preview = [("read", -1), ("copy", 0), ("copy", 35), ("copy", 70), ("drivers", -1), ("add", -1), ("add", -1), ("write", 0), ("write", 35), ("write", 70), ("check", -1), ("check", -1)];
    // Without the drivers of this PC the script never sends that step.
    let preview: Vec<(&str, i32)> = preview.into_iter().filter(|(stage, _)| drivers || *stage != "drivers").collect();
    let result = job(app, "IsoBuilder.ps1", &args, &cleanup, &preview, json!({ "ok": true, "path": target, "sizeGb": 8.4 }));
    if result["ok"] == json!(true) {
        *MADE.lock().unwrap_or_else(|e| e.into_inner()) = Some(output.to_path_buf());
    }
    result
}

/* ---------- USB stick ---------- */

pub fn usb_sticks() -> Value {
    if preview_mode() {
        let mut sticks = json!([
            { "disk": 2, "id": "preview", "name": "SanDisk Ultra USB 3.0", "size": 61_530_439_680u64, "letters": "E:" },
            { "disk": 3, "id": "preview", "name": "Kingston DataTraveler 3.0", "size": 31_004_295_168u64, "letters": "F:" },
            { "disk": 4, "id": "preview", "name": "Samsung Flash Drive", "size": 128_320_801_792u64, "letters": "G:" },
        ]);
        // "--one-stick" shows the page as most people see it.
        if let (true, Some(all)) = (std::env::args().any(|a| a == "--one-stick"), sticks.as_array_mut()) {
            all.truncate(1);
        }
        return json!({ "ok": true, "sticks": sticks });
    }
    ask_script("UsbWriter.ps1", &["-List"], "The USB sticks could not be read.")
}

/// Opens the ISO for a moment and looks whether it is one of Raspberry X. Read only, so not a job of UsbWriter.ps1.
pub fn check_made_iso(path: &str) -> Value {
    if preview_mode() {
        return ok();
    }
    if !is_iso(Path::new(path)) || !Path::new(path).is_file() {
        return fail("Choose an ISO file.");
    }
    ask_script("IsoBuilder.ps1", &["-SourceIso", path, "-CheckMade"], "The ISO could not be read.")
}

/// Erases the stick. The script checks again that it is the same USB drive the user confirmed.
pub fn write_usb(app: &AppHandle, iso: &str, disk: u32, id: &str, size: u64) -> Value {
    if !preview_mode() {
        if !is_admin() {
            return fail("Administrator rights are required to write a USB stick.");
        }
        if !is_iso(Path::new(iso)) || !Path::new(iso).is_file() {
            return fail("Choose an ISO file.");
        }
        if disk == 0 || size == 0 || id.starts_with('-') || id.contains('"') {
            return fail("Choose a USB stick.");
        }
    }
    let (disk, size) = (disk.to_string(), size.to_string());
    let args = ["-IsoFile", iso, "-Disk", &disk, "-Id", id, "-Size", &size];
    let preview = [("erase", -1), ("write", 0), ("write", 50), ("write", 90), ("check", -1)];
    job(app, "UsbWriter.ps1", &args, &["-IsoFile", iso, "-Cleanup"], &preview, json!({ "ok": true, "path": "E:", "ejected": true }))
}

/// Ends the running job and the tool it uses. `job` then removes the unfinished files.
pub fn stop_iso() -> Value {
    if BUSY.load(Ordering::SeqCst) {
        STOPPED.store(true, Ordering::SeqCst);
        let pid = BUILD.load(Ordering::SeqCst);
        if pid != 0 {
            let _ = run_process("taskkill.exe", &["/PID".into(), pid.to_string(), "/T".into(), "/F".into()]);
        }
    }
    ok()
}

pub fn show_iso() -> Value {
    if preview_mode() {
        return ok();
    }
    match MADE.lock().unwrap_or_else(|e| e.into_inner()).as_deref().and_then(Path::parent) {
        Some(folder) => crate::open_target(&folder.to_string_lossy()),
        None => fail("There is no new ISO."),
    }
}

/// For the self-test.
pub fn step_test() -> Result<(), String> {
    let good = clean_step("security", Some("High")) == Some(json!({ "step": "security", "profile": "High" }))
        && clean_step("profile", Some("Other")) == Some(json!({ "step": "profile", "profile": null }))
        && clean_step("welcome", None).is_none();
    if good { Ok(()) } else { Err("The saved step of the setup is wrong".into()) }
}
