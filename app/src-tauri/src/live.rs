//! Notices settings that were changed in Windows itself (Settings, Control Panel, another program) and tells the page.
//! It only reads the registry, five times a second and only while the window can be seen.

use crate::{list_power_plans, preview_mode};
use serde_json::{json, Value};
use std::collections::hash_map::DefaultHasher;
use std::collections::BTreeMap;
use std::hash::{Hash, Hasher};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::Mutex;
use std::time::Duration;
use tauri::{AppHandle, Emitter, Manager};
use winreg::enums::{HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE, KEY_READ};
use winreg::RegKey;

const SCHEMES: &str = r"SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes";

/// Registry values behind the options, grouped by "scope|path". Comes from Tweaker.ps1 with the first report.
static WATCH: Mutex<BTreeMap<String, Vec<String>>> = Mutex::new(BTreeMap::new());
/// A profile is being applied. Its own changes are not news.
pub static PAUSED: AtomicBool = AtomicBool::new(false);
/// Changes that the app makes itself right now, and that they are done. The page already shows them, so reading all options again would only slow down the next click.
static OWN: AtomicU32 = AtomicU32::new(0);
static OWN_DONE: AtomicBool = AtomicBool::new(false);

pub struct OwnChange;

pub fn own_change() -> OwnChange {
    OWN.fetch_add(1, Ordering::SeqCst);
    OwnChange
}

impl Drop for OwnChange {
    fn drop(&mut self) {
        OWN_DONE.store(true, Ordering::SeqCst);
        OWN.fetch_sub(1, Ordering::SeqCst);
    }
}

/// The window can be seen. The helper of optionhost.rs stays ready then.
pub static SEEN: AtomicBool = AtomicBool::new(false);

pub fn watch(report: &Value) {
    let mut list = WATCH.lock().unwrap_or_else(|e| e.into_inner());
    if !list.is_empty() {
        return;
    }
    for entry in report["Watch"].as_array().into_iter().flatten().filter_map(Value::as_str) {
        let mut parts = entry.rsplitn(2, '|');
        if let (Some(name), Some(key)) = (parts.next(), parts.next()) {
            list.entry(key.to_string()).or_default().push(if name == "(default)" { String::new() } else { name.to_string() });
        }
    }
}

fn options_print() -> Option<u64> {
    let list = WATCH.lock().unwrap_or_else(|e| e.into_inner());
    if list.is_empty() {
        return None;
    }
    let mut hash = DefaultHasher::new();
    for (key, names) in list.iter() {
        let (scope, path) = key.split_once('|')?;
        let root = RegKey::predef(if scope == "HKLM" { HKEY_LOCAL_MACHINE } else { HKEY_CURRENT_USER });
        let open = root.open_subkey_with_flags(path, KEY_READ);
        open.is_ok().hash(&mut hash);
        for name in names {
            open.as_ref().ok().and_then(|k| k.get_raw_value(name).ok()).map(|v| v.bytes.to_vec()).hash(&mut hash);
        }
    }
    Some(hash.finish())
}

/// The active plan and the list of plans.
fn plans_print() -> Option<(String, Vec<String>)> {
    let key = RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey_with_flags(SCHEMES, KEY_READ).ok()?;
    Some((key.get_value("ActivePowerScheme").unwrap_or_default(), key.enum_keys().flatten().collect()))
}

pub fn start(app: &AppHandle) {
    if preview_mode() {
        return;
    }
    let app = app.clone();
    std::thread::spawn(move || {
        let (mut options, mut plans) = (None, None);
        loop {
            std::thread::sleep(Duration::from_millis(200));
            let Some(window) = app.get_webview_window("main") else { return };
            let seen = window.is_visible().unwrap_or(false) && !window.is_minimized().unwrap_or(true);
            SEEN.store(seen, Ordering::Relaxed);
            if !seen || PAUSED.load(Ordering::SeqCst) || OWN.load(Ordering::SeqCst) > 0 {
                continue;
            }
            let own = OWN_DONE.swap(false, Ordering::SeqCst);
            let now = options_print();
            if options.is_some() && now != options && !own {
                let _ = app.emit("windows-options", json!({}));
            }
            options = now;
            let now = plans_print();
            if plans.is_some() && now != plans {
                let _ = app.emit("power-plans", list_power_plans());
            }
            plans = now;
        }
    });
}

/// Read-only checks for --self-test.
pub fn self_test(report: &Value) -> Result<(), String> {
    watch(report);
    let count: usize = WATCH.lock().unwrap_or_else(|e| e.into_inner()).values().map(Vec::len).sum();
    if count < 200 {
        return Err(format!("Only {count} values of Windows are watched"));
    }
    if options_print().is_none() || options_print() != options_print() || plans_print().is_none_or(|p| p.1.is_empty()) {
        return Err("Changes made in Windows cannot be noticed".into());
    }
    Ok(())
}
