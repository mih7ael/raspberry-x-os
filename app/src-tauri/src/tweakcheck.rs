//! A Windows update can set tweaks back. After every apply the app remembers which tweaks this PC does not
//! have (a missing right, a choice of the user). When Windows has a new version, everything else that is
//! missing was changed by the update. The user sees the list and decides; nothing is changed without a click.

use crate::{app_updated, fail, is_admin, preview_mode, read_json, run_options_mode, rx_os, saved_setup, shell, write_json, NOT_RX_OS, OPTIONS_LOCK};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};
use winreg::enums::HKEY_LOCAL_MACHINE;
use winreg::RegKey;

/// `--preview-check`: a Windows update has changed a few tweaks.
pub static PREVIEW: AtomicBool = AtomicBool::new(false);
/// Everything that was missing at the last look.
static LAST: Mutex<Vec<String>> = Mutex::new(Vec::new());

fn seen_file(root: &Path) -> PathBuf {
    root.join("Config").join("tweaks-seen.json")
}

/// "26300.10251". The second number goes up with every monthly update.
fn windows_version() -> String {
    let Ok(key) = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(r"SOFTWARE\Microsoft\Windows NT\CurrentVersion") else { return String::new() };
    let build: String = key.get_value("CurrentBuild").unwrap_or_default();
    format!("{build}.{}", key.get_value::<u32, _>("UBR").unwrap_or(0))
}

fn keys_of(list: &[Value]) -> Vec<String> {
    list.iter().filter_map(|t| t["Key"].as_str().map(String::from)).collect()
}

fn remember(root: &Path, off: &[String]) {
    let _ = write_json(&seen_file(root), &json!({ "windows": windows_version(), "at": now_seconds(), "off": off }));
}

fn now_seconds() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

/// Looked at this Windows version within the last day. The check needs some seconds, so it does not run at every start.
fn is_fresh(seen: &Value, version: &str) -> bool {
    seen["windows"] == json!(version) && seen["at"].as_u64().is_some_and(|at| now_seconds().saturating_sub(at) < 86400)
}

/// What the update changed. Nothing when Windows is the same or when this is the first look.
fn changed_by_update(seen: Option<&Value>, version: &str, now: &[Value]) -> Vec<Value> {
    let Some(seen) = seen.filter(|s| s["windows"].is_string() && s["windows"] != json!(version)) else { return Vec::new() };
    let before: Vec<&str> = seen["off"].as_array().into_iter().flatten().filter_map(Value::as_str).collect();
    now.iter().filter(|t| t["Key"].as_str().is_some_and(|k| !before.contains(&k))).cloned().collect()
}

fn read(root: &Path) -> Result<Option<Vec<Value>>, String> {
    let saved = saved_setup(root);
    // After an update of the app all tweaks are applied again anyway.
    let Some(profile) = saved.profile.filter(|_| rx_os() && !saved.reverted && !saved.new_tweaks && !app_updated(root)) else { return Ok(None) };
    let report = run_options_mode(root, &["-CheckTweaks", "-Profile", &profile], &saved.options, "tweak-check.json")?;
    let list = report["Changed"].as_array().cloned().unwrap_or_default();
    *LAST.lock().unwrap_or_else(|e| e.into_inner()) = keys_of(&list);
    Ok(Some(list))
}

/// Called right before an apply, so an old list never counts for the new tweaks.
pub fn forget(root: &Path) {
    let _ = std::fs::remove_file(seen_file(root));
}

/// Runs after every apply: remembers what this PC does not take over.
pub fn after_apply(root: &Path) {
    if let Ok(Some(now)) = read(root) {
        remember(root, &keys_of(&now));
    }
}

/// Runs once when the app opens. It only reads.
pub fn check(root: &Path) -> Result<Value, String> {
    if preview_mode() {
        let item = |key: &str, kind: &str, title: &str, name: &str| json!({ "Key": key, "Kind": kind, "Title": title, "Name": name, "Warning": "" });
        let list = if PREVIEW.load(Ordering::Relaxed) {
            vec![
                item("reg|1", "setting", "No suggested content in Settings", "SubscribedContent-338393Enabled"),
                item("reg|2", "setting", "File Explorer is not loaded in advance", "ShouldPrelaunchFileExplorer"),
                item("svc|DiagTrack", "service", "Telemetry service", "DiagTrack"),
                item("task|1", "task", "Background task off", "QueueReporting"),
            ]
        } else {
            Vec::new()
        };
        return Ok(json!({ "ok": true, "changed": list }));
    }
    let seen = read_json(&seen_file(root));
    if seen.as_ref().is_some_and(|s| is_fresh(s, &windows_version())) {
        return Ok(json!({ "ok": true, "changed": [] }));
    }
    let Some(now) = read(root)? else { return Ok(json!({ "ok": true, "changed": [] })) };
    let changed = changed_by_update(seen.as_ref(), &windows_version(), &now);
    if changed.is_empty() {
        remember(root, &keys_of(&now));
    }
    Ok(json!({ "ok": true, "changed": changed }))
}

/// The user keeps what Windows changed. The app does not ask for these again.
pub fn keep(root: &Path) -> Value {
    if preview_mode() {
        PREVIEW.store(false, Ordering::Relaxed);
    } else {
        remember(root, &LAST.lock().unwrap_or_else(|e| e.into_inner()));
    }
    crate::ok()
}

/// Sets the chosen tweaks again. The others stay as Windows has them now.
pub fn repair(root: &Path, keys: &[String]) -> Result<Value, String> {
    if keys.is_empty() {
        return Ok(fail("Choose at least one tweak."));
    }
    if preview_mode() {
        std::thread::sleep(std::time::Duration::from_millis(900));
        PREVIEW.store(false, Ordering::Relaxed);
        return Ok(json!({ "ok": true, "failed": 0 }));
    }
    if !rx_os() {
        return Ok(fail(NOT_RX_OS));
    }
    if !is_admin() {
        return Ok(fail("Administrator rights are required. Open Raspberry X Manager again and accept the Windows prompt."));
    }
    let _turn = OPTIONS_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let saved = saved_setup(root);
    let Some(profile) = saved.profile else { return Ok(fail("No profile is applied yet.")) };
    let mut request = saved.options;
    request["apply"] = json!(keys);
    let result = run_options_mode(root, &["-RepairTweaks", "-Profile", &profile], &request, "tweak-repair.json")?;
    let still: Vec<String> = result["Failed"].as_array().into_iter().flatten().filter_map(|k| k.as_str().map(String::from)).collect();
    let options: Vec<String> = keys.iter().filter_map(|k| k.strip_prefix("opt|win|")).filter_map(|k| k.split('|').next()).map(|k| format!("win|{k}")).collect();
    shell::announce(&options, result["OptionRegistry"].as_array().map_or(&[], |a| a.as_slice()));
    remember(root, &still);
    Ok(json!({ "ok": true, "failed": keys.iter().filter(|k| still.contains(k)).count() }))
}

/// For the self-test.
pub fn test() -> Result<(), String> {
    let now = [json!({ "Key": "a" }), json!({ "Key": "b" })];
    let seen = json!({ "windows": "1.1", "off": ["a"] });
    let found = |seen: Option<&Value>, version: &str| keys_of(&changed_by_update(seen, version, &now));
    if found(Some(&seen), "1.2") != ["b"] || !found(Some(&seen), "1.1").is_empty() || !found(None, "1.2").is_empty() || !found(Some(&json!({})), "1.2").is_empty() {
        return Err("The check after a Windows update finds the wrong tweaks.".into());
    }
    let version = windows_version();
    if !is_fresh(&json!({ "windows": version, "at": now_seconds() }), &version) || is_fresh(&json!({ "windows": version, "at": 5 }), &version) || is_fresh(&json!({ "windows": "1.1", "at": now_seconds() }), &version) {
        return Err("The check after a Windows update runs at the wrong time.".into());
    }
    if !windows_version().contains('.') || windows_version().starts_with('.') {
        return Err("The Windows version could not be read.".into());
    }
    Ok(())
}
