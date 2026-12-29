// Browser-only mock so `npm run preview:mock` shows the app without the Tauri backend.
// The real app always calls the Rust commands and Tweaker.ps1.
import mockPlan from "./mockPlan.json";
import appList from "../../payload/RaspberryX/Tweaks/Overall/remove-apps.txt?raw";
import { KEPT_KEYS } from "./apps";
import type { AppState, OptionsConfig, OptionValues, Plan, ProfileKey, SystemData } from "./types";

const base = mockPlan as unknown as Plan;
const POWER: Record<string, [string, string]> = {
  Low: ["a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e51", "Raspberry X Low"],
  Balanced: ["a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52", "Raspberry X Balanced"],
  High: ["a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53", "Raspberry X Ultimate"],
};
const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));
const mockCancelled = new Set<string>();

// ?pc=1 shows the app of a normal Windows.
// ?offline=1 shows the Wi-Fi step of the setup.
// ?done=1 opens the app itself, without it the first-run setup is shown.
let applied: ProfileKey | null = new URLSearchParams(location.search).get("done") ? "High" : null;
let config: OptionsConfig = { removeEdge: true, disabled: [...KEPT_KEYS], windows: {} };
let power = applied ? POWER.High[0] : "381b4222-f694-41f0-9685-ff5bb260df2e";
const plans = new Set([power]);
let tamper = true;
/** Windows has an update until a moment after its Settings page was opened. */
let updatesOpened = 0;
const modes = [[2560, 1440], [1920, 1080]].flatMap(([width, height]) => [165, 120, 60].map((hz) => ({ width, height, hz })));
const system: SystemData = {
  display: { displays: [{ device: "d1", name: "Raspberry X Monitor", primary: true, width: 2560, height: 1440, hz: 165, modes }] },
  sound: { output: { name: "Headphones", volume: 60, muted: false }, input: { name: "Microphone", volume: 85, muted: false }, outputs: [{ id: "o1", name: "Headphones", active: true }, { id: "o2", name: "Speakers with a very long name (High Definition Audio Device)", active: false }], inputs: [{ id: "i1", name: "Microphone", active: true }] },
  bios: { board: "Raspberry X Board", version: "F19", date: "2024-09-02", memoryType: "DDR4", memorySpeed: 2666, memoryRated: 3200, virtualization: true },
  power: { monitorAc: 15, monitorDc: 5, sleepAc: 0, sleepDc: 15, button: 3, lid: 1, sleepButton: 1, mode: 1, modeWorks: true },
  apps: { apps: ["7-Zip", "Discord", "OBS Studio", "Steam"].map((name, i) => ({ id: name, name, publisher: "Publisher", version: `1.${i}`, sizeMb: 40 * i })) },
  startup: { apps: ["Discord", "Steam"].map((name, i) => ({ id: name, name, command: `${name}.exe`, enabled: i === 0 })) },
  time: { current: "b", zones: [{ id: "a", name: "(UTC+00:00) London" }, { id: "b", name: "(UTC+01:00) Berlin, Vienna" }] },
  wifi: { available: true, on: true, blocked: false, networks: [
    { ssid: "Raspberry X", signal: 92, secure: true, saved: true, connected: true, supported: true },
    { ssid: "Neighbor", signal: 55, secure: true, saved: false, connected: false, supported: true },
    { ssid: "Cafe", signal: 30, secure: false, saved: false, connected: false, supported: true },
    { ssid: "Company", signal: 48, secure: true, saved: false, connected: false, supported: false },
  ] },
  bluetooth: { available: true, on: true, devices: [{ id: "b1", name: "Wireless Controller", paired: true, connected: true }] },
  network: { adapters: [{ name: "Ethernet", kind: "Ethernet", device: "Gigabit adapter", connected: true, speed: 1000, ip: "192.168.1.20", ip6: "", gateway: "192.168.1.1", dns: "192.168.1.1", mac: "00-11-22-33-44-55" }] },
  store: { ready: true, apps: [["Raspberry X", "RX Launcher", "Official launcher from Raspberry X"], ["Graphics", "NVIDIA App", "Your PC has an NVIDIA graphics card. Keeps its driver up to date"], ["Browsers", "Google Chrome", "Browser from Google"], ["Games", "Steam", "Game store and library"], ["Games", "Epic Games Launcher", "Fortnite and the Epic store"], ["Music and video", "Spotify", "Music and podcasts"], ["Record", "OBS Studio", "Record and stream your screen"]].map(([group, name, about]) => ({ id: name === "RX Launcher" ? "RaspberryX.Launcher" : name, name, group, about, installed: name === "Steam", page: false })) },
  startMenu: { apps: ["Discord", "File Explorer", "Google Chrome", "Spotify", "Steam"].map((name) => ({ id: name, name, exe: `C:\\${name}.exe` })) },
  notices: { allowed: true, list: [["Discord", "Raspberry X", "Someone joined your voice channel.", 2], ["Steam", "Download finished", "Counter-Strike 2 is ready to play. This text is a little longer to see how it wraps.", 95]].map(([app, title, text, minutes], i) => ({ id: i, app: String(app), appId: String(app), title: String(title), text: String(text), at: Date.now() - Number(minutes) * 60_000 })) },
  about: { pcName: "RASPBERRY-X", pendingName: "", drives: [{ letter: "C:", label: "Windows", totalGb: 953, freeGb: 612 }] },
};

const DEVICES = [{ name: "PRO X SUPERLIGHT Wireless Mouse", kind: "mouse", battery: 87, charging: false }, { name: "Wireless keyboard", kind: "keyboard", battery: 42, charging: true }];
let taskbar: Record<string, unknown> = JSON.parse(new URLSearchParams(location.search).get("bar") ?? '{"enabled":false}');
/** A colored letter instead of the real app icon. */
const letter = (name: string) => `data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="hsl(${(name.length * 47) % 360} 60% 45%)"/><text x="32" y="44" font-size="34" font-family="Segoe UI" font-weight="700" text-anchor="middle" fill="#fff">${name.replace(/^.*[.\\\\]/, "")[0]?.toUpperCase() ?? "?"}</text></svg>`)}`;

function plan(profile: string, removeEdge: boolean, disabled: string[]): Plan {
  const off = new Set(disabled.map((k) => k.toLowerCase()));
  const split = <T extends { Key: string }>(list: T[]) => [list.filter((x) => !off.has(x.Key.toLowerCase())), list.filter((x) => off.has(x.Key.toLowerCase()))];
  const [Registry, r] = split(base.Registry);
  const [Services, s] = split(base.Services);
  const [Tasks, t] = split(base.Tasks);
  const [Commands, c] = split(base.Commands);
  return {
    ...base, SelectedProfile: profile as ProfileKey, PowerPlan: POWER[profile][1], EdgeRemovalPlanned: removeEdge,
    Registry, Services, Tasks, Commands, Skipped: { Registry: r, Services: s, Tasks: t, Commands: c },
    AppList: base.AppCatalog.filter((a) => !off.has(`app|${a}`.toLowerCase())),
  };
}

/** The same as the preview in parts.rs. */
const parts: Record<string, any> = {
  removable: { list: [{ id: "u1", name: "Windows cumulative update (KB5098122)", date: 1796800000 }, { id: "u2", name: ".NET Framework update (KB5098001)", date: 1796700000 }] },
  ip: { list: [
    { id: "Ethernet", connected: true, dhcp: true, servers: [], ip: "192.168.0.20", mask: "255.255.255.0", gateway: "192.168.0.1" },
    { id: "Wi-Fi", connected: true, dhcp: false, servers: ["1.1.1.1", "1.0.0.1"], ip: "192.168.0.21", mask: "255.255.255.0", gateway: "192.168.0.1" },
  ] },
  eee: { list: [{ id: "Ethernet", on: true }] },
  proxy: { on: false, address: "", bypass: "" },
  vpn: { list: [{ id: "Home", server: "vpn.example.com", connected: false }] },
  hotspot: { available: true, on: false, name: "RASPBERRY-X", password: "raspberry" },
  features: { list: ["NetFx3", "DirectPlay", "WindowsMediaPlayer", "Microsoft-Windows-Subsystem-Linux", "VirtualMachinePlatform", "Containers-DisposableClientVM", "Microsoft-Hyper-V-All"].map((id) => ({ id, on: id === "WindowsMediaPlayer" })) },
  languages: { list: [{ id: "en-US", display: true }, { id: "de-DE", display: false }] },
  keyboards: { list: [{ id: "0409:00000409" }, { id: "0407:00000407" }] },
  license: { active: true, key: "3V66T" },
  cleanup: { list: [{ id: "temp", bytes: 1.84e9 }, { id: "bin", bytes: 6.2e8 }, { id: "crashes", bytes: 9.6e7 }] },
  accent: { color: "#0078d4" },
  lock: { kind: "raspberry", picture: "" },
  fonts: { list: [{ id: "Raspberry Sans" }] },
  mixer: { sounds: true, list: [{ id: "Discord", volume: 80, muted: false }, { id: "Spotify", volume: 55, muted: true }] },
  pointer: { size: 1, black: false },
  touchpad: { tap: true, reverse: true, speed: 10, sensitivity: 2 },
  tools: { magnifier: false, narrator: false },
  account: { local: true, name: "Raspberry", login: "Raspberry" },
  undo: { saved: true, late: false, at: "2026-12-21T12:00:00Z" },
  compact: { on: false },
  spatial: { available: true, on: false },
  scale: { list: [{ id: "a", scale: 100, scales: [100, 125, 150, 175, 200], hdr: false }] },
};
async function changePart(name: string, action: string, data: any) {
  await wait(500);
  if (name === "lock") parts.lock = { kind: action === "pick" ? "custom" : action, picture: "" };
  const part = parts[name] ?? {};
  const same = (x: any) => x.id === data.id;
  if (part.list && action === "add" && data.id) part.list.push(data);
  else if (part.list && action === "remove") part.list = part.list.filter((x: any) => !same(x));
  else if (part.list && action === "use") part.list.forEach((x: any) => (x.display = same(x)));
  else if (part.list && action === "clean") part.list.forEach((x: any) => data.ids.includes(x.id) && (x.bytes = 0));
  else if (action === "connect" || action === "disconnect") part.list.find(same).connected = action === "connect";
  else if (["dns", "static", "dhcp", "set"].includes(action)) {
    const target = part.list && data.id ? part.list.find(same) : part;
    Object.assign(target, data);
    if (action === "static" || action === "dhcp") target.dhcp = action === "dhcp";
  }
  return { ok: true, restart: name === "removable" || name === "features" || action === "revert" };
}

// ?done=1&updated=app shows the steps after an update of the app, ?updated=tweaks one with new tweaks, ?changed=1 the check after a Windows update.
let updated = new URLSearchParams(location.search).get("updated");
let changed = new URLSearchParams(location.search).has("changed");
const CHANGED = [
  ["setting", "No suggested content in Settings", "SubscribedContent-338393Enabled", ""], ["setting", "No suggested content in Settings", "SubscribedContent-353698Enabled", ""],
  ["setting", "File Explorer is not loaded in advance", "ShouldPrelaunchFileExplorer", ""], ["service", "Telemetry", "DiagTrack", ""],
  ["task", "Background task off", "QueueReporting", ""], ["task", "Background task off", "MapsUpdateTask", ""],
  ["setting", "SmartScreen", "EnableSmartScreen", "SmartScreen warns you before you open an unknown app."],
].map(([Kind, Title, Name, Warning]) => ({ Key: Name, Kind, Title, Name, Warning }));

const state = (withPlan: boolean): AppState => ({
  windowsName: "Windows 11 Pro 26H2", rxOs: !new URLSearchParams(location.search).has("pc"), ownPc: new URLSearchParams(location.search).has("own"), copiedOs: new URLSearchParams(location.search).has("copied"), setupDone: applied !== null, setupResume: 0, setupStep: new URLSearchParams(location.search).has("step") ? { step: new URLSearchParams(location.search).get("step") as "profile", profile: "Low" } : null, newTweaks: updated === "tweaks", appUpdated: updated !== null, appliedProfile: applied, appliedAt: applied && "2026-12-21T12:00:00Z", config,
  plan: withPlan ? plan(applied ?? "High", config.removeEdge, config.disabled) : null,
  powerPlans: [["381b4222-f694-41f0-9685-ff5bb260df2e", "Balanced"], ...Object.values(POWER).filter(([id]) => plans.has(id))].map(([id, name]) => ({ id, name, active: id === power })),
  baseDir: "C:\\RaspberryX", logDir: "C:\\RaspberryX\\Logs", version: "1.0.0", elevated: true,
});

/** The same groups as remove-apps.txt. */
const ISO_APPS = (() => {
  const here = "Clipchamp.Clipchamp MSTeams Microsoft.BingNews Microsoft.BingSearch Microsoft.BingWeather Microsoft.GamingApp Microsoft.GetHelp Microsoft.MicrosoftOfficeHub Microsoft.MicrosoftSolitaireCollection Microsoft.MicrosoftStickyNotes Microsoft.OneDriveSync Microsoft.OutlookForWindows Microsoft.PowerAutomateDesktop Microsoft.ScreenSketch Microsoft.StorePurchaseApp Microsoft.Todos Microsoft.Windows.DevHome Microsoft.Windows.Photos Microsoft.WindowsAlarms Microsoft.WindowsCalculator Microsoft.WindowsCamera Microsoft.WindowsFeedbackHub Microsoft.WindowsNotepad Microsoft.WindowsSoundRecorder Microsoft.WindowsStore Microsoft.WindowsTerminal Microsoft.XboxGamingOverlay Microsoft.XboxSpeechToTextOverlay Microsoft.YourPhone Microsoft.ZuneMusic MicrosoftCorporationII.QuickAssist MicrosoftWindows.Client.WebExperience MicrosoftWindows.CrossDevice".split(" ");
  let group = "";
  return appList.split(/\r?\n/).flatMap((line) => {
    if (line.startsWith("#")) group = line.slice(1).split("(")[0].trim();
    return !line || line.startsWith("#") ? [] : [{ id: line, group, here: here.includes(line) }];
  });
})();

let looks = 0;

/* eslint-disable @typescript-eslint/no-explicit-any */
export async function handle(command: string, a: any): Promise<unknown> {
  const ok = { ok: true };
  switch (command) {
    case "finish_app_update": updated = null; return ok;
    case "check_tweaks": await wait(600); return { ok: true, changed: changed ? CHANGED : [] };
    case "repair_tweaks": await wait(900); changed = false; return { ok: true, failed: 0 };
    case "keep_tweaks": changed = false; return ok;
    case "get_boot": return state(false);
    case "get_state": await wait(700); return state(true);
    case "get_options": return { config, options: base.WindowsOptions.map((o) => ({ ...o, Current: config.windows[o.Key] ?? o.Value })) };
    case "set_options": config = { ...config, windows: { ...config.windows, ...(a.values as OptionValues) } }; return { ok: true, config };
    case "preview_plan": await wait(200); return plan(a.profile, a.removeEdge, a.disabled);
    case "apply_profile":
      await wait(1500);
      applied = a.profile; power = POWER[a.profile][0]; plans.add(power);
      config = { removeEdge: a.removeEdge, disabled: a.disabled, windows: a.windows };
      return { ok: true, exitCode: 0, result: plan(a.profile, a.removeEdge, a.disabled) };
    case "get_system":
      if (a.section === "network" && new URLSearchParams(location.search).has("offline")) return { adapters: [] };
      return structuredClone(system[a.section as keyof SystemData]);
    case "set_display_mode": Object.assign(system.display.displays[0], { width: a.width, height: a.height, hz: a.hz }); return ok;
    case "set_sound": {
      const device = a.input ? system.sound.input : system.sound.output;
      if (device && a.volume !== null) device.volume = a.volume;
      if (device && a.muted !== null) device.muted = a.muted;
      return ok;
    }
    case "set_sound_device": {
      const list = a.input ? system.sound.inputs : system.sound.outputs;
      list.forEach((d) => (d.active = d.id === a.id));
      const device = a.input ? system.sound.input : system.sound.output;
      if (device) device.name = list.find((d) => d.active)?.name ?? "";
      return ok;
    }
    case "wifi_scan": await wait(900); return structuredClone(system.wifi);
    case "wifi_radio": system.wifi.on = a.on; return ok;
    case "wifi_connect": await wait(900); system.wifi.networks.forEach((n) => { n.connected = n.ssid === a.ssid; n.saved ||= n.connected; }); return ok;
    case "wifi_disconnect": system.wifi.networks.forEach((n) => (n.connected = false)); return ok;
    case "wifi_forget": system.wifi.networks.forEach((n) => { if (n.ssid === a.ssid) n.saved = n.connected = false; }); return ok;
    case "bluetooth_search": await wait(1200); if (system.bluetooth.devices.length < 2) system.bluetooth.devices.push({ id: "b2", name: "Headset", paired: false, connected: false }); return structuredClone(system.bluetooth);
    case "bluetooth_power": system.bluetooth.on = a.on; return ok;
    case "bluetooth_pair": case "bluetooth_remove": await wait(700); system.bluetooth.devices.forEach((d) => { if (d.id === a.id) d.paired = d.connected = command === "bluetooth_pair"; }); return ok;
    case "cancel_install": mockCancelled.add(a.id); return ok;
    case "install_app": mockCancelled.delete(a.id); await wait(3000); if (mockCancelled.delete(a.id)) return { ok: false, cancelled: true }; system.store.apps.forEach((x) => { if (x.id === a.id) x.installed = true; }); return ok;
    case "get_taskbar": case "bar_config": return structuredClone(taskbar);
    case "save_taskbar": taskbar = { ...taskbar, ...a.config, enabled: taskbar.enabled }; return ok;
    case "device_batteries": return DEVICES;
    case "get_protection": await wait(200); return { ok: true, active: true, tamper, realtime: tamper, cloud: tamper, samples: tamper };
    case "open_windows_security": window.setTimeout(() => (tamper = !tamper), 1500); return ok;
    case "update_store_apps": await wait(600); return ok;
    // "?found": a download is finished after a few looks.
    case "find_iso":
      if (a.seen.length > 0 || !location.search.includes("found") || (looks += 1) < 3) return { ok: true, path: "" };
      return { ...(await handle("pick_iso", {}) as object), id: "a" };
    case "pick_iso": window.dispatchEvent(new CustomEvent("mock-check", { detail: "Win11_English_x64.iso" })); await wait(1500); return { ok: true, path: "C:\\Win11.iso", name: "Windows 11 Pro", build: "26300.9457", language: "en-US", sizeGb: 8.4, apps: ISO_APPS };
    // "?pc" is a normal Windows, "?pc&blocked" one that cannot be tuned.
    case "check_this_pc": await wait(900); return { ok: true, blocked: location.search.includes("home") ? "You have Windows 11 Home. Raspberry X needs Windows 11 Pro. With a Pro license you can change to Pro in Windows Settings, or go back and create an ISO." : location.search.includes("blocked") ? "This PC belongs to a company or school network. The tweaks turn off things that such a network needs." : "", antivirus: location.search.includes("antivirus") ? "Avast Antivirus" : "", apps: ISO_APPS };
    case "tune_this_pc": await wait(1500); location.search = "?own"; return ok;
    case "iso_defaults": return { timeZone: "b", zones: system.time.zones, keyboard: "0409:00000407", keyboards: [{ id: "0407:00000407", name: "German" }, { id: "0409:00000409", name: "US" }], browsers: [["Google.Chrome.EXE", "Google Chrome", "Browser from Google"], ["Mozilla.Firefox", "Mozilla Firefox", "Open source browser from Mozilla"]].map(([id, name, about]) => ({ id, name, about })) };
    case "pick_files": return { ok: true, path: "C:\\Users\\me\\Documents\\My installers", sizeMb: 740 };
    case "pick_made_iso": return { ok: true, path: "C:\\Users\\me\\Desktop\\RaspberryX-OS.iso" };
    case "check_made_iso": await wait(1500); return location.search.includes("wrongiso") ? { ok: false, message: "This is not a Raspberry X OS ISO. Create one with this app first." } : ok;
    case "usb_sticks": await wait(location.search.includes("slowusb") ? 60000 : 300); if (location.search.includes("manyusb")) return { ok: true, sticks: [[2, "SanDisk Ultra USB 3.0", 61530439680, "E:"], [3, "Kingston DataTraveler 3.0", 31004295168, "F:"], [4, "", 123060879360, ""]].map(([disk, name, size, letters]) => ({ disk, id: "same", name, size, letters })) }; if (location.search.includes("nousb")) return { ok: true, sticks: [] }; return { ok: true, sticks: [{ disk: 2, id: "x", name: "SanDisk Ultra USB 3.0", size: 61530439680, letters: "E:" }] };
    case "write_usb": case "make_iso":
      for (const [stage, percent] of (command === "make_iso" ? [["read", -1], ["copy", 0], ["copy", 60], ["drivers", -1], ["add", -1], ["write", 40], ["check", -1]] : [["erase", -1], ["write", 40], ["check", -1]])) {
        window.dispatchEvent(new CustomEvent("mock-iso", { detail: { stage, percent } }));
        await wait(700);
      }
      return { ok: true, path: "C:\\RaspberryX-OS.iso", sizeGb: 8.4 };
    case "remove_notice": system.notices.list = system.notices.list.filter((n) => a.id !== null && n.id !== a.id); return ok;
    case "bar_live": return { config: 1, windows: ["Files", "Browser"].map((title, id) => ({ id, title, exe: title, app: "", icon: title, active: id === 0, minimized: false })), stats: { cpu: 12, ram: 41, ramGb: 13.1, battery: 86, charging: false, volume: 55, muted: false, output: "Headphones (Raspberry X Audio)" }, devices: DEVICES, song: { title: "Song name", artist: "Artist", playing: true }, tray: ["Discord", "Steam", "NVIDIA", "G HUB", "Claude", "OBS"].map((tip) => ({ id: tip, tip, picture: letter(tip) })) };
    case "app_icon": return letter(a.source);
    case "pick_icon": return { ok: true, url: letter("Custom") };
    case "set_power_timeout": system.power[a.name as "sleepAc"] = a.minutes; return ok;
    case "uninstall_app": system.apps.apps = system.apps.apps.filter((x) => x.id !== a.id); return ok;
    case "set_startup_app": system.startup.apps.forEach((x) => { if (x.id === a.id) x.enabled = a.enabled; }); return ok;
    case "set_time_zone": system.time.current = a.id; return ok;
    case "rename_pc": system.about.pendingName = a.name; return ok;
    case "install_power_plan": await wait(900); power = POWER[a.key][0]; plans.add(power); return { ok: true, powerPlans: state(false).powerPlans };
    case "set_active_power_plan": power = a.guid; return ok;
    case "custom_wallpaper": return "";
    case "pick_wallpaper": return { ok: true, path: "", url: "" };
    case "install_update": await wait(1500); return ok;
    case "check_update": return { ok: true, current: "1.0.0", latest: new URLSearchParams(location.search).get("newer"), updateAvailable: new URLSearchParams(location.search).has("newer"), url: "", checked: true };
    case "install_windows_updates": updatesOpened ||= Date.now(); return ok;
    case "windows_update_status": {
      if (new URLSearchParams(location.search).has("problem")) return { ok: true, upToDate: false, searching: false, working: false, searched: Date.now() / 1000, reboot: false, running: false, problem: "Windows could not install an update. The download failed. (0x80240022)", waiting: [{ title: "2026-12 Security Update (KB5099001)", state: "waiting", percent: null }], failed: [], optional: [] };
      if (new URLSearchParams(location.search).has("paused")) return { ok: true, upToDate: false, searching: false, working: true, searched: Date.now() / 1000, reboot: false, paused: Date.now() / 1000 + 86400, waiting: [], failed: [], optional: [] };
      const since = updatesOpened ? Date.now() - updatesOpened : 0;
      const restart = new URLSearchParams(location.search).has("reboot") && since < 9000;
      const other = { title: "2026-12 .NET Framework Security Update (KB5099002)", state: "restart", percent: null };
      const main = { title: "2026-12 Security Update (KB5099001)", state: since < 1500 ? "waiting" : since < 4000 ? "downloading" : since < 6000 ? "installing" : "restart", percent: since < 1500 ? null : Math.floor((since % 2000) / 20) };
      const waiting = since > 6000 && !restart ? [] : since > 1500 && restart ? [other, main] : [main];
      const reboot = since > 6000 && restart;
      return { ok: true, upToDate: waiting.length === 0, searching: since > 0 && since < 1500, working: since > 1500 && since < 6000, searched: Date.now() / 1000, reboot, waiting, failed: [], optional: ["Raspberry X Audio driver update"] };
    }
    case "windows_update_history": return { ok: true, history: [{ title: "2026-12 Security Update (KB5098122)", date: 1796800000, removed: false }] };
    case "read_part": await wait(250); return structuredClone(parts[a.part]);
    case "change_part": return changePart(a.part, a.action, a.data);
    default: return ok;
  }
}
