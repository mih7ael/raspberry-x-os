//! Opens the app with administrator rights without the Windows prompt.
//! An elevated copy of the app makes a scheduled task. A normal start runs that task and ends. Only until the first setup
//! is finished the task also starts at the sign-in, because RunOnce did not always open the setup after Windows updates.
//! The task has a fixed program and fixed arguments, and it is only made when nobody but administrators
//! can change the app folder. Otherwise any program could swap the file and get administrator rights.
//! Without the task the app asks Windows for the rights as before.

use crate::shell::wide;
use crate::{app_root, hidden_command, preview_mode};
use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::ptr::null_mut;
use std::sync::OnceLock;
use std::time::{Duration, Instant};
use windows::core::HSTRING;
use windows::Win32::Storage::EnhancedStorage::PKEY_AppUserModel_ID;
use windows::Win32::System::Com::StructuredStorage::PROPVARIANT;
use windows::Win32::System::Com::{CoInitializeEx, COINIT_MULTITHREADED};
use windows::Win32::UI::Shell::PropertiesSystem::{IPropertyStore, SHGetPropertyStoreFromParsingName, GPS_READWRITE};
use windows_sys::Win32::Foundation::{CloseHandle, LocalFree, WAIT_TIMEOUT};
use windows_sys::Win32::Security::Authorization::ConvertSidToStringSidW;
use windows_sys::Win32::Security::{GetTokenInformation, TokenUser, TOKEN_QUERY, TOKEN_USER};
use windows_sys::Win32::System::Diagnostics::ToolHelp::{CreateToolhelp32Snapshot, Process32FirstW, Process32NextW, PROCESSENTRY32W, TH32CS_SNAPPROCESS};
use windows_sys::Win32::System::Threading::{CreateMutexW, GetCurrentProcess, OpenProcess, OpenProcessToken, QueryFullProcessImageNameW, WaitForSingleObject, PROCESS_QUERY_LIMITED_INFORMATION};
use windows_sys::Win32::UI::Shell::SetCurrentProcessExplicitAppUserModelID;
use windows_sys::Win32::UI::WindowsAndMessaging::{
    AllowSetForegroundWindow, EnumWindows, GetLastActivePopup, GetWindow, GetWindowTextLengthW, GetWindowThreadProcessId, IsIconic, IsWindowVisible, SetForegroundWindow, ShowWindow, GW_OWNER, SW_RESTORE,
};
use winreg::{enums::HKEY_LOCAL_MACHINE, RegKey};

/// The task starts the app with this argument, so a task without administrator rights cannot start itself again.
pub const FROM_TASK: &str = "--from-task";
pub const OS_FOLDER: &str = r"C:\RaspberryX";
const ANY_PROCESS: u32 = u32::MAX;

fn user_sid() -> Option<String> {
    unsafe {
        let mut token = null_mut();
        if OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &mut token) == 0 {
            return None;
        }
        // u64 keeps the buffer aligned for TOKEN_USER.
        let mut data = [0u64; 32];
        let mut size = 0;
        let read = GetTokenInformation(token, TokenUser, data.as_mut_ptr().cast(), std::mem::size_of_val(&data) as u32, &mut size) != 0;
        CloseHandle(token);
        let mut text = null_mut();
        if !read || ConvertSidToStringSidW((*data.as_ptr().cast::<TOKEN_USER>()).User.Sid, &mut text) == 0 {
            return None;
        }
        let len = (0..).take_while(|i| *text.add(*i) != 0).count();
        let sid = String::from_utf16_lossy(std::slice::from_raw_parts(text, len));
        LocalFree(text.cast());
        Some(sid)
    }
}

/// Every user has an own task, because a task runs as one user.
fn task_name(sid: &str) -> String {
    format!("Raspberry X {sid}")
}

fn system_tool(name: &str) -> String {
    let windows = std::env::var("SystemRoot").unwrap_or_else(|_| r"C:\Windows".into());
    format!(r"{windows}\System32\{name}")
}

fn schtasks(args: &[&str]) -> Option<String> {
    let args: Vec<String> = args.iter().map(|a| a.to_string()).collect();
    let out = hidden_command(&system_tool("schtasks.exe"), &args).output().ok()?;
    out.status.success().then(|| String::from_utf8_lossy(&out.stdout).into_owned())
}

fn inside(path: &Path, folder: &str) -> bool {
    let (path, folder) = (path.to_string_lossy().to_lowercase(), folder.trim_end_matches('\\').to_lowercase());
    !folder.is_empty() && !path.contains("..") && path.starts_with(&format!("{folder}\\"))
}

/// The ISO puts the app and its first-logon script in this folder. RaspberryX-Manager.exe never does.
pub fn in_iso_folder() -> bool {
    let root = app_root();
    root.join("FirstLogonSetup.cmd").is_file() && inside(&root.join("x"), OS_FOLDER)
}

pub const OS_KEY: &str = r"SOFTWARE\Raspberry X OS";
const OS_MARK: &str = "InstalledFromIso";
/// "Install on this PC" sets this one instead (thispc.rs). FirstLogonSetup.cmd must never see such a PC as a fresh install.
pub const OWN_PC_MARK: &str = "InstalledOnThisPc";

pub fn own_folder_mark() -> bool {
    RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(OS_KEY).and_then(|k| k.get_value::<u32, _>(OWN_PC_MARK)).is_ok_and(|v| v == 1)
}

/// A normal Windows where the user chose "Install on this PC". Tweaker.ps1 looks for the same mark.
pub fn is_own_pc() -> bool {
    static FOUND: OnceLock<bool> = OnceLock::new();
    *FOUND.get_or_init(|| inside(&app_root().join("x"), OS_FOLDER) && own_folder_mark() && !is_marked_os())
}

/// Windows Setup sets the mark while it installs from our ISO (autounattend.xml). An older ISO did not have it yet, but
/// Windows keeps the answer file. A copy of the app folder on another PC has neither. Tweaker.ps1 checks the same.
pub fn is_marked_os() -> bool {
    static FOUND: OnceLock<bool> = OnceLock::new();
    *FOUND.get_or_init(|| {
        let windows = std::env::var("SystemRoot").unwrap_or_else(|_| r"C:\Windows".into());
        has_mark()
            || [r"Panther\unattend.xml", r"Panther\Unattend\unattend.xml", r"System32\Sysprep\unattend.xml"]
                .iter()
                .any(|file| std::fs::read(Path::new(&windows).join(file)).is_ok_and(|text| is_our_answer(&String::from_utf8_lossy(&text))))
    })
}

fn has_mark() -> bool {
    RegKey::predef(HKEY_LOCAL_MACHINE).open_subkey(OS_KEY).and_then(|k| k.get_value::<u32, _>(OS_MARK)).is_ok_and(|v| v == 1)
}

fn is_our_answer(text: &str) -> bool {
    text.contains(r"RaspberryX\FirstLogonSetup.cmd")
}

/// A big Windows update can remove the answer file, so a PC from an older ISO gets the mark too.
pub fn keep_mark() {
    if !preview_mode() && crate::is_admin() && crate::rx_os() && !is_own_pc() && !has_mark() {
        let _ = RegKey::predef(HKEY_LOCAL_MACHINE).create_subkey(OS_KEY).and_then(|(k, _)| k.set_value(OS_MARK, &1u32));
    }
}

/// Program Files, or the folder of Raspberry X OS after its rights were set.
fn safe_place(exe: &Path) -> bool {
    let files: String = RegKey::predef(HKEY_LOCAL_MACHINE)
        .open_subkey(r"SOFTWARE\Microsoft\Windows\CurrentVersion")
        .and_then(|k| k.get_value("ProgramFilesDir"))
        .unwrap_or_default();
    inside(exe, &files) || ((in_iso_folder() || is_own_pc()) && inside(exe, OS_FOLDER))
}

/// RaspberryX-Manager.exe unpacks the app into this folder of Program Files and removes it at the end (single-exe.nsi).
pub fn is_unpacked() -> bool {
    app_root().file_name().is_some_and(|name| name == "RaspberryX-Manager-Temp")
}

/// Only an app in a protected folder may update itself.
pub fn in_safe_place() -> bool {
    own_exe().is_some_and(|exe| safe_place(&exe))
}

/// A folder directly on C: can be changed by every user until its rights are set.
/// Users keep the right to read and run, so the shortcuts work.
fn protect_os_folder() -> bool {
    if !in_iso_folder() && !is_own_pc() {
        return true;
    }
    set_folder_rights()
}

pub fn set_folder_rights() -> bool {
    let run = |args: &[&str]| {
        let args: Vec<String> = args.iter().map(|a| a.to_string()).collect();
        hidden_command(&system_tool("icacls.exe"), &args).status().is_ok_and(|s| s.success())
    };
    let content = format!(r"{OS_FOLDER}\*");
    run(&[OS_FOLDER, "/setowner", "*S-1-5-32-544", "/T", "/C", "/Q"])
        && run(&[OS_FOLDER, "/inheritance:r", "/grant:r", "*S-1-5-18:(OI)(CI)F", "*S-1-5-32-544:(OI)(CI)F", "*S-1-5-32-545:(OI)(CI)RX", "/Q"])
        && run(&[&content, "/reset", "/T", "/C", "/Q"])
}

fn escape(text: &str) -> String {
    text.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;")
}

fn task_xml(exe: &str, sid: &str, at_sign_in: bool) -> String {
    let (exe, sid) = (escape(exe), escape(sid));
    let triggers = if at_sign_in { format!("<Triggers><LogonTrigger><Enabled>true</Enabled><UserId>{sid}</UserId></LogonTrigger></Triggers>") } else { "<Triggers />".into() };
    // Priority 4 is normal. The default of tasks is below normal and would slow down the app and the tweaks.
    format!(
        r#"<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Author>Raspberry X</Author><Description>Opens Raspberry X Manager with administrator rights.</Description></RegistrationInfo>
  {triggers}
  <Principals><Principal id="Author"><UserId>{sid}</UserId><LogonType>InteractiveToken</LogonType><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>Parallel</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <Enabled>true</Enabled>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Priority>4</Priority>
  </Settings>
  <Actions Context="Author"><Exec><Command>{exe}</Command><Arguments>{FROM_TASK}</Arguments></Exec></Actions>
</Task>"#
    )
}

fn is_for(xml: &str, exe: &str) -> bool {
    xml.to_lowercase().contains(&format!("<command>{}</command>", escape(exe).to_lowercase()))
}

fn own_exe() -> Option<PathBuf> {
    std::env::current_exe().ok()
}

/// Makes the task. Needs administrator rights. Only on Raspberry X OS: on a normal Windows the user confirms every start
/// (user decision), and the task of an older version is removed.
pub fn register() -> Result<(), String> {
    if preview_mode() {
        return Ok(());
    }
    if !crate::rx_os() {
        unregister();
        return Ok(());
    }
    let (Some(exe), Some(sid)) = (own_exe(), user_sid()) else { return Err("Windows did not name the user or the program".into()) };
    if !crate::is_admin() {
        return Err("Administrator rights are missing".into());
    }
    if !safe_place(&exe) {
        return Err("The app folder is not protected, so Windows keeps asking".into());
    }
    if !protect_os_folder() {
        return Err("The rights of the app folder could not be set".into());
    }
    let exe = exe.to_string_lossy();
    make_task(&task_name(&sid), &task_xml(&exe, &sid, opens_at_sign_in()))
}

fn make_task(name: &str, xml: &str) -> Result<(), String> {
    // The app folder and not the temp folder: another program must not be able to change this file.
    let file = app_root().join("launch-task.xml");
    let text: Vec<u8> = std::iter::once(0xFEFFu16).chain(xml.encode_utf16()).flat_map(u16::to_le_bytes).collect();
    std::fs::write(&file, text).map_err(|e| e.to_string())?;
    let made = schtasks(&["/create", "/tn", name, "/xml", &file.to_string_lossy(), "/f"]);
    let _ = std::fs::remove_file(&file);
    made.map(|_| ()).ok_or_else(|| "Windows did not save the task".into())
}

fn opens_at_sign_in() -> bool {
    crate::setuplock::unfinished() || crate::setuplock::comes_back()
}

fn starts_at_sign_in(xml: &str) -> bool {
    xml.contains("<LogonTrigger")
}

/// Runs in the background at every elevated start and after the setup: makes or repairs the task.
pub fn keep_ready() {
    if preview_mode() || !crate::is_admin() {
        return;
    }
    let (Some(exe), Some(sid)) = (own_exe(), user_sid()) else { return };
    let ready = schtasks(&["/query", "/tn", &task_name(&sid), "/xml"]).is_some_and(|xml| is_for(&xml, &exe.to_string_lossy()) && starts_at_sign_in(&xml) == opens_at_sign_in());
    if ready != crate::rx_os() {
        let _ = register();
    }
}

/// The same id as in tauri.conf.json. The shortcuts have it too.
pub const APP_ID: &str = "com.raspberryx.os";

/// Without this Windows does not know that the window belongs to the pinned shortcut and shows a second icon.
pub fn use_app_id() {
    unsafe { SetCurrentProcessExplicitAppUserModelID(wide(APP_ID).as_ptr()) };
}

/// Gives our own shortcuts the id too. Shortcuts that already have it stay as they are.
pub fn name_shortcuts() {
    if preview_mode() {
        return;
    }
    let folders = [
        ("ProgramData", r"Microsoft\Windows\Start Menu\Programs"),
        ("PUBLIC", "Desktop"),
        ("USERPROFILE", "Desktop"),
        ("APPDATA", r"Microsoft\Windows\Start Menu\Programs"),
        ("APPDATA", r"Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"),
    ];
    unsafe {
        let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
    }
    for (variable, folder) in folders {
        let Some(base) = std::env::var_os(variable) else { continue };
        let file = Path::new(&base).join(folder).join("Raspberry X Manager.lnk");
        if file.is_file() {
            let _ = name_shortcut(&file);
        }
    }
}

fn name_shortcut(file: &Path) -> windows::core::Result<()> {
    unsafe {
        let store: IPropertyStore = SHGetPropertyStoreFromParsingName(&HSTRING::from(file), None, GPS_READWRITE)?;
        if store.GetValue(&PKEY_AppUserModel_ID).is_ok_and(|v| v.to_string() == APP_ID) {
            return Ok(());
        }
        store.SetValue(&PKEY_AppUserModel_ID, &PROPVARIANT::from(APP_ID))?;
        store.Commit()
    }
}

const PIN_POLICY: &str = r"SOFTWARE\Policies\Microsoft\Windows\Explorer";
/// 1: Explorer has to read the pin. 2: done, so a user who removes the icon does not get it again.
const PIN_MARK: &str = "TaskbarPin";

/// No "Replace": the icons that the user has must stay. The ISO makes its own clean taskbar (FirstLogonCleanup.ps1).
const PIN_LAYOUT: &str = r#"<?xml version="1.0" encoding="utf-8"?>
<LayoutModificationTemplate xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification" xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout" xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout" xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout" Version="1">
  <CustomTaskbarLayoutCollection>
    <defaultlayout:TaskbarLayout>
      <taskbar:TaskbarPinList>
        <taskbar:DesktopApp DesktopApplicationLinkPath="%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\Raspberry X Manager.lnk" />
      </taskbar:TaskbarPinList>
    </defaultlayout:TaskbarLayout>
  </CustomTaskbarLayoutCollection>
</LayoutModificationTemplate>
"#;

fn pin_file() -> Option<PathBuf> {
    std::env::var_os("APPDATA").map(|base| Path::new(&base).join(r"Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Raspberry X Manager.lnk"))
}

/// "Install on this PC": puts the app on the taskbar, one time. An update calls this too, for a PC that was installed before.
/// Explorer reads the pins only when it starts, so it is restarted.
pub fn pin_once() {
    if preview_mode() || !crate::is_admin() || !is_own_pc() {
        return;
    }
    let machine = RegKey::predef(HKEY_LOCAL_MACHINE);
    let Ok((mark, _)) = machine.create_subkey(OS_KEY) else { return };
    if mark.get_value::<u32, _>(PIN_MARK).is_ok() {
        return;
    }
    let pinned = || pin_file().is_some_and(|file| file.is_file());
    if pinned() {
        let _ = mark.set_value(PIN_MARK, &2u32);
        return;
    }
    let Ok((policy, _)) = machine.create_subkey(PIN_POLICY) else { return };
    // Somebody else already manages the taskbar of this PC.
    if policy.get_value::<String, _>("StartLayoutFile").is_ok_and(|file| !file.is_empty()) {
        return;
    }
    let layout = app_root().join("TaskbarLayout.xml");
    let written = std::fs::write(&layout, PIN_LAYOUT)
        .and_then(|_| mark.set_value(PIN_MARK, &1u32))
        .and_then(|_| policy.set_value("StartLayoutFile", &layout.to_string_lossy().as_ref()))
        .and_then(|_| policy.set_value("LockedStartLayout", &1u32));
    if written.is_ok() {
        crate::new_explorer();
        for _ in 0..40 {
            if pinned() {
                break;
            }
            std::thread::sleep(Duration::from_millis(500));
        }
        if !pinned() {
            crate::errorlog::note("taskbar pin", "Windows did not add the icon in 20 seconds.");
        }
    }
    free_taskbar();
}

/// The taskbar is locked only until Explorer has read the pin. Also after a start that was cut off.
pub fn free_taskbar() {
    if preview_mode() || !crate::is_admin() || !is_own_pc() {
        return;
    }
    let machine = RegKey::predef(HKEY_LOCAL_MACHINE);
    let Ok((mark, _)) = machine.create_subkey(OS_KEY) else { return };
    if mark.get_value::<u32, _>(PIN_MARK).is_ok_and(|v| v == 1) {
        let unlocked = machine.create_subkey(PIN_POLICY).and_then(|(policy, _)| policy.set_value("LockedStartLayout", &0u32));
        if unlocked.is_ok() {
            let _ = mark.set_value(PIN_MARK, &2u32);
        }
    }
}

pub fn unregister() {
    if let Some(sid) = user_sid().filter(|_| !preview_mode()) {
        let _ = schtasks(&["/delete", "/tn", &task_name(&sid), "/f"]);
    }
}

fn copies(exe: &Path) -> HashSet<u32> {
    let name = exe.file_name().map(|n| n.to_string_lossy().to_lowercase()).unwrap_or_default();
    processes(|_, program| program == name)
}

/// True when this process has started another program. Its own console window (conhost) does not count.
pub fn has_child(pid: u32) -> bool {
    !processes(|parent, program| parent == pid && program != "conhost.exe").is_empty()
}

/// `wanted` gets the id of the parent process and the file name in small letters.
fn processes(wanted: impl Fn(u32, &str) -> bool) -> HashSet<u32> {
    let mut found = HashSet::new();
    unsafe {
        let list = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        let mut entry = PROCESSENTRY32W { dwSize: std::mem::size_of::<PROCESSENTRY32W>() as u32, ..std::mem::zeroed() };
        let mut more = Process32FirstW(list, &mut entry) != 0;
        while more {
            let end = entry.szExeFile.iter().position(|c| *c == 0).unwrap_or(0);
            if wanted(entry.th32ParentProcessID, &String::from_utf16_lossy(&entry.szExeFile[..end]).to_lowercase()) {
                found.insert(entry.th32ProcessID);
            }
            more = Process32NextW(list, &mut entry) != 0;
        }
        CloseHandle(list);
    }
    found
}

/// True while a program with this file name runs, for example Magnify.exe.
pub fn program_runs(name: &str) -> bool {
    !copies(Path::new(name)).is_empty()
}

/// The setup can be started by the task, RunOnce and the user at the same time. Only one copy may show it.
/// Waits a moment for a copy that is closing, for example during an update of the app.
pub fn only_setup() -> bool {
    unsafe {
        let lock = CreateMutexW(std::ptr::null(), 0, wide(r"Local\RaspberryXSetup").as_ptr());
        // Never closed: Windows frees it when this process ends.
        lock.is_null() || WaitForSingleObject(lock, 10_000) != WAIT_TIMEOUT
    }
}

/// Starts the app through the task. False when that did not work, then the caller asks Windows for the rights.
pub fn open_elevated(args: &[String]) -> bool {
    // The task cannot take arguments. Only the shortcut's own argument has no meaning and may get lost.
    if preview_mode() || args.iter().skip(1).any(|a| a != "--first-run") {
        return false;
    }
    let (Some(exe), Some(sid)) = (own_exe(), user_sid()) else { return false };
    let name = task_name(&sid);
    if !schtasks(&["/query", "/tn", &name, "/xml"]).is_some_and(|xml| is_for(&xml, &exe.to_string_lossy())) {
        return false;
    }
    let before = copies(&exe);
    // Without this the new window can open behind the others.
    unsafe { AllowSetForegroundWindow(ANY_PROCESS) };
    if schtasks(&["/run", "/tn", &name]).is_none() {
        return false;
    }
    let start = Instant::now();
    while start.elapsed() < Duration::from_secs(6) {
        if copies(&exe).iter().any(|pid| !before.contains(pid)) {
            return true;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    false
}

/// Takes the lock with this name until this process ends. False when another copy keeps it.
fn take_lock(name: &str, wait: u32) -> bool {
    unsafe {
        let lock = CreateMutexW(std::ptr::null(), 0, wide(name).as_ptr());
        // Null: a copy with more rights made it, so it runs.
        if lock.is_null() {
            return false;
        }
        let free = WaitForSingleObject(lock, wait) != WAIT_TIMEOUT;
        if !free {
            CloseHandle(lock);
        }
        free
    }
}

fn program_of(pid: u32) -> Option<String> {
    unsafe {
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if process.is_null() {
            return None;
        }
        let mut path = [0u16; 1024];
        let mut len = path.len() as u32;
        let read = QueryFullProcessImageNameW(process, 0, path.as_mut_ptr(), &mut len) != 0;
        CloseHandle(process);
        read.then(|| String::from_utf16_lossy(&path[..len as usize]))
    }
}

unsafe extern "system" fn find_main(hwnd: windows_sys::Win32::Foundation::HWND, found: isize) -> i32 {
    let (pids, window) = &mut *(found as *mut (HashSet<u32>, windows_sys::Win32::Foundation::HWND));
    let mut pid = 0;
    GetWindowThreadProcessId(hwnd, &mut pid);
    if pids.contains(&pid) && IsWindowVisible(hwnd) != 0 && GetWindow(hwnd, GW_OWNER).is_null() && GetWindowTextLengthW(hwnd) > 0 {
        *window = hwnd;
        return 0;
    }
    1
}

/// Brings the window of another copy of this program to the front. False when it has none (yet).
fn show_other(exe: &Path) -> bool {
    let own = std::process::id();
    let pids: HashSet<u32> = copies(exe).into_iter().filter(|pid| *pid != own && program_of(*pid).is_some_and(|p| p.eq_ignore_ascii_case(&exe.to_string_lossy()))).collect();
    let mut found: (HashSet<u32>, windows_sys::Win32::Foundation::HWND) = (pids, null_mut());
    unsafe {
        EnumWindows(Some(find_main), &mut found as *mut _ as isize);
        let window = found.1;
        if window.is_null() {
            return false;
        }
        if IsIconic(window) != 0 {
            ShowWindow(window, SW_RESTORE);
        }
        // A question of the app, for example "Choose a file", is in front of its window.
        SetForegroundWindow(GetLastActivePopup(window));
    }
    true
}

/// Only one window of the app (user decision): two could change settings at the same time. A second start shows the first one.
/// The lock belongs to the folder, because "Install on this PC" opens the new copy while the old one closes.
/// A copy that closes gets a moment. When there is no window after it, the app opens anyway, so nobody is locked out.
pub fn only_window() -> bool {
    let Some(exe) = own_exe() else { return true };
    let name = format!("Local\\RaspberryXManager{}-{}", if preview_mode() { "Preview" } else { "" }, exe.to_string_lossy().to_lowercase().replace('\\', "/"));
    let start = Instant::now();
    while start.elapsed() < Duration::from_secs(15) {
        if take_lock(&name, 200) {
            return true;
        }
        if show_other(&exe) {
            // `open_elevated` looks for this new process. When it misses it, Windows would ask for the rights.
            std::thread::sleep(Duration::from_millis(1000));
            return false;
        }
    }
    true
}

/// Read-only checks for --self-test. Makes no task.
pub fn self_test() -> Result<(), String> {
    if !is_our_answer(r"<CommandLine>cmd.exe /c C:\RaspberryX\FirstLogonSetup.cmd</CommandLine>") || is_our_answer("<unattend></unattend>") {
        return Err("Raspberry X OS is not detected".into());
    }
    let sid = user_sid().filter(|s| s.starts_with("S-1-")).ok_or("The user could not be read")?;
    let exe = r"C:\Program Files\Raspberry X & Co\RaspberryX.exe";
    let xml = task_xml(exe, &sid, false);
    if starts_at_sign_in(&xml) || !xml.contains("<Triggers />") || !starts_at_sign_in(&task_xml(exe, &sid, true)) {
        return Err("The start at the sign-in is wrong".into());
    }
    if !is_for(&xml, exe) || is_for(&xml, r"C:\Other\RaspberryX.exe") || !xml.contains("Raspberry X &amp; Co") {
        return Err("The start task is wrong".into());
    }
    if !safe_place(Path::new(r"C:\Program Files\Raspberry X\RaspberryX.exe"))
        || safe_place(Path::new(r"C:\Program Files Copy\RaspberryX.exe"))
        || safe_place(Path::new(r"C:\Program Files\..\Users\Public\RaspberryX.exe"))
        || safe_place(Path::new(r"C:\Users\Public\Desktop\RaspberryX.exe"))
    {
        return Err("The start task would be made for an unsafe folder".into());
    }
    let own = own_exe().ok_or("The program path could not be read")?;
    if !copies(&own).contains(&std::process::id()) {
        return Err("The running copies of the app are not found".into());
    }
    let lock = format!("Local\\RaspberryXSelfTest{}", std::process::id());
    let second = lock.clone();
    if !take_lock(&lock, 0) || std::thread::spawn(move || take_lock(&second, 0)).join().unwrap_or(true) {
        return Err("The app could open twice".into());
    }
    if !program_of(std::process::id()).is_some_and(|p| p.eq_ignore_ascii_case(&own.to_string_lossy())) {
        return Err("The path of a running copy is not read".into());
    }
    let start = ["app", "--whats-this"].map(String::from);
    if open_elevated(&start) {
        return Err("The start task ignores arguments".into());
    }
    Ok(())
}
