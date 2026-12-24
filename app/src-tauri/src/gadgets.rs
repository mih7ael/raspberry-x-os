//! Values for the widgets and panels: batteries of wireless devices, the current song and the
//! notifications of Windows. Everything here is only read, except removing a notification.

use crate::{fail, ok, preview_mode};
use serde_json::{json, Value};
use std::io::{Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use windows::Media::Control::{GlobalSystemMediaTransportControlsSessionManager as Sessions, GlobalSystemMediaTransportControlsSessionPlaybackStatus as Status};
use windows::UI::Notifications::Management::{UserNotificationListener, UserNotificationListenerAccessStatus};
use windows::UI::Notifications::{KnownNotificationBindings, NotificationKinds, UserNotification};

/* ---------- batteries ---------- */

static DEVICES: Mutex<Option<(Instant, Vec<Value>)>> = Mutex::new(None);

/// Batteries change slowly, so they are read once a minute. A device that wakes up is found sooner.
pub fn devices() -> Vec<Value> {
    let mut saved = DEVICES.lock().unwrap_or_else(|e| e.into_inner());
    if let Some((at, list)) = saved.as_ref() {
        if at.elapsed() < Duration::from_secs(if list.is_empty() { 10 } else { 60 }) {
            return list.clone();
        }
    }
    let old = saved.take().map(|s| s.1).unwrap_or_default();
    let mut list = ghub(&old).unwrap_or_default();
    for device in bluetooth_batteries() {
        if !list.iter().any(|d| d["name"] == device["name"]) {
            list.push(device);
        }
    }
    *saved = Some((Instant::now(), list.clone()));
    list
}

/// Logitech G HUB answers on this PC only (127.0.0.1). Its interface is not documented by Logitech,
/// so every unexpected answer simply means: no devices.
fn ghub(old: &[Value]) -> Option<Vec<Value>> {
    let mut socket = TcpStream::connect_timeout(&SocketAddr::from(([127, 0, 0, 1], 9010)), Duration::from_millis(250)).ok()?;
    socket.set_read_timeout(Some(Duration::from_millis(1500))).ok()?;
    socket.set_write_timeout(Some(Duration::from_millis(1500))).ok()?;
    socket.write_all(b"GET / HTTP/1.1\r\nHost: localhost:9010\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: UmFzcGJlcnJ5WFJhc3BiZQ==\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: json\r\nOrigin: file://\r\n\r\n").ok()?;
    let mut head = Vec::new();
    let mut byte = [0u8];
    while !head.ends_with(b"\r\n\r\n") {
        socket.read_exact(&mut byte).ok()?;
        head.push(byte[0]);
        if head.len() > 8192 {
            return None;
        }
    }
    if !head.starts_with(b"HTTP/1.1 101") {
        return None;
    }
    let list = ask(&mut socket, "/devices/list")?;
    let mut out = Vec::new();
    for d in list["payload"]["deviceInfos"].as_array()? {
        let id = d["id"].as_str().unwrap_or("");
        let plain = !id.is_empty() && id.bytes().all(|b| b.is_ascii_alphanumeric());
        let name = d["extendedDisplayName"].as_str().or(d["displayName"].as_str()).unwrap_or("Logitech device");
        // A mouse that sleeps has no value in G HUB. The last one is still right.
        if d["state"] != json!("ACTIVE") {
            out.extend(old.iter().find(|o| o["name"] == json!(name)).cloned());
            continue;
        }
        if !plain || d["capabilities"]["hasBatteryStatus"] != json!(true) {
            continue;
        }
        let state = ask(&mut socket, &format!("/battery/{id}/state"))?;
        if let Some(percent) = state["payload"]["percentage"].as_f64() {
            let kind = match d["deviceType"].as_str() { Some("MOUSE") => "mouse", Some("KEYBOARD") => "keyboard", Some("HEADSET") => "headset", _ => "device" };
            out.push(json!({ "name": name, "kind": kind, "battery": percent.round().clamp(0.0, 100.0) as u32, "charging": state["payload"]["charging"] == json!(true) }));
        }
    }
    Some(out)
}

/// One text message, masked as the WebSocket standard asks of clients.
fn frame(text: &str) -> Vec<u8> {
    let mask = [0x52u8, 0x58, 0x4F, 0x53];
    let mut out = vec![0x81];
    if text.len() < 126 {
        out.push(0x80 | text.len() as u8);
    } else {
        out.push(0x80 | 126);
        out.extend((text.len() as u16).to_be_bytes());
    }
    out.extend(mask);
    out.extend(text.bytes().enumerate().map(|(i, b)| b ^ mask[i % 4]));
    out
}

fn ask(socket: &mut TcpStream, path: &str) -> Option<Value> {
    socket.write_all(&frame(&json!({ "msgId": "", "verb": "GET", "path": path }).to_string())).ok()?;
    let (start, mut data) = (Instant::now(), Vec::new());
    // Other news of G HUB can come first.
    while start.elapsed() < Duration::from_secs(3) {
        let mut head = [0u8; 2];
        socket.read_exact(&mut head).ok()?;
        let length = match head[1] & 127 {
            126 => { let mut n = [0u8; 2]; socket.read_exact(&mut n).ok()?; u16::from_be_bytes(n) as u64 }
            127 => { let mut n = [0u8; 8]; socket.read_exact(&mut n).ok()?; u64::from_be_bytes(n) }
            n => n as u64,
        };
        if length > 8 * 1024 * 1024 {
            return None;
        }
        let mut part = vec![0u8; length as usize];
        socket.read_exact(&mut part).ok()?;
        // Ping, pong and close carry no answer.
        if head[0] & 15 >= 8 {
            continue;
        }
        data.extend(part);
        if head[0] & 0x80 == 0 {
            continue;
        }
        let message: Value = serde_json::from_slice(&data).unwrap_or(Value::Null);
        data.clear();
        if message["path"] == json!(path) {
            return Some(message);
        }
    }
    None
}

/// The battery level that Windows itself shows for Bluetooth devices.
fn bluetooth_batteries() -> Vec<Value> {
    use windows_sys::Win32::Devices::DeviceAndDriverInstallation::*;
    use windows_sys::Win32::Foundation::DEVPROPKEY;
    use windows_sys::core::GUID;
    const BATTERY: DEVPROPKEY = DEVPROPKEY { fmtid: GUID::from_u128(0x104EA319_6EE2_4701_BD47_8DDBF425BBE5), pid: 2 };
    const CONNECTED: DEVPROPKEY = DEVPROPKEY { fmtid: GUID::from_u128(0x83DA6326_97A6_4088_9453_A1923F573B29), pid: 15 };
    const NAME: DEVPROPKEY = DEVPROPKEY { fmtid: GUID::from_u128(0xA45C254E_DF1C_4EFD_8020_67D146A850E0), pid: 14 };
    let mut out: Vec<Value> = Vec::new();
    for bus in ["BTHENUM", "BTHLE", "BTHLEDEVICE"] {
        unsafe {
            let set = SetupDiGetClassDevsW(std::ptr::null(), crate::shell::wide(bus).as_ptr(), std::ptr::null_mut(), DIGCF_ALLCLASSES | DIGCF_PRESENT);
            if set == -1 {
                continue;
            }
            let mut device = SP_DEVINFO_DATA { cbSize: std::mem::size_of::<SP_DEVINFO_DATA>() as u32, ..std::mem::zeroed() };
            let mut index = 0;
            while SetupDiEnumDeviceInfo(set, index, &mut device) != 0 {
                index += 1;
                let read = |key: &DEVPROPKEY| {
                    let (mut buffer, mut kind, mut size) = ([0u8; 512], 0u32, 0u32);
                    (SetupDiGetDevicePropertyW(set, &device, key, &mut kind, buffer.as_mut_ptr(), 512, &mut size, 0) != 0).then(|| buffer[..size as usize].to_vec())
                };
                let Some(level) = read(&BATTERY).and_then(|b| b.first().copied()).filter(|b| *b <= 100) else { continue };
                if read(&CONNECTED).and_then(|b| b.first().copied()) == Some(0) {
                    continue;
                }
                let name: Vec<u16> = read(&NAME).unwrap_or_default().chunks_exact(2).map(|b| u16::from_le_bytes([b[0], b[1]])).take_while(|c| *c != 0).collect();
                let name = String::from_utf16_lossy(&name).replace(" Hands-Free AG", "").trim().to_string();
                if !name.is_empty() && !out.iter().any(|d| d["name"] == json!(name)) {
                    out.push(json!({ "name": name, "kind": "device", "battery": level, "charging": false }));
                }
            }
            SetupDiDestroyDeviceInfoList(set);
        }
    }
    out
}

/* ---------- the current song ---------- */

pub fn song() -> Value {
    let read = || -> windows::core::Result<Value> {
        let session = Sessions::RequestAsync()?.join()?.GetCurrentSession()?;
        let song = session.TryGetMediaPropertiesAsync()?.join()?;
        let playing = session.GetPlaybackInfo()?.PlaybackStatus()? == Status::Playing;
        Ok(json!({ "title": song.Title()?.to_string(), "artist": song.Artist()?.to_string(), "playing": playing }))
    };
    read().unwrap_or(Value::Null)
}

/* ---------- notifications ---------- */

static PREVIEW: Mutex<Option<Vec<Value>>> = Mutex::new(None);

fn preview_notices() -> Vec<Value> {
    let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| d.as_millis() as u64);
    [("Discord", "Raspberry X", "Someone joined your voice channel.", 2), ("Steam", "Download finished", "Counter-Strike 2 is ready to play.", 25), ("Raspberry X", "High-end is applied", "Restart once to finish the last tweaks.", 70)]
        .iter()
        .enumerate()
        .map(|(i, (app, title, text, minutes))| json!({ "id": i + 1, "app": app, "appId": "", "title": title, "text": text, "at": now - minutes * 60_000 }))
        .collect()
}

fn notice(n: &UserNotification) -> windows::core::Result<Value> {
    let binding = n.Notification()?.Visual()?.GetBinding(&KnownNotificationBindings::ToastGeneric()?)?;
    let mut lines: Vec<String> = Vec::new();
    for part in binding.GetTextElements()? {
        lines.push(part.Text()?.to_string());
    }
    let app = n.AppInfo();
    let name = app.as_ref().ok().and_then(|a| a.DisplayInfo().and_then(|d| d.DisplayName()).ok()).map(|s| s.to_string()).unwrap_or_default();
    let id = app.ok().and_then(|a| a.AppUserModelId().ok()).map(|s| s.to_string()).unwrap_or_default();
    // Windows counts in steps of 100 ns since 1601.
    let at = n.CreationTime()?.UniversalTime / 10_000 - 11_644_473_600_000;
    let title = if lines.is_empty() { String::new() } else { lines.remove(0) };
    Ok(json!({ "id": n.Id()?, "app": name, "appId": id, "title": title, "text": lines.join("\n"), "at": at }))
}

/// `allowed` is false while Windows does not let programs read notifications.
pub fn notices() -> Value {
    if preview_mode() {
        return json!({ "allowed": true, "list": PREVIEW.lock().unwrap_or_else(|e| e.into_inner()).get_or_insert_with(preview_notices) });
    }
    let read = || -> windows::core::Result<Vec<Value>> {
        let listener = UserNotificationListener::Current()?;
        if listener.GetAccessStatus()? == UserNotificationListenerAccessStatus::Denied {
            return Err(windows::core::Error::from_hresult(windows::core::HRESULT(0x8007_0005_u32 as i32)));
        }
        let mut list: Vec<Value> = listener.GetNotificationsAsync(NotificationKinds::Toast)?.join()?.into_iter().filter_map(|n| notice(&n).ok()).collect();
        list.sort_by_key(|n| std::cmp::Reverse(n["at"].as_i64()));
        Ok(list)
    };
    read().map_or_else(|_| json!({ "allowed": false, "list": [] }), |list| json!({ "allowed": true, "list": list }))
}

/// Removes one notification, or all of them without an id.
pub fn remove_notice(id: Option<u32>) -> Value {
    if preview_mode() {
        PREVIEW.lock().unwrap_or_else(|e| e.into_inner()).get_or_insert_with(preview_notices).retain(|n| id.is_some_and(|id| n["id"] != json!(id)));
        return ok();
    }
    let done = UserNotificationListener::Current().and_then(|l| match id { Some(id) => l.RemoveNotification(id), None => l.ClearNotifications() });
    if done.is_ok() { ok() } else { fail("Windows did not remove this notification.") }
}

pub fn self_test() -> Result<(), String> {
    let short = frame("{}");
    if short[..2] != [0x81, 0x82] || short[6] ^ 0x52 != b'{' || frame(&"a".repeat(300))[1..4] != [0xFE, 1, 44] {
        return Err("Messages to G HUB are wrong".into());
    }
    for d in devices() {
        if d["battery"].as_u64().is_none_or(|b| b > 100) || d["name"].as_str().is_none_or(str::is_empty) {
            return Err("A device battery was read wrong".into());
        }
    }
    let _ = song();
    if !notices()["list"].is_array() {
        return Err("Notifications have no list".into());
    }
    Ok(())
}
