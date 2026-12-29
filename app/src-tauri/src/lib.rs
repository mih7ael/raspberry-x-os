//! Shared code of the two Raspberry X programs: `settings_app` (RaspberryX.exe) and
//! `taskbar_app` (RaspberryX-Taskbar.exe).
//!
//! This is the bridge to Tweaker.ps1. It runs the tweaker in dry-run mode for the
//! hardware report and tweak catalog, in unattended mode when the user confirms a
//! profile, and in -ApplyOptions mode when the user changes one Windows option.
//! Profile tweaks and Windows options are only written by Tweaker.ps1. The system
//! pages (display, sound, apps, time, updates) use Windows APIs in system.rs and updates.rs.

mod errorlog;
mod gadgets;
mod launch;
mod live;
mod manager;
mod tray;
mod bar;
mod net;
mod parts;
mod selfupdate;
mod optionhost;
mod setuplock;
mod shell;
mod store;
mod system;
mod thispc;
mod tweakcheck;
mod updates;
mod updatework;

use serde_json::{json, Value};
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::{Duration, SystemTime, UNIX_EPOCH};
use tauri::{Emitter, Manager, WebviewWindow};
use tauri_plugin_dialog::DialogExt;

#[cfg(windows)]
use std::os::windows::process::CommandExt;
#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x08000000;

const VERSION: &str = "1.0.0";
/// Holds the number of this build and the list for "What's new". Every file for the release needs a higher number.
const NEWS: &str = include_str!("../../src/news.json");
/// The official download page of the Windows 11 ISO.
const YOUTUBE_URL: &str = "https://www.youtube.com/results?search_query=how+to+change+bios+settings";
const WINDOWS_URL: &str = "https://www.microsoft.com/en-us/software-download/windows11";
const PROFILES: [&str; 3] = ["Low", "Balanced", "High"];
const PLAN_NAMES: [(&str, &str); 3] = [
    ("Low", "Raspberry X Low"),
    ("Balanced", "Raspberry X Balanced"),
    ("High", "Raspberry X Ultimate"),
];
const PLAN_GUIDS: [(&str, &str); 3] = [
    ("Low", "a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e51"),
    ("Balanced", "a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52"),
    ("High", "a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53"),
];
// GitHub repository for app update checks. Users can change it in Config\updates.json.
const DEFAULT_UPDATE_REPO: &str = "mih7ael/raspberry-x-os";
const WEBSITE_URL: &str = "https://raspberryx.net";
const DOCS_URL: &str = "https://raspberryx.net/docs/";
const DISCORD_URL: &str = "https://discord.gg/DSuF6XgXMG";

// Safe preview mode (`--preview`): simulated hardware, dry runs and in-memory state only.
// Buttons work in the UI, but no Windows setting, app, power plan, wallpaper or file is changed.
static PREVIEW_MODE: AtomicBool = AtomicBool::new(false);
static PREVIEW_PC: AtomicBool = AtomicBool::new(false);
/// "Install on this PC" was used in the preview.
static PREVIEW_OWN: AtomicBool = AtomicBool::new(false);
static PREVIEW_APPLIED: Mutex<Option<String>> = Mutex::new(None);
static PREVIEW_APPLIED_AT: Mutex<Option<String>> = Mutex::new(None);
static PREVIEW_OPTIONS: Mutex<Option<Value>> = Mutex::new(None);
static PREVIEW_ACTIVE_POWER: Mutex<Option<String>> = Mutex::new(None);
/// Raspberry X power plans that were installed in the preview.
static PREVIEW_PLANS: Mutex<Vec<String>> = Mutex::new(Vec::new());
static UPDATE_RESULT: Mutex<Option<Value>> = Mutex::new(None);
// Hardware does not change while the app runs, so it is detected once per run. Detection takes
// seconds; every later dry run reuses it. A real apply always detects the hardware again.
static HARDWARE: Mutex<Option<Value>> = Mutex::new(None);
static PLANS: Mutex<Option<HashMap<String, Value>>> = Mutex::new(None);
// Windows options are applied one after the other, in the order of the clicks.
static OPTIONS_LOCK: Mutex<()> = Mutex::new(());

/// The number of this build. It finds an update when the version stays the same.
fn build_number() -> u64 {
    serde_json::from_str::<Value>(NEWS).ok().and_then(|n| n["build"].as_u64()).unwrap_or(0)
}

/// After the simulated update of `--preview-update` the app shows the new version.
fn shown_version() -> &'static str {
    if selfupdate::PREVIEW.load(Ordering::Relaxed) >= 2 { selfupdate::PREVIEW_VERSION } else { VERSION }
}

fn reload_page(app: &tauri::AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.eval("location.reload()");
    }
}

fn ok() -> Value {
    json!({ "ok": true })
}

fn fail(message: &str) -> Value {
    json!({ "ok": false, "message": message })
}

fn preview_mode() -> bool {
    PREVIEW_MODE.load(Ordering::Relaxed)
}

/// Windows that was installed with the Raspberry X ISO, or where the user chose "Install on this PC". Everywhere else no tweak runs.
fn rx_os() -> bool {
    if preview_mode() { !PREVIEW_PC.load(Ordering::Relaxed) } else { (launch::in_iso_folder() && launch::is_marked_os()) || launch::is_own_pc() }
}
/// Raspberry X is on a Windows that was in use before, without a new installation.
fn own_pc() -> bool {
    if preview_mode() { PREVIEW_OWN.load(Ordering::Relaxed) } else { launch::is_own_pc() }
}
/// The preview goes on as if the app was on this PC now.
fn preview_own_pc(app: &tauri::AppHandle, options: &Value) {
    if let Ok(mut slot) = PREVIEW_OPTIONS.lock() { *slot = Some(normalize_options(options)); }
    PREVIEW_OWN.store(true, Ordering::Relaxed);
    PREVIEW_PC.store(false, Ordering::Relaxed);
    reload_page(app);
}
/// The app folder of the ISO was copied to a Windows that was not installed with it.
fn copied_os() -> bool {
    !preview_mode() && launch::in_iso_folder() && !launch::is_marked_os() && !launch::is_own_pc()
}
const NOT_RX_OS: &str = "Raspberry X is not set up on this PC. Choose Install on this PC, or install Raspberry X OS.";

fn reset_preview_state() {
    PREVIEW_OWN.store(false, Ordering::Relaxed);
    PREVIEW_MODE.store(false, Ordering::Relaxed);
    if let Ok(mut slot) = PREVIEW_APPLIED.lock() { *slot = None; }
    if let Ok(mut slot) = PREVIEW_APPLIED_AT.lock() { *slot = None; }
    if let Ok(mut slot) = PREVIEW_ACTIVE_POWER.lock() { *slot = None; }
    if let Ok(mut slot) = PREVIEW_PLANS.lock() { slot.clear(); }
    if let Ok(mut slot) = PREVIEW_OPTIONS.lock() { *slot = None; }
    if let Ok(mut slot) = UPDATE_RESULT.lock() { *slot = None; }
    if let Ok(mut slot) = PLANS.lock() { *slot = None; }
    system::reset_preview();
    net::reset_preview();
    parts::reset_preview();
    store::reset_preview();
    updates::reset_preview();
    manager::reset_preview();
}

fn plan_guid_for(profile: &str) -> &'static str {
    PLAN_GUIDS
        .iter()
        .find(|(key, _)| *key == profile)
        .map(|(_, guid)| *guid)
        .unwrap_or("a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53")
}

const PREVIEW_HARDWARE_JSON: &str = r#"{
  "ComputerManufacturer": "Raspberry X",
  "ComputerModel": "Desktop PC",
  "IsVM": false,
  "IsLaptop": false,
  "CPUName": "Raspberry X 8-Core CPU (16 threads)",
  "Cores": 8,
  "LogicalProcessors": 16,
  "RAMGB": 16,
  "GPUNames": ["Raspberry X Graphics"],
  "GPUName": "Raspberry X Graphics",
  "DiskName": "Raspberry X NVMe SSD",
  "DiskClass": "NVMe SSD",
  "DiskMediaType": "SSD",
  "DiskBusType": "NVMe",
  "DiskSizeGB": 1024,
  "DiskSummary": "Raspberry X NVMe SSD - NVMe SSD (SSD, NVMe, 1024 GB)",
  "IsSlowDisk": false,
  "IsFastDisk": true,
  "Firmware": "UEFI",
  "SecureBoot": "On",
  "TPMSummary": "Present",
  "OSName": "Microsoft Windows 11 Pro",
  "OSBuild": "26300",
  "SupportsHagsCandidate": true
}"#;

fn preview_active_guid() -> String {
    PREVIEW_ACTIVE_POWER
        .lock()
        .ok()
        .and_then(|g| g.clone())
        .unwrap_or_else(|| "381b4222-f694-41f0-9685-ff5bb260df2e".to_string())
}

fn preview_install_plan(profile: &str) {
    let guid = plan_guid_for(profile).to_string();
    if let Ok(mut plans) = PREVIEW_PLANS.lock() {
        if !plans.contains(&guid) {
            plans.push(guid.clone());
        }
    }
    if let Ok(mut active) = PREVIEW_ACTIVE_POWER.lock() {
        *active = Some(guid);
    }
}

fn preview_power_plans() -> Vec<Value> {
    let active = preview_active_guid();
    let all = [
        ("381b4222-f694-41f0-9685-ff5bb260df2e", "Balanced"),
        ("8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c", "High performance"),
        (plan_guid_for("Low"), "Raspberry X Low"),
        (plan_guid_for("Balanced"), "Raspberry X Balanced"),
        (plan_guid_for("High"), "Raspberry X Ultimate"),
    ];
    let installed = PREVIEW_PLANS.lock().map(|p| p.clone()).unwrap_or_default();
    all.iter()
        .filter(|(id, name)| !name.starts_with("Raspberry X") || installed.iter().any(|p| p == id))
        .map(|(id, name)| json!({ "id": id, "name": name, "active": id.eq_ignore_ascii_case(&active) }))
        .collect()
}

fn app_root() -> PathBuf {
    // Use the folder next to the exe. Test runs pass --root explicitly instead.
    std::env::current_exe()
        .ok()
        .and_then(|p| p.parent().map(|d| d.to_path_buf()))
        .unwrap_or_else(|| PathBuf::from("."))
}

fn arg_value(args: &[String], flag: &str) -> Option<String> {
    args.iter()
        .position(|a| a == flag)
        .and_then(|i| args.get(i + 1))
        .cloned()
}

fn hidden_command(program: &str, args: &[String]) -> Command {
    let mut cmd = Command::new(program);
    cmd.args(args);
    #[cfg(windows)]
    {
        cmd.creation_flags(CREATE_NO_WINDOW);
    }
    cmd
}

fn run_process(program: &str, args: &[String]) -> (i32, String, String) {
    run_process_known(program, args, |_| ())
}

/// `started` gets the id of the process, so that it can be stopped.
fn run_process_known(program: &str, args: &[String], started: impl FnOnce(u32)) -> (i32, String, String) {
    let child = hidden_command(program, args).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn();
    match child.and_then(|c| {
        started(c.id());
        c.wait_with_output()
    }) {
        Ok(out) => (
            out.status.code().unwrap_or(-1),
            decode(&out.stdout),
            decode(&out.stderr),
        ),
        Err(err) => (-1, String::new(), err.to_string()),
    }
}

/// The tools of Windows answer in the old character set of its language, for example "Höchstleistung" on a German Windows.
fn decode(bytes: &[u8]) -> String {
    use windows_sys::Win32::Globalization::{MultiByteToWideChar, CP_OEMCP};
    if let Ok(text) = std::str::from_utf8(bytes) {
        return text.to_string();
    }
    // One byte is never more than one character here.
    let mut text = vec![0u16; bytes.len()];
    let size = unsafe { MultiByteToWideChar(CP_OEMCP, 0, bytes.as_ptr(), bytes.len() as i32, text.as_mut_ptr(), text.len() as i32) };
    if size > 0 { String::from_utf16_lossy(&text[..size as usize]) } else { String::from_utf8_lossy(bytes).to_string() }
}

fn unique_temp_dir(tag: &str) -> PathBuf {
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_nanos())
        .unwrap_or(0);
    let dir = std::env::temp_dir().join(format!("raspberryx-app-{}-{}-{}", tag, std::process::id(), stamp));
    let _ = fs::create_dir_all(&dir);
    dir
}

fn read_json(path: &Path) -> Option<Value> {
    let text = fs::read_to_string(path).ok()?;
    // Windows PowerShell 5.1 writes UTF-8 with a BOM; serde_json needs it removed.
    let text = text.trim_start_matches('\u{feff}');
    serde_json::from_str(text).ok()
}

fn write_json(path: &Path, value: &Value) -> Result<(), String> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).map_err(|e| format!("Could not create {}: {}", parent.display(), e))?;
    }
    let text = serde_json::to_string_pretty(value).map_err(|e| e.to_string())?;
    fs::write(path, text).map_err(|e| format!("Could not write {}: {}", path.display(), e))
}

/// These apps stay when the user chose nothing (user decision). Tweaker.ps1 and apps.ts have the same list.
const KEPT_APPS: [&str; 2] = ["app|Microsoft.WindowsStore", "app|Microsoft.StorePurchaseApp"];

fn default_options() -> Value {
    json!({ "removeEdge": true, "disabled": KEPT_APPS, "windows": {} })
}

fn normalize_options(value: &Value) -> Value {
    let remove_edge = value.get("removeEdge").and_then(|v| v.as_bool()).unwrap_or(true);
    let mut disabled: Vec<String> = Vec::new();
    if let Some(list) = value.get("disabled").and_then(|v| v.as_array()) {
        for item in list {
            if let Some(text) = item.as_str() {
                let trimmed = text.trim();
                if !trimmed.is_empty() && !disabled.iter().any(|d| d.eq_ignore_ascii_case(trimmed)) {
                    disabled.push(trimmed.to_string());
                }
            }
        }
    }
    let mut windows = serde_json::Map::new();
    if let Some(obj) = value.get("windows").and_then(|v| v.as_object()) {
        let mut keys: Vec<&String> = obj.keys().collect();
        keys.sort();
        for key in keys {
            let item = &obj[key];
            let name = key.trim();
            if name.is_empty() {
                continue;
            }
            if let Some(flag) = item.as_bool() {
                windows.insert(name.to_string(), json!(flag));
            } else if let Some(text) = item.as_str() {
                windows.insert(name.to_string(), json!(text.trim()));
            }
        }
    }
    json!({ "removeEdge": remove_edge, "disabled": disabled, "windows": Value::Object(windows) })
}

fn clean_list(items: &[String]) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for item in items {
        let trimmed = item.trim();
        if !trimmed.is_empty() && !out.iter().any(|d| d.eq_ignore_ascii_case(trimmed)) {
            out.push(trimmed.to_string());
        }
    }
    out
}

fn tail(text: &str, max: usize) -> String {
    let clean = text.trim();
    if clean.len() <= max {
        return clean.to_string();
    }
    let mut start = clean.len() - max;
    while !clean.is_char_boundary(start) {
        start += 1;
    }
    clean[start..].to_string()
}

/// Run Tweaker.ps1 in dry-run mode and return plan.json.
fn run_tweaker_plan(
    root: &Path,
    profile_arg: &str,
    options: &Value,
    log_dir: &Path,
    simulate_hardware: Option<&Path>,
    config_dir: &Path,
) -> Result<Value, String> {
    let tweaker = root.join("Tweaker.ps1");
    if !tweaker.is_file() {
        return Err(format!("Tweaker.ps1 was not found next to the app: {}", tweaker.display()));
    }
    fs::create_dir_all(log_dir).map_err(|e| format!("Could not create log folder: {}", e))?;
    let scratch = unique_temp_dir("options");
    let options_file = scratch.join("options.json");
    write_json(&options_file, &normalize_options(options))?;

    let mut args: Vec<String> = vec![
        "-NoProfile".into(),
        "-ExecutionPolicy".into(),
        "Bypass".into(),
        "-File".into(),
        tweaker.to_string_lossy().to_string(),
        "-DryRun".into(),
        "-NonInteractive".into(),
        "-Profile".into(),
        profile_arg.to_string(),
        "-LogRoot".into(),
        log_dir.to_string_lossy().to_string(),
        "-OptionsFile".into(),
        options_file.to_string_lossy().to_string(),
        "-ConfigRoot".into(),
        config_dir.to_string_lossy().to_string(),
    ];
    if let Some(sim) = simulate_hardware {
        args.push("-SimulateHardwareJson".into());
        args.push(sim.to_string_lossy().to_string());
    }
    let (code, stdout, stderr) = run_process("powershell.exe", &args);
    let _ = fs::remove_dir_all(&scratch);
    if code != 0 {
        return Err(format!(
            "Tweaker dry run failed (exit code {}): {}",
            code,
            tail(&format!("{}\n{}", stdout, stderr), 800)
        ));
    }
    let plan_path = log_dir.join("plan.json");
    read_json(&plan_path).ok_or_else(|| format!("Tweaker finished without writing {}", plan_path.display()))
}

/// Safe preview plan: simulated hardware and a temporary config/log folder.
/// Nothing is written in the app folder and no Windows settings are touched.
fn preview_plan_for(root: &Path, profile_arg: &str, options: &Value) -> Result<Value, String> {
    if let Some(plan) = cached_plan(profile_arg, options) {
        return Ok(plan);
    }
    let scratch = unique_temp_dir("preview");
    let fixture = scratch.join("hardware.json");
    if let Err(e) = fs::write(&fixture, PREVIEW_HARDWARE_JSON) {
        let _ = fs::remove_dir_all(&scratch);
        return Err(format!("Could not write preview hardware: {}", e));
    }
    let result = run_tweaker_plan(
        root,
        profile_arg,
        options,
        &scratch.join("log"),
        Some(&fixture),
        &scratch.join("config"),
    );
    let _ = fs::remove_dir_all(&scratch);
    if let Ok(plan) = &result {
        remember_plan(profile_arg, options, plan);
    }
    result
}

fn plan_key(profile: &str, options: &Value) -> String {
    format!("{}|{}", profile, options)
}

fn cached_plan(profile: &str, options: &Value) -> Option<Value> {
    PLANS.lock().ok()?.as_ref()?.get(&plan_key(profile, options)).cloned()
}

fn remember_plan(profile: &str, options: &Value, plan: &Value) {
    if let Ok(mut slot) = PLANS.lock() {
        slot.get_or_insert_with(HashMap::new).insert(plan_key(profile, options), plan.clone());
    }
}

/// Dry-run plan for this PC. Detects the hardware once, then reuses it.
fn host_plan(root: &Path, profile: &str, options: &Value) -> Result<Value, String> {
    if let Some(plan) = cached_plan(profile, options) {
        return Ok(plan);
    }
    let scratch = unique_temp_dir("plan");
    let hardware = HARDWARE.lock().ok().and_then(|h| h.clone());
    let fixture = scratch.join("hardware.json");
    let known = hardware.is_some_and(|h| write_json(&fixture, &h).is_ok());
    let result = run_tweaker_plan(root, profile, options, &scratch.join("log"), known.then_some(fixture.as_path()), &root.join("Config"));
    let _ = fs::remove_dir_all(&scratch);
    let plan = result?;
    if let (Ok(mut slot), Some(found)) = (HARDWARE.lock(), plan.get("Hardware")) {
        *slot = Some(found.clone());
    }
    remember_plan(profile, options, &plan);
    Ok(plan)
}

fn extract_guid(text: &str) -> Option<String> {
    for token in text.split(|c: char| c.is_whitespace() || c == '(' || c == ')' || c == '*') {
        let t = token.trim();
        if t.len() == 36 {
            let parts: Vec<&str> = t.split('-').collect();
            let lens: Vec<usize> = parts.iter().map(|p| p.len()).collect();
            if lens == vec![8, 4, 4, 4, 12] && parts.iter().all(|p| p.chars().all(|c| c.is_ascii_hexdigit())) {
                return Some(t.to_ascii_lowercase());
            }
        }
    }
    None
}

fn list_power_plans() -> Vec<Value> {
    // The labels are translated on other Windows languages, so only the GUID, the name in
    // brackets and the star after the active plan are used.
    let (_, out, _) = run_process("powercfg.exe", &["/list".into()]);
    let mut plans: Vec<Value> = Vec::new();
    for line in out.lines() {
        let Some(guid) = extract_guid(line) else { continue };
        let name = match (line.find('('), line.rfind(')')) {
            (Some(a), Some(b)) if b > a => line[a + 1..b].trim().to_string(),
            _ => guid.clone(),
        };
        plans.push(json!({ "id": guid, "name": name, "active": line.trim_end().ends_with('*') }));
    }
    plans
}

/// Copies of our own plans and the plan that takes their place: (copy, plan that stays).
fn extra_plans(plans: &[Value]) -> Vec<(String, String)> {
    let id = |p: &Value| p["id"].as_str().unwrap_or_default().to_lowercase();
    let mut extra = Vec::new();
    for ((_, name), (_, own)) in PLAN_NAMES.iter().zip(PLAN_GUIDS) {
        let same: Vec<&Value> = plans.iter().filter(|p| p["name"] == *name).collect();
        let Some(stays) = same.iter().find(|p| id(p) == own).or(same.iter().find(|p| p["active"] == json!(true))).or(same.first()) else { continue };
        extra.extend(same.iter().filter(|p| id(p) != id(stays)).map(|p| (id(p), id(stays))));
    }
    extra
}

/// Before build 3 an apply on a Windows that is not English made copies of our plan and of Ultimate Performance.
/// Only a PC with such copies is changed. A copy of Ultimate Performance goes only when nobody changed it and it is not in use.
fn remove_extra_plans() {
    if preview_mode() || !rx_os() || !is_admin() {
        return;
    }
    let plans = list_power_plans();
    let extra = extra_plans(&plans);
    if extra.is_empty() {
        return;
    }
    let powercfg = |command: &str, id: &str| run_process("powercfg.exe", &[command.to_string(), id.to_string()]);
    for (copy, stays) in &extra {
        let active = plans.iter().any(|p| p["active"] == json!(true) && p["id"].as_str().is_some_and(|i| i.eq_ignore_ascii_case(copy)));
        if !active || powercfg("/setactive", stays).0 == 0 {
            powercfg("/delete", copy);
        }
    }
    const ULTIMATE: &str = "e9a42b02-d5df-448d-aa00-03f14749eb61";
    // The first line has the GUID of the plan, the rest are its settings.
    let settings = |id: &str| {
        let (code, out, _) = powercfg("/qh", id);
        (code == 0).then(|| out.lines().skip(1).collect::<Vec<_>>().join("\n")).filter(|text| !text.trim().is_empty())
    };
    let Some(original) = settings(ULTIMATE) else { return };
    let schemes = winreg::RegKey::predef(winreg::enums::HKEY_LOCAL_MACHINE).open_subkey(r"SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes");
    for plan in list_power_plans().iter().filter(|p| p["active"] != json!(true)) {
        let id = plan["id"].as_str().unwrap_or_default();
        let name: String = schemes.as_ref().ok().and_then(|k| k.open_subkey(id).ok()).and_then(|k| k.get_value("FriendlyName").ok()).unwrap_or_default();
        if !id.eq_ignore_ascii_case(ULTIMATE) && name.contains("powrprof.dll,-19,") && settings(id).as_ref() == Some(&original) {
            powercfg("/delete", id);
        }
    }
}

struct Saved {
    options: Value,
    profile: Option<String>,
    applied_at: Value,
    /// The app was updated and has other tweaks than the ones that were applied last.
    new_tweaks: bool,
    /// The user took everything back with "Revert changes". The setup is still done.
    reverted: bool,
}

/// What the user chose earlier: from memory in preview mode, else from the Config folder.
fn saved_setup(root: &Path) -> Saved {
    if preview_mode() {
        return Saved {
            options: PREVIEW_OPTIONS.lock().ok().and_then(|o| o.clone()).unwrap_or_else(default_options),
            profile: PREVIEW_APPLIED.lock().ok().and_then(|a| a.clone()),
            applied_at: json!(PREVIEW_APPLIED_AT.lock().ok().and_then(|a| a.clone())),
            new_tweaks: selfupdate::PREVIEW.load(Ordering::Relaxed) == 2,
            reverted: false,
        };
    }
    let config = root.join("Config");
    let setup = read_json(&config.join("setup.json")).unwrap_or(Value::Null);
    let profile = setup["profile"].as_str().filter(|p| PROFILES.contains(p)).map(String::from);
    let reverted = setup["reverted"] == json!(true);
    Saved {
        reverted,
        new_tweaks: !reverted && profile.is_some() && rx_os() && setup["tweaks"].as_str() != Some(selfupdate::tweaks_id(root).as_str()),
        options: normalize_options(&read_json(&config.join("options.json")).unwrap_or_else(default_options)),
        profile,
        applied_at: setup["appliedAt"].clone(),
    }
}

/// The app was updated and the steps after the update (Windows updates, new tweaks) are not finished yet.
/// The first test versions saved no version, so a missing one counts as older.
fn app_updated(root: &Path) -> bool {
    if preview_mode() {
        return selfupdate::PREVIEW.load(Ordering::Relaxed) == 2;
    }
    rx_os() && read_json(&root.join("Config").join("setup.json")).is_some_and(|s| s["profile"].is_string() && s["reverted"] != json!(true) && (s["version"] != json!(VERSION) || s["build"] != json!(build_number())))
}

/// Everything the first screen needs. Runs no PowerShell, so the window can open at once.
fn build_boot(root: &Path) -> Value {
    let saved = saved_setup(root);
    let plan = if preview_mode() { None } else { read_json(&root.join("Config").join("state-cache.json")).filter(|c| c["version"] == json!(VERSION)) };
    json!({
        "rxOs": rx_os(), "ownPc": own_pc(), "windowsName": windows_name(),
        "copiedOs": copied_os(),
        "setupApps": store::setup_apps(root),
        "setupDone": saved.profile.is_some(),
        "setupResume": manager::resume_round(root), "setupStep": manager::setup_step(root),
        "newTweaks": saved.new_tweaks,
        "appUpdated": app_updated(root),
        "appliedProfile": saved.profile.filter(|_| !saved.reverted),
        "appliedAt": saved.applied_at,
        "config": saved.options,
        "plan": plan.map(|c| c["plan"].clone()).unwrap_or(Value::Null),
        "powerPlans": if preview_mode() { preview_power_plans() } else { list_power_plans() },
        "baseDir": root.to_string_lossy(),
        "logDir": root.join("Logs").to_string_lossy(),
        "version": shown_version(),
        "elevated": preview_mode() || is_admin(),
        "previewMode": preview_mode()
    })
}

/// "Windows 11 Pro 26H2" for the start page. The registry of Windows 11 still says "Windows 10", so the build decides.
fn windows_name() -> String {
    let Ok(key) = winreg::RegKey::predef(winreg::enums::HKEY_LOCAL_MACHINE).open_subkey(r"SOFTWARE\Microsoft\Windows NT\CurrentVersion") else { return String::new() };
    let text = |name: &str| key.get_value::<String, _>(name).unwrap_or_default();
    windows_label(&text("ProductName"), text("CurrentBuildNumber").parse().unwrap_or(0), &text("DisplayVersion"))
}

fn windows_label(product: &str, build: u32, version: &str) -> String {
    let name = if build >= 22000 { product.replacen("Windows 10", "Windows 11", 1) } else { product.to_string() };
    format!("{name} {version}").trim().to_string()
}

fn build_state(root: &Path) -> Result<Value, String> {
    if preview_mode() {
        let options = saved_setup(root).options;
        let applied = PREVIEW_APPLIED.lock().ok().and_then(|a| a.clone());
        let applied_at = PREVIEW_APPLIED_AT.lock().ok().and_then(|a| a.clone());
        let plan = preview_plan_for(root, applied.as_deref().unwrap_or("Auto"), &options)?;
        return Ok(json!({
            "rxOs": rx_os(), "ownPc": own_pc(), "windowsName": windows_name(),
            "copiedOs": copied_os(),
        "setupApps": store::setup_apps(root),
            "setupDone": applied.is_some(),
            "setupResume": 0, "setupStep": Value::Null,
            "newTweaks": saved_setup(root).new_tweaks,
            "appUpdated": app_updated(root),
            "appliedProfile": applied,
            "appliedAt": applied_at,
            "config": options,
            "plan": plan,
            "powerPlans": preview_power_plans(),
            "baseDir": root.to_string_lossy(),
            "logDir": root.join("Logs").to_string_lossy(),
            "version": shown_version(),
            "elevated": true,
            "previewMode": true
        }));
    }
    let saved = saved_setup(root);
    let plan = host_plan(root, saved.profile.as_deref().unwrap_or("Auto"), &saved.options)?;
    if saved.profile.is_some() {
        // Shown at the next start while the plan is read again.
        let _ = write_json(&root.join("Config").join("state-cache.json"), &json!({ "version": VERSION, "plan": plan }));
    }
    Ok(json!({
        "rxOs": rx_os(), "ownPc": own_pc(), "windowsName": windows_name(),
        "copiedOs": copied_os(),
        "setupApps": store::setup_apps(root),
        "setupDone": saved.profile.is_some(),
        "setupResume": manager::resume_round(root), "setupStep": manager::setup_step(root),
        "newTweaks": saved.new_tweaks,
        "appUpdated": app_updated(root),
        "appliedProfile": saved.profile.filter(|_| !saved.reverted),
        "appliedAt": saved.applied_at,
        "config": saved.options,
        "plan": plan,
        "powerPlans": list_power_plans(),
        "baseDir": root.to_string_lossy(),
        "logDir": root.join("Logs").to_string_lossy(),
        "version": shown_version(),
        "elevated": is_admin(),
        "previewMode": false
    }))
}

/// Windows options with the value Windows uses now.
fn read_options(root: &Path) -> Result<Value, String> {
    let options = saved_setup(root).options;
    let report = read_report(root, &options)?;
    Ok(report["WindowsOptions"].clone())
}

fn read_report(root: &Path, options: &Value) -> Result<Value, String> {
    run_options_mode(root, &["-OptionsReport"], options, "options-report.json")
}

/// How every option looked the last time. A profile apply deletes it.
fn seen_file(root: &Path) -> PathBuf {
    root.join("Config").join("options-seen.json")
}

/// The options that the user changed in Windows itself since the last look.
/// After a new Windows version nothing counts: Windows can reset settings by itself then.
/// A value with a warning (less safe) is never taken over. That needs a choice in the app.
fn changed_in_windows(seen: &Value, report: &Value) -> Vec<(String, Value)> {
    if seen["build"] != report["Build"] {
        return Vec::new();
    }
    let has_text = |v: &Value| v.as_str().is_some_and(|t| !t.is_empty());
    let mut found = Vec::new();
    for option in report["WindowsOptions"].as_array().into_iter().flatten() {
        let (Some(key), current) = (option["Key"].as_str(), &option["Current"]) else { continue };
        let Some(before) = seen["values"].get(key) else { continue };
        if current.is_null() || before == current {
            continue;
        }
        let choice = option["Choices"].as_array().and_then(|list| list.iter().find(|c| c["Value"] == *current));
        let warned = (current.as_bool() == Some(option["WarnOn"] == json!(true)) && has_text(&option["Warning"])) || choice.is_some_and(|c| has_text(&c["Warning"]));
        if !warned {
            found.push((key.to_string(), current.clone()));
        }
    }
    found
}

fn seen_values(report: &Value) -> Value {
    let values: serde_json::Map<String, Value> =
        report["WindowsOptions"].as_array().into_iter().flatten().filter_map(|o| Some((o["Key"].as_str()?.to_string(), o["Current"].clone()))).collect();
    json!({ "build": report["Build"], "values": values })
}

/// The live options and the saved choices. Changes made in Windows are saved as choices, so the next apply keeps them.
fn live_options(root: &Path) -> Result<Value, String> {
    let _turn = OPTIONS_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let saved = saved_setup(root);
    let mut options = saved.options;
    let report = read_report(root, &options)?;
    live::watch(&report);
    if !preview_mode() && rx_os() && is_admin() && saved.profile.is_some() {
        let file = seen_file(root);
        let changes = read_json(&file).map(|seen| changed_in_windows(&seen, &report)).unwrap_or_default();
        if !changes.is_empty() {
            for (key, value) in changes {
                options["windows"][key.as_str()] = value;
            }
            options = normalize_options(&options);
            write_json(&root.join("Config").join("options.json"), &options)?;
        }
        write_json(&file, &seen_values(&report))?;
    }
    Ok(json!({ "options": report["WindowsOptions"], "config": options }))
}

/// Installs a Raspberry X power plan and turns it on, without applying a profile.
fn install_power_plan_blocking(root: &Path, key: &str) -> Result<Value, String> {
    if !PROFILES.contains(&key) || key == "Auto" {
        return Ok(fail("Unknown power plan."));
    }
    if !rx_os() {
        return Ok(fail(NOT_RX_OS));
    }
    if preview_mode() {
        preview_install_plan(key);
        return Ok(json!({ "ok": true, "powerPlans": preview_power_plans() }));
    }
    if !is_admin() {
        return Ok(fail("Administrator rights are required to install a power plan."));
    }
    let result = run_options_mode(root, &["-InstallPowerPlan", key], &json!({}), "power-result.json")?;
    if result["Ok"] != json!(true) {
        return Ok(fail("Windows did not accept this power plan."));
    }
    Ok(json!({ "ok": true, "powerPlans": list_power_plans() }))
}

/// Run one of the fast option modes of Tweaker.ps1 and return its JSON file.
fn run_options_mode(root: &Path, mode: &[&str], options: &Value, file: &str) -> Result<Value, String> {
    let quick = match mode {
        ["-ApplyOptions"] => Some("apply"),
        ["-OptionsReport"] => Some("report"),
        _ => None,
    };
    if let Some(answer) = quick.and_then(|command| optionhost::ask(root, command, options, file)) {
        return answer.map_err(|e| format!("The tweaker could not read or change Windows options. {e}"));
    }
    let scratch = unique_temp_dir("options");
    let options_file = scratch.join("options.json");
    write_json(&options_file, options)?;
    let mut args: Vec<String> = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File"].map(String::from).to_vec();
    args.push(root.join("Tweaker.ps1").to_string_lossy().to_string());
    args.extend(mode.iter().map(|m| m.to_string()));
    if preview_mode() {
        args.push("-DryRun".into());
    }
    for (name, value) in [("-LogRoot", &scratch), ("-OptionsFile", &options_file), ("-ConfigRoot", &scratch)] {
        args.push(name.into());
        args.push(value.to_string_lossy().to_string());
    }
    let (code, out, err) = run_process("powershell.exe", &args);
    let result = read_json(&scratch.join(file));
    let _ = fs::remove_dir_all(&scratch);
    match result {
        Some(value) if code == 0 => Ok(value),
        _ => Err(format!("The tweaker could not read or change Windows options. {}", tail(&format!("{} {}", out, err), 400))),
    }
}

/// Apply changed Windows options at once and save them for later profile applies.
fn set_options_blocking(root: &Path, values: &serde_json::Map<String, Value>) -> Result<Value, String> {
    if !rx_os() {
        return Ok(fail(NOT_RX_OS));
    }
    let _turn = OPTIONS_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let mut options = saved_setup(root).options;
    let keys: Vec<String> = values.keys().cloned().collect();
    for (key, value) in values {
        options["windows"][key] = value.clone();
    }
    let options = normalize_options(&options);
    if preview_mode() {
        if let Ok(mut slot) = PREVIEW_OPTIONS.lock() {
            *slot = Some(options.clone());
        }
        return Ok(json!({ "ok": true, "config": options }));
    }
    if !is_admin() {
        return Ok(fail("Administrator rights are required to change this setting. Open Raspberry X Manager again and accept the Windows prompt."));
    }
    if values.get("win|defender") == Some(&json!(false)) && manager::protection()["tamper"] == json!(true) {
        return Ok(fail("Turn off Tamper Protection in Windows Security first."));
    }
    let _own = live::own_change();
    let mut request = options.clone();
    request["apply"] = json!(keys);
    let result = run_options_mode(root, &["-ApplyOptions"], &request, "options-result.json")?;
    if result["RegistryFailed"].as_i64().unwrap_or(0) > 0 {
        return Ok(fail("Windows blocked this change. The setting was not saved."));
    }
    // A window that does not answer must not hold up the switch.
    let entries = result["OptionRegistry"].as_array().cloned().unwrap_or_default();
    std::thread::spawn(move || shell::announce(&keys, &entries));
    write_json(&root.join("Config").join("options.json"), &options)?;
    if let Some(mut seen) = read_json(&seen_file(root)) {
        for (key, value) in values {
            seen["values"][key.as_str()] = value.clone();
        }
        let _ = write_json(&seen_file(root), &seen);
    }
    Ok(json!({ "ok": true, "config": options, "restart": result["Restart"] == json!(true) }))
}

/// Writes the values from before Raspberry X back. Removed apps and the app itself stay as they are.
pub(crate) fn revert_changes(root: &Path) -> Value {
    if preview_mode() {
        std::thread::sleep(std::time::Duration::from_millis(900));
        if let Ok(mut slot) = PREVIEW_OPTIONS.lock() {
            *slot = Some(default_options());
        }
        if let Ok(mut slot) = PREVIEW_APPLIED.lock() {
            *slot = None;
        }
        return json!({ "ok": true, "restart": true });
    }
    let _turn = OPTIONS_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    live::PAUSED.store(true, Ordering::SeqCst);
    let mut options = saved_setup(root).options;
    let done = run_options_mode(root, &["-Revert"], &options, "revert-result.json");
    live::PAUSED.store(false, Ordering::SeqCst);
    let result = match done {
        Ok(result) => result,
        Err(message) => return fail(&message),
    };
    options["windows"] = json!({});
    let config = root.join("Config");
    let _ = write_json(&config.join("options.json"), &options);
    let _ = fs::remove_file(seen_file(root));
    let _ = fs::remove_file(config.join("state-cache.json"));
    tweakcheck::forget(root);
    if let Some(mut setup) = read_json(&config.join("setup.json")) {
        setup["reverted"] = json!(true);
        let _ = write_json(&config.join("setup.json"), &setup);
    }
    let failed = result["Failed"].as_array().map_or(0, Vec::len);
    if failed > 0 {
        return fail(&format!("{failed} values could not be written back. Everything else is reverted. Restart the PC and try again."));
    }
    json!({ "ok": true, "restart": true })
}

fn preview_plan_blocking(
    root: &Path,
    profile: &str,
    remove_edge: bool,
    disabled: &[String],
    windows: &Value,
) -> Result<Value, String> {
    if !PROFILES.contains(&profile) {
        return Err(format!("Unknown profile: {}", profile));
    }
    let options = normalize_options(&json!({
        "removeEdge": remove_edge,
        "disabled": clean_list(disabled),
        "windows": windows
    }));
    if preview_mode() {
        return preview_plan_for(root, profile, &options);
    }
    host_plan(root, profile, &options)
}

/// An apply goes on without the app when the app closes or crashes. A new one waits for its end, else both change the same things.
/// The lock belongs to `Enter-OnlyRun` in `Tweaker.ps1`. False: the other one is still not finished.
fn wait_for_other_run() -> bool {
    use windows_sys::Win32::Foundation::{CloseHandle, WAIT_TIMEOUT};
    use windows_sys::Win32::System::Threading::{CreateMutexW, ReleaseMutex, WaitForSingleObject};
    let name: Vec<u16> = "Global\\RaspberryXTweaker\0".encode_utf16().collect();
    unsafe {
        let lock = CreateMutexW(std::ptr::null(), 0, name.as_ptr());
        if lock.is_null() {
            return true;
        }
        let free = WaitForSingleObject(lock, 20 * 60 * 1000) != WAIT_TIMEOUT;
        if free {
            ReleaseMutex(lock);
        }
        CloseHandle(lock);
        free
    }
}

fn apply_profile_blocking(
    root: &Path,
    profile: &str,
    remove_edge: bool,
    disabled: &[String],
    windows: &Value,
    after_update: bool,
) -> Result<Value, String> {
    if !PROFILES.contains(&profile) {
        return Err(format!("Unknown profile: {}", profile));
    }
    if !rx_os() {
        return Err(NOT_RX_OS.into());
    }
    if preview_mode() {
        // Simulate a complete apply in memory only. No file, registry, app, power plan or wallpaper changes.
        let options = normalize_options(&json!({
            "removeEdge": remove_edge,
            "disabled": clean_list(disabled),
            "windows": windows
        }));
        let mut result = preview_plan_for(root, profile, &options)?;
        let reg_n = result.get("Registry").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
        let opt_n = result.get("OptionRegistry").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
        let svc_n = result.get("Services").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
        let task_n = result.get("Tasks").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
        let app_n = result.get("AppList").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
        let timestamp = result.get("Timestamp").cloned().unwrap_or(Value::Null);
        if let Ok(mut slot) = PREVIEW_OPTIONS.lock() {
            *slot = Some(options);
        }
        if let Ok(mut slot) = PREVIEW_APPLIED.lock() {
            *slot = Some(profile.to_string());
        }
        if let Ok(mut slot) = PREVIEW_APPLIED_AT.lock() {
            *slot = Some(timestamp.as_str().unwrap_or("").to_string());
        }
        let _ = selfupdate::PREVIEW.compare_exchange(2, 3, Ordering::Relaxed, Ordering::Relaxed);
        if !after_update {
            preview_install_plan(profile);
        }
        if let Some(obj) = result.as_object_mut() {
            obj.insert("DryRun".to_string(), json!(false));
            if let Some(counts) = obj.get_mut("Counts").and_then(|c| c.as_object_mut()) {
                counts.insert("RegistryApplied".to_string(), json!(reg_n + opt_n));
                counts.insert("RegistryFailed".to_string(), json!(0));
                counts.insert("ServicesChanged".to_string(), json!(svc_n));
                counts.insert("TasksDisabled".to_string(), json!(task_n));
                counts.insert("AppsRemovedProvisioned".to_string(), json!(app_n));
                counts.insert("AppsFailed".to_string(), json!(0));
                counts.insert("OptionRegistryApplied".to_string(), json!(opt_n));
            }
        }
        return Ok(json!({ "ok": true, "exitCode": 0, "result": result }));
    }
    if !is_admin() {
        return Ok(json!({
            "ok": false,
            "exitCode": -1,
            "message": "Administrator rights are required. Close Raspberry X Manager, open it again and accept the Windows UAC prompt."
        }));
    }
    let tweaker = root.join("Tweaker.ps1");
    if !tweaker.is_file() {
        return Err(format!("Tweaker.ps1 was not found next to the app: {}", tweaker.display()));
    }
    let config_dir = root.join("Config");
    let log_dir = root.join("Logs");
    fs::create_dir_all(&config_dir).map_err(|e| format!("Could not create config folder: {}", e))?;
    fs::create_dir_all(&log_dir).map_err(|e| format!("Could not create log folder: {}", e))?;
    let _turn = OPTIONS_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    if !wait_for_other_run() {
        return Ok(json!({ "ok": false, "exitCode": -1, "message": "The tweaks are still being applied from before. Restart your PC and try again." }));
    }
    // The apply changes settings itself. They are not choices of the user.
    let _ = fs::remove_file(seen_file(root));
    tweakcheck::forget(root);
    // Remove results of earlier runs first, so a failed or unelevated run can never look like a success.
    let result_path = log_dir.join("result.json");
    let _ = fs::remove_file(&result_path);
    let _ = fs::remove_file(log_dir.join("tweaks-last-run.json"));
    let disabled_clean = clean_list(disabled);
    let options = normalize_options(&json!({
        "removeEdge": remove_edge,
        "disabled": disabled_clean,
        "windows": windows
    }));
    let options_file = config_dir.join("options.json");
    write_json(&options_file, &options)?;

    let mut args: Vec<String> = vec![
        "-NoProfile".into(),
        "-ExecutionPolicy".into(),
        "Bypass".into(),
        "-File".into(),
        tweaker.to_string_lossy().to_string(),
        "-Profile".into(),
        profile.to_string(),
        "-UnattendedApply".into(),
        "-NonInteractive".into(),
        "-NoReboot".into(),
        "-LogRoot".into(),
        log_dir.to_string_lossy().to_string(),
        "-OptionsFile".into(),
        options_file.to_string_lossy().to_string(),
        "-ConfigRoot".into(),
        config_dir.to_string_lossy().to_string(),
    ];
    if after_update {
        // The user keeps the apps, the power plan, the wallpaper and the Start pins of today.
        args.push("-AfterUpdate".into());
    }
    let (code, stdout, stderr) = run_process("powershell.exe", &args);
    if let Ok(mut slot) = PLANS.lock() {
        *slot = None;
    }
    if code != 0 {
        return Ok(json!({
            "ok": false,
            "exitCode": code,
            "message": tail(&format!("{}\n{}", stdout, stderr), 900)
        }));
    }
    let result = read_json(&result_path)
        .ok_or_else(|| "Tweaker finished but result.json is missing. The apply did not run with administrator rights.".to_string())?;
    if result.get("DryRun").and_then(|v| v.as_bool()) != Some(false)
        || result.get("SelectedProfile").and_then(|v| v.as_str()) != Some(profile)
    {
        return Err("Tweaker result is not a real apply result for the selected profile.".to_string());
    }
    let setup = json!({
        "profile": profile,
        "tweaks": selfupdate::tweaks_id(root),
        "version": VERSION,
        "build": build_number(),
        "appliedAt": result.get("Timestamp").cloned().unwrap_or(Value::Null),
        "powerPlan": result.get("PowerPlan").cloned().unwrap_or(Value::Null),
        "removeEdge": remove_edge,
        "disabledCount": disabled_clean.len(),
        "windows": options.get("windows").cloned().unwrap_or_else(|| json!({}))
    });
    write_json(&config_dir.join("setup.json"), &setup)?;
    if own_pc() || setuplock::is_locked() {
        setuplock::unlock();
        manager::forget_resume(root);
        manager::forget_setup_step(root);
        // The task no longer starts at the sign-in.
        std::thread::spawn(launch::keep_ready);
    }
    let base = root.to_path_buf();
    std::thread::spawn(move || {
        tweakcheck::after_apply(&base);
    });
    Ok(json!({ "ok": true, "exitCode": 0, "result": result }))
}

/// Run slow work outside the window thread, so the page never freezes.
async fn background<T: Send + 'static>(work: impl FnOnce(PathBuf) -> T + Send + 'static) -> Result<T, String> {
    let root = app_root();
    tauri::async_runtime::spawn_blocking(move || work(root)).await.map_err(|e| e.to_string())
}

/// Moves the window with the mouse. Only while the button is still down, else Windows would keep the window on the mouse.
#[tauri::command]
fn drag_window(window: tauri::WebviewWindow) {
    use windows_sys::Win32::UI::Input::KeyboardAndMouse::{GetAsyncKeyState, VK_LBUTTON, VK_RBUTTON};
    use windows_sys::Win32::UI::WindowsAndMessaging::{GetSystemMetrics, SM_SWAPBUTTON};
    // GetAsyncKeyState reads the real buttons, also when the user swapped them.
    let button = if unsafe { GetSystemMetrics(SM_SWAPBUTTON) } != 0 { VK_RBUTTON } else { VK_LBUTTON };
    if unsafe { GetAsyncKeyState(button as i32) } < 0 {
        let _ = window.start_dragging();
    }
}

#[tauri::command]
async fn get_boot() -> Result<Value, String> {
    background(|root| build_boot(&root)).await
}

#[tauri::command]
async fn get_options() -> Result<Value, String> {
    background(|root| live_options(&root)).await?
}

#[tauri::command]
async fn set_options(values: serde_json::Map<String, Value>) -> Result<Value, String> {
    background(move |root| set_options_blocking(&root, &values)).await?
}

#[tauri::command]
async fn get_protection() -> Result<Value, String> {
    background(|_| manager::protection()).await
}

#[tauri::command]
fn open_windows_security() -> Value {
    manager::open_windows_security()
}

#[tauri::command]
async fn update_store_apps() -> Result<Value, String> {
    background(|_| manager::update_store_apps()).await
}

#[tauri::command]
async fn setup_restart() -> Result<Value, String> {
    background(|root| manager::restart_and_resume(&root)).await
}

/// The setup waits for Windows updates. Windows can restart at any time now, so the app opens again after the sign-in.
#[tauri::command]
async fn setup_watch() -> Result<Value, String> {
    background(|root| manager::resume_later(&root)).await
}

/// The setup goes on at this step after a restart or a crash.
#[tauri::command]
async fn save_setup_step(step: String, profile: Option<String>) -> Result<Value, String> {
    background(move |root| manager::save_setup_step(&root, &step, profile.as_deref())).await
}

#[tauri::command]
async fn setup_ready() -> Result<Value, String> {
    background(|root| {
        manager::forget_resume(&root);
        // The profile is still missing, so the setup opens again after the next sign-in too.
        if setuplock::is_locked() {
            let _ = manager::open_after_restart();
        }
        ok()
    })
    .await
}

/// The steps after an update of the app are finished. The app does not show them again.
#[tauri::command]
async fn finish_app_update() -> Result<Value, String> {
    background(|root| {
        if preview_mode() {
            let _ = selfupdate::PREVIEW.compare_exchange(2, 3, Ordering::Relaxed, Ordering::Relaxed);
            return ok();
        }
        let file = root.join("Config").join("setup.json");
        if let Some(mut setup) = read_json(&file) {
            setup["version"] = json!(VERSION);
            setup["build"] = json!(build_number());
            let _ = write_json(&file, &setup);
        }
        ok()
    })
    .await
}

#[tauri::command]
async fn check_tweaks() -> Result<Value, String> {
    background(|root| tweakcheck::check(&root)).await?
}

#[tauri::command]
async fn repair_tweaks(keys: Vec<String>) -> Result<Value, String> {
    background(move |root| tweakcheck::repair(&root, &keys)).await?
}

#[tauri::command]
async fn keep_tweaks() -> Result<Value, String> {
    background(|root| tweakcheck::keep(&root)).await
}

#[tauri::command]
async fn pick_iso(window: WebviewWindow) -> Result<Value, String> {
    background(move |_| {
        // The page shows the name while the file is checked.
        let checking = |name: &str| {
            let _ = window.emit("iso-checking", name);
        };
        if preview_mode() {
            checking("Win11_English_x64.iso");
            std::thread::sleep(std::time::Duration::from_secs(2));
            return manager::preview_iso();
        }
        let mut dialog = window.dialog().file().set_parent(&window).set_title("Choose the Windows 11 ISO from Microsoft").add_filter("ISO", &["iso"]);
        if let Ok(downloads) = window.app_handle().path().download_dir() {
            dialog = dialog.set_directory(downloads);
        }
        match dialog.blocking_pick_file().and_then(|f| f.into_path().ok()) {
            Some(path) => {
                checking(&path.file_name().unwrap_or_default().to_string_lossy());
                manager::inspect_iso(&path)
            }
            None => json!({ "ok": true, "path": "" }),
        }
    })
    .await
}

/// The page asks again and again while it waits for a Windows ISO. `seen` holds the files that it already tried.
#[tauri::command]
async fn find_iso(window: WebviewWindow, seen: Vec<String>) -> Result<Value, String> {
    background(move |_| {
        let info = manager::find_iso(window.app_handle().path().download_dir().ok(), &seen, |name| {
            let _ = window.emit("iso-checking", name);
        });
        // The user is usually still in the browser: the taskbar button blinks.
        if info["path"] != json!("") && !window.is_focused().unwrap_or(true) {
            let _ = window.request_user_attention(Some(tauri::UserAttentionType::Informational));
        }
        info
    })
    .await
}

#[tauri::command]
async fn make_iso(window: WebviewWindow, source: String, drivers: bool, choices: Value) -> Result<Value, String> {
    background(move |_| {
        let picked = if preview_mode() {
            Some(PathBuf::from(r"C:\Users\Preview\Downloads\RaspberryX-OS.iso"))
        } else {
            window.dialog().file().set_parent(&window).set_title("Save the new ISO").set_file_name("RaspberryX-OS.iso").add_filter("ISO", &["iso"]).blocking_save_file().and_then(|f| f.into_path().ok())
        };
        match picked {
            Some(path) => manager::make_iso(window.app_handle(), &source, drivers, &choices, &path),
            None => json!({ "ok": true, "path": "" }),
        }
    })
    .await
}

/// "Install on this PC": what is on this PC. Read only.
#[tauri::command]
async fn check_this_pc() -> Result<Value, String> {
    background(|_| thispc::check()).await
}

/// Puts the app on this PC. Its setup applies the tweaks later.
#[tauri::command]
async fn tune_this_pc(app: tauri::AppHandle, choices: Value) -> Result<Value, String> {
    background(move |_| thispc::install(&app, &choices)).await
}

/// Time zone, keyboard and browsers for the ISO steps. Read only.
#[tauri::command]
async fn iso_defaults() -> Result<Value, String> {
    background(|_| system::iso_defaults()).await
}

/// A folder of the user that is on the desktop of the new Windows.
#[tauri::command]
async fn pick_files(window: WebviewWindow) -> Result<Value, String> {
    background(move |_| {
        if preview_mode() {
            return json!({ "ok": true, "path": r"C:\Users\Preview\Documents\My installers", "sizeMb": 740 });
        }
        match parts::start_in(window.dialog().file(), window.app_handle().path().document_dir().ok()).set_parent(&window).set_title("Choose the folder for your desktop").blocking_pick_folder().and_then(|f| f.into_path().ok()) {
            Some(path) => manager::check_files(&path),
            None => json!({ "ok": true, "path": "" }),
        }
    })
    .await
}

/// An ISO that was made here before, for the USB stick.
#[tauri::command]
async fn pick_made_iso(window: WebviewWindow) -> Result<Value, String> {
    background(move |_| {
        if preview_mode() {
            return json!({ "ok": true, "path": r"C:\Users\Preview\Downloads\RaspberryX-OS.iso" });
        }
        let picked = parts::start_in(window.dialog().file(), window.app_handle().path().download_dir().ok()).set_parent(&window).set_title("Choose your Raspberry X OS ISO").add_filter("ISO", &["iso"]).blocking_pick_file().and_then(|f| f.into_path().ok());
        json!({ "ok": true, "path": picked.map(|p| p.to_string_lossy().into_owned()).unwrap_or_default() })
    })
    .await
}

#[tauri::command]
async fn check_made_iso(path: String) -> Result<Value, String> {
    background(move |_| manager::check_made_iso(&path)).await
}

#[tauri::command]
async fn usb_sticks() -> Result<Value, String> {
    background(|_| manager::usb_sticks()).await
}

#[tauri::command]
async fn write_usb(app: tauri::AppHandle, iso: String, disk: u32, id: String, size: u64) -> Result<Value, String> {
    background(move |_| manager::write_usb(&app, &iso, disk, &id, size)).await
}

#[tauri::command]
async fn stop_iso() -> Result<Value, String> {
    background(|_| manager::stop_iso()).await
}

#[tauri::command]
fn show_iso() -> Value {
    manager::show_iso()
}

#[tauri::command]
async fn install_power_plan(key: String) -> Result<Value, String> {
    background(move |root| install_power_plan_blocking(&root, &key)).await?
}

#[tauri::command]
async fn get_system(section: String) -> Result<Value, String> {
    background(move |_| match section.as_str() {
        "store" => Ok(store::read()),
        "startMenu" => Ok(bar::apps()),
        "notices" => Ok(gadgets::notices()),
        "bios" => manager::bios(),
        _ => net::read(&section).map_or_else(|| system::read(&section), Ok),
    })
    .await?
}

#[tauri::command]
async fn set_display_mode(device: String, width: u32, height: u32, hz: u32, keep: bool) -> Result<Value, String> {
    background(move |_| system::set_display_mode(&device, width, height, hz, keep)).await
}

#[tauri::command]
async fn set_sound_device(input: bool, id: String) -> Result<Value, String> {
    background(move |_| system::set_sound_device(input, &id)).await
}

#[tauri::command]
async fn project_display(mode: String) -> Result<Value, String> {
    background(move |_| system::project(&mode)).await
}

#[tauri::command]
async fn wifi_scan() -> Result<Value, String> {
    background(move |_| net::wifi_scan()).await
}

#[tauri::command]
async fn wifi_radio(on: bool) -> Result<Value, String> {
    background(move |_| net::wifi_radio(on)).await
}

#[tauri::command]
async fn wifi_connect(ssid: String, password: String) -> Result<Value, String> {
    background(move |_| net::wifi_connect(&ssid, &password)).await
}

#[tauri::command]
async fn wifi_disconnect() -> Result<Value, String> {
    background(move |_| net::wifi_disconnect()).await
}

#[tauri::command]
async fn wifi_forget(ssid: String) -> Result<Value, String> {
    background(move |_| net::wifi_forget(&ssid)).await
}

#[tauri::command]
async fn bluetooth_search() -> Result<Value, String> {
    background(move |_| net::bluetooth_search()).await
}

#[tauri::command]
async fn bluetooth_power(on: bool) -> Result<Value, String> {
    background(move |_| net::bluetooth_power(on)).await
}

#[tauri::command]
async fn bluetooth_pair(app: tauri::AppHandle, id: String) -> Result<Value, String> {
    background(move |_| net::bluetooth_pair(&app, &id)).await
}

#[tauri::command]
async fn bluetooth_answer(yes: bool) -> Result<Value, String> {
    background(move |_| net::bluetooth_answer(yes)).await
}

#[tauri::command]
async fn bluetooth_remove(id: String) -> Result<Value, String> {
    background(move |_| net::bluetooth_remove(&id)).await
}

#[tauri::command]
async fn install_app(id: String) -> Result<Value, String> {
    background(move |_| store::install(&id)).await
}

#[tauri::command]
async fn cancel_install(id: String) -> Result<Value, String> {
    background(move |_| store::cancel(&id)).await
}

#[tauri::command]
async fn get_taskbar() -> Result<Value, String> {
    background(move |_| bar::load()).await
}

#[tauri::command]
async fn save_taskbar(config: Value) -> Result<Value, String> {
    background(move |_| bar::save(&config)).await
}

#[tauri::command]
async fn window_area(window: WebviewWindow, parts: Vec<[f64; 4]>) -> Result<Value, String> {
    background(move |_| bar::cut_window(&window, &parts)).await
}

#[tauri::command]
async fn remove_notice(id: Option<u32>) -> Result<Value, String> {
    background(move |_| gadgets::remove_notice(id)).await
}

/// Batteries for the preview on the widgets page.
#[tauri::command]
async fn device_batteries() -> Result<Value, String> {
    background(move |_| json!(gadgets::devices())).await
}

#[tauri::command]
async fn bar_config() -> Result<Value, String> {
    background(move |_| bar::running_config()).await
}

#[tauri::command]
async fn bar_live(parts: Vec<String>) -> Result<Value, String> {
    background(move |_| bar::live(&parts)).await
}

#[tauri::command]
async fn bar_window(id: i64, close: bool) -> Result<Value, String> {
    background(move |_| bar::use_window(id, close)).await
}

#[tauri::command]
async fn bar_action(name: String, value: String) -> Result<Value, String> {
    background(move |_| bar::action(&name, &value)).await
}

#[tauri::command]
async fn app_icon(source: String) -> Result<String, String> {
    background(move |_| bar::icon(&source)).await
}

/// A picture for a taskbar button, as a data URL.
#[tauri::command]
async fn pick_icon(window: WebviewWindow) -> Result<Value, String> {
    background(move |_| {
        let picked = parts::start_in(window.dialog().file(), window.app_handle().path().picture_dir().ok()).set_parent(&window).set_title("Choose an icon").add_filter("Pictures", &["png", "jpg", "jpeg", "ico", "exe"]).blocking_pick_file().and_then(|f| f.into_path().ok());
        let Some(path) = picked else { return json!({ "ok": true, "url": "" }) };
        let url = if is_picture(&path) {
            if fs::metadata(&path).is_ok_and(|m| m.len() > 512 * 1024) {
                return fail("Choose a picture smaller than 512 KB.");
            }
            picture_url(&path)
        } else {
            bar::icon(&path.to_string_lossy())
        };
        if url.is_empty() { fail("This file has no picture that can be used.") } else { json!({ "ok": true, "url": url }) }
    })
    .await
}

#[tauri::command]
async fn revert_display_mode(device: String) -> Result<Value, String> {
    background(move |_| system::revert_display_mode(&device)).await
}

#[tauri::command]
async fn set_sound(input: bool, volume: Option<u32>, muted: Option<bool>) -> Result<Value, String> {
    background(move |_| system::set_sound(input, volume, muted)).await
}

#[tauri::command]
async fn set_power_timeout(name: String, minutes: u32) -> Result<Value, String> {
    background(move |_| system::set_power_timeout(&name, minutes)).await
}

#[tauri::command]
async fn uninstall_app(id: String) -> Result<Value, String> {
    background(move |_| system::uninstall_app(&id)).await
}

#[tauri::command]
async fn set_startup_app(id: String, enabled: bool) -> Result<Value, String> {
    background(move |_| system::set_startup_app(&id, enabled)).await
}

#[tauri::command]
async fn set_time_zone(id: String) -> Result<Value, String> {
    background(move |_| system::set_time_zone(&id)).await
}

#[tauri::command]
async fn rename_pc(name: String) -> Result<Value, String> {
    background(move |_| system::rename_pc(&name)).await
}

/// Settings that were only in the Settings app before. `parts.rs` knows every part and checks the values.
#[tauri::command]
async fn read_part(part: String) -> Result<Value, String> {
    background(move |_| parts::read(&part)).await?
}

#[tauri::command]
async fn change_part(window: WebviewWindow, part: String, action: String, data: Value) -> Result<Value, String> {
    background(move |_| parts::act(&window, &part, &action, &data)).await
}

#[tauri::command]
fn open_settings_page(page: String) -> Value {
    let Some(uri) = system::settings_page_uri(&page) else { return fail("Unknown Windows settings page.") };
    if preview_mode() {
        updates::opened_in_preview(&page);
        return ok();
    }
    open_target(&uri)
}

fn new_explorer() {
    let _ = run_process("taskkill.exe", &["/f".into(), "/im".into(), "explorer.exe".into()]);
    // Windows normally starts Explorer again by itself.
    std::thread::sleep(Duration::from_millis(2500));
    if !shell::taskbar_visible() {
        let _ = Command::new("explorer.exe").spawn();
    }
}

/// Some taskbar options are only read when Explorer starts.
#[tauri::command]
async fn restart_explorer() -> Result<Value, String> {
    background(|_| {
        if preview_mode() {
            return ok();
        }
        new_explorer();
        ok()
    })
    .await
}

fn is_picture(path: &Path) -> bool {
    path.extension().and_then(|e| e.to_str()).is_some_and(|e| ["png", "jpg", "jpeg", "bmp"].contains(&e.to_ascii_lowercase().as_str()))
}

fn base64(data: &[u8]) -> String {
    const SET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(data.len().div_ceil(3) * 4);
    for chunk in data.chunks(3) {
        let n = (chunk[0] as u32) << 16 | (*chunk.get(1).unwrap_or(&0) as u32) << 8 | *chunk.get(2).unwrap_or(&0) as u32;
        for i in 0..4 {
            out.push(if i <= chunk.len() { SET[(n >> (18 - 6 * i)) as usize & 63] as char } else { '=' });
        }
    }
    out
}

/// The picture as a data URL for the wallpaper preview. Empty for very large files.
pub(crate) fn picture_url(path: &Path) -> String {
    let small = fs::metadata(path).is_ok_and(|m| m.len() <= 16 * 1024 * 1024);
    let kind = match path.extension().and_then(|e| e.to_str()).map(|e| e.to_ascii_lowercase()).as_deref() {
        Some("png") => "png",
        Some("bmp") => "bmp",
        _ => "jpeg",
    };
    match fs::read(path) {
        Ok(data) if small && is_picture(path) => format!("data:image/{};base64,{}", kind, base64(&data)),
        _ => String::new(),
    }
}

#[tauri::command]
async fn pick_wallpaper(window: WebviewWindow) -> Result<Value, String> {
    background(move |_| {
        let picked = parts::start_in(window.dialog().file(), window.app_handle().path().picture_dir().ok())
            .set_parent(&window)
            .set_title("Choose a wallpaper")
            .add_filter("Pictures", &["png", "jpg", "jpeg", "bmp"])
            .blocking_pick_file()
            .and_then(|f| f.into_path().ok());
        match picked {
            Some(path) if is_picture(&path) => json!({ "ok": true, "path": path.to_string_lossy(), "url": picture_url(&path) }),
            Some(_) => fail("Choose a PNG, JPG or BMP picture."),
            None => json!({ "ok": true, "path": "", "url": "" }),
        }
    })
    .await
}

/// The saved picture of the user, for the wallpaper preview.
#[tauri::command]
async fn custom_wallpaper() -> Result<String, String> {
    background(|root| saved_setup(&root).options["windows"]["win|backgroundPath"].as_str().map(|p| picture_url(Path::new(p))).unwrap_or_default()).await
}

/// Setup covers the whole screen. Outside preview mode the taskbar and desktop icons are hidden too.
#[tauri::command]
fn set_focus_mode(window: WebviewWindow, on: bool) -> Value {
    let _ = window.set_fullscreen(on);
    if on && !preview_mode() {
        shell::hide_shell();
        setuplock::lock();
    } else {
        setuplock::unlock();
        shell::restore_shell();
    }
    ok()
}

/// The page is drawn. The window stays hidden until now, so there is no empty frame at the start.
pub static PAGE_READY: AtomicBool = AtomicBool::new(false);
#[tauri::command]
fn window_ready(window: WebviewWindow) {
    PAGE_READY.store(true, Ordering::SeqCst);
    let _ = window.show();
    let _ = window.set_focus();
}

#[tauri::command]
async fn windows_update_status() -> Result<Value, String> {
    background(|_| updates::status()).await
}

/// Searches, downloads and installs without the Settings app.
#[tauri::command]
async fn install_windows_updates() -> Result<Value, String> {
    background(|_| updatework::start()).await
}

#[tauri::command]
async fn windows_update_history() -> Result<Value, String> {
    background(|_| updates::history()).await
}

#[tauri::command]
async fn get_state() -> Result<Value, String> {
    let root = app_root();
    tauri::async_runtime::spawn_blocking(move || build_state(&root))
        .await
        .map_err(|e| e.to_string())?
}

#[tauri::command]
async fn preview_plan(profile: String, remove_edge: bool, disabled: Vec<String>, windows: Value) -> Result<Value, String> {
    let root = app_root();
    tauri::async_runtime::spawn_blocking(move || preview_plan_blocking(&root, &profile, remove_edge, &disabled, &windows))
        .await
        .map_err(|e| e.to_string())?
}

#[tauri::command]
async fn apply_profile(profile: String, remove_edge: bool, disabled: Vec<String>, windows: Value, after_update: bool) -> Result<Value, String> {
    let root = app_root();
    live::PAUSED.store(true, Ordering::SeqCst);
    let done = tauri::async_runtime::spawn_blocking(move || apply_profile_blocking(&root, &profile, remove_edge, &disabled, &windows, after_update)).await;
    live::PAUSED.store(false, Ordering::SeqCst);
    done.map_err(|e| e.to_string())?
}

/// `reopen`: at the end of the setup the app opens again and says when protection is still off.
#[tauri::command]
fn restart_pc(reopen: bool) -> Value {
    if preview_mode() {
        return json!({ "ok": true });
    }
    if reopen {
        let _ = manager::open_after_restart();
    }
    updates::restart_windows(10, "Raspberry X Manager restarts Windows in 10 seconds.").map_or_else(|message| fail(&message), |_| ok())
}

/// The setup hides the Start menu, so it has its own power button.
#[tauri::command]
fn setup_power(restart: bool) -> Value {
    if preview_mode() {
        return ok();
    }
    if restart {
        return updates::restart_windows(0, "Raspberry X Manager restarts Windows.").map_or_else(|message| fail(&message), |_| ok());
    }
    let (code, _, err) = run_process("shutdown.exe", &["/s", "/t", "0"].map(String::from));
    if code == 0 { ok() } else { fail(&err) }
}

/// Restarts straight into the BIOS. Windows does this itself (`shutdown /fw`); nothing in the BIOS is changed.
#[tauri::command]
async fn restart_to_bios() -> Result<Value, String> {
    background(|_| {
        if preview_mode() {
            return json!({ "ok": true });
        }
        let args = ["/r", "/fw", "/t", "5"].map(String::from);
        // Windows can answer the first call with an error and accept the second one.
        let ok = (0..2).any(|_| run_process("shutdown.exe", &args).0 == 0);
        json!({ "ok": ok, "message": if ok { "" } else { "Windows cannot open the BIOS on this PC. Restart and press Del, F2 or F10 as soon as the PC starts." } })
    })
    .await
}

#[tauri::command]
fn open_logs() -> Value {
    if preview_mode() {
        return json!({ "ok": true });
    }
    let dir = errorlog::folder();
    let _ = fs::create_dir_all(&dir);
    open_target(&dir.to_string_lossy())
}

/// Open a folder, web page or ms-settings page.
fn open_target(target: &str) -> Value {
    if shell::open_with_explorer(target) { ok() } else { fail("Windows could not open this.") }
}

fn valid_guid(guid: &str) -> bool {
    let parts: Vec<&str> = guid.split('-').collect();
    let lens: Vec<usize> = parts.iter().map(|p| p.len()).collect();
    lens == vec![8, 4, 4, 4, 12]
        && parts
            .iter()
            .all(|p| !p.is_empty() && p.chars().all(|c| c.is_ascii_hexdigit()))
}

fn valid_repo(repo: &str) -> bool {
    let parts: Vec<&str> = repo.split('/').collect();
    parts.len() == 2
        && parts.iter().all(|p| {
            !p.is_empty()
                && !p.starts_with('.')
                && p.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '_' || c == '-')
        })
}

fn update_settings(root: &Path) -> (String, bool) {
    let cfg = read_json(&root.join("Config").join("updates.json"))
        .or_else(|| read_json(&root.join("updates.json")));
    let repo = cfg
        .as_ref()
        .and_then(|c| c.get("githubRepo"))
        .and_then(|v| v.as_str())
        .map(|s| s.trim().to_string())
        .filter(|s| valid_repo(s))
        .unwrap_or_else(|| DEFAULT_UPDATE_REPO.to_string());
    let check = cfg
        .as_ref()
        .and_then(|c| c.get("checkUpdates"))
        .and_then(|v| v.as_bool())
        .unwrap_or(true);
    (repo, check)
}

fn release_url(repo: &str) -> String {
    format!("https://github.com/{}/releases/latest", repo)
}

fn parse_version(text: &str) -> Option<(u32, u32, u32)> {
    let clean = text.trim().trim_start_matches(['v', 'V']);
    let clean = clean.split(['-', '+']).next()?;
    let mut it = clean.split('.');
    let major: u32 = it.next()?.parse().ok()?;
    let minor: u32 = it.next().unwrap_or("0").parse().ok()?;
    let patch: u32 = it.next().unwrap_or("0").parse().ok()?;
    if it.next().is_some() {
        return None;
    }
    Some((major, minor, patch))
}

/// A higher version, or the same version with a higher build. The text of the release names its build: `<!-- rx-build: 2 -->`.
/// Without it, only the version counts.
fn is_newer(latest: &str, build: u64) -> bool {
    match (parse_version(latest), parse_version(VERSION)) {
        (Some(l), Some(c)) => l > c || (l == c && build > build_number()),
        _ => false,
    }
}

fn check_update_blocking(root: &Path, force: bool) -> Result<Value, String> {
    let (repo, enabled) = update_settings(root);
    let url = release_url(&repo);
    if preview_mode() {
        let newer = selfupdate::PREVIEW.load(Ordering::Relaxed) == 1;
        return Ok(json!({
            "ok": true,
            "current": VERSION,
            "latest": if newer { json!(selfupdate::PREVIEW_VERSION) } else { Value::Null },
            "updateAvailable": newer,
            "url": url,
            "repo": repo,
            "checked": true,
            "message": ""
        }));
    }
    if !enabled {
        return Ok(json!({
            "ok": false,
            "current": VERSION,
            "latest": Value::Null,
            "updateAvailable": false,
            "url": url,
            "repo": repo,
            "checked": false,
            "message": "Update checks are turned off in Config\\updates.json."
        }));
    }
    if !force {
        if let Some(cached) = UPDATE_RESULT.lock().ok().and_then(|c| c.clone()) {
            return Ok(cached);
        }
    }
    let api = format!("https://api.github.com/repos/{}/releases/latest", repo);
    let script = format!(
        "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try {{ $r = Invoke-RestMethod -Uri {} -Headers @{{ 'User-Agent' = 'RaspberryX'; 'Accept' = 'application/vnd.github+json' }} -TimeoutSec 10; $b = 0; if ([string]$r.body -match '<!--\\s*rx-build:\\s*(\\d{{1,9}})\\s*-->') {{ $b = [int]$Matches[1] }}; [pscustomobject]@{{ build = $b; tag_name = [string]$r.tag_name; draft = [bool]$r.draft; prerelease = [bool]$r.prerelease }} | ConvertTo-Json -Compress }} catch {{ Write-Output ('ERR:' + $_.Exception.Message); if ($_.Exception.Response) {{ exit 2 }}; exit 1 }}",
        ps_quote(&api)
    );
    let args: Vec<String> = vec![
        "-NoProfile".into(),
        "-ExecutionPolicy".into(),
        "Bypass".into(),
        "-Command".into(),
        script,
    ];
    let (code, out, err) = run_process("powershell.exe", &args);
    let mut result = if code == 0 {
        match serde_json::from_str::<Value>(out.trim()) {
            Ok(release) => {
                let draft = release.get("draft").and_then(|v| v.as_bool()).unwrap_or(false);
                let prerelease = release.get("prerelease").and_then(|v| v.as_bool()).unwrap_or(false);
                let tag = release.get("tag_name").and_then(|v| v.as_str()).unwrap_or("").trim();
                let latest = tag.trim_start_matches(['v', 'V']).to_string();
                let newer = !draft
                    && !prerelease
                    && is_newer(&latest, release["build"].as_u64().unwrap_or(0));
                json!({
                    "ok": true,
                    "current": VERSION,
                    "latest": if newer { json!(latest) } else { Value::Null },
                    "updateAvailable": newer,
                    "url": url,
                    "repo": repo,
                    "checked": true,
                    "message": ""
                })
            }
            Err(_) => json!({
                "ok": false,
                "current": VERSION,
                "latest": Value::Null,
                "updateAvailable": false,
                "url": url,
                "repo": repo,
                "checked": true,
                "message": "GitHub did not return a valid release."
            }),
        }
    } else {
        json!({
            "ok": false,
            "current": VERSION,
            "latest": Value::Null,
            "updateAvailable": false,
            "url": url,
            "repo": repo,
            "checked": true,
            "message": tail(&format!("Could not reach GitHub. {} {}", out, err), 200),
            // Exit code 2: GitHub answered with an error, for example too many questions. Asking again at once does not help.
            "retry": code != 2
        })
    };
    if let Some(obj) = result.as_object_mut() {
        obj.insert("force".to_string(), json!(force));
    }
    // Only a real answer is kept. After a failed try the next question goes to GitHub again.
    if result["ok"] == json!(true) {
        if let Ok(mut cached) = UPDATE_RESULT.lock() {
            *cached = Some(result.clone());
        }
    }
    Ok(result)
}

/// Right after a start the internet can need a moment, so the app asks again for `wait` seconds. Only the last error is saved.
fn check_update_patient(root: &Path, force: bool, wait: u64) -> Result<Value, String> {
    let started = std::time::Instant::now();
    let mut pause = 3;
    loop {
        let mut result = check_update_blocking(root, force)?;
        let again = result.as_object_mut().and_then(|r| r.remove("retry")) == Some(json!(true));
        if !again || started.elapsed().as_secs() + pause > wait {
            return Ok(result);
        }
        std::thread::sleep(Duration::from_secs(pause));
        pause = (pause * 2).min(30);
    }
}

#[tauri::command]
async fn check_update(force: Option<bool>, wait: Option<u32>) -> Result<Value, String> {
    let root = app_root();
    let force = force.unwrap_or(false);
    let wait = u64::from(wait.unwrap_or(0).min(900));
    tauri::async_runtime::spawn_blocking(move || check_update_patient(&root, force, wait))
        .await
        .map_err(|e| e.to_string())?
}

#[tauri::command]
async fn install_update(app: tauri::AppHandle) -> Result<Value, String> {
    background(move |root| selfupdate::install(&app, &root)).await
}

#[tauri::command]
fn open_link(link: String) -> Value {
    if preview_mode() {
        return json!({ "ok": true });
    }
    let root = app_root();
    let (repo, _) = update_settings(&root);
    let url = match link.as_str() {
        "website" => WEBSITE_URL.to_string(),
        "discord" => DISCORD_URL.to_string(),
        "releases" => release_url(&repo),
        "windows" => WINDOWS_URL.to_string(),
        "youtube" => YOUTUBE_URL.to_string(),
        "docs" => DOCS_URL.to_string(),
        "launcher" => format!("https://github.com/{}", store::LAUNCHER_REPO),
        // Setup without internet: the user opens a network driver from a USB stick.
        "files" => "shell:MyComputerFolder".to_string(),
        _ => return json!({ "ok": false, "message": "Unknown link." }),
    };
    open_target(&url)
}

#[tauri::command]
fn open_data_folder() -> Value {
    if preview_mode() {
        return json!({ "ok": true });
    }
    open_target(&app_root().to_string_lossy())
}

#[tauri::command]
fn set_active_power_plan(guid: String) -> Value {
    let g = guid.trim().to_ascii_lowercase();
    if !valid_guid(&g) {
        return json!({ "ok": false, "message": "Unknown power plan." });
    }
    if preview_mode() {
        let known = preview_power_plans()
            .iter()
            .any(|p| p.get("id").and_then(|v| v.as_str()) == Some(g.as_str()));
        if !known {
            return json!({ "ok": false, "message": "That power plan is not on this PC." });
        }
        if let Ok(mut active) = PREVIEW_ACTIVE_POWER.lock() {
            *active = Some(g);
        }
        return json!({ "ok": true });
    }
    if !is_admin() {
        return json!({ "ok": false, "message": "Administrator rights are required to change the power plan." });
    }
    let args: Vec<String> = vec!["/setactive".into(), g];
    let (code, out, err) = run_process("powercfg.exe", &args);
    if code == 0 {
        json!({ "ok": true })
    } else {
        json!({ "ok": false, "message": tail(&format!("Power plan change failed. {} {}", out, err), 200) })
    }
}

#[cfg(windows)]
fn is_admin() -> bool {
    unsafe { windows_sys::Win32::UI::Shell::IsUserAnAdmin() != 0 }
}

#[cfg(not(windows))]
fn is_admin() -> bool {
    true
}

fn ps_quote(value: &str) -> String {
    format!("'{}'", value.replace('\'', "''"))
}

fn relaunch_elevated(args: &[String]) -> bool {
    let Ok(exe) = std::env::current_exe() else { return false };
    let forwarded: Vec<String> = args.iter().skip(1).map(|a| format!("\"{}\"", a.replace('"', ""))).collect();
    shell::run_elevated(&exe, &forwarded.join(" "))
}

fn run_self_test(args: &[String]) -> i32 {
    let root = arg_value(args, "--root").map(PathBuf::from).unwrap_or_else(app_root);
    match self_test_inner(&root) {
        Ok(message) => {
            println!("{}", message);
            0
        }
        Err(err) => {
            eprintln!("SELF-TEST FAILED: {}", err);
            1
        }
    }
}

fn self_test_inner(root: &Path) -> Result<String, String> {
    let scratch = unique_temp_dir("selftest");
    let options = default_options();
    let plan = run_tweaker_plan(root, "Auto", &options, &scratch.join("auto"), None, &scratch.join("config"))?;

    let profiles = plan.get("Profiles").and_then(|v| v.as_array()).cloned().unwrap_or_default();
    if profiles.len() != 3 {
        return Err(format!("Expected 3 profiles, got {}", profiles.len()));
    }
    for (key, name) in PLAN_NAMES {
        let found = profiles.iter().find(|p| p.get("Key").and_then(|v| v.as_str()) == Some(key));
        let Some(found) = found else { return Err(format!("Profile {} is missing", key)) };
        let actual = found.get("PowerPlan").and_then(|v| v.as_str()).unwrap_or("");
        if actual != name {
            return Err(format!("Profile {} uses power plan [{}], expected [{}]", key, actual, name));
        }
    }
    if plan.get("EdgeRemovalPlanned").and_then(|v| v.as_bool()) != Some(true) {
        return Err("Default options must plan Microsoft Edge removal".into());
    }
    let registry = plan.get("Registry").and_then(|v| v.as_array()).cloned().unwrap_or_default();
    if registry.is_empty() {
        return Err("Registry tweak catalog is empty".into());
    }
    let first_reg_key = registry[0].get("Key").and_then(|v| v.as_str()).unwrap_or("").to_string();
    let app_name = plan
        .get("AppCatalog")
        .and_then(|v| v.as_array())
        .and_then(|a| a.first())
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .to_string();
    if first_reg_key.is_empty() || app_name.is_empty() {
        return Err("Tweak catalog is missing keys or app names".into());
    }

    let options2 = json!({
        "removeEdge": false,
        "disabled": [first_reg_key.clone(), "svc|Spooler", format!("app|{}", app_name)]
    });
    let low = run_tweaker_plan(root, "Low", &options2, &scratch.join("low"), None, &scratch.join("config"))?;
    if low.get("PowerPlan").and_then(|v| v.as_str()) != Some("Raspberry X Low") {
        return Err(format!("Low dry run used plan [{}]", low.get("PowerPlan").and_then(|v| v.as_str()).unwrap_or("")));
    }
    if low.get("EdgeRemovalPlanned").and_then(|v| v.as_bool()) != Some(false) {
        return Err("removeEdge=false was not respected".into());
    }
    let low_registry = low.get("Registry").and_then(|v| v.as_array()).cloned().unwrap_or_default();
    if low_registry.iter().any(|r| r.get("Key").and_then(|v| v.as_str()) == Some(first_reg_key.as_str())) {
        return Err("Disabled registry tweak is still in the plan".into());
    }
    let low_services = low.get("Services").and_then(|v| v.as_array()).cloned().unwrap_or_default();
    if low_services.iter().any(|s| s.get("Name").and_then(|v| v.as_str()) == Some("Spooler")) {
        return Err("Disabled service Spooler is still in the plan".into());
    }
    let low_apps = low.get("AppList").and_then(|v| v.as_array()).cloned().unwrap_or_default();
    if low_apps.iter().any(|a| a.as_str() == Some(app_name.as_str())) {
        return Err("Disabled app is still in the removal list".into());
    }
    let disabled_applied = low.get("DisabledApplied").and_then(|v| v.as_array()).cloned().unwrap_or_default();
    if disabled_applied.len() != 3 {
        return Err(format!("Expected 3 disabled tweaks in the plan, got {}", disabled_applied.len()));
    }

    // Preview mode: simulated hardware, in-memory apply simulation, no host or file changes.
    let preview = preview_plan_for(root, "Auto", &options)?;
    let preview_model = preview
        .get("Hardware")
        .and_then(|h| h.get("ComputerModel"))
        .and_then(|v| v.as_str())
        .unwrap_or("");
    if !preview_model.contains("Desktop PC") {
        return Err("Preview plan did not use simulated hardware".into());
    }
    let options_count = plan.get("WindowsOptions").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
    let option_reg_count = preview.get("OptionRegistry").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0);
    if options_count < 10 || option_reg_count == 0 {
        return Err("Plan is missing Windows options or their registry entries".into());
    }
    let tweaks = selfupdate::tweaks_id(root);
    if tweaks != selfupdate::tweaks_id(root) || tweaks == selfupdate::tweaks_id(&root.join("missing")) {
        return Err("The tweak files have no stable number".into());
    }
    let had_config = root.join("Config").exists();
    let had_logs = root.join("Logs").exists();
    reset_preview_state();
    PREVIEW_MODE.store(true, Ordering::Relaxed);
    let simulated = apply_profile_blocking(
        root,
        "Low",
        false,
        &[],
        &json!({ "win|background": "black", "win|gameMode": false }),
        false,
    );
    let preview_state = build_state(root);
    let preview_high = preview_plan_blocking(
        root,
        "High",
        true,
        &[],
        &json!({ "win|background": "keep" }),
    );
    let plans_before = preview_power_plans().len();
    let plan_install = install_power_plan_blocking(root, "High");
    let plans_after = preview_power_plans();
    let power_switch = set_active_power_plan("381b4222-f694-41f0-9685-ff5bb260df2e".to_string());
    let switched_state = build_state(root);
    let updates_off = check_update_blocking(root, false);
    reset_preview_state();
    let simulated = simulated?;
    // The apply before has installed Low. High is new and must be active.
    if plan_install?["ok"] != json!(true) || plans_after.len() != plans_before + 1 || !plans_after.iter().any(|p| p["id"] == json!(plan_guid_for("High")) && p["active"] == json!(true)) {
        return Err("Preview did not install a power plan without a profile".into());
    }
    if simulated.get("ok").and_then(|v| v.as_bool()) != Some(true) {
        return Err("Preview mode did not simulate apply success".into());
    }
    let sim_result = simulated.get("result").cloned().unwrap_or(Value::Null);
    if sim_result.get("DryRun").and_then(|v| v.as_bool()) != Some(false)
        || sim_result.get("SelectedProfile").and_then(|v| v.as_str()) != Some("Low")
        || sim_result.get("WallpaperMode").and_then(|v| v.as_str()) != Some("black")
    {
        return Err("Preview apply simulation returned an invalid result".into());
    }
    let game_mode_value = sim_result
        .get("WindowsOptions")
        .and_then(|v| v.as_array())
        .and_then(|a| a.iter().find(|o| o.get("Key").and_then(|k| k.as_str()) == Some("win|gameMode")))
        .and_then(|o| o.get("Value"))
        .and_then(|v| v.as_bool());
    if game_mode_value != Some(false) {
        return Err("Preview apply did not keep the Windows option values".into());
    }
    let active_name = |state: &Value| -> String {
        state
            .get("powerPlans")
            .and_then(|v| v.as_array())
            .and_then(|a| a.iter().find(|p| p.get("active").and_then(|v| v.as_bool()) == Some(true)))
            .and_then(|p| p.get("name"))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string()
    };
    let preview_state = preview_state?;
    if preview_state.get("setupDone").and_then(|v| v.as_bool()) != Some(true)
        || preview_state.get("appliedProfile").and_then(|v| v.as_str()) != Some("Low")
        || preview_state.get("previewMode").and_then(|v| v.as_bool()) != Some(true)
    {
        return Err("Preview simulated apply state was not kept in memory".into());
    }
    if active_name(&preview_state) != "Raspberry X Low" {
        return Err(format!("Preview active power plan is [{}], expected Raspberry X Low", active_name(&preview_state)));
    }
    if power_switch.get("ok").and_then(|v| v.as_bool()) != Some(true) {
        return Err("Preview power plan switch failed".into());
    }
    let switched_state = switched_state?;
    if active_name(&switched_state) != "Balanced" {
        return Err("Preview power plan switch did not change the active plan".into());
    }
    let preview_high = preview_high?;
    if preview_high.get("SelectedProfile").and_then(|v| v.as_str()) != Some("High")
        || preview_high.get("PowerPlan").and_then(|v| v.as_str()) != Some("Raspberry X Ultimate")
        || preview_high.get("WallpaperMode").and_then(|v| v.as_str()) != Some("keep")
    {
        return Err("Preview profile preview did not return the High plan".into());
    }
    let now = build_number();
    if now == 0 || is_newer(VERSION, now) || is_newer(VERSION, 0) || !is_newer(VERSION, now + 1) || !is_newer("99.0.0", 0) || is_newer("0.9.0", now + 1) || is_newer("x", now + 1) {
        return Err("The app does not find newer builds correctly".into());
    }
    let updates_off = updates_off?;
    if updates_off.get("updateAvailable").and_then(|v| v.as_bool()) != Some(false)
        || !updates_off.get("url").and_then(|v| v.as_str()).unwrap_or("").ends_with("/releases/latest")
    {
        return Err("Preview update check failed".into());
    }
    // Windows options in preview mode: saved in memory, reported back, nothing written.
    PREVIEW_MODE.store(true, Ordering::Relaxed);
    let changed = set_options_blocking(root, json!({ "win|darkMode": false }).as_object().unwrap_or(&serde_json::Map::new()));
    let reported = read_options(root);
    let boot = build_boot(root);
    let volume = system::set_sound(false, Some(35), None);
    let sound = system::read("sound");
    reset_preview_state();
    if changed?["config"]["windows"]["win|darkMode"] != json!(false) {
        return Err("Preview option change was not saved in memory".into());
    }
    let reported = reported?;
    let dark = reported.as_array().and_then(|a| a.iter().find(|o| o["Key"] == json!("win|darkMode")).cloned()).unwrap_or(Value::Null);
    if dark["Current"] != json!(false) {
        return Err("Options report does not show the changed option".into());
    }
    if boot["setupDone"] != json!(false) || boot["config"]["windows"]["win|darkMode"] != json!(false) || boot["previewMode"] != json!(true) {
        return Err("Start data is wrong in preview mode".into());
    }
    if volume["ok"] != json!(true) || sound?["output"]["volume"] != json!(35) {
        return Err("Preview system pages do not keep their values".into());
    }
    let seen = json!({ "build": 1, "values": { "a": true, "b": true, "c": "x", "d": "x", "e": true } });
    let options = json!([
        { "Key": "a", "Current": false }, { "Key": "b", "Current": false, "Warning": "Less safe" },
        { "Key": "c", "Current": "y", "Choices": [{ "Value": "y", "Warning": "Less safe" }] }, { "Key": "d", "Current": "y", "Choices": [{ "Value": "y", "Warning": "" }] },
        { "Key": "e", "Current": true }, { "Key": "new", "Current": true }
    ]);
    let same = json!({ "Build": 1, "WindowsOptions": options });
    if changed_in_windows(&seen, &same) != [("a".to_string(), json!(false)), ("d".to_string(), json!("y"))]
        || !changed_in_windows(&seen, &json!({ "Build": 2, "WindowsOptions": same["WindowsOptions"] })).is_empty()
        || !changed_in_windows(&seen_values(&same), &same).is_empty()
    {
        return Err("Changes made in Windows are not found correctly".into());
    }
    tweakcheck::test()?;
    updates::self_test()?;
    updatework::self_test()?;
    setuplock::self_test()?;
    errorlog::self_test()?;
    system::self_test()?;
    net::self_test()?;
    parts::self_test()?;
    store::self_test()?;
    bar::self_test()?;
    launch::self_test()?;
    let entry = |id: &str, name: &str, active: bool| json!({ "id": id, "name": name, "active": active });
    let own = PLAN_GUIDS[2].1;
    let sample = [entry("381b4222-f694-41f0-9685-ff5bb260df2e", "Ausbalanciert", false), entry("copy", PLAN_NAMES[2].1, true), entry(own, PLAN_NAMES[2].1, false), entry("other", "Ultimative Leistung", false)];
    if PLAN_NAMES.iter().zip(PLAN_GUIDS).any(|(a, b)| a.0 != b.0) || extra_plans(&sample) != [("copy".to_string(), own.to_string())] || !extra_plans(&sample[2..]).is_empty() {
        return Err("Copies of the power plans are not found".into());
    }
    if decode("Höchst".as_bytes()) != "Höchst" || decode(b"Balanced") != "Balanced" || decode(b"H\x94chst").chars().count() != 6 {
        return Err("The answers of Windows are read wrongly".into());
    }
    thispc::self_test(root)?;
    if windows_label("Windows 10 Pro", 26300, "26H2") != "Windows 11 Pro 26H2" || windows_label("Windows 10 Home", 19045, "22H2") != "Windows 10 Home 22H2" {
        return Err("The name of Windows is wrong".into());
    }
    // Only planned, never written: the helper runs with -DryRun in preview mode.
    PREVIEW_MODE.store(true, Ordering::Relaxed);
    let helper = optionhost::self_test(&root).and_then(|_| live::self_test(&read_report(&root, &default_options())?));
    PREVIEW_MODE.store(false, Ordering::Relaxed);
    helper?;
    if base64(b"RaspX") != "UmFzcFg=" || base64(b"abc") != "YWJj" {
        return Err("Picture encoding is wrong".into());
    }

    if (!had_config && root.join("Config").exists()) || (!had_logs && root.join("Logs").exists()) {
        return Err("Preview mode simulation wrote files in the app folder".into());
    }

    // The finished Windows ISO in the Downloads folder.
    let downloads = scratch.join("downloads");
    fs::create_dir_all(&downloads).map_err(|e| e.to_string())?;
    let iso = "Win11_25H2_English_x64.iso";
    for (name, size) in [("Win11_empty.iso", 0), ("Win11_25H2_Arm64.iso", 90), ("ubuntu.iso", 90), ("Win11_new.iso.crdownload", 90), (iso, 90)] {
        fs::write(downloads.join(name), vec![0u8; size]).map_err(|e| e.to_string())?;
    }
    let (path, id) = manager::newest_iso(&downloads, 50, &[]).ok_or("The Windows ISO was not found in the test folder")?;
    if !path.ends_with(iso) || manager::newest_iso(&downloads, 50, &[id]).is_some() {
        return Err("The wrong ISO was taken from the test folder".into());
    }
    let writing = fs::OpenOptions::new().append(true).open(&path).map_err(|e| e.to_string())?;
    if manager::newest_iso(&downloads, 50, &[]).is_some() {
        return Err("An ISO that is still written was taken".into());
    }
    drop(writing);

    let _ = fs::remove_dir_all(&scratch);
    Ok(format!(
        "SELF-TEST OK profiles=3 recommended={} registry={} windowsOptions={} optionRegistry={} services={} tasks={} apps={} disabledFilter=ok edgeRemoval={} lowPlan={} preview=simulated",
        plan.get("RecommendedProfile").and_then(|v| v.as_str()).unwrap_or("?"),
        registry.len(),
        options_count,
        option_reg_count,
        plan.get("Services").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0),
        plan.get("Tasks").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0),
        plan.get("AppCatalog").and_then(|v| v.as_array()).map(|a| a.len()).unwrap_or(0),
        if plan.get("EdgeRemovalPlanned").and_then(|v| v.as_bool()) == Some(true) { "on" } else { "off" },
        low.get("PowerPlan").and_then(|v| v.as_str()).unwrap_or("?")
    ))
}

/// The page commands of the settings app.
fn builder() -> tauri::Builder<tauri::Wry> {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .on_window_event(|_, event| {
            if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                // The ISO builder needs the files of the app until it is finished. "Stop" ends it.
                if setuplock::is_locked() || (manager::busy() && !preview_mode()) || (thispc::running() && !preview_mode()) {
                    api.prevent_close();
                }
            }
        })
        .invoke_handler(tauri::generate_handler![
            get_boot,
            drag_window,
            check_this_pc,
            tune_this_pc,
            get_state,
            get_options,
            set_options,
            get_system,
            set_display_mode,
            revert_display_mode,
            set_sound,
            set_power_timeout,
            uninstall_app,
            set_startup_app,
            set_time_zone,
            rename_pc,
            open_settings_page,
            read_part,
            change_part,
            restart_explorer,
            pick_wallpaper,
            custom_wallpaper,
            set_focus_mode,
            window_ready,
            preview_plan,
            apply_profile,
            restart_pc,
            restart_to_bios,
            open_logs,
            errorlog::log_error,
            set_active_power_plan,
            install_power_plan,
            get_protection,
            open_windows_security,
            update_store_apps,
            setup_restart,
            setup_watch,
            setup_power,
            setup_ready,
            save_setup_step,
            finish_app_update,
            check_tweaks,
            repair_tweaks,
            keep_tweaks,
            pick_iso,
            find_iso,
            make_iso,
            iso_defaults,
            pick_files,
            pick_made_iso,
            check_made_iso,
            usb_sticks,
            write_usb,
            stop_iso,
            show_iso,
            check_update,
            install_update,
            open_link,
            open_data_folder,
            windows_update_status,
            windows_update_history,
            install_windows_updates,
            set_sound_device,
            project_display,
            wifi_scan,
            wifi_radio,
            wifi_connect,
            wifi_disconnect,
            wifi_forget,
            bluetooth_search,
            bluetooth_power,
            bluetooth_pair,
            bluetooth_answer,
            bluetooth_remove,
            install_app,
            cancel_install,
            get_taskbar,
            save_taskbar,
            device_batteries,
            app_icon,
            pick_icon
        ])
}

/// The taskbar program only knows the commands it needs.
pub(crate) fn taskbar_builder() -> tauri::Builder<tauri::Wry> {
    tauri::Builder::default().invoke_handler(tauri::generate_handler![
        bar_config, bar_live, bar_window, bar_action, app_icon, get_system, window_area, remove_notice, wifi_radio, bluetooth_power, set_sound, set_sound_device
    ])
}

pub(crate) fn context() -> tauri::Context<tauri::Wry> {
    tauri::generate_context!()
}

pub fn taskbar_app() {
    let args: Vec<String> = std::env::args().collect();
    if args.iter().any(|a| a == "--version") {
        println!("Raspberry X {}", VERSION);
        return;
    }
    // An update calls this before it replaces the program.
    if args.iter().any(|a| a == "--quit") {
        bar::quit();
        return;
    }
    if let Some(pid) = arg_value(&args, "--restore-taskbar-after").and_then(|p| p.parse().ok()) {
        shell::wait_for_end(pid);
        bar::restore_windows_taskbar();
        return;
    }
    if args.iter().any(|a| a == "--preview") {
        PREVIEW_MODE.store(true, Ordering::Relaxed);
    }
    bar::run(&args);
}

/// Small screens and laptops with a high scaling have less room than the window wants. Then it gets smaller instead of being cut off.
fn fit_screen(config: &mut tauri::utils::config::WindowConfig) {
    use windows_sys::Win32::Foundation::RECT;
    use windows_sys::Win32::UI::{HiDpi::GetDpiForSystem, WindowsAndMessaging::*};
    let mut area: RECT = unsafe { std::mem::zeroed() };
    let (read, dpi, screen) = unsafe { (SystemParametersInfoW(SPI_GETWORKAREA, 0, (&mut area as *mut RECT).cast(), 0), GetDpiForSystem(), GetSystemMetrics(SM_CYSCREEN)) };
    if read == 0 || dpi == 0 {
        return;
    }
    let real = |pixels: i32| pixels as f64 * 96.0 / dpi as f64;
    // The first setup hides the taskbar, so its room is always kept free.
    let (width, height) = (real(area.right - area.left), real(area.bottom - area.top).min(real(screen) - 48.0));
    if width < 320.0 || height < 240.0 {
        return;
    }
    (config.width, config.height) = (config.width.min(width), config.height.min(height));
    (config.min_width, config.min_height) = (config.min_width.map(|w| w.min(width)), config.min_height.map(|h| h.min(height)));
    config.center = false;
    config.x = Some(real(area.left) + (width - config.width) / 2.0);
    config.y = Some(real(area.top) + (height - config.height) / 2.0);
}

pub fn settings_app() {
    let args: Vec<String> = std::env::args().collect();
    if args.iter().any(|a| a == "--self-test") {
        std::process::exit(run_self_test(&args));
    }
    if args.iter().any(|a| a == "--version") {
        println!("Raspberry X {}", VERSION);
        return;
    }
    if args.iter().any(|a| a == "--test-launcher-download") {
        match store::test_launcher_download() {
            Ok(size) => println!("RX Launcher downloaded and checked: {size} bytes"),
            Err(message) => {
                eprintln!("{message}");
                std::process::exit(1);
            }
        }
        return;
    }
    if args.iter().any(|a| a == "--test-nvidia-link") {
        println!("{}", store::test_nvidia_link().unwrap_or_else(|e| e));
        return;
    }
    if let Some(pid) = arg_value(&args, "--restore-shell-after").and_then(|p| p.parse().ok()) {
        shell::restore_after(pid);
        return;
    }
    // The first sign-in of RX OS and an update call these with administrator rights.
    if args.iter().any(|a| a == "--register-launch-task") {
        launch::name_shortcuts();
        launch::pin_once();
        if let Err(message) = launch::register() {
            eprintln!("{message}");
            std::process::exit(1);
        }
        return;
    }
    if args.iter().any(|a| a == "--remove-launch-task") {
        launch::unregister();
        return;
    }
    // "--preview-pc" shows the app as it is on a normal Windows, "--preview" as it is on Raspberry X OS.
    let normal_pc = args.iter().any(|a| a == "--preview-pc");
    // "--preview-update" is Raspberry X OS with a finished setup and a new version of the app.
    let new_version = args.iter().any(|a| a == "--preview-update");
    // "--preview-check": a Windows update has changed some tweaks.
    let changed = args.iter().any(|a| a == "--preview-check");
    let preview = normal_pc || new_version || changed || args.iter().any(|a| a == "--preview");
    if preview {
        PREVIEW_PC.store(normal_pc, Ordering::Relaxed);
        PREVIEW_MODE.store(true, Ordering::Relaxed);
        if new_version {
            selfupdate::PREVIEW.store(1, Ordering::Relaxed);
        }
        tweakcheck::PREVIEW.store(changed, Ordering::Relaxed);
        if new_version || changed {
            *PREVIEW_APPLIED.lock().unwrap_or_else(|e| e.into_inner()) = Some("Balanced".into());
            *PREVIEW_APPLIED_AT.lock().unwrap_or_else(|e| e.into_inner()) = Some("2026-12-01T12:00:00Z".into());
        }
    }
    launch::use_app_id();
    shell::no_ghost_window();
    if !preview && !is_admin() {
        // The app needs administrator rights for Tweaker.ps1. The task gives them without a prompt.
        // Without the task, or when it did not help, Windows asks once at start. A normal Windows always asks (user decision).
        let from_task = args.iter().any(|a| a == launch::FROM_TASK);
        if (rx_os() && !from_task && launch::open_elevated(&args)) || relaunch_elevated(&args) {
            return;
        }
    }

    let in_setup = setuplock::unfinished() || setuplock::comes_back();
    if in_setup && !launch::only_setup() {
        return;
    }
    // The setup takes this lock too, so a second start after it finds the window. It has its own rules above.
    let only = launch::only_window();
    if !in_setup && !only {
        return;
    }
    std::panic::set_hook(Box::new(move |info| {
        errorlog::note("crash", &info.to_string());
        if in_setup {
            setuplock::note(&info.to_string());
        }
    }));
    if in_setup {
        setuplock::prepare();
    }

    builder()
        .setup(|app| {
            // The window is made here and not from the config, because the taskbar must not open it.
            // The first setup covers the whole screen. Its window is there at once, before the page is loaded.
            let first_setup = rx_os() && !own_pc() && saved_setup(&app_root()).profile.is_none();
            if let Some(mut config) = app.config().app.windows.first().cloned() {
                config.visible = first_setup;
                config.fullscreen = first_setup;
                // The ISO maker is a small window without a sidebar.
                if !rx_os() {
                    (config.width, config.height) = (960.0, 740.0);
                    (config.min_width, config.min_height) = (Some(760.0), Some(600.0));
                }
                fit_screen(&mut config);
                tauri::WebviewWindowBuilder::from_config(app, &config)?.build()?;
            }
            if first_setup && !preview_mode() {
                setuplock::lock();
                shell::close_first_start_menu();
            }
            live::start(app.handle());
            std::thread::spawn(|| {
                bar::turn_off();
                launch::keep_mark();
                launch::keep_ready();
                launch::free_taskbar();
                launch::name_shortcuts();
                remove_extra_plans();
                selfupdate::clean_up(&app_root());
            });
            // Normally the page shows the window. This is only for a page that never loads.
            if let Some(window) = app.get_webview_window("main") {
                if let Ok(hwnd) = window.hwnd() {
                    bar::allow_restore(hwnd.0 as isize);
                    shell::MAIN_WINDOW.store(hwnd.0 as isize, Ordering::SeqCst);
                    if !first_setup {
                        shell::fit_window();
                    }
                }
                std::thread::spawn(move || {
                    // The first start on a new PC takes longer.
                    std::thread::sleep(Duration::from_secs(if first_setup { setuplock::PAGE_SECONDS + 5 } else { 6 }));
                    if !PAGE_READY.load(Ordering::SeqCst) {
                        setuplock::unlock();
                        let _ = window.set_fullscreen(false);
                        let _ = window.show();
                    }
                });
            }
            Ok(())
        })
        .build(context())
        .expect("error while running Raspberry X")
        .run(|_, event| {
            if let tauri::RunEvent::Exit = event {
                shell::restore_shell();
                bar::close_preview();
                // The guard opens a setup again that ended while it was locked.
                if !preview_mode() && setuplock::unfinished() && !setuplock::is_locked() {
                    std::process::exit(setuplock::PLANNED as i32);
                }
            }
        });
}
