//! Keeps one Tweaker.ps1 loaded while the user changes settings, so a switch does not wait for PowerShell to start.
//! It only does what -ApplyOptions and -OptionsReport do, and it ends with the app or a few minutes after the window was closed or minimized.

use crate::{hidden_command, preview_mode, read_json, unique_temp_dir, write_json};
use serde_json::Value;
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant};

const IDLE: Duration = Duration::from_secs(300);

struct Host {
    child: Child,
    input: ChildStdin,
    output: BufReader<ChildStdout>,
    folder: PathBuf,
    root: PathBuf,
    preview: bool,
    count: u64,
    used: Instant,
}

static HOST: Mutex<Option<Host>> = Mutex::new(None);
static WATCHED: AtomicBool = AtomicBool::new(false);

fn start(root: &Path) -> Option<Host> {
    let folder = unique_temp_dir("host");
    let mut args: Vec<String> = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File"].map(String::from).to_vec();
    args.push(root.join("Tweaker.ps1").to_string_lossy().into_owned());
    args.push("-OptionsServer".into());
    if preview_mode() {
        args.push("-DryRun".into());
    }
    for name in ["-LogRoot", "-ConfigRoot"] {
        args.push(name.into());
        args.push(folder.to_string_lossy().into_owned());
    }
    let mut child = hidden_command("powershell.exe", &args).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::null()).spawn().ok()?;
    let input = child.stdin.take()?;
    let output = BufReader::new(child.stdout.take()?);
    Some(Host { child, input, output, folder, root: root.to_path_buf(), preview: preview_mode(), count: 0, used: Instant::now() })
}

impl Host {
    /// None: the helper is gone. Its answer is one line: "RX:ok" or "RX:error <text>".
    fn send(&mut self, line: &str) -> Option<Result<(), String>> {
        writeln!(self.input, "{line}").ok()?;
        self.input.flush().ok()?;
        loop {
            let mut bytes = Vec::new();
            if self.output.read_until(b'\n', &mut bytes).ok()? == 0 {
                return None;
            }
            let text = String::from_utf8_lossy(&bytes);
            let text = text.trim().trim_start_matches('\u{feff}');
            if text == "RX:ok" {
                return Some(Ok(()));
            }
            if let Some(message) = text.strip_prefix("RX:error") {
                return Some(Err(message.trim().to_string()));
            }
        }
    }

    fn fits(&mut self, root: &Path) -> bool {
        self.root == root && self.preview == preview_mode() && matches!(self.child.try_wait(), Ok(None))
    }
}

/// `command` is "apply" or "report", `file` is the answer that Tweaker.ps1 writes.
/// None: there is no helper. The caller then starts Tweaker.ps1 the slow way.
pub fn ask(root: &Path, command: &str, options: &Value, file: &str) -> Option<Result<Value, String>> {
    let mut slot = HOST.lock().unwrap_or_else(|e| e.into_inner());
    if !slot.as_mut().is_some_and(|h| h.fits(root)) {
        // Dropping the old one closes its input, and it ends.
        *slot = None;
        *slot = Some(start(root)?);
        watch();
    }
    let host = slot.as_mut()?;
    host.count += 1;
    let name = format!("r{}", host.count);
    let folder = host.folder.join(&name);
    write_json(&folder.join("options.json"), options).ok()?;
    let sent = host.send(&format!("{command} {name}"));
    host.used = Instant::now();
    let answer = read_json(&folder.join(file));
    let _ = std::fs::remove_dir_all(&folder);
    match sent {
        None => {
            *slot = None;
            None
        }
        Some(Err(message)) => Some(Err(message)),
        Some(Ok(())) => Some(answer.ok_or_else(|| "Tweaker.ps1 gave no answer.".to_string())),
    }
}

/// Ends the helper when nobody used the app for a while, so it takes no memory.
fn watch() {
    if WATCHED.swap(true, Ordering::SeqCst) {
        return;
    }
    std::thread::spawn(|| loop {
        std::thread::sleep(Duration::from_secs(20));
        let mut slot = HOST.lock().unwrap_or_else(|e| e.into_inner());
        if crate::live::SEEN.load(Ordering::Relaxed) {
            if let Some(host) = slot.as_mut() {
                host.used = Instant::now();
            }
        }
        if slot.as_ref().is_none_or(|h| h.used.elapsed() > IDLE) {
            *slot = None;
            WATCHED.store(false, Ordering::SeqCst);
            return;
        }
    });
}

/// For the self-test. Call it only in preview mode, so nothing on the PC is changed.
pub fn self_test(root: &Path) -> Result<(), String> {
    if !preview_mode() {
        return Err("The settings helper may be tested only in preview mode".into());
    }
    let request = serde_json::json!({ "windows": { "win|gameMode": true, "win|taskbarWidgets": false }, "apply": ["win|gameMode"] });
    for _ in 0..2 {
        let answer = ask(root, "apply", &request, "options-result.json").ok_or("The settings helper did not start")??;
        if answer["DryRun"] != serde_json::json!(true) || answer["RegistryApplied"].as_i64().unwrap_or(0) < 1 {
            return Err("The settings helper gave a wrong answer".into());
        }
    }
    let wrong = ask(root, "apply", &serde_json::json!({ "apply": ["win|none"] }), "options-result.json").ok_or("The settings helper ended after an error")?;
    if wrong.is_ok() {
        return Err("The settings helper accepts unknown settings".into());
    }
    Ok(())
}
