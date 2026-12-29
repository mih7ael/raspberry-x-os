import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";
import type { DeviceBattery, Live, LivePart } from "./bar/model";
import type {
  ActionResult,
  AppState,
  ApplyResult,
  ChangedTweak,
  IsoChoices,
  IsoDefaults,
  IsoInfo,
  IsoMade,
  IsoStep,
  OptionsConfig,
  OptionsResult,
  Protection,
  PickedFiles,
  PowerPlanEntry,
  ProfileKey,
  OptionValues,
  PartAnswer,
  PartData,
  Plan,
  SystemData,
  ThisPcChoices,
  ThisPcInfo,
  UpdateInfo,
  UsbStick,
  WindowsOption,
  WinUpdateHistory,
  WinUpdateStatus,
} from "./types";

export const inTauri = typeof window !== "undefined" && "__TAURI_INTERNALS__" in window;

// The browser mock is compiled only for `npm run preview:mock` (vite --mode mock).
// It is dead code in the production build, so the mock plan is never shipped in the exe.
/** Saves an error in errors.log on this PC. */
export function saveError(action: string, message: string) {
  if (inTauri && message) void invoke("log_error", { action, message }).catch(() => undefined);
}

/** Texts that must never be in the log, for example the password of a Wi-Fi. */
function secrets(value: unknown, name = ""): string[] {
  if (typeof value === "string") return value && /pass|secret|^key$/i.test(name) ? [value] : [];
  return value && typeof value === "object" ? Object.entries(value).flatMap(([k, v]) => secrets(v, k)) : [];
}

/** Every button and page asks Windows here, so every error passes here too. */
async function saved<T>(command: string, args: Record<string, unknown>): Promise<T> {
  // "part" and "action" say which setting it was.
  const action = [command, args.part, args.action].filter((word) => typeof word === "string").join(" ");
  const save = (text: string) => saveError(action, secrets(args).reduce((all, secret) => all.split(secret).join("***"), text));
  try {
    const answer = await invoke<T>(command, args);
    const { ok, message, problem } = (answer ?? {}) as { ok?: unknown; message?: unknown; problem?: unknown };
    if (ok === false && typeof message === "string") save(message);
    if (typeof problem === "string") save(problem);
    return answer;
  } catch (e) {
    save(e instanceof Error ? e.message : String(e));
    throw e;
  }
}

async function call<T>(command: string, args: Record<string, unknown> = {}): Promise<T> {
  if (inTauri) return saved<T>(command, args);
  if (import.meta.env.MODE === "mock") return (await import("./mock")).handle(command, args) as Promise<T>;
  throw new Error("This build has no backend. Open Raspberry X Manager instead.");
}

export const getBoot = () => call<AppState>("get_boot");
export const getState = () => call<AppState>("get_state");
export const getOptions = () => call<{ options: WindowsOption[]; config: OptionsConfig }>("get_options");
export const setOptions = (values: OptionValues) => call<OptionsResult>("set_options", { values });
export const previewPlan = (profile: string, removeEdge: boolean, disabled: string[], windows: OptionValues) =>
  call<Plan>("preview_plan", { profile, removeEdge, disabled, windows });
/** `afterUpdate`: only the tweaks of a new version. Apps, power plan, wallpaper and Start pins stay. */
export const applyProfile = (profile: string, removeEdge: boolean, disabled: string[], windows: OptionValues, afterUpdate = false) =>
  call<ApplyResult>("apply_profile", { profile, removeEdge, disabled, windows, afterUpdate });

export const getSystem = <K extends keyof SystemData>(section: K) => call<SystemData[K]>("get_system", { section });
export const setDisplayMode = (device: string, width: number, height: number, hz: number, keep: boolean) =>
  call<ActionResult>("set_display_mode", { device, width, height, hz, keep });
export const revertDisplayMode = (device: string) => call<ActionResult>("revert_display_mode", { device });
export const setSound = (input: boolean, change: { volume?: number; muted?: boolean }) =>
  call<ActionResult>("set_sound", { input, volume: change.volume ?? null, muted: change.muted ?? null });
export const setPowerTimeout = (name: string, minutes: number) => call<ActionResult>("set_power_timeout", { name, minutes });
export const uninstallApp = (id: string) => call<ActionResult>("uninstall_app", { id });
export const setStartupApp = (id: string, enabled: boolean) => call<ActionResult>("set_startup_app", { id, enabled });
export const setTimeZone = (id: string) => call<ActionResult>("set_time_zone", { id });
export const renamePc = (name: string) => call<ActionResult>("rename_pc", { name });
/** Settings that were only in the Settings app before. */
export const readPart = <K extends keyof PartData>(part: K) => call<PartData[K]>("read_part", { part });
export const changePart = (part: string, action: string, data: object) => call<PartAnswer>("change_part", { part, action, data });
export const saveSetupStep = (step: string, profile: string | null) => call<ActionResult>("save_setup_step", { step, profile });
export const openSettingsPage = (page: string) => call<ActionResult>("open_settings_page", { page });
export const restartExplorer = () => call<ActionResult>("restart_explorer");
export const pickWallpaper = () => call<ActionResult & { path?: string; url?: string }>("pick_wallpaper");
export const customWallpaper = () => call<string>("custom_wallpaper");

export const setSoundDevice = (input: boolean, id: string) => call<ActionResult>("set_sound_device", { input, id });
export const projectDisplay = (mode: string) => call<ActionResult>("project_display", { mode });

export const wifiScan = () => call<SystemData["wifi"]>("wifi_scan");
export const wifiRadio = (on: boolean) => call<ActionResult>("wifi_radio", { on });
export const wifiConnect = (ssid: string, password: string) => call<ActionResult>("wifi_connect", { ssid, password });
export const wifiDisconnect = () => call<ActionResult>("wifi_disconnect");
export const wifiForget = (ssid: string) => call<ActionResult>("wifi_forget", { ssid });
export const bluetoothSearch = () => call<SystemData["bluetooth"]>("bluetooth_search");
export const bluetoothPower = (on: boolean) => call<ActionResult>("bluetooth_power", { on });
export const bluetoothPair = (id: string) => call<ActionResult>("bluetooth_pair", { id });
export const bluetoothAnswer = (yes: boolean) => call<ActionResult>("bluetooth_answer", { yes });
export const bluetoothRemove = (id: string) => call<ActionResult>("bluetooth_remove", { id });
export const installApp = (id: string) => call<ActionResult & { cancelled?: boolean }>("install_app", { id });
export const cancelInstall = (id: string) => call<ActionResult>("cancel_install", { id });

export const getTaskbar = () => call<unknown>("get_taskbar");
export const saveTaskbar = (config: unknown) => call<ActionResult>("save_taskbar", { config });
export const appIcon = (source: string) => call<string>("app_icon", { source });
export const pickIcon = () => call<ActionResult & { url?: string }>("pick_icon");
export const enableDesk = (on: boolean) => call<ActionResult>("enable_desk", { on });
export const deviceBatteries = () => call<DeviceBattery[]>("device_batteries");
export const windowArea = (parts: number[][]) => call<ActionResult>("window_area", { parts });
export const removeNotice = (id: number | null) => call<ActionResult>("remove_notice", { id });
export const getProtection = () => call<Protection>("get_protection");
export const openWindowsSecurity = () => call<ActionResult>("open_windows_security");
export const updateStoreApps = () => call<ActionResult>("update_store_apps");
export const setupRestart = () => call<ActionResult>("setup_restart");
export const dragWindow = () => call<void>("drag_window");
export const setupPower = (restart: boolean) => call<ActionResult>("setup_power", { restart });
export const setupWatch = () => call<ActionResult>("setup_watch");
export const setupReady = () => call<ActionResult>("setup_ready");
export const finishAppUpdate = () => call<ActionResult>("finish_app_update");
export const checkTweaks = () => call<ActionResult & { changed?: ChangedTweak[] }>("check_tweaks");
export const repairTweaks = (keys: string[]) => call<ActionResult & { failed?: number }>("repair_tweaks", { keys });
export const keepTweaks = () => call<ActionResult>("keep_tweaks");
export const pickIso = () => call<IsoInfo>("pick_iso");
/** A new Windows ISO in the Downloads folder. Without one the path is empty. */
export const findIso = (seen: string[]) => call<IsoInfo>("find_iso", { seen });
export const makeIso = (source: string, drivers: boolean, choices: IsoChoices) => call<IsoMade>("make_iso", { source, drivers, choices });
/** "Install on this PC": what is on this PC. Changes nothing. */
export const checkThisPc = () => call<ThisPcInfo>("check_this_pc");
export const tuneThisPc = (choices: ThisPcChoices) => call<ActionResult>("tune_this_pc", { choices });
export const isoDefaults = () => call<IsoDefaults>("iso_defaults");
export const pickFiles = () => call<PickedFiles>("pick_files");
export const pickMadeIso = () => call<IsoMade>("pick_made_iso");
/** Is this an ISO of Raspberry X? */
export const checkMadeIso = (path: string) => call<IsoMade>("check_made_iso", { path });
export const usbSticks = () => call<{ ok: boolean; message?: string; sticks?: UsbStick[] }>("usb_sticks");
export const writeUsb = (iso: string, stick: UsbStick) => call<IsoMade>("write_usb", { iso, disk: stick.disk, id: stick.id, size: stick.size });
export const stopIso = () => call<ActionResult>("stop_iso");
export const showIso = () => call<ActionResult>("show_iso");
export const barConfig = () => call<unknown>("bar_config");
export const barLive = (parts: LivePart[]) => call<Live>("bar_live", { parts });
export const barWindow = (id: number, close: boolean) => call<ActionResult>("bar_window", { id, close });
export const barAction = (name: string, value: string) => call<ActionResult>("bar_action", { name, value });

export const setFocusMode = (on: boolean) => call<ActionResult>("set_focus_mode", { on });
export const windowReady = () => call<void>("window_ready");

export const restartToBios = () => call<ActionResult>("restart_to_bios");
export const restartPc = (reopen = false) => call<ActionResult>("restart_pc", { reopen });
export const installPowerPlan = (key: ProfileKey) => call<ActionResult & { powerPlans?: PowerPlanEntry[] }>("install_power_plan", { key });
export const setActivePowerPlan = (guid: string) => call<ActionResult>("set_active_power_plan", { guid });
/** `wait`: so many seconds the app asks again when the internet is not ready. */
export const checkUpdate = (force = false, wait = 0) => call<UpdateInfo>("check_update", { force, wait });
/** Downloads and starts the new version. The app closes and opens again. */
export const installUpdate = () => call<ActionResult>("install_update");
export const openLink = (link: "website" | "discord" | "releases" | "windows" | "youtube" | "docs" | "files" | "launcher") => call<ActionResult>("open_link", { link });
export const openDataFolder = () => call<ActionResult>("open_data_folder");
export const openLogs = () => call<ActionResult>("open_logs");

/** Windows updates without the Settings app. Returns at once; windowsUpdateStatus shows the progress. */
export const installWindowsUpdates = () => call<ActionResult>("install_windows_updates");
export const windowsUpdateStatus = () => call<WinUpdateStatus>("windows_update_status");
export const windowsUpdateHistory = () => call<WinUpdateHistory>("windows_update_history");

/** Progress of the ISO builder. */
export function onIsoStep(handler: (step: IsoStep) => void): () => void {
  if (!inTauri) {
    const onStep = (e: Event) => handler((e as CustomEvent<IsoStep>).detail);
    window.addEventListener("mock-iso", onStep);
    return () => window.removeEventListener("mock-iso", onStep);
  }
  const stop = listen<IsoStep>("iso-step", (e) => handler(e.payload));
  return () => void stop.then((f) => f());
}

/** The user chose a Windows ISO and the app reads it now. */
export function onIsoCheck(handler: (name: string) => void): () => void {
  if (!inTauri) {
    const onCheck = (e: Event) => handler((e as CustomEvent<string>).detail);
    window.addEventListener("mock-check", onCheck);
    return () => window.removeEventListener("mock-check", onCheck);
  }
  const stop = listen<string>("iso-checking", (e) => handler(e.payload));
  return () => void stop.then((f) => f());
}

/** A setting was changed in Windows itself: its options, or the list of power plans. */
export function onWindowsChange(options: () => void, plans: (list: PowerPlanEntry[]) => void): () => void {
  if (!inTauri) return () => undefined;
  const stops = [listen("windows-options", options), listen<PowerPlanEntry[]>("power-plans", (e) => plans(e.payload))];
  return () => stops.forEach((s) => void s.then((f) => f()));
}

/** The code that a Bluetooth device wants to compare or typed in. */
export function onBluetoothCode(handler: (code: { code: string; confirm: boolean }) => void): () => void {
  if (!inTauri) return () => undefined;
  const stop = listen<{ code: string; confirm: boolean }>("bluetooth-code", (e) => handler(e.payload));
  return () => void stop.then((f) => f());
}

/** Events of the taskbar process: "bar-changed", "menu-open", "menu-close", "menu-config" and "desk-config". */
export function onBarEvent(name: string, handler: (payload: string) => void): () => void {
  if (!inTauri) return () => undefined;
  const stop = listen<string>(name, (e) => handler(e.payload));
  return () => void stop.then((f) => f());
}

