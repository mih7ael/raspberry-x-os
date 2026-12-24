//! Wi-Fi, Bluetooth and network adapters. Wi-Fi uses the Native Wifi API, Bluetooth uses the
//! Windows device and radio APIs. Passwords go straight to Windows and are never logged or saved here.

use crate::shell::wide;
use crate::{fail, ok, preview_mode};
use serde_json::{json, Value};
use std::net::{Ipv4Addr, Ipv6Addr};
use std::ptr::{null, null_mut};
use std::sync::mpsc::{channel, Sender};
use std::sync::Mutex;
use std::time::Duration;
use tauri::{AppHandle, Emitter};
use windows::core::HSTRING;
use windows::Devices::Bluetooth::{BluetoothDevice, BluetoothLEDevice};
use windows::Devices::Enumeration::*;
use windows::Devices::Radios::{Radio, RadioAccessStatus, RadioKind, RadioState};
use windows::Foundation::TypedEventHandler;
use windows::Win32::System::Com::{CoInitializeEx, COINIT_MULTITHREADED};
use windows_sys::core::GUID;
use windows_sys::Win32::Foundation::HANDLE;
use windows_sys::Win32::NetworkManagement::IpHelper::*;
use windows_sys::Win32::NetworkManagement::WiFi::*;
use windows_sys::Win32::Networking::WinSock::{AF_INET, AF_INET6, AF_UNSPEC, SOCKADDR_IN, SOCKADDR_IN6, SOCKET_ADDRESS};

fn text(buf: &[u16]) -> String {
    String::from_utf16_lossy(&buf[..buf.iter().position(|c| *c == 0).unwrap_or(buf.len())])
}

/* ---------- preview: simulated networks and devices ---------- */

static PREVIEW: Mutex<Option<Value>> = Mutex::new(None);

fn preview<T>(f: impl FnOnce(&mut Value) -> T) -> T {
    let mut slot = PREVIEW.lock().unwrap_or_else(|e| e.into_inner());
    f(slot.get_or_insert_with(|| {
        let net = |ssid: &str, signal: u32, secure: bool, saved: bool, connected: bool| json!({ "ssid": ssid, "signal": signal, "secure": secure, "saved": saved, "connected": connected, "supported": true });
        let device = |id: &str, name: &str, paired: bool, connected: bool| json!({ "id": id, "name": name, "paired": paired, "connected": connected });
        json!({
            "wifi": { "available": true, "on": true, "blocked": false, "networks": [
                net("Raspberry X 5G", 92, true, true, true), net("Raspberry X Guest", 74, false, false, false),
                net("Neighbour", 48, true, false, false), net("Phone hotspot", 35, true, true, false)
            ] },
            "bluetooth": { "available": true, "on": true, "devices": [
                device("d1", "Wireless Controller", true, true), device("d2", "Headphones", true, false),
                device("d3", "Keyboard", false, false), device("d4", "Phone", false, false)
            ] },
            "network": { "adapters": [
                { "name": "Ethernet", "kind": "Ethernet", "device": "Raspberry X 2.5G LAN", "connected": true, "speed": 2500, "ip": "192.168.0.20", "ip6": "", "gateway": "192.168.0.1", "dns": "192.168.0.1", "mac": "00:00:5E:00:53:01" },
                { "name": "Wi-Fi", "kind": "Wi-Fi", "device": "Raspberry X Wi-Fi 7", "connected": true, "speed": 1200, "ip": "192.168.0.21", "ip6": "", "gateway": "192.168.0.1", "dns": "192.168.0.1", "mac": "00:00:5E:00:53:02" }
            ] }
        })
    }))
}

pub fn reset_preview() {
    *PREVIEW.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

pub fn read(section: &str) -> Option<Value> {
    if preview_mode() {
        return preview(|p| p.get(section).cloned());
    }
    match section {
        "wifi" => Some(wifi()),
        "bluetooth" => Some(bluetooth(false).unwrap_or_else(|_| json!({ "available": false, "on": false, "devices": [] }))),
        "network" => Some(json!({ "adapters": adapters() })),
        _ => None,
    }
}

/* ---------- Wi-Fi ---------- */

const ACCESS_DENIED: u32 = 5;
const CONNECTED: u32 = 1; // WLAN_AVAILABLE_NETWORK_CONNECTED
const HAS_PROFILE: u32 = 2; // WLAN_AVAILABLE_NETWORK_HAS_PROFILE

struct Wlan {
    handle: HANDLE,
    adapter: GUID,
    connected: bool,
}

impl Drop for Wlan {
    fn drop(&mut self) {
        unsafe { WlanCloseHandle(self.handle, null()) };
    }
}

impl Wlan {
    fn open() -> Option<Wlan> {
        unsafe {
            let (mut version, mut handle) = (0u32, null_mut());
            if WlanOpenHandle(2, null(), &mut version, &mut handle) != 0 {
                return None;
            }
            let mut wlan = Wlan { handle, adapter: std::mem::zeroed(), connected: false };
            let mut list: *mut WLAN_INTERFACE_INFO_LIST = null_mut();
            if WlanEnumInterfaces(handle, null(), &mut list) != 0 {
                return None;
            }
            let found = std::slice::from_raw_parts((*list).InterfaceInfo.as_ptr(), (*list).dwNumberOfItems as usize).first().copied();
            WlanFreeMemory(list.cast());
            let adapter = found?;
            wlan.adapter = adapter.InterfaceGuid;
            wlan.connected = adapter.isState == wlan_interface_state_connected;
            Some(wlan)
        }
    }

    /// Err holds the Windows error code. Access denied means that location access is off.
    fn networks(&self) -> Result<Vec<WLAN_AVAILABLE_NETWORK>, u32> {
        unsafe {
            let mut list: *mut WLAN_AVAILABLE_NETWORK_LIST = null_mut();
            let code = WlanGetAvailableNetworkList(self.handle, &self.adapter, 0, null(), &mut list);
            if code != 0 {
                return Err(code);
            }
            let out = std::slice::from_raw_parts((*list).Network.as_ptr(), (*list).dwNumberOfItems as usize).to_vec();
            WlanFreeMemory(list.cast());
            Ok(out)
        }
    }

    fn radios(&self) -> Vec<WLAN_PHY_RADIO_STATE> {
        unsafe {
            let (mut size, mut data) = (0u32, null_mut());
            if WlanQueryInterface(self.handle, &self.adapter, wlan_intf_opcode_radio_state, null(), &mut size, &mut data, null_mut()) != 0 {
                return Vec::new();
            }
            let state = &*(data as *const WLAN_RADIO_STATE);
            let out = state.PhyRadioState.iter().take(state.dwNumberOfPhys as usize).copied().collect();
            WlanFreeMemory(data);
            out
        }
    }

    fn is_on(&self) -> bool {
        let radios = self.radios();
        radios.is_empty() || radios.iter().any(|r| r.dot11SoftwareRadioState == dot11_radio_state_on && r.dot11HardwareRadioState != dot11_radio_state_off)
    }

    fn profiles(&self) -> Vec<String> {
        unsafe {
            let mut list: *mut WLAN_PROFILE_INFO_LIST = null_mut();
            if WlanGetProfileList(self.handle, &self.adapter, null(), &mut list) != 0 {
                return Vec::new();
            }
            let out = std::slice::from_raw_parts((*list).ProfileInfo.as_ptr(), (*list).dwNumberOfItems as usize).iter().map(|p| text(&p.strProfileName)).collect();
            WlanFreeMemory(list.cast());
            out
        }
    }
}

fn ssid_of(n: &WLAN_AVAILABLE_NETWORK) -> String {
    String::from_utf8_lossy(&n.dot11Ssid.ucSSID[..(n.dot11Ssid.uSSIDLength as usize).min(32)]).to_string()
}

/// Profile values for the sign-in methods this app can set up. Company networks need Windows Settings.
fn security_of(n: &WLAN_AVAILABLE_NETWORK) -> Option<(&'static str, &'static str)> {
    if n.bSecurityEnabled == 0 {
        return Some(("open", "none"));
    }
    match n.dot11DefaultAuthAlgorithm {
        DOT11_AUTH_ALGO_RSNA_PSK => Some(("WPA2PSK", "AES")),
        DOT11_AUTH_ALGO_WPA3_SAE => Some(("WPA3SAE", "AES")),
        DOT11_AUTH_ALGO_WPA_PSK => Some(("WPAPSK", "TKIP")),
        _ => None,
    }
}

fn wifi() -> Value {
    let Some(wlan) = Wlan::open() else { return json!({ "available": false, "on": false, "blocked": false, "networks": [] }) };
    let on = wlan.is_on();
    let mut networks: Vec<Value> = Vec::new();
    let mut blocked = false;
    match wlan.networks() {
        Ok(mut list) => {
            // The same name shows up once with its saved profile and once without.
            list.sort_by_key(|n| (n.dwFlags & CONNECTED == 0, n.dwFlags & HAS_PROFILE == 0, std::cmp::Reverse(n.wlanSignalQuality)));
            for n in &list {
                let ssid = ssid_of(n);
                if ssid.is_empty() || networks.iter().any(|x| x["ssid"] == json!(ssid)) {
                    continue;
                }
                let saved = n.dwFlags & HAS_PROFILE != 0;
                networks.push(json!({
                    "ssid": ssid, "signal": n.wlanSignalQuality, "secure": n.bSecurityEnabled != 0, "saved": saved,
                    "connected": n.dwFlags & CONNECTED != 0, "supported": saved || security_of(n).is_some()
                }));
            }
        }
        Err(code) => {
            blocked = code == ACCESS_DENIED;
            // The names of saved networks can still be read.
            networks = wlan.profiles().iter().map(|name| json!({ "ssid": name, "signal": 0, "secure": true, "saved": true, "connected": false, "supported": true })).collect();
        }
    }
    json!({ "available": true, "on": on, "blocked": blocked, "networks": networks })
}

/// Ask the adapter to look around. The list is complete a few seconds later.
pub fn wifi_scan() -> Value {
    if !preview_mode() {
        if let Some(wlan) = Wlan::open() {
            unsafe { WlanScan(wlan.handle, &wlan.adapter, null(), null(), null()) };
        }
        std::thread::sleep(Duration::from_secs(4));
    }
    read("wifi").unwrap_or(Value::Null)
}

pub fn wifi_radio(on: bool) -> Value {
    if preview_mode() {
        return preview(|p| { p["wifi"]["on"] = json!(on); ok() });
    }
    let Some(wlan) = Wlan::open() else { return fail("This PC has no Wi-Fi adapter.") };
    let mut code = 0;
    for mut radio in wlan.radios() {
        radio.dot11SoftwareRadioState = if on { dot11_radio_state_on } else { dot11_radio_state_off };
        let size = std::mem::size_of::<WLAN_PHY_RADIO_STATE>() as u32;
        code = unsafe { WlanSetInterface(wlan.handle, &wlan.adapter, wlan_intf_opcode_radio_state, size, (&radio as *const WLAN_PHY_RADIO_STATE).cast(), null()) };
    }
    if code == 0 { ok() } else { fail("Windows could not switch Wi-Fi. Check the Wi-Fi key of your laptop.") }
}

fn xml(value: &str) -> String {
    value.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;").replace('"', "&quot;").replace('\'', "&apos;")
}

fn wifi_profile(ssid: &str, auth: &str, cipher: &str, password: &str) -> String {
    let hex: String = ssid.bytes().map(|b| format!("{b:02X}")).collect();
    let key = if auth == "open" {
        String::new()
    } else {
        format!("<sharedKey><keyType>passPhrase</keyType><protected>false</protected><keyMaterial>{}</keyMaterial></sharedKey>", xml(password))
    };
    format!(
        "<?xml version=\"1.0\"?><WLANProfile xmlns=\"http://www.microsoft.com/networking/WLAN/profile/v1\"><name>{0}</name><SSIDConfig><SSID><hex>{hex}</hex><name>{0}</name></SSID></SSIDConfig><connectionType>ESS</connectionType><connectionMode>auto</connectionMode><MSM><security><authEncryption><authentication>{auth}</authentication><encryption>{cipher}</encryption><useOneX>false</useOneX></authEncryption>{key}</security></MSM></WLANProfile>",
        xml(ssid)
    )
}

pub fn wifi_connect(ssid: &str, password: &str) -> Value {
    if ssid.is_empty() || ssid.len() > 32 {
        return fail("Unknown network.");
    }
    if preview_mode() {
        std::thread::sleep(Duration::from_millis(900));
        return preview(|p| {
            for n in p["wifi"]["networks"].as_array_mut().into_iter().flatten() {
                let mine = n["ssid"] == json!(ssid);
                n["connected"] = json!(mine);
                if mine { n["saved"] = json!(true); }
            }
            ok()
        });
    }
    let Some(wlan) = Wlan::open() else { return fail("This PC has no Wi-Fi adapter.") };
    let found = wlan.networks().ok().and_then(|list| list.into_iter().filter(|n| ssid_of(n) == ssid).max_by_key(|n| n.dwFlags & HAS_PROFILE));
    let saved = found.as_ref().map(|n| text(&n.strProfileName)).filter(|n| !n.is_empty()).or_else(|| wlan.profiles().into_iter().find(|p| p == ssid));
    let mut created = false;
    let profile = match saved {
        Some(name) if password.is_empty() => name,
        _ => {
            let Some((auth, cipher)) = found.as_ref().and_then(security_of) else {
                return fail("This network needs a sign-in that only Windows Settings can set up.");
            };
            if auth != "open" && !(8..=63).contains(&password.len()) {
                return fail("A Wi-Fi password has 8 to 63 characters.");
            }
            let mut reason = 0;
            let profile = wide(&wifi_profile(ssid, auth, cipher, password));
            if unsafe { WlanSetProfile(wlan.handle, &wlan.adapter, 0, profile.as_ptr(), null(), 1, null(), &mut reason) } != 0 {
                return fail("Windows did not accept this password.");
            }
            created = true;
            ssid.to_string()
        }
    };
    let name = wide(&profile);
    let mut target: WLAN_CONNECTION_PARAMETERS = unsafe { std::mem::zeroed() };
    target.wlanConnectionMode = wlan_connection_mode_profile;
    target.strProfile = name.as_ptr();
    target.dot11BssType = dot11_BSS_type_any;
    if unsafe { WlanConnect(wlan.handle, &wlan.adapter, &target, null()) } != 0 {
        return fail("Windows could not start the connection.");
    }
    for _ in 0..16 {
        std::thread::sleep(Duration::from_millis(1000));
        let here = match wlan.networks() {
            Ok(list) => list.iter().any(|n| n.dwFlags & CONNECTED != 0 && ssid_of(n) == ssid),
            Err(_) => Wlan::open().is_some_and(|w| w.connected),
        };
        if here {
            return ok();
        }
    }
    if created {
        unsafe { WlanDeleteProfile(wlan.handle, &wlan.adapter, name.as_ptr(), null()) };
        return fail("Could not connect. Check the password and try again.");
    }
    fail("Could not connect to this network.")
}

pub fn wifi_disconnect() -> Value {
    if preview_mode() {
        return preview(|p| {
            for n in p["wifi"]["networks"].as_array_mut().into_iter().flatten() { n["connected"] = json!(false); }
            ok()
        });
    }
    let Some(wlan) = Wlan::open() else { return fail("This PC has no Wi-Fi adapter.") };
    if unsafe { WlanDisconnect(wlan.handle, &wlan.adapter, null()) } == 0 { ok() } else { fail("Windows could not disconnect.") }
}

pub fn wifi_forget(ssid: &str) -> Value {
    if preview_mode() {
        return preview(|p| {
            for n in p["wifi"]["networks"].as_array_mut().into_iter().flatten() {
                if n["ssid"] == json!(ssid) { n["saved"] = json!(false); n["connected"] = json!(false); }
            }
            ok()
        });
    }
    let Some(wlan) = Wlan::open() else { return fail("This PC has no Wi-Fi adapter.") };
    let name = wlan.networks().ok().and_then(|l| l.iter().find(|n| ssid_of(n) == ssid && n.dwFlags & HAS_PROFILE != 0).map(|n| text(&n.strProfileName))).unwrap_or_else(|| ssid.to_string());
    if unsafe { WlanDeleteProfile(wlan.handle, &wlan.adapter, wide(&name).as_ptr(), null()) } == 0 { ok() } else { fail("This network is not saved.") }
}

/* ---------- Bluetooth ---------- */

fn com() {
    unsafe { let _ = CoInitializeEx(None, COINIT_MULTITHREADED); }
}

fn bluetooth_radio() -> windows::core::Result<Option<Radio>> {
    com();
    Ok(Radio::GetRadiosAsync()?.join()?.into_iter().find(|r| r.Kind() == Ok(RadioKind::Bluetooth)))
}

fn devices(paired: bool) -> windows::core::Result<Vec<DeviceInformation>> {
    let mut out: Vec<DeviceInformation> = Vec::new();
    for selector in [BluetoothDevice::GetDeviceSelectorFromPairingState(paired)?, BluetoothLEDevice::GetDeviceSelectorFromPairingState(paired)?] {
        out.extend(DeviceInformation::FindAllAsyncAqsFilter(&selector)?.join()?);
    }
    Ok(out)
}

fn is_connected(id: &HSTRING) -> bool {
    use windows::Devices::Bluetooth::BluetoothConnectionStatus;
    let classic = BluetoothDevice::FromIdAsync(id).and_then(|d| d.join()).and_then(|d| d.ConnectionStatus());
    let status = classic.or_else(|_| BluetoothLEDevice::FromIdAsync(id).and_then(|d| d.join()).and_then(|d| d.ConnectionStatus()));
    status == Ok(BluetoothConnectionStatus::Connected)
}

/// `search` also looks for new devices nearby. Windows needs up to half a minute for that.
fn bluetooth(search: bool) -> windows::core::Result<Value> {
    let Some(radio) = bluetooth_radio()? else { return Ok(json!({ "available": false, "on": false, "devices": [] })) };
    let on = radio.State()? == RadioState::On;
    let mut list: Vec<Value> = Vec::new();
    for paired in if search && on { &[true, false][..] } else { &[true][..] } {
        for d in devices(*paired)? {
            let (id, name) = (d.Id()?, d.Name()?.to_string());
            // Many devices show up twice, once for each kind of Bluetooth.
            if name.trim().is_empty() || list.iter().any(|x| x["name"] == json!(name)) {
                continue;
            }
            list.push(json!({ "id": id.to_string(), "name": name, "paired": paired, "connected": *paired && on && is_connected(&id) }));
        }
    }
    Ok(json!({ "available": true, "on": on, "devices": list }))
}

pub fn bluetooth_search() -> Value {
    if preview_mode() {
        std::thread::sleep(Duration::from_millis(900));
        return read("bluetooth").unwrap_or(Value::Null);
    }
    bluetooth(true).unwrap_or_else(|_| json!({ "available": false, "on": false, "devices": [] }))
}

pub fn bluetooth_power(on: bool) -> Value {
    if preview_mode() {
        return preview(|p| { p["bluetooth"]["on"] = json!(on); ok() });
    }
    let switch = || -> windows::core::Result<bool> {
        let Some(radio) = bluetooth_radio()? else { return Ok(false) };
        if Radio::RequestAccessAsync()?.join()? != RadioAccessStatus::Allowed {
            return Ok(false);
        }
        Ok(radio.SetStateAsync(if on { RadioState::On } else { RadioState::Off })?.join()? == RadioAccessStatus::Allowed)
    };
    if switch().unwrap_or(false) { ok() } else { fail("Windows did not allow this. Turn on Radios under Privacy, App permissions, and try again.") }
}

// The answer of the user to "does this code match?".
static PAIR_ANSWER: Mutex<Option<Sender<bool>>> = Mutex::new(None);

pub fn bluetooth_answer(yes: bool) -> Value {
    if let Some(sender) = PAIR_ANSWER.lock().unwrap_or_else(|e| e.into_inner()).take() {
        let _ = sender.send(yes);
    }
    ok()
}

pub fn bluetooth_pair(app: &AppHandle, id: &str) -> Value {
    if preview_mode() {
        std::thread::sleep(Duration::from_millis(900));
        return preview(|p| {
            for d in p["bluetooth"]["devices"].as_array_mut().into_iter().flatten() {
                if d["id"] == json!(id) { d["paired"] = json!(true); d["connected"] = json!(true); }
            }
            ok()
        });
    }
    com();
    let app = app.clone();
    let pair = || -> windows::core::Result<DevicePairingResultStatus> {
        let device = DeviceInformation::CreateFromIdAsync(&HSTRING::from(id))?.join()?;
        let custom = device.Pairing()?.Custom()?;
        let handler = TypedEventHandler::<DeviceInformationCustomPairing, DevicePairingRequestedEventArgs>::new(move |_, args| {
            let Some(args) = args.as_ref() else { return Ok(()) };
            let kind = args.PairingKind()?;
            if kind == DevicePairingKinds::ConfirmPinMatch {
                // Both screens must show the same code, so the user has to look at it.
                let (sender, answer) = channel();
                *PAIR_ANSWER.lock().unwrap_or_else(|e| e.into_inner()) = Some(sender);
                let _ = app.emit("bluetooth-code", json!({ "code": args.Pin()?.to_string(), "confirm": true }));
                if answer.recv_timeout(Duration::from_secs(40)) != Ok(true) {
                    return Ok(());
                }
            } else if kind == DevicePairingKinds::DisplayPin {
                let _ = app.emit("bluetooth-code", json!({ "code": args.Pin()?.to_string(), "confirm": false }));
            }
            args.Accept()
        });
        let token = custom.PairingRequested(&handler)?;
        let kinds = DevicePairingKinds::ConfirmOnly | DevicePairingKinds::ConfirmPinMatch | DevicePairingKinds::DisplayPin;
        let result = custom.PairAsync(kinds)?.join();
        custom.RemovePairingRequested(token)?;
        result?.Status()
    };
    match pair() {
        Ok(DevicePairingResultStatus::Paired | DevicePairingResultStatus::AlreadyPaired) => ok(),
        Ok(DevicePairingResultStatus::AuthenticationFailure | DevicePairingResultStatus::PairingCanceled) => fail("The code was not confirmed."),
        _ => fail("Could not pair. Put the device in pairing mode, keep it close and try again."),
    }
}

pub fn bluetooth_remove(id: &str) -> Value {
    if preview_mode() {
        return preview(|p| {
            for d in p["bluetooth"]["devices"].as_array_mut().into_iter().flatten() {
                if d["id"] == json!(id) { d["paired"] = json!(false); d["connected"] = json!(false); }
            }
            ok()
        });
    }
    com();
    let unpair = || -> windows::core::Result<DeviceUnpairingResultStatus> {
        DeviceInformation::CreateFromIdAsync(&HSTRING::from(id))?.join()?.Pairing()?.UnpairAsync()?.join()?.Status()
    };
    match unpair() {
        Ok(DeviceUnpairingResultStatus::Unpaired | DeviceUnpairingResultStatus::AlreadyUnpaired) => ok(),
        _ => fail("Windows could not remove this device."),
    }
}

/* ---------- adapters ---------- */

fn address(a: &SOCKET_ADDRESS) -> String {
    unsafe {
        if a.lpSockaddr.is_null() {
            return String::new();
        }
        match (*a.lpSockaddr).sa_family {
            AF_INET => Ipv4Addr::from(u32::from_be((*(a.lpSockaddr as *const SOCKADDR_IN)).sin_addr.S_un.S_addr)).to_string(),
            AF_INET6 => Ipv6Addr::from((*(a.lpSockaddr as *const SOCKADDR_IN6)).sin6_addr.u.Byte).to_string(),
            _ => String::new(),
        }
    }
}

unsafe fn string(p: *const u16) -> String {
    let mut len = 0;
    while !p.is_null() && *p.add(len) != 0 {
        len += 1;
    }
    if p.is_null() { String::new() } else { String::from_utf16_lossy(std::slice::from_raw_parts(p, len)) }
}

pub fn adapters() -> Vec<Value> {
    let mut size = 32 * 1024u32;
    let mut out = Vec::new();
    for _ in 0..3 {
        // u64 keeps the buffer aligned for the structures inside.
        let mut buf = vec![0u64; size as usize / 8 + 1];
        let first = buf.as_mut_ptr().cast::<IP_ADAPTER_ADDRESSES_LH>();
        let code = unsafe { GetAdaptersAddresses(AF_UNSPEC as u32, GAA_FLAG_INCLUDE_GATEWAYS, null(), first, &mut size) };
        if code == 111 {
            continue; // the buffer was too small, size holds the needed size
        }
        if code != 0 {
            break;
        }
        let mut next = first as *const IP_ADAPTER_ADDRESSES_LH;
        while let Some(a) = unsafe { next.as_ref() } {
            next = a.Next;
            let kind = match a.IfType { 6 => "Ethernet", 71 => "Wi-Fi", _ => continue };
            let (mut ip, mut ip6) = (String::new(), String::new());
            let mut unicast = a.FirstUnicastAddress;
            while let Some(u) = unsafe { unicast.as_ref() } {
                let value = address(&u.Address);
                if value.contains(':') { if ip6.is_empty() { ip6 = value; } } else if ip.is_empty() { ip = value; }
                unicast = u.Next;
            }
            let gateway = unsafe { a.FirstGatewayAddress.as_ref() }.map(|g| address(&g.Address)).unwrap_or_default();
            let mut dns = Vec::new();
            let mut server = a.FirstDnsServerAddress;
            while let Some(d) = unsafe { server.as_ref() } {
                dns.push(address(&d.Address));
                server = d.Next;
            }
            let connected = a.OperStatus == 1;
            let mac: Vec<String> = a.PhysicalAddress.iter().take(a.PhysicalAddressLength as usize).map(|b| format!("{b:02X}")).collect();
            out.push(json!({
                "guid": unsafe { std::ffi::CStr::from_ptr(a.AdapterName.cast()) }.to_string_lossy(), "name": unsafe { string(a.FriendlyName) }, "kind": kind, "device": unsafe { string(a.Description) }, "connected": connected,
                "speed": if connected && a.TransmitLinkSpeed != u64::MAX { a.TransmitLinkSpeed / 1_000_000 } else { 0 },
                "ip": ip, "ip6": ip6, "gateway": gateway, "dns": dns.join(", "), "mac": mac.join(":")
            }));
        }
        break;
    }
    out.sort_by_key(|a| (a["connected"] != json!(true), a["gateway"] == json!("")));
    out
}

/// Read-only checks for --self-test.
pub fn self_test() -> Result<(), String> {
    let profile = wifi_profile("A&B", "WPA2PSK", "AES", "p<ss'word");
    if !profile.contains("<hex>412642</hex><name>A&amp;B</name>") || !profile.contains("<keyMaterial>p&lt;ss&apos;word</keyMaterial>") {
        return Err("Wi-Fi profile text is wrong".into());
    }
    if wifi_profile("Cafe", "open", "none", "").contains("sharedKey") {
        return Err("An open Wi-Fi profile must not hold a key".into());
    }
    for section in ["wifi", "bluetooth", "network"] {
        if read(section).is_none() {
            return Err(format!("Network section {section} is missing"));
        }
    }
    Ok(())
}
