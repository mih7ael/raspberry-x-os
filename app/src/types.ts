export type ProfileKey = "Low" | "Balanced" | "High";

export interface PlanProfile {
  Key: ProfileKey;
  DisplayName: string;
  IntendedFor: string;
  PowerPlan: string;
  Recommended: boolean;
}

export interface HardwareInfo {
  ComputerManufacturer: string;
  ComputerModel: string;
  IsVM: boolean;
  IsLaptop: boolean;
  CPUName: string;
  Cores: number;
  LogicalProcessors: number;
  RAMGB: number;
  GPUNames: string[];
  GPUName: string;
  DiskName: string;
  DiskClass: string;
  DiskMediaType: string;
  DiskBusType: string;
  DiskSizeGB: number;
  DiskSummary: string;
  IsSlowDisk: boolean;
  IsFastDisk: boolean;
  Firmware: string;
  SecureBoot: string;
  TPMSummary: string;
  OSName: string;
  OSBuild: string;
  SupportsHagsCandidate: boolean;
}

export interface RegTweak {
  Key: string;
  Scope: string;
  Path: string;
  Name: string;
  Type: string;
  Value: string | number;
  When: string;
  Note: string;
  /** "Feature": turns off something a user may miss. Empty: safe. */
  Level?: string;
  /** Values with the same name here are one row in the app. */
  Row?: string;
}

export interface ServiceTweak {
  Key: string;
  Name: string;
  StartupType: string;
  Reason: string;
  Level?: string;
}

export interface TaskTweak {
  Key: string;
  Path: string;
  Name: string;
  Action: string;
}

export interface CommandTweak {
  Key: string;
  Program: string;
  Arguments: string[];
  Note: string;
  Level?: string;
}

export interface WindowsOptionChoice {
  Value: string;
  Label: string;
  Description: string;
  /** Asked before this choice is used. */
  Warning?: string;
}

export interface Protection {
  /** False: Windows did not show the switches. */
  ok: boolean;
  /** False: Defender does not run, for example next to another antivirus app. */
  active: boolean;
  /** Tamper Protection. Only the user can turn it off, in Windows Security. */
  tamper: boolean;
  realtime: boolean;
  cloud: boolean;
  samples: boolean;
}

export interface IsoInfo {
  ok: boolean;
  message?: string;
  path: string;
  name: string;
  build: string;
  language: string;
  sizeGb: number;
  /** Of findIso: this file in this state. */
  id?: string;
  /** Every app that can be removed. `here`: this Windows has it. */
  apps: { id: string; group: string; here: boolean }[];
}
export interface IsoDefaults {
  timeZone: string;
  zones: { id: string; name: string }[];
  /** Empty when Windows uses an input program that the setup cannot set. */
  keyboard: string;
  keyboards: { id: string; name: string }[];
  browsers: { id: string; name: string; about: string }[];
}
export interface PickedFiles {
  ok: boolean;
  message?: string;
  path: string;
  sizeMb?: number;
}
/** What goes into the ISO. IsoBuilder.ps1 checks every value again. */
export interface IsoChoices {
  userName: string;
  pcName: string;
  timeZone: string;
  keyboard: string;
  /** Apps that stay. */
  keep: string[];
  removeEdge: boolean;
  browser: string;
  /** RX Launcher, on by default (user decision). */
  launcher: boolean;
  files: string;
  /** Windows options that are different from the default. Read-Choices in IsoBuilder.ps1 has the allowed ones. */
  windows: Record<string, boolean | string>;
}
export interface UsbStick {
  disk: number;
  id: string;
  name: string;
  size: number;
  letters: string;
}
export interface IsoMade {
  ejected?: boolean;
  ok: boolean;
  message?: string;
  path?: string;
  sizeGb?: number;
}
export interface IsoStep {
  stage: "read" | "copy" | "unpack" | "drivers" | "add" | "erase" | "write" | "check";
  /** -1: Windows does not say how far it is. */
  percent: number;
}

export interface WindowsOption {
  Key: string;
  Group: string;
  Name: string;
  Kind: "Toggle" | "Choice";
  Short: string;
  Description: string;
  Value: boolean | string;
  /** The Raspberry X value, used when a profile is applied. */
  Default: boolean | string;
  OnText: string;
  OffText: string;
  /** Asked before the option is turned off. */
  Warning?: string;
  /** The warning is asked when the option is turned on, not off. */
  WarnOn?: boolean;
  /** What Windows uses now. Null: a value that is not one of the choices. Only in the options report. */
  Current?: boolean | string | null;
  /** This PC has nothing behind the option, for example no NVIDIA driver. */
  Missing?: boolean;
  /** When the change shows: at once, after an Explorer restart or after signing in again. */
  Restart: "" | "explorer" | "signout" | "restart";
  Choices: WindowsOptionChoice[];
}

export interface Plan {
  SchemaVersion: number;
  DryRun: boolean;
  Timestamp: string;
  SelectedProfile: ProfileKey;
  RecommendedProfile: ProfileKey;
  Reasons: string[];
  Hardware: HardwareInfo;
  PowerPlan: string;
  Profiles: PlanProfile[];
  AppList: string[];
  AppCatalog: string[];
  Registry: RegTweak[];
  Services: ServiceTweak[];
  Tasks: TaskTweak[];
  Commands: CommandTweak[];
  WindowsOptions: WindowsOption[];
  OptionRegistry: RegTweak[];
  WallpaperMode: string;
  EdgeRemovalPlanned: boolean;
  EdgeRemoved: boolean;
  RemoveEdgeOption: boolean;
  WallpaperApplied: string;
  /** Tweaks the user turned off. They are not in the lists above. */
  Skipped: { Registry: RegTweak[]; Services: ServiceTweak[]; Tasks: TaskTweak[]; Commands: CommandTweak[] };
  DisabledApplied: string[];
  DisabledRequested: string[];
  Counts: Record<string, string | number>;
}

export type OptionValues = Record<string, boolean | string>;

export interface OptionsConfig {
  removeEdge: boolean;
  disabled: string[];
  windows: OptionValues;
}

/** A tweak that Windows does not have anymore. */
export interface ChangedTweak {
  Key: string;
  Kind: "setting" | "service" | "task";
  Title: string;
  Name: string;
  Warning: string;
}

export interface PowerPlanEntry {
  id: string;
  name: string;
  active: boolean;
}

/** "Install on this PC". An empty `blocked` means that this PC can be tuned. */
export interface ThisPcInfo extends ActionResult {
  blocked?: string;
  antivirus?: string;
  apps?: { id: string; group: string; here: boolean }[];
}

export interface ThisPcChoices {
  restore: boolean;
  launcher: boolean;
  /** Id of the browser that the setup installs, or empty. */
  browser: string;
  removeEdge: boolean;
  /** Apps that stay. */
  keep: string[];
  /** Protection and updates, only what is different from the default. */
  windows: Record<string, boolean | string>;
}

export interface AppState {
  /** Installed with the Raspberry X ISO, or set up with "Install on this PC". A normal Windows only gets the start page and the ISO maker. */
  rxOs: boolean;
  /** Set up with "Install on this PC": a Windows that was in use before. */
  ownPc?: boolean;
  /** The Windows on this PC, for example "Windows 11 Pro 26H2". */
  windowsName?: string;
  /** The app of the ISO was copied to another Windows. The tweaks stay locked there. */
  copiedOs?: boolean;
  /** Chosen while the ISO was made. The first setup installs it. */
  /** The browser and RX Launcher, when they were chosen while the ISO was made. */
  setupApps?: { id: string; name: string }[];
  setupDone: boolean;
  /** How often the setup restarted the PC for updates. Above 0 it goes on with the updates. */
  setupResume: number;
  /** Where the setup was when the PC restarted. */
  setupStep: { step: "ready" | "profile" | "security" | "applying"; profile: ProfileKey | null } | null;
  /** The app was updated and its tweaks are not applied yet. */
  newTweaks: boolean;
  /** The app was updated and its last steps (Windows updates, new tweaks) are not finished. */
  appUpdated: boolean;
  appliedProfile: ProfileKey | null;
  appliedAt: string | null;
  config: OptionsConfig;
  /** Null until the first hardware check is finished. */
  plan: Plan | null;
  powerPlans: PowerPlanEntry[];
  baseDir: string;
  logDir: string;
  version: string;
  elevated: boolean;
}

export interface ApplyResult {
  ok: boolean;
  exitCode: number;
  message?: string;
  result?: Plan;
}

export interface UpdateInfo {
  ok: boolean;
  current?: string;
  latest?: string | null;
  updateAvailable: boolean;
  url: string;
  repo?: string;
  checked?: boolean;
  message?: string;
}

export interface ActionResult {
  ok: boolean;
  message?: string;
}

export interface OptionsResult extends ActionResult {
  config?: OptionsConfig;
  /** Windows could not stop or start a service now, so the change waits for a restart. */
  restart?: boolean;
}

export interface WinUpdate {
  title: string;
  state: "waiting" | "downloading" | "installing" | "restart";
  percent: number | null;
}

/** `canceled`: the user closed the file window. */
export interface PartAnswer extends ActionResult {
  restart?: boolean;
  canceled?: boolean;
}

interface PartList<T> {
  list: T[];
}
/** The parts of parts.rs. */
export interface PartData {
  removable: PartList<{ id: string; name: string; date: number }>;
  ip: PartList<{ id: string; connected: boolean; dhcp: boolean; servers: string[]; ip: string; mask: string; gateway: string }>;
  /** Wired network cards whose driver can save power (*EEE). */
  eee: PartList<{ id: string; on: boolean }>;
  proxy: { on: boolean; address: string; bypass: string };
  vpn: PartList<{ id: string; server: string; connected: boolean }>;
  hotspot: { available: boolean; on: boolean; name: string; password: string };
  features: PartList<{ id: string; on: boolean }>;
  languages: PartList<{ id: string; display: boolean }>;
  keyboards: PartList<{ id: string }>;
  /** The last five letters of the product key. */
  license: { active: boolean; key: string };
  cleanup: PartList<{ id: string; bytes: number }>;
  accent: { color: string };
  /** `other`: a picture that was chosen in Windows itself and cannot be shown. */
  lock: { kind: "raspberry" | "custom" | "black" | "other"; picture: string };
  fonts: PartList<{ id: string }>;
  mixer: PartList<{ id: string; volume: number; muted: boolean }> & { sounds: boolean };
  pointer: { size: number; black: boolean };
  touchpad: { tap: boolean; reverse: boolean; speed: number; sensitivity: number };
  tools: { magnifier: boolean; narrator: boolean };
  account: { local: boolean; name: string; login: string };
  /** `late`: the values were saved after the first apply, so they are not the ones from before. */
  undo: { saved: boolean; late: boolean; at: string | null };
  compact: { on: boolean };
  spatial: { available: boolean; on: boolean };
  scale: PartList<{ id: string; scale: number | null; scales: number[]; hdr: boolean | null }>;
}

/** What Windows Update says. The titles are the same as in Settings. */
export interface WinUpdateStatus extends ActionResult {
  /** Searched since the last start of the PC, and nothing is left to do. */
  upToDate?: boolean;
  searching?: boolean;
  /** Windows downloads or installs something. */
  working?: boolean;
  /** Last search, in seconds since 1970. */
  searched?: number | null;
  /** Updates are paused in Settings until then, in seconds since 1970. Waiting updates are hidden meanwhile. */
  paused?: number | null;
  /** Every update is ready and only the restart is missing. */
  reboot?: boolean;
  waiting?: WinUpdate[];
  /** The app looks for updates and installs them. */
  running?: boolean;
  /** Why the app stopped before every update was in. */
  problem?: string | null;
  /** Windows gave up on these. */
  failed?: string[];
  optional?: string[];
}

export interface WinUpdateHistory extends ActionResult {
  history?: { title: string; date: number; removed: boolean }[];
}

export interface DisplayMode {
  width: number;
  height: number;
  hz: number;
}

export interface Display extends DisplayMode {
  device: string;
  name: string;
  primary: boolean;
  modes: DisplayMode[];
}

export interface SoundDevice {
  name: string;
  volume: number;
  muted: boolean;
}

export interface SoundEndpoint {
  id: string;
  name: string;
  active: boolean;
}

export interface WifiNetwork {
  ssid: string;
  /** 0 to 100 */
  signal: number;
  secure: boolean;
  saved: boolean;
  connected: boolean;
  /** False: needs a company sign-in that only Windows can set up. */
  supported: boolean;
}

export interface StartApp {
  id: string;
  name: string;
  exe: string;
}

export interface Notice {
  id: number;
  app: string;
  appId: string;
  title: string;
  text: string;
  at: number;
}

export interface SystemData {
  /** `blocked`: Windows hides the networks while location access is off. */
  wifi: { available: boolean; on: boolean; blocked: boolean; networks: WifiNetwork[] };
  bluetooth: { available: boolean; on: boolean; devices: { id: string; name: string; paired: boolean; connected: boolean }[] };
  network: { adapters: { name: string; kind: string; device: string; connected: boolean; speed: number; ip: string; ip6: string; gateway: string; dns: string; mac: string }[] };
  store: { ready: boolean; apps: { id: string; name: string; group: string; about: string; installed: boolean; page: boolean }[] };
  startMenu: { apps: StartApp[] };
  notices: { allowed: boolean; list: Notice[] };
  display: { displays: Display[] };
  sound: { output: SoundDevice | null; input: SoundDevice | null; outputs: SoundEndpoint[]; inputs: SoundEndpoint[] };
  bios: { board: string; version: string; date: string; memoryType: string; memorySpeed: number; memoryRated: number; virtualization: boolean };
  power: { monitorAc: number; monitorDc: number; sleepAc: number; sleepDc: number; button: number; lid: number; sleepButton: number; /** 0 to 2. Null: this Windows has no power mode. */ mode: number | null; /** Windows uses it only with a balanced plan. */ modeWorks: boolean };
  apps: { apps: { id: string; name: string; publisher: string; version: string; sizeMb: number }[] };
  startup: { apps: { id: string; name: string; command: string; enabled: boolean }[] };
  time: { current: string; zones: { id: string; name: string }[] };
  about: { pcName: string; pendingName: string; drives: { letter: string; label: string; totalGb: number; freeGb: number }[] };
}
