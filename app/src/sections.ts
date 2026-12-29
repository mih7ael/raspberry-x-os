// Pages and tabs of the app, and what the search finds.
import type { WindowsOption } from "./types";
import type { IconName } from "./ui";

interface TabDef {
  id: string;
  label: string;
  /** Options of the tweaker with this group name are shown on the tab. */
  group?: string;
  /** Other settings on the tab, for the search. */
  find?: readonly string[];
}
interface PageDef {
  id: string;
  label: string;
  icon: IconName;
  find?: readonly string[];
  tabs: readonly TabDef[];
}

export const PAGES = [
  { id: "home", label: "Home", icon: "home", tabs: [] },
  { id: "profiles", label: "Profiles", icon: "profiles", tabs: [], find: ["Low-end", "Balanced", "High-end"] },
  {
    id: "tweaks", label: "Tweaks", icon: "tweaks",
    tabs: [
      { id: "registry", label: "Windows" },
      { id: "services", label: "Services" },
      { id: "tasks", label: "Background tasks" },
      { id: "commands", label: "Commands" },
    ],
  },
  {
    id: "customize", label: "Customization", icon: "palette",
    tabs: [
      { id: "windowsbar", label: "Windows taskbar & Start", group: "Taskbar & Start" },
      { id: "homescreen", label: "Home screen", group: "Home screen", find: ["Lock screen"] },
      { id: "look", label: "Look", group: "Appearance", find: ["Accent color", "Fonts"] },
      { id: "explorer", label: "File Explorer", group: "File Explorer" },
      { id: "menu", label: "Right-click menu", group: "Right-click menu", find: ["Context menu"] },
      { id: "windows", label: "Windows", group: "Windows & multitasking" },
    ],
  },
  {
    id: "system", label: "System", icon: "monitor",
    tabs: [
      { id: "display", label: "Display", find: ["Resolution", "Refresh rate", "Second screen", "Scaling", "Size of text and apps", "HDR", "Night light", "Brightness", "Video playback"] },
      { id: "sound", label: "Sound", group: "Sound behavior", find: ["Volume", "Volume per app", "Windows sounds", "Microphone volume", "Output device", "Input device", "Spatial sound", "Windows Sonic"] },
      { id: "power", label: "Power", group: "Startup", find: ["Power plan", "Raspberry X Low", "Raspberry X Balanced", "Raspberry X Ultimate", "Turn off screen", "Sleep", "Power button", "Sleep button", "Lid", "Power mode"] },
      { id: "input", label: "Mouse & keyboard", group: "Mouse & keyboard", find: ["Pointer size", "Pointer color", "Touchpad", "Pen"] },
      { id: "gaming", label: "Gaming", group: "Gaming" },
      { id: "performance", label: "Performance", group: "Performance", find: ["Background services", "SysMain", "Windows Search"] },
      { id: "notifications", label: "Notifications", group: "Notifications", find: ["Do not disturb", "Notifications per app"] },
      { id: "accessibility", label: "Accessibility", group: "Accessibility", find: ["Magnifier", "Narrator", "Contrast themes", "Captions"] },
      { id: "region", label: "Time & region", group: "Time & region", find: ["Time zone", "Language", "Keyboard layout", "Country"] },
      { id: "storage", label: "Storage", group: "Storage", find: ["Drives", "Free space", "Clean up", "Temporary files", "Recycle Bin", "Compress Windows", "Compact OS"] },
      { id: "pc", label: "This PC", group: "Advanced", find: ["Core isolation", "PC name", "Account name", "User name", "Restore point", "Revert changes", "Undo", "God Mode", "All Windows settings", "Performance counters", "Hardware", "Activation", "Product key", "Recovery", "Reset this PC", "Repair Windows", "Troubleshoot", "Accounts", "Password", "PIN", "Other users", "Printers", "Camera settings", "Remote Desktop"] },
      { id: "bios", label: "BIOS", find: ["XMP", "EXPO", "Resizable BAR", "Secure Boot", "Virtualization", "Fan speed", "Overclocking", "UEFI"] },
    ],
  },
  {
    id: "network", label: "Network", icon: "wifi",
    tabs: [
      { id: "wifi", label: "Wi-Fi", group: "Wi-Fi", find: ["Turn off Wi-Fi", "Wireless", "Wi-Fi password"] },
      { id: "bluetooth", label: "Bluetooth", group: "Bluetooth", find: ["Turn off Bluetooth", "Pair a device", "Controller", "Headphones"] },
      { id: "connection", label: "Connection", group: "Network", find: ["IP address", "Own IP address", "Ethernet", "DNS", "VPN", "Hotspot", "Proxy", "Airplane mode", "Network card power saving", "Energy Efficient Ethernet"] },
    ],
  },
  {
    id: "apps", label: "Apps", icon: "apps",
    tabs: [
      { id: "get", label: "Get apps", find: ["Install apps", "RX Launcher", "Google Chrome", "OBS Studio", "Spotify", "Discord", "Steam", "Epic Games Launcher"] },
      { id: "installed", label: "Installed", find: ["Uninstall apps", "Default apps", "Windows features", ".NET Framework 3.5"] },
      { id: "startup", label: "Startup", find: ["Startup apps"] },
      { id: "preinstalled", label: "Microsoft apps", find: ["Remove Microsoft Edge", "Preinstalled apps"] },
    ],
  },
  {
    id: "privacy", label: "Privacy", icon: "shield",
    tabs: [
      { id: "permissions", label: "App permissions", group: "App permissions" },
      { id: "security", label: "Security", group: "Protection", find: ["Antivirus", "Tamper Protection", "UAC", "Windows Security", "Firewall", "Virus check"] },
      { id: "data", label: "Data & sharing", group: "Data & sharing" },
    ],
  },
  {
    id: "updates", label: "Updates", icon: "updates",
    tabs: [
      { id: "available", label: "Available", find: ["Windows Update"] },
      { id: "history", label: "Installed updates", find: ["Update history", "Remove an update", "Uninstall an update"] },
      { id: "settings", label: "Settings", group: "Update settings", find: ["Turn off Windows updates", "Pause updates"] },
    ],
  },
  { id: "iso", label: "Install Raspberry X OS", icon: "usb", tabs: [] },
  { id: "about", label: "About", icon: "about", tabs: [] },
] as const satisfies readonly PageDef[];

export type PageId = (typeof PAGES)[number]["id"];
export interface Place {
  page: PageId;
  tab: string;
}
export type Go = (page: PageId, tab?: string) => void;

export const pageOf = (id: PageId): PageDef => PAGES.find((p) => p.id === id)!;

export interface Hit extends Place {
  title: string;
  where: string;
}

export function searchSettings(query: string, options: WindowsOption[]): Hit[] {
  const words = query.toLowerCase().split(/\s+/).filter(Boolean);
  if (words.length === 0) return [];
  const fits = (text: string) => words.every((w) => text.toLowerCase().includes(w));
  const hits: Hit[] = [];
  for (const p of PAGES as readonly PageDef[]) {
    const page = p.id as PageId;
    if (fits(p.label)) hits.push({ page, tab: "", title: p.label, where: "" });
    for (const title of p.find ?? []) if (fits(title)) hits.push({ page, tab: "", title, where: p.label });
    for (const t of p.tabs) {
      const where = `${p.label} › ${t.label}`;
      if (fits(t.label)) hits.push({ page, tab: t.id, title: t.label, where: p.label });
      for (const title of t.find ?? []) if (fits(title)) hits.push({ page, tab: t.id, title, where });
      if (t.group) for (const o of options) if (o.Group === t.group && !o.Missing && fits(`${o.Name} ${o.Short}`)) hits.push({ page, tab: t.id, title: o.Name, where });
    }
  }
  // Matches in the title are more useful than matches in the text.
  return hits.sort((a, b) => Number(fits(b.title)) - Number(fits(a.title))).slice(0, 9);
}
