//! "Install on this PC" (user decision): puts the Manager on a normal Windows 11 without a new installation. The ISO way does not use this.
//! It only copies the app to C:\RaspberryX, saves the choices and marks the PC. No tweak runs here: the setup of the
//! app does that later, after its own steps. The mark is not the one of the ISO, so nothing takes this PC for a fresh
//! install: no locked setup, no touched password, no full screen. Everything of the OS is applied, and only what the user chose to keep stays.

use crate::launch::{own_folder_mark, set_folder_rights, OS_FOLDER, OS_KEY, OWN_PC_MARK};
use crate::{app_root, fail, hidden_command, is_admin, manager, ok, preview_mode, run_process, tail, write_json};
use serde_json::{json, Map, Value};
use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};
use winreg::{enums::*, RegKey};

const FILES: [&str; 5] = ["Tweaker.ps1", "updates.json", "raspberry-x-wallpaper.png", "raspberry-x-user.png", "RaspberryX.exe"];
const FOLDERS: [&str; 2] = ["Tweaks", "Iso"];
const ONEDRIVE: &str = "Microsoft.OneDriveSync";
/// The tweak that stops OneDrive. It must not run when the user keeps OneDrive.
const ONEDRIVE_TWEAK: &str = r"reg|HKLM|SOFTWARE\Policies\Microsoft\Windows\OneDrive|DisableFileSyncNGSC|";
/// The questions that the ISO steps ask too, with the answers that differ from the default. `Read-Choices` in IsoBuilder.ps1 has the same list.
const SETTINGS: [(&str, &[&str]); 5] = [
    ("win|defender", &["false"]),
    ("win|processorProtection", &["false"]),
    ("win|memoryIntegrity", &["true", "false"]),
    ("win|windowsUpdates", &["\"manual\"", "\"off\""]),
    ("win|driverUpdates", &["false"]),
];
static RUNNING: AtomicBool = AtomicBool::new(false);

fn powershell(script: &str) -> (i32, String) {
    let (code, out, err) = run_process("powershell.exe", &["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", script].map(String::from));
    (code, if out.trim().is_empty() { err } else { out }.trim().to_string())
}

/// Why this PC cannot be tuned. Empty: it can.
fn blocked(build: u32, kind: &str, edition: &str, drive: &str, arch: &str, company: bool, folder: bool) -> &'static str {
    if build < 22000 || kind != "Client" {
        "Raspberry X needs Windows 11."
    } else if edition.starts_with("Core") {
        // Windows Home. Atlas refuses it too (user decision).
        "You have Windows 11 Home. Raspberry X needs Windows 11 Pro. With a Pro license you can change to Pro in Windows Settings, or go back and create an ISO."
    } else if arch != "AMD64" {
        "Raspberry X needs a 64-bit PC with an Intel or AMD processor."
    } else if !drive.eq_ignore_ascii_case("C:") {
        "Windows must be on drive C."
    } else if company {
        "This PC belongs to a company or school network. The tweaks turn off things that such a network needs."
    } else if folder {
        "The folder C:\\RaspberryX is already on this PC. Rename or delete it, then open the app again."
    } else {
        ""
    }
}

/// Reads what is on this PC. Changes nothing.
pub fn check() -> Value {
    let mut info = if preview_mode() {
        json!({ "ok": true, "blocked": "", "antivirus": "", "packages": manager::PREVIEW_PACKAGES })
    } else {
        let script = "$ErrorActionPreference='SilentlyContinue'; $c=Get-CimInstance Win32_ComputerSystem; $a=@(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntivirusProduct | Where-Object { $_.displayName -notmatch 'Windows Defender|Microsoft Defender' } | ForEach-Object displayName | Select-Object -Unique) -join ', '; $p=@(Get-AppxPackage -AllUsers | ForEach-Object Name | Select-Object -Unique); if ((Test-Path 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\OneDriveSetup.exe') -or (Test-Path 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\OneDriveSetup.exe')) { $p+='Microsoft.OneDriveSync' }; [pscustomobject]@{ company=[bool]$c.PartOfDomain; antivirus=[string]$a; packages=@($p) } | ConvertTo-Json -Compress";
        let (_, out) = powershell(script);
        let Some(read) = out.lines().rev().find_map(|l| serde_json::from_str::<Value>(l.trim().trim_start_matches('\u{feff}')).ok()) else {
            return fail("Windows did not answer. Open the app again.");
        };
        let version = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(r"SOFTWARE\Microsoft\Windows NT\CurrentVersion");
        let text = |name: &str| version.as_ref().ok().and_then(|k| k.get_value::<String, _>(name).ok()).unwrap_or_default();
        let env = |name: &str| std::env::var(name).unwrap_or_default();
        let reason = blocked(text("CurrentBuildNumber").parse().unwrap_or(0), &text("InstallationType"), &text("EditionID"), &env("SystemDrive"), &env("PROCESSOR_ARCHITECTURE"), read["company"] == json!(true), Path::new(OS_FOLDER).exists());
        json!({ "ok": true, "blocked": reason, "antivirus": read["antivirus"], "packages": read["packages"] })
    };
    manager::add_apps(&mut info);
    info
}

/// The saved choices for the setup, in the format that the app and the ISO use.
fn options_for(choices: &Value, catalog: &Value) -> Value {
    let on = |name: &str| choices[name] == json!(true);
    // Only names from our own list.
    let keep: Vec<&str> = catalog.as_array().into_iter().flatten().filter_map(|a| a["id"].as_str()).filter(|id| choices["keep"].as_array().is_some_and(|k| k.iter().any(|x| x == id))).collect();
    let mut disabled: Vec<String> = keep.iter().map(|id| format!("app|{id}")).collect();
    if keep.contains(&ONEDRIVE) {
        disabled.push(ONEDRIVE_TWEAK.into());
    }
    // Only our own questions and answers.
    let windows: Map<String, Value> = SETTINGS.iter().filter_map(|(key, answers)| {
        let answer = &choices["windows"][*key];
        answers.contains(&answer.to_string().as_str()).then(|| (key.to_string(), answer.clone()))
    }).collect();
    json!({ "removeEdge": on("removeEdge"), "disabled": disabled, "windows": windows })
}

/// Windows makes at most one restore point in 24 hours. One from today is good enough: no tweak ran since then.
pub fn restore_point() -> Result<(), String> {
    let script = "$ErrorActionPreference='Stop'; try { Enable-ComputerRestore -Drive 'C:\\'; Checkpoint-Computer -Description 'Before Raspberry X' -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue; $last=Get-ComputerRestorePoint | Sort-Object SequenceNumber | Select-Object -Last 1; if (-not $last -or [Management.ManagementDateTimeConverter]::ToDateTime($last.CreationTime) -lt (Get-Date).AddHours(-25)) { throw 'Windows did not save it.' } } catch { Write-Output $_.Exception.Message; exit 1 }";
    let (code, out) = powershell(script);
    if code == 0 { Ok(()) } else { Err(format!("The restore point could not be made. {} Turn off \"Create a restore point\" to continue without it.", tail(&out, 200))) }
}

fn copy_folder(from: &Path, to: &Path) -> std::io::Result<()> {
    std::fs::create_dir_all(to)?;
    for entry in std::fs::read_dir(from)? {
        let entry = entry?;
        let target = to.join(entry.file_name());
        if entry.file_type()?.is_dir() { copy_folder(&entry.path(), &target)? } else { std::fs::copy(entry.path(), target).map(|_| ())? }
    }
    Ok(())
}

fn copy_app(from: &Path, to: &Path) -> std::io::Result<()> {
    for name in FOLDERS {
        copy_folder(&from.join(name), &to.join(name))?;
    }
    for name in FILES {
        std::fs::copy(from.join(name), to.join(name))?;
    }
    Ok(())
}

fn set_mark(on: bool) -> std::io::Result<()> {
    let (key, _) = RegKey::predef(HKEY_LOCAL_MACHINE).create_subkey(OS_KEY)?;
    if on { key.set_value(OWN_PC_MARK, &1u32) } else { key.delete_value(OWN_PC_MARK) }
}

/// The setup installs the Windows updates before it applies anything, so "I install them myself" has to count before that.
/// The ISO does the same in `Invoke-SetupAppRemoval`. The value is the one of `win|driverUpdates`.
fn stop_drivers(options: &Value) -> std::io::Result<()> {
    if options["windows"]["win|driverUpdates"] != json!(false) {
        return Ok(());
    }
    let (key, _) = RegKey::predef(HKEY_LOCAL_MACHINE).create_subkey(r"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate")?;
    key.set_value("ExcludeWUDriversInQualityUpdate", &1u32)
}

fn fill(target: &Path, options: &Value, apps: &Value) -> Result<(), String> {
    if !set_folder_rights() {
        return Err("The rights of the app folder could not be set.".into());
    }
    // Before the rights were set, another program could put a file there.
    if std::fs::read_dir(target).map_err(|e| e.to_string())?.next().is_some() {
        return Err("Another program changed the new app folder. Try again.".into());
    }
    copy_app(&app_root(), target).map_err(|e| format!("The app could not be copied. {e}"))?;
    let config = target.join("Config");
    write_json(&config.join("options.json"), options)?;
    write_json(&config.join("iso.json"), apps)?;
    set_mark(true).map_err(|e| format!("Windows did not save the setup. {e}"))?;
    // Last, so nothing stays behind when an earlier step fails.
    stop_drivers(options).map_err(|e| format!("Windows did not save the choice for drivers. {e}"))
}

fn work(app: &tauri::AppHandle, choices: &Value) -> Result<(), String> {
    let info = check();
    if info["ok"] != json!(true) {
        return Err(info["message"].as_str().unwrap_or_default().into());
    }
    if let Some(reason) = info["blocked"].as_str().filter(|r| !r.is_empty()) {
        return Err(reason.into());
    }
    let options = options_for(choices, &info["apps"]);
    if choices["restore"] == json!(true) {
        restore_point()?;
    }
    let target = Path::new(OS_FOLDER);
    // Fails when the folder is there, so nothing of somebody else is ever used or deleted.
    std::fs::create_dir(target).map_err(|e| format!("The app folder could not be made. {e}"))?;
    // store.rs takes a browser only from its own list.
    let apps = json!({ "browser": choices["browser"].as_str().unwrap_or_default(), "launcher": choices["launcher"] == json!(true) });
    if let Err(message) = fill(target, &options, &apps) {
        let _ = set_mark(false);
        let _ = std::fs::remove_dir_all(target);
        return Err(message);
    }
    let exe = target.join("RaspberryX.exe");
    // Without the shortcuts or the task the app still works, so a problem there does not stop anything.
    let (code, out) = powershell("$ErrorActionPreference='Stop'; $w=New-Object -ComObject WScript.Shell; foreach ($f in @((Join-Path $env:ProgramData 'Microsoft\\Windows\\Start Menu\\Programs'), (Join-Path $env:PUBLIC 'Desktop'))) { $s=$w.CreateShortcut((Join-Path $f 'Raspberry X Manager.lnk')); $s.TargetPath='C:\\RaspberryX\\RaspberryX.exe'; $s.Arguments='--first-run'; $s.WorkingDirectory='C:\\RaspberryX'; $s.IconLocation='C:\\RaspberryX\\RaspberryX.exe,0'; $s.Description='Raspberry X Manager'; $s.Save() }");
    if code != 0 {
        crate::errorlog::note("shortcuts", &out);
    }
    let _ = hidden_command(&exe.to_string_lossy(), &["--register-launch-task".to_string()]).status();
    std::process::Command::new(&exe).arg("--first-run").current_dir(target).spawn().map_err(|e| format!("The app is in C:\\RaspberryX, but it did not open. Open it from the desktop. {e}"))?;
    let app = app.clone();
    std::thread::spawn(move || {
        std::thread::sleep(std::time::Duration::from_millis(1200));
        app.exit(0);
    });
    Ok(())
}

pub fn running() -> bool {
    RUNNING.load(Ordering::SeqCst)
}

pub fn install(app: &tauri::AppHandle, choices: &Value) -> Value {
    if crate::rx_os() {
        return fail("Raspberry X is already on this PC.");
    }
    if manager::busy() {
        return fail("Wait until the ISO or the USB stick is finished.");
    }
    if !is_admin() && !preview_mode() {
        return fail("Administrator rights are required. Close the app, open it again and choose Yes.");
    }
    if RUNNING.swap(true, Ordering::SeqCst) {
        return fail("It is already running.");
    }
    let done = if preview_mode() {
        std::thread::sleep(std::time::Duration::from_millis(1800));
        crate::preview_own_pc(app, &options_for(choices, &check()["apps"]));
        Ok(())
    } else if !crate::launch::in_safe_place() {
        // Files in a normal folder can be changed by every program.
        Err("Open RaspberryX-Manager.exe from our releases page for this.".into())
    } else {
        work(app, choices)
    };
    RUNNING.store(false, Ordering::SeqCst);
    done.map_or_else(|message| fail(&message), |_| ok())
}

/// Read-only checks for --self-test.
pub fn self_test(root: &Path) -> Result<(), String> {
    let good = |build, kind, drive, arch, company, folder| blocked(build, kind, "Professional", drive, arch, company, folder).is_empty();
    if !good(26100, "Client", "C:", "AMD64", false, false)
        || blocked(26100, "Client", "Core", "C:", "AMD64", false, false).is_empty()
        || blocked(26100, "Client", "CoreSingleLanguage", "C:", "AMD64", false, false).is_empty()
        || good(19045, "Client", "C:", "AMD64", false, false)
        || good(26100, "Server", "C:", "AMD64", false, false)
        || good(26100, "Client", "D:", "AMD64", false, false)
        || good(26100, "Client", "C:", "ARM64", false, false)
        || good(26100, "Client", "C:", "AMD64", true, false)
        || good(26100, "Client", "C:", "AMD64", false, true)
    {
        return Err("The check of this PC is wrong".into());
    }
    let catalog = json!([{ "id": ONEDRIVE }, { "id": "Microsoft.BingNews" }]);
    let kept = options_for(&json!({ "keep": [ONEDRIVE, "Other.App"], "windows": { "win|defender": false, "win|driverUpdates": true, "win|memoryIntegrity": true, "win|windowsUpdates": "off", "win|other": false } }), &catalog);
    if kept != json!({ "removeEdge": false, "disabled": [format!("app|{ONEDRIVE}"), ONEDRIVE_TWEAK], "windows": { "win|defender": false, "win|memoryIntegrity": true, "win|windowsUpdates": "off" } }) {
        return Err(format!("The choices for this PC are wrong: {kept}"));
    }
    if options_for(&json!({ "removeEdge": true }), &catalog) != json!({ "removeEdge": true, "disabled": [], "windows": {} }) {
        return Err("Without choices something is kept".into());
    }
    if own_folder_mark() && crate::launch::is_marked_os() {
        return Err("This PC has both marks".into());
    }
    // Every file of the list is part of the app, and every group and tweak name is right.
    let mut texts = String::new();
    for file in std::fs::read_dir(root.join(r"Tweaks\Overall")).map_err(|e| e.to_string())?.flatten() {
        texts += &std::fs::read_to_string(file.path()).unwrap_or_default();
    }
    if let Some((name, _)) = SETTINGS.iter().find(|(key, _)| !texts.contains(&format!("'{key}'"))) {
        return Err(format!("There is no setting {name}"));
    }
    if !texts.contains("DisableFileSyncNGSC") {
        return Err("A tweak that can be kept has another name now".into());
    }
    let to = crate::unique_temp_dir("thispc");
    let copied = copy_app(root, &to);
    let there = FILES.iter().chain(FOLDERS.iter()).all(|n| to.join(n).exists()) && to.join(r"Tweaks\Overall\Baseline.psd1").is_file();
    let _ = std::fs::remove_dir_all(&to);
    if copied.is_err() || !there { Err("The app could not be copied".into()) } else { Ok(()) }
}
