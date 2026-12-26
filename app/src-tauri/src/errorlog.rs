//! Every error of the app in one small text file, so that a user can send it (user decision). It is never sent by the app.

use crate::{app_root, ok, preview_mode, rx_os, updates};
use serde_json::Value;
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::time::{Duration, Instant};

const MAX_BYTES: usize = 1024 * 1024;
/// Some pages ask Windows every few seconds. The same error is written only once in this time.
const REPEAT: Duration = Duration::from_secs(600);
static LAST: Mutex<Option<HashMap<String, Instant>>> = Mutex::new(None);

/// On a normal Windows the app folder is removed when the app closes, so the file is in a folder that stays.
pub fn folder() -> PathBuf {
    match std::env::var_os("ProgramData") {
        Some(base) if !rx_os() => PathBuf::from(base).join("Raspberry X Manager"),
        _ => app_root().join("Logs"),
    }
}

fn line(action: &str, message: &str) -> String {
    let short = |text: &str, most: usize| text.split_whitespace().collect::<Vec<_>>().join(" ").chars().take(most).collect::<String>();
    format!("{} {}: {}", updates::format_utc(updates::unix_now()), short(action, 60), short(message, 1_000))
}

/// The newest half, from the start of a line.
fn newest(text: &str) -> &str {
    let mut from = text.len() / 2;
    while !text.is_char_boundary(from) {
        from += 1;
    }
    text[from..].find('\n').map_or("", |end| &text[from + end + 1..])
}

fn is_new(key: String) -> bool {
    let mut last = LAST.lock().unwrap_or_else(|e| e.into_inner());
    let seen = last.get_or_insert_with(HashMap::new);
    seen.retain(|_, at| at.elapsed() < REPEAT);
    seen.insert(key, Instant::now()).is_none()
}

pub fn note(action: &str, message: &str) {
    if !preview_mode() && !message.trim().is_empty() && is_new(format!("{action}\n{message}")) {
        write(&folder(), &line(action, message));
    }
}

fn write(folder: &Path, text: &str) {
    use std::io::Write;
    let file = folder.join("errors.log");
    // The app has administrator rights, so it must not follow a link that another program put there.
    let is_link = |path: &Path| std::fs::symlink_metadata(path).is_ok_and(|m| std::os::windows::fs::MetadataExt::file_attributes(&m) & 0x400 != 0);
    if std::fs::create_dir_all(folder).is_err() || is_link(folder) || is_link(&file) {
        return;
    }
    if std::fs::metadata(&file).is_ok_and(|m| m.len() as usize > MAX_BYTES) {
        let old = std::fs::read(&file).unwrap_or_default();
        let _ = std::fs::write(&file, newest(&String::from_utf8_lossy(&old)));
    }
    if let Ok(mut out) = std::fs::OpenOptions::new().create(true).append(true).open(&file) {
        let _ = writeln!(out, "{text}");
    }
}

/// `api.ts` sends every failed answer here. It takes passwords out first.
#[tauri::command]
pub fn log_error(action: String, message: String) -> Value {
    note(&action, &message);
    ok()
}

/// For the self-test: writes only into a folder of its own in Temp.
pub fn self_test() -> Result<(), String> {
    let one = line("make_iso", "a\r\n b");
    let right = one.ends_with(" make_iso: a b") && !one.contains('\n') && newest("aaaa\nbbbb\ncc\n") == "cc\n" && newest("ääääää").is_empty() && is_new("self-test".into()) && !is_new("self-test".into());
    let folder = crate::unique_temp_dir("errorlog");
    write(&folder, &"x".repeat(MAX_BYTES));
    write(&folder, "second");
    write(&folder, "last");
    let text = std::fs::read_to_string(folder.join("errors.log")).unwrap_or_default();
    let _ = std::fs::remove_dir_all(&folder);
    if right && text == "second\nlast\n" { Ok(()) } else { Err("The error log is wrong".into()) }
}
