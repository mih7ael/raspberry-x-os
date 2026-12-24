// The Raspberry X taskbar: what it can hold and how it looks. Saved as Config\taskbar.json.
import type { IconName } from "../ui";

export type Zone = "left" | "center" | "right";
export const ZONES: Zone[] = ["left", "center", "right"];

export type ItemType =
  | "start" | "search" | "taskview" | "desktop" | "raspberry" | "app" | "windows" | "clock" | "cpu" | "ram" | "volume" | "battery"
  | "media" | "devices" | "quick" | "notifications" | "tray" | "text" | "line" | "space";

export interface ClockLook {
  hours: "24" | "12";
  seconds: boolean;
  date: "none" | "short" | "long" | "weekday" | "iso";
  layout: "stack" | "dateFirst" | "line";
  bold: boolean;
}

export interface BarItem {
  id: string;
  type: ItemType;
  /** Pinned app. `appId` is its Start menu id, `exe` finds its open windows. */
  appId?: string;
  exe?: string;
  name?: string;
  /** Own picture instead of the normal icon (data URL). */
  icon?: string;
  /** Size of the icon or text compared to the rest, in percent. */
  size?: number;
  clock?: ClockLook;
  text?: string;
  width?: number;
  /** Own colors of this item. Empty: the ones of the taskbar. */
  color?: string;
  back?: string;
  /** Extra space left and right. */
  pad?: number;
  /** Song name next to the music buttons. */
  title?: boolean;
  /** Background apps: show every icon on the taskbar instead of behind the arrow. */
  inline?: boolean;
}

export type Hover = "none" | "light" | "lift" | "grow" | "glow" | "bounce";
export type Motion = "none" | "fade" | "slide" | "pop";

export interface BarLook {
  position: "bottom" | "top";
  height: number;
  margin: number;
  radius: number;
  /** 0 is fully transparent. */
  opacity: number;
  color: string;
  textColor: string;
  accent: string;
  border: boolean;
  iconSize: number;
  gap: number;
  fontSize: number;
  indicator: "line" | "dot" | "none";
  titles: boolean;
  /** Second background color. Empty: one color. */
  color2: string;
  borderColor: string;
  borderWidth: number;
  font: string;
  /** Round corners of the buttons. */
  buttonRadius: number;
  hover: Hover;
  /** How the Start menu and the panels appear. */
  motion: Motion;
  /** Milliseconds. */
  speed: number;
  /** Only as wide as its content. */
  fit: boolean;
  autohide: boolean;
}

/** Parts of the quick settings panel. */
export const QUICK_PARTS = [["wifi", "Wi-Fi"], ["bluetooth", "Bluetooth"], ["mute", "Sound on and off"], ["mic", "Microphone"], ["volume", "Volume"], ["output", "Speakers and headphones"], ["devices", "Batteries"]] as const;
export type QuickPart = (typeof QUICK_PARTS)[number][0];

export const FONTS = ["Segoe UI", "Segoe UI Variable Display", "Bahnschrift", "Consolas", "Georgia", "Impact", "Trebuchet MS", "Verdana"];

/** The own Start menu and search. Colors come from the taskbar. */
export interface MenuLook {
  /** False: the Start and search buttons open the ones of Windows. */
  own: boolean;
  columns: number;
  height: number;
  opacity: number;
  radius: number;
  iconSize: number;
  allApps: boolean;
  pins: { id: string; name: string }[];
  quick: QuickPart[];
}

export interface BarConfig {
  enabled: boolean;
  look: BarLook;
  menu: MenuLook;
  zones: Record<Zone, BarItem[]>;
}

export interface BarWindow {
  id: number;
  title: string;
  exe: string;
  app: string;
  /** What to ask for to get the icon. */
  icon: string;
  active: boolean;
  minimized: boolean;
}

export interface BarStats {
  cpu: number;
  ram: number;
  ramGb: number;
  battery: number | null;
  charging: boolean;
  volume: number | null;
  muted: boolean | null;
  /** Name of the speakers or headphones. */
  output?: string | null;
}

export interface DeviceBattery {
  name: string;
  kind: "mouse" | "keyboard" | "headset" | "device";
  battery: number;
  charging: boolean;
}
export interface TrayIcon {
  id: string;
  tip: string;
  picture: string;
}
export interface Song {
  title: string;
  artist: string;
  playing: boolean;
}
export type LivePart = "windows" | "stats" | "devices" | "tray" | "song";
/** Only the parts that were asked for are there. */
export interface Live {
  config: number;
  windows?: BarWindow[];
  stats?: BarStats;
  devices?: DeviceBattery[];
  tray?: TrayIcon[];
  song?: Song | null;
}

export const ITEMS: Record<ItemType, { name: string; about: string; icon: IconName }> = {
  start: { name: "Start", about: "Opens the Start menu", icon: "start" },
  search: { name: "Search", about: "Finds apps, files and web pages", icon: "search" },
  taskview: { name: "Task view", about: "Shows all open windows", icon: "tasks" },
  desktop: { name: "Show desktop", about: "Hides all windows", icon: "desktop" },
  raspberry: { name: "Raspberry X", about: "Opens this app", icon: "settings" },
  app: { name: "App", about: "A pinned app", icon: "apps" },
  windows: { name: "Open windows", about: "Apps that are open and not pinned", icon: "overview" },
  clock: { name: "Clock", about: "Time and date", icon: "clock" },
  cpu: { name: "Processor", about: "How busy the processor is", icon: "chip" },
  ram: { name: "Memory", about: "How full the memory is", icon: "profiles" },
  volume: { name: "Volume", about: "Click for a slider, scroll to change", icon: "sound" },
  battery: { name: "Battery", about: "Only on PCs with a battery", icon: "battery" },
  media: { name: "Music", about: "Back, play and next", icon: "play" },
  devices: { name: "Device battery", about: "Battery of your wireless mouse, keyboard or headset", icon: "mouse" },
  quick: { name: "Quick settings", about: "Wi-Fi, Bluetooth, sound and microphone", icon: "tweaks" },
  notifications: { name: "Notifications", about: "Notifications and calendar", icon: "bell" },
  tray: { name: "Background apps", about: "Small icons of apps that run in the background", icon: "chevron" },
  text: { name: "Text", about: "Your own words", icon: "text" },
  line: { name: "Line", about: "Separates two groups", icon: "minus" },
  space: { name: "Space", about: "Empty space", icon: "square" },
};

let counter = 0;
export const newItem = (type: ItemType, more: Partial<BarItem> = {}): BarItem => ({
  id: `${type}-${Date.now().toString(36)}-${counter++}`,
  type,
  ...(type === "clock" ? { clock: { hours: "24", seconds: false, date: "short", layout: "stack", bold: false } } : {}),
  ...(type === "text" ? { text: "Raspberry X" } : {}),
  ...(type === "space" ? { width: 24 } : {}),
  ...more,
});

const LOOK: BarLook = {
  position: "bottom", height: 48, margin: 0, radius: 0, opacity: 92, color: "#0a0607", textColor: "#ffffff", accent: "#da1340",
  border: true, iconSize: 26, gap: 4, fontSize: 12, indicator: "line", titles: false,
  color2: "", borderColor: "#3d2e33", borderWidth: 1, font: "Segoe UI", buttonRadius: 6, hover: "light", motion: "slide", speed: 160, fit: false, autohide: false,
};

const MENU: MenuLook = { own: true, columns: 6, height: 600, opacity: 96, radius: 14, iconSize: 36, allApps: true, pins: [], quick: QUICK_PARTS.map((p) => p[0]) };

const make = (list: ItemType[]) => list.map((type) => newItem(type));

export const PRESETS: { id: string; name: string; look: Partial<BarLook>; zones: () => Record<Zone, BarItem[]> }[] = [
  { id: "classic", name: "Classic", look: {}, zones: () => ({ left: [], center: make(["start", "search", "raspberry", "windows"]), right: make(["tray", "volume", "battery", "quick", "clock", "notifications"]) }) },
  { id: "clear", name: "Clear", look: { opacity: 0, border: false, indicator: "dot" }, zones: () => ({ left: make(["start", "search", "raspberry"]), center: make(["windows"]), right: make(["tray", "volume", "quick", "clock"]) }) },
  { id: "dock", name: "Dock", look: { height: 56, margin: 10, radius: 18, opacity: 80, iconSize: 32, gap: 6, indicator: "dot" }, zones: () => ({ left: make(["clock"]), center: make(["start", "raspberry", "windows", "line", "search"]), right: make(["tray", "volume", "battery", "notifications"]) }) },
  { id: "gamer", name: "Gamer", look: { height: 44, opacity: 65, iconSize: 24 }, zones: () => ({ left: make(["start", "raspberry", "windows"]), center: [newItem("clock", { clock: { hours: "24", seconds: true, date: "none", layout: "line", bold: true } })], right: make(["cpu", "ram", "line", "media", "volume", "tray"]) }) },
];

/** `keep`: pinned apps stay when the user picks another style. */
export function fromPreset(id: string, enabled: boolean, keep: BarItem[] = [], menu: MenuLook = MENU): BarConfig {
  const preset = PRESETS.find((p) => p.id === id) ?? PRESETS[0];
  const zones = preset.zones();
  const zone = ZONES.find((z) => zones[z].some((i) => i.type === "windows")) ?? "center";
  zones[zone].splice(zones[zone].findIndex((i) => i.type === "windows"), 0, ...keep);
  return { enabled, look: { ...LOOK, ...preset.look }, menu, zones };
}

/** Files can be edited by hand or come from an older version, so every part is checked. */
export function readConfig(raw: unknown): BarConfig {
  const saved = (raw ?? {}) as Partial<BarConfig>;
  if (!saved.look || !saved.zones) return fromPreset("classic", saved.enabled === true);
  const list = (zone: Zone) => (Array.isArray(saved.zones?.[zone]) ? saved.zones[zone].filter((i) => i && i.id && i.type in ITEMS) : []);
  return { enabled: saved.enabled === true, look: { ...LOOK, ...saved.look }, menu: { ...MENU, ...saved.menu, pins: Array.isArray(saved.menu?.pins) ? saved.menu.pins : [], quick: Array.isArray(saved.menu?.quick) ? saved.menu.quick : MENU.quick }, zones: { left: list("left"), center: list("center"), right: list("right") } };
}

const lower = (s?: string) => (s ?? "").toLowerCase();
export const belongsTo = (w: BarWindow, item: BarItem) =>
  (item.type === "raspberry" && /[\\/]raspberryx\.exe$/i.test(w.exe)) ||
  item.type === "app" && ((lower(item.exe) !== "" && lower(item.exe) === lower(w.exe)) || (lower(item.appId) !== "" && lower(item.appId) === lower(w.app)));
