//! Popular apps that can be installed from the app. winget (part of Windows) downloads each one from
//! its maker and checks the file. Only the entries of this list can be installed.
//! The Raspberry X Launcher is not in winget. It comes from its own GitHub releases.

use crate::{fail, ok, preview_mode, shell, system};
use serde_json::{json, Value};
use std::sync::Mutex;

struct App {
    id: &'static str,
    name: &'static str,
    group: &'static str,
    about: &'static str,
    /// Start of the name in the list of installed apps.
    installed_as: &'static str,
}

const fn app(group: &'static str, id: &'static str, name: &'static str, about: &'static str, installed_as: &'static str) -> App {
    App { id, name, group, about, installed_as }
}

/// Id of the own launcher. Everything else is a winget id.
const LAUNCHER: &str = "RaspberryX.Launcher";
pub const LAUNCHER_REPO: &str = "mih7ael/raspberry-x-launcher";

/// Not in winget: the setup file comes from the NVIDIA page and must be signed by NVIDIA.
const NVIDIA: &str = "Nvidia.App";
/// Not in winget, and the AMD site lets only browsers download. The app opens the page.
const AMD: &str = "Amd.Software";
const AMD_PAGE: &str = "https://www.amd.com/en/support/download/drivers.html";
const GRAPHICS: &str = "Graphics";
const BROWSERS: &str = "Browsers";

/// Their installers belong to the user and refuse administrator rights or then put the app in the wrong place.
const AS_USER: [&str; 3] = ["Discord.Discord", "Spotify.Spotify", "Roblox.Roblox"];

const APPS: [App; 20] = [
    app("Raspberry X", LAUNCHER, "RX Launcher", "Official launcher from Raspberry X", "raspberry x launcher"),
    app(GRAPHICS, NVIDIA, "NVIDIA App", "Your PC has an NVIDIA graphics card. Keeps its driver up to date", "nvidia app"),
    app(GRAPHICS, AMD, "AMD Software", "Your PC has an AMD graphics card. Keeps its driver up to date. Opens the AMD page in your browser", "amd software"),
    app(GRAPHICS, "Intel.IntelDriverAndSupportAssistant", "Intel Driver & Support Assistant", "Your PC has Intel graphics. Keeps the driver up to date", "intel\u{ae} driver"),
    app(BROWSERS, "Google.Chrome.EXE", "Google Chrome", "Browser from Google", "google chrome"),
    app(BROWSERS, "Mozilla.Firefox", "Mozilla Firefox", "Open source browser from Mozilla", "mozilla firefox"),
    app("Games", "Valve.Steam", "Steam", "Game store and library", "steam"),
    app("Games", "EpicGames.EpicGamesLauncher", "Epic Games Launcher", "Fortnite and the Epic store", "epic games launcher"),
    app("Games", "GOG.Galaxy", "GOG Galaxy", "Games without copy protection", "gog galaxy"),
    app("Games", "ElectronicArts.EADesktop", "EA app", "Games from EA", "ea app"),
    app("Games", "Ubisoft.Connect", "Ubisoft Connect", "Games from Ubisoft", "ubisoft connect"),
    app("Games", "Blizzard.BattleNet", "Battle.net", "Games from Blizzard and Activision", "battle.net"),
    app("Games", "Roblox.Roblox", "Roblox", "Play Roblox games", "roblox player"),
    app("Games", "Mojang.MinecraftLauncher", "Minecraft Launcher", "Java and Bedrock edition", "minecraft launcher"),
    app("Chat", "Discord.Discord", "Discord", "Voice and text chat", "discord"),
    app("Music and video", "Spotify.Spotify", "Spotify", "Music and podcasts", "spotify"),
    app("Record", "OBSProject.OBSStudio", "OBS Studio", "Record and stream your screen", "obs studio"),
    app("Tools", "7zip.7zip", "7-Zip", "Open and make archives", "7-zip"),
    app("Tools", "RARLab.WinRAR", "WinRAR", "Open and make archives", "winrar"),
    app("Hardware", "Guru3D.Afterburner", "MSI Afterburner", "Graphics card tuning", "msi afterburner"),
];

static INSTALLING: Mutex<()> = Mutex::new(());
static PREVIEW: Mutex<Vec<String>> = Mutex::new(Vec::new());

/// An app that waits for its turn or is being installed.
struct Job {
    id: String,
    /// winget or the download, 0 while nothing runs.
    pid: u32,
    /// The setup of the app itself runs. Stopping it halfway could leave a broken app.
    setup: bool,
    cancelled: bool,
}
static JOBS: Mutex<Vec<Job>> = Mutex::new(Vec::new());

fn with_job<T>(id: &str, work: impl FnOnce(&mut Job) -> T) -> Option<T> {
    JOBS.lock().unwrap_or_else(|e| e.into_inner()).iter_mut().find(|j| j.id == id).map(work)
}

fn started(id: &str, pid: u32) {
    with_job(id, |job| {
        job.pid = pid;
        // Cancelled in the moment before it started.
        if job.cancelled {
            shell::stop(pid);
        }
    });
}

fn ended(id: &str) {
    with_job(id, |job| job.pid = 0);
}

/// From here on the install cannot be cancelled. False when it already was.
fn setup_begins(id: &str) -> bool {
    with_job(id, |job| {
        job.pid = 0;
        job.setup = !job.cancelled;
        job.setup
    })
    .unwrap_or(true)
}

/// Stops the waiting or the download. A setup that already runs is never stopped.
pub fn cancel(id: &str) -> Value {
    with_job(id, |job| {
        // winget starts the setup of the app as its own child.
        if job.setup || (job.pid != 0 && crate::launch::has_child(job.pid)) {
            return fail("The download is done and the setup already runs. Stopping it now could break the app. You can uninstall it when it is finished.");
        }
        if job.pid != 0 && !job.cancelled && !shell::stop(job.pid) {
            return fail("It is too late to cancel, the install is almost finished.");
        }
        job.cancelled = true;
        ok()
    })
    .unwrap_or_else(|| fail("This app is not being installed anymore."))
}

pub fn reset_preview() {
    PREVIEW.lock().unwrap_or_else(|e| e.into_inner()).clear();
}

/// Whole words only, so "Git" is not found in "GitHub Desktop".
fn matches(installed: &str, start: &str) -> bool {
    installed.strip_prefix(start).is_some_and(|rest| !rest.starts_with(|c: char| c.is_alphanumeric()))
}

/// For the choice in the ISO steps.
pub fn browsers() -> Value {
    json!(APPS.iter().filter(|a| a.group == BROWSERS).map(|a| json!({ "id": a.id, "name": a.name, "about": a.about })).collect::<Vec<_>>())
}

/// The browser and RX Launcher, when the user chose them while making the ISO. The first setup installs them after the tweaks.
pub fn setup_apps(root: &std::path::Path) -> Value {
    let chosen = if preview_mode() { json!({ "browser": "Google.Chrome.EXE", "launcher": true }) } else { crate::read_json(&root.join("Config").join("iso.json")).unwrap_or(Value::Null) };
    let list = APPS.iter().filter(|a| (a.group == BROWSERS && chosen["browser"] == json!(a.id)) || (a.id == LAUNCHER && chosen["launcher"] == json!(true)));
    json!(list.map(|a| json!({ "id": a.id, "name": a.name })).collect::<Vec<_>>())
}

pub fn read() -> Value {
    let done = PREVIEW.lock().unwrap_or_else(|e| e.into_inner()).clone();
    let names = system::installed_names();
    let cards = graphics_cards();
    let list: Vec<Value> = APPS
        .iter()
        .filter(|a| a.group != GRAPHICS || cards.contains(&a.id))
        .map(|a| json!({ "id": a.id, "name": a.name, "group": a.group, "about": a.about, "page": a.id == AMD, "installed": done.iter().any(|d| d == a.id) || names.iter().any(|n| matches(n, a.installed_as)) }))
        .collect();
    json!({ "apps": list, "ready": preview_mode() || winget().is_some() })
}

fn card_app(hardware_id: &str) -> Option<&'static str> {
    let id = hardware_id.to_ascii_uppercase();
    [("VEN_10DE", NVIDIA), ("VEN_1002", AMD), ("VEN_8086", "Intel.IntelDriverAndSupportAssistant")].into_iter().find(|(maker, _)| id.starts_with("PCI\\") && id.contains(maker)).map(|(_, app)| app)
}

/// The driver apps for the graphics cards in this PC. Works without a driver too, because it reads the number of the maker.
fn graphics_cards() -> Vec<&'static str> {
    use windows_sys::core::GUID;
    use windows_sys::Win32::Devices::DeviceAndDriverInstallation::*;
    const DISPLAY: GUID = GUID::from_u128(0x4d36e968_e325_11ce_bfc1_08002be10318);
    let mut found = Vec::new();
    unsafe {
        let set = SetupDiGetClassDevsW(&DISPLAY, std::ptr::null(), std::ptr::null_mut(), DIGCF_PRESENT);
        if set == -1 {
            return found;
        }
        let mut device = SP_DEVINFO_DATA { cbSize: std::mem::size_of::<SP_DEVINFO_DATA>() as u32, ..std::mem::zeroed() };
        let mut index = 0;
        while SetupDiEnumDeviceInfo(set, index, &mut device) != 0 {
            index += 1;
            let mut id = [0u16; 512];
            if SetupDiGetDeviceInstanceIdW(set, &device, id.as_mut_ptr(), id.len() as u32, std::ptr::null_mut()) != 0 {
                let end = id.iter().position(|c| *c == 0).unwrap_or(id.len());
                if let Some(app) = card_app(&String::from_utf16_lossy(&id[..end])).filter(|a| !found.contains(a)) {
                    found.push(app);
                }
            }
        }
        SetupDiDestroyDeviceInfoList(set);
    }
    found
}

fn winget() -> Option<String> {
    let path = std::path::Path::new(&std::env::var_os("LOCALAPPDATA")?).join(r"Microsoft\WindowsApps\winget.exe");
    // The file is an app alias, so only its directory entry can be read.
    std::fs::symlink_metadata(&path).ok().map(|_| path.to_string_lossy().to_string())
}

/// winget in the protected folder of Windows. Never start the alias of `winget()` with administrator rights:
/// every program of the user can replace it.
fn protected_winget() -> Option<std::path::PathBuf> {
    let base = std::path::Path::new(&std::env::var_os("ProgramFiles")?).join("WindowsApps");
    let version = |name: &str| -> Option<Vec<u32>> {
        let rest = name.strip_prefix("Microsoft.DesktopAppInstaller_")?.strip_suffix("_x64__8wekyb3d8bbwe")?;
        rest.split('.').map(|part| part.parse().ok()).collect()
    };
    let newest = std::fs::read_dir(base).ok()?.flatten().filter_map(|e| Some((version(&e.file_name().to_string_lossy())?, e.path().join("winget.exe")))).filter(|(_, exe)| exe.is_file()).max()?;
    Some(newest.1)
}

/// The app already has administrator rights, so Windows does not ask again. Behind the first setup nobody could see the question.
fn install_as_admin(id: &str, source: &str) -> Option<u32> {
    use std::process::Stdio;
    let args = ["install", "--id", id, "--exact", "--source", source, "--silent", "--accept-package-agreements", "--accept-source-agreements", "--disable-interactivity"].map(String::from);
    // Without pipes: an app that the installer starts would keep them open.
    let mut winget = crate::hidden_command(&protected_winget()?.to_string_lossy(), &args).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn().ok()?;
    started(id, winget.id());
    let status = winget.wait().ok();
    ended(id);
    status?.code().map(|code| code as u32)
}

pub fn install(id: &str) -> Value {
    let Some(app) = APPS.iter().find(|a| a.id == id) else { return fail("Unknown app.") };
    {
        let mut jobs = JOBS.lock().unwrap_or_else(|e| e.into_inner());
        if jobs.iter().any(|j| j.id == id) {
            return fail(&format!("{} is already being installed.", app.name));
        }
        jobs.push(Job { id: id.to_string(), pid: 0, setup: false, cancelled: false });
    }
    // One after the other: Windows allows only one installer at a time.
    let _turn = INSTALLING.lock().unwrap_or_else(|e| e.into_inner());
    let result = if with_job(id, |job| job.cancelled) == Some(true) { ok() } else { install_now(app) };
    let mut jobs = JOBS.lock().unwrap_or_else(|e| e.into_inner());
    let cancelled = jobs.iter().any(|j| j.id == id && j.cancelled);
    jobs.retain(|j| j.id != id);
    if cancelled {
        return json!({ "ok": false, "cancelled": true });
    }
    result
}

fn install_now(app: &App) -> Value {
    if app.id == AMD {
        return if preview_mode() { ok() } else { crate::open_target(AMD_PAGE) };
    }
    if preview_mode() {
        for _ in 0..30 {
            std::thread::sleep(std::time::Duration::from_millis(100));
            if with_job(app.id, |job| job.cancelled) == Some(true) {
                return ok();
            }
        }
        PREVIEW.lock().unwrap_or_else(|e| e.into_inner()).push(app.id.to_string());
        return ok();
    }
    if app.id == LAUNCHER {
        return install_launcher();
    }
    if app.id == NVIDIA {
        return install_nvidia();
    }
    let Some(winget) = winget() else { return fail("App Installer is missing. Install it from the Microsoft Store and try again.") };
    let source = if app.id.contains('.') { "winget" } else { "msstore" };
    let line = format!("\"{winget}\" install --id {} --exact --source {source} --silent --accept-package-agreements --accept-source-agreements --disable-interactivity", app.id);
    let as_admin = if crate::is_admin() && !AS_USER.contains(&app.id) { install_as_admin(app.id, source) } else { None };
    // 0xC0000135: this copy of winget cannot start by itself.
    let done = as_admin.filter(|code| *code != 0xC000_0135).or_else(|| shell::run_as_user_and_wait(&line, |pid| started(app.id, pid)));
    ended(app.id);
    match done {
        // 0, "already installed" and "no newer version"
        Some(0 | 0x8A15_0061 | 0x8A15_002B) => ok(),
        Some(code) => fail(&format!("{} was not installed (winget error 0x{code:08X}).", app.name)),
        None => fail("The installer could not be started."),
    }
}

fn download_launcher(folder: &std::path::Path) -> Result<String, String> {
    crate::selfupdate::download_release(LAUNCHER_REPO, "*_x64-setup.exe", folder, |pid| started(LAUNCHER, pid)).map_err(|e| format!("RX Launcher could not be downloaded. {e}"))
}

/// `check` only looks for the link. Else the file is downloaded and must have a valid signature of NVIDIA.
fn nvidia_script(folder: &str, check: bool) -> String {
    let load = if check {
        "Write-Output $u".to_string()
    } else {
        format!("$f=Join-Path {} 'NVIDIA-App-Setup.exe'; (New-Object Net.WebClient).DownloadFile($u, $f); $s=Get-AuthenticodeSignature -LiteralPath $f; if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch '(^|, )O=NVIDIA Corporation(,|$)') {{ Remove-Item -LiteralPath $f -Force; throw 'The downloaded file is not signed by NVIDIA.' }}; Write-Output $f", crate::ps_quote(folder))
    };
    format!(
        "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; try {{ $p=(Invoke-WebRequest 'https://www.nvidia.com/en-us/software/nvidia-app/' -UseBasicParsing -TimeoutSec 30).Content; $m=[regex]::Match($p, 'https://us\\.download\\.nvidia\\.com/nvapp/client/[0-9.]+/x64/NVIDIA_app_v[0-9.]+_x64\\.exe'); if (-not $m.Success) {{ throw 'NVIDIA changed its page. Download the app from nvidia.com.' }}; $u=$m.Value; {load} }} catch {{ Write-Output $_.Exception.Message; exit 1 }}"
    )
}

fn run_nvidia_script(folder: &str, check: bool) -> Result<String, String> {
    let (code, out, _) = crate::run_process_known("powershell.exe", &["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", &nvidia_script(folder, check)].map(String::from), |pid| started(NVIDIA, pid));
    if code == 0 { Ok(out.trim().to_string()) } else { Err(format!("NVIDIA App could not be downloaded. {}", crate::tail(out.trim(), 200))) }
}

/// Finds the link without downloading the file. Only for tests by hand (--test-nvidia-link).
pub fn test_nvidia_link() -> Result<String, String> {
    run_nvidia_script("", true)
}

fn install_nvidia() -> Value {
    if !crate::is_admin() || !crate::launch::in_safe_place() {
        return fail("Administrator rights are required to install the NVIDIA App.");
    }
    // It runs with administrator rights, so it is saved in the protected app folder and not in Temp.
    let folder = crate::app_root().join("Download");
    let _ = std::fs::remove_dir_all(&folder);
    if let Err(e) = std::fs::create_dir_all(&folder) {
        return fail(&format!("The file could not be saved. {e}"));
    }
    let result = match run_nvidia_script(&folder.to_string_lossy(), false) {
        Ok(_) if !setup_begins(NVIDIA) => ok(),
        // The window of NVIDIA opens, and the user accepts its license there.
        Ok(file) => match std::process::Command::new(file).status() {
            Ok(status) if status.success() => ok(),
            Ok(_) => fail("NVIDIA App was not installed."),
            Err(_) => fail("The installer could not be started."),
        },
        Err(message) => fail(&message),
    };
    let _ = std::fs::remove_dir_all(folder);
    result
}

fn install_launcher() -> Value {
    let folder = crate::unique_temp_dir("launcher");
    let result = match download_launcher(&folder) {
        Ok(_) if !setup_begins(LAUNCHER) => ok(),
        // The setup file installs for the signed-in user and needs no administrator rights.
        Ok(file) => match shell::run_as_user_and_wait(&format!("\"{file}\" /S"), |_| ()) {
            Some(0) => ok(),
            Some(code) => fail(&format!("RX Launcher was not installed (error {code}).")),
            None => fail("The installer could not be started."),
        },
        Err(message) => fail(&message),
    };
    let _ = std::fs::remove_dir_all(folder);
    result
}

/// Downloads and checks the setup file without installing it. Only for tests by hand (--test-launcher-download).
pub fn test_launcher_download() -> Result<u64, String> {
    let folder = crate::unique_temp_dir("launcher");
    let size = download_launcher(&folder).and_then(|file| std::fs::metadata(file).map(|m| m.len()).map_err(|e| e.to_string()));
    let _ = std::fs::remove_dir_all(folder);
    size
}

/// Cancels a waiting app and a download, but never a program that already started a setup.
fn test_cancel() -> Result<(), String> {
    const TEST: &str = "Self.Test";
    let add = || JOBS.lock().unwrap_or_else(|e| e.into_inner()).push(Job { id: TEST.into(), pid: 0, setup: false, cancelled: false });
    let clear = || JOBS.lock().unwrap_or_else(|e| e.into_inner()).retain(|j| j.id != TEST);
    let run = |program: &str, args: &[&str]| {
        let args: Vec<String> = args.iter().map(|a| a.to_string()).collect();
        crate::hidden_command(program, &args).stdout(std::process::Stdio::null()).spawn().map_err(|e| e.to_string())
    };
    if cancel(TEST)["ok"] != json!(false) {
        return Err("An app that is not being installed was cancelled".into());
    }
    add();
    let waiting = cancel(TEST)["ok"] == json!(true) && !setup_begins(TEST);
    clear();

    add();
    let mut download = run("ping.exe", &["-n", "20", "127.0.0.1"])?;
    started(TEST, download.id());
    let stopped = cancel(TEST)["ok"] == json!(true);
    if !stopped {
        let _ = download.kill();
    }
    let _ = download.wait();
    clear();

    add();
    let mut parent = run("cmd.exe", &["/c", "ping -n 4 127.0.0.1"])?;
    started(TEST, parent.id());
    for _ in 0..30 {
        if crate::launch::has_child(parent.id()) {
            break;
        }
        std::thread::sleep(std::time::Duration::from_millis(100));
    }
    let kept = cancel(TEST)["ok"] == json!(false) && parent.try_wait().is_ok_and(|end| end.is_none());
    let _ = parent.wait();
    clear();
    if waiting && stopped && kept { Ok(()) } else { Err(format!("Cancel an install: waiting={waiting} download={stopped} setup kept={kept}")) }
}

pub fn self_test() -> Result<(), String> {
    test_cancel()?;
    if !matches("git", "git") || matches("github desktop", "git") || !matches("steam", "steam") || !matches("7-zip 26.00 (x64)", "7-zip") {
        return Err("Installed apps are not recognized".into());
    }
    if card_app(r"PCI\VEN_10DE&DEV_2882") != Some(NVIDIA) || card_app(r"PCI\VEN_1002&DEV_744C") != Some(AMD) || card_app(r"ROOT\DISPLAY\0000").is_some() || card_app(r"PCI\VEN_15AD&DEV_0405").is_some() {
        return Err("The maker of the graphics card is not recognized".into());
    }
    let mut ids: Vec<&str> = APPS.iter().map(|a| a.id).collect();
    ids.sort();
    ids.dedup();
    if ids.len() != APPS.len() || ids.iter().any(|id| !id.chars().all(|c| c.is_ascii_alphanumeric() || ".-+".contains(c))) {
        return Err("The app list has a double or invalid id".into());
    }
    Ok(())
}
