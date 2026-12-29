// Shared building blocks of the app: icons, controls, title bar and info popup.
import { getCurrentWindow } from "@tauri-apps/api/window";
import { useCallback, useEffect, useId, useLayoutEffect, useRef, useState, type KeyboardEvent as KeyEvent, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { dragWindow, inTauri, setupPower } from "./api";
import type { ProfileKey, WinUpdate } from "./types";
import osLogo from "./assets/logo-os.svg";
import launcherLogo from "./assets/logo-launcher.svg";
import logo from "./assets/logo-manager.svg";
import mark from "./assets/mark.svg";

export type IconName =
  | "about"
  | "alert"
  | "gpu"
  | "apps"
  | "arrow"
  | "battery"
  | "bell"
  | "bluetooth"
  | "calendar"
  | "check"
  | "chevron"
  | "chip"
  | "clock"
  | "desktop"
  | "box"
  | "file"
  | "install"
  | "usb"
  | "discord"
  | "github"
  | "download"
  | "folder"
  | "gamepad"
  | "home"
  | "image"
  | "info"
  | "keyboard"
  | "link"
  | "lock"
  | "mic"
  | "minus"
  | "next"
  | "monitor"
  | "mouse"
  | "overview"
  | "palette"
  | "play"
  | "plus"
  | "power"
  | "previous"
  | "profiles"
  | "restart"
  | "search"
  | "settings"
  | "shield"
  | "sound"
  | "square"
  | "start"
  | "taskbar"
  | "tasks"
  | "text"
  | "trash"
  | "tweaks"
  | "updates"
  | "wifi"
  | "x";

/** The icons of the three profiles, drawn by the user. */
const PROFILE_ICONS: Record<ProfileKey, string> = {
  Low: "M20 4c-7 0-13 4-13 11v2M7 17l-3 3M7 14h6M10 10.5h6",
  Balanced: "M12 4v16M8 20h8M5 7h14M5 7l-2.5 6h5zM19 7l-2.5 6h5z",
  High: "M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z",
};

export function ProfileIcon({ profile }: { profile: ProfileKey }) {
  return (
    <svg className="profile-icon" width={30} height={30} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.6} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d={PROFILE_ICONS[profile]} />
    </svg>
  );
}

export function Icon({ name, size = 16, className = "" }: { name: IconName; size?: number; className?: string }) {
  const props = {
    width: size,
    height: size,
    viewBox: "0 0 24 24",
    fill: "none",
    stroke: "currentColor",
    strokeWidth: 1.8,
    strokeLinecap: "round" as const,
    strokeLinejoin: "round" as const,
    className,
    "aria-hidden": true,
  };
  switch (name) {
    case "battery":
      return (
        <svg {...props}>
          <rect x="3" y="8" width="15" height="9" rx="2" /><path d="M21 11v3M6.5 11v3" />
        </svg>
      );
    case "bluetooth":
      return (
        <svg {...props}>
          <path d="m7 7.5 10 9L12 21V3l5 4.5-10 9" />
        </svg>
      );
    case "box":
      return (
        <svg {...props}>
          <path d="M12 3 4 7.3v9.4L12 21l8-4.3V7.3zM4 7.3l8 4.3 8-4.3M12 11.6V21M8 5.2l8 4.3" />
        </svg>
      );
    case "file":
      return (
        <svg {...props}>
          <path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8zM14 3v5h5M9 13h6M9 17h6" />
        </svg>
      );
    case "install":
      return (
        <svg {...props}>
          <rect x="3" y="4" width="18" height="12.5" rx="2" /><path d="M12 7.5v5M9.8 10.5l2.2 2.2 2.2-2.2M12 16.5V20M8.5 20h7" />
        </svg>
      );
    case "desktop":
      return (
        <svg {...props}>
          <rect x="3" y="5" width="18" height="14" rx="2" /><path d="M16 5v14" />
        </svg>
      );
    case "lock":
      return (
        <svg {...props}>
          <rect x="6" y="11" width="12" height="9" rx="2" /><path d="M8.5 11V8a3.5 3.5 0 0 1 7 0v3" />
        </svg>
      );
    case "next":
      return (
        <svg {...props}>
          <path d="M6 6v12l9-6-9-6zM18 6v12" />
        </svg>
      );
    case "previous":
      return (
        <svg {...props}>
          <path d="M18 6v12l-9-6 9-6zM6 6v12" />
        </svg>
      );
    case "play":
      return (
        <svg {...props}>
          <path d="M7 5v14l11-7-11-7z" />
        </svg>
      );
    case "plus":
      return (
        <svg {...props}>
          <path d="M12 5v14M5 12h14" />
        </svg>
      );
    case "sound":
      return (
        <svg {...props}>
          <path d="M4 10v4h3l5 4V6L7 10H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" />
        </svg>
      );
    case "start":
      return (
        <svg {...props}>
          <path d="M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z" fill="currentColor" stroke="none" />
        </svg>
      );
    case "tasks":
      return (
        <svg {...props}>
          <rect x="3" y="7" width="12" height="12" rx="2" /><path d="M8 4h11a2 2 0 0 1 2 2v10" />
        </svg>
      );
    case "text":
      return (
        <svg {...props}>
          <path d="M5 6h14M12 6v13" />
        </svg>
      );
    case "trash":
      return (
        <svg {...props}>
          <path d="M5 7h14M10 7V5h4v2M7 7l1 12h8l1-12" />
        </svg>
      );
    case "wifi":
      return (
        <svg {...props}>
          <path d="M3.5 9.5a12 12 0 0 1 17 0M6.5 12.7a8 8 0 0 1 11 0M9.5 15.8a3.8 3.8 0 0 1 5 0" /><circle cx="12" cy="18.8" r="0.6" fill="currentColor" />
        </svg>
      );
    case "home":
      return (
        <svg {...props}>
          <path d="M4 11 12 4l8 7v8a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1v-8z" />
        </svg>
      );
    case "settings":
      return (
        <svg {...props}>
          <path d="M12 15.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z" /><path d="M19.4 13.5a7.7 7.7 0 0 0 0-3l2-1.5-2-3.4-2.3 1a7.6 7.6 0 0 0-2.6-1.5L14.1 2.6h-4.2l-.4 2.5a7.6 7.6 0 0 0-2.6 1.5l-2.3-1-2 3.4 2 1.5a7.7 7.7 0 0 0 0 3l-2 1.5 2 3.4 2.3-1a7.6 7.6 0 0 0 2.6 1.5l.4 2.5h4.2l.4-2.5a7.6 7.6 0 0 0 2.6-1.5l2.3 1 2-3.4z" />
        </svg>
      );
    case "chevron":
      return (
        <svg {...props}>
          <path d="m6 9 6 6 6-6" />
        </svg>
      );
    case "image":
      return (
        <svg {...props}>
          <rect x="3" y="4" width="18" height="16" rx="2" /><circle cx="8.5" cy="9.5" r="1.5" /><path d="m4 18 5-5 4 4 3-3 4 4" />
        </svg>
      );
    case "palette":
      return (
        <svg {...props}>
          <path d="M12 3a9 9 0 1 0 0 18c1.5 0 2-1 2-2 0-1.5.5-2 2-2h2a3 3 0 0 0 3-3c0-6-4-11-9-11z" /><circle cx="7.5" cy="11" r="0.8" /><circle cx="11" cy="7.5" r="0.8" /><circle cx="16" cy="9" r="0.8" />
        </svg>
      );
    case "taskbar":
      return (
        <svg {...props}>
          <rect x="3" y="4" width="18" height="16" rx="2" /><path d="M3 16h18M7 18h2M11 18h2" />
        </svg>
      );
    case "gpu":
      return (
        <svg {...props}>
          <path d="M3 4v16" /><rect x="3" y="6" width="18" height="10" rx="2" /><path d="M7 16v3h7v-3" />
          <circle cx="8.8" cy="11" r="2.2" /><circle cx="15.6" cy="11" r="2.2" />
        </svg>
      );
    case "monitor":
      return (
        <svg {...props}>
          <rect x="3" y="4" width="18" height="12" rx="2" /><path d="M9 20h6M12 16v4" />
        </svg>
      );
    case "mouse":
      return (
        <svg {...props}>
          <rect x="7" y="3" width="10" height="18" rx="5" /><path d="M12 7v3" />
        </svg>
      );
    case "gamepad":
      return (
        <svg {...props}>
          <path d="M7 8h10a4 4 0 0 1 4 4.5l-.5 3A2.5 2.5 0 0 1 16 17l-1.5-2h-5L8 17a2.5 2.5 0 0 1-4.5-1.5l-.5-3A4 4 0 0 1 7 8z" /><path d="M8 10.5v3M6.5 12h3M15.5 12h.01M17.5 11h.01" />
        </svg>
      );
    case "calendar":
      return (
        <svg {...props}>
          <rect x="4" y="5" width="16" height="15" rx="2" /><path d="M4 10h16M8 3v4M16 3v4" />
        </svg>
      );
    case "keyboard":
      return (
        <svg {...props}>
          <rect x="3" y="6" width="18" height="12" rx="2" /><path d="M7 10h.01M11 10h.01M15 10h.01M8 14h8" />
        </svg>
      );
    case "mic":
      return (
        <svg {...props}>
          <rect x="9" y="3" width="6" height="11" rx="3" /><path d="M6 11a6 6 0 0 0 12 0M12 17v4" />
        </svg>
      );
    case "bell":
      return (
        <svg {...props}>
          <path d="M6 10a6 6 0 0 1 12 0c0 5 2 6 2 7H4c0-1 2-2 2-7z" /><path d="M10 20h4" />
        </svg>
      );
    case "clock":
      return (
        <svg {...props}>
          <circle cx="12" cy="12" r="9" /><path d="M12 7v5l3 2" />
        </svg>
      );
    case "apps":
      return (
        <svg {...props}>
          <rect x="4" y="4" width="6" height="6" rx="1" /><rect x="4" y="14" width="6" height="6" rx="1" /><rect x="14" y="14" width="6" height="6" rx="1" /><path d="M17 4v6M14 7h6" />
        </svg>
      );
    case "overview":
      return (
        <svg {...props}>
          <rect x="3" y="3" width="7" height="7" rx="1.5" />
          <rect x="14" y="3" width="7" height="7" rx="1.5" />
          <rect x="3" y="14" width="7" height="7" rx="1.5" />
          <rect x="14" y="14" width="7" height="7" rx="1.5" />
        </svg>
      );
    case "profiles":
      return (
        <svg {...props}>
          <path d="M4 7h10M4 12h16M4 17h7" />
          <circle cx="18" cy="7" r="2" />
          <circle cx="15" cy="17" r="2" />
        </svg>
      );
    case "tweaks":
      return (
        <svg {...props}>
          <path d="M4 6h10M18 6h2M4 12h2M10 12h10M4 18h12" />
          <circle cx="16" cy="6" r="2" />
          <circle cx="8" cy="12" r="2" />
          <circle cx="18" cy="18" r="2" />
        </svg>
      );
    case "power":
      return (
        <svg {...props}>
          <path d="M12 3v8M7 6.3a8 8 0 1 0 10 0" />
        </svg>
      );
    case "updates":
      return (
        <svg {...props}>
          <path d="M12 4v11" />
          <path d="m7 11 5 5 5-5" />
          <path d="M5 20h14" />
        </svg>
      );
    case "about":
      return (
        <svg {...props}>
          <circle cx="12" cy="12" r="9" />
          <path d="M12 11v5" />
          <circle cx="12" cy="8" r="0.7" fill="currentColor" />
        </svg>
      );
    case "check":
      return (
        <svg {...props}>
          <path d="m5 12 4.5 4.5L19 7" />
        </svg>
      );
    case "x":
      return (
        <svg {...props}>
          <path d="M6 6l12 12M18 6 6 18" />
        </svg>
      );
    case "minus":
      return (
        <svg {...props}>
          <path d="M5 12h14" />
        </svg>
      );
    case "square":
      return (
        <svg {...props}>
          <rect x="5" y="5" width="14" height="14" rx="1.5" />
        </svg>
      );
    case "shield":
      return (
        <svg {...props}>
          <path d="M12 3 5 6v6c0 4 3 7 7 9 4-2 7-5 7-9V6l-7-3z" />
          <path d="m9 12 2 2 4-4" />
        </svg>
      );
    case "search":
      return (
        <svg {...props}>
          <circle cx="11" cy="11" r="6" />
          <path d="m20 20-4-4" />
        </svg>
      );
    case "restart":
      return (
        <svg {...props}>
          <path d="M20 12a8 8 0 1 1-2.34-5.66" />
          <path d="M20 4v5h-5" />
        </svg>
      );
    case "github":
      return (
        <svg {...props} viewBox="0 0 16 16" fill="currentColor" stroke="none">
          <path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27s1.36.09 2 .27c1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8" />
        </svg>
      );
    case "discord":
      return (
        <svg {...props} fill="currentColor" stroke="none">
          <path d="M20.317 4.3698a19.7913 19.7913 0 00-4.8851-1.5152.0741.0741 0 00-.0785.0371c-.211.3753-.4447.8648-.6083 1.2495-1.8447-.2762-3.68-.2762-5.4868 0-.1636-.3933-.4058-.8742-.6177-1.2495a.077.077 0 00-.0785-.037 19.7363 19.7363 0 00-4.8852 1.515.0699.0699 0 00-.0321.0277C.5334 9.0458-.319 13.5799.0992 18.0578a.0824.0824 0 00.0312.0561c2.0528 1.5076 4.0413 2.4228 5.9929 3.0294a.0777.0777 0 00.0842-.0276c.4616-.6304.8731-1.2952 1.226-1.9942a.076.076 0 00-.0416-.1057c-.6528-.2476-1.2743-.5495-1.8722-.8923a.077.077 0 01-.0076-.1277c.1258-.0943.2517-.1923.3718-.2914a.0743.0743 0 01.0776-.0105c3.9278 1.7933 8.18 1.7933 12.0614 0a.0739.0739 0 01.0785.0095c.1202.099.246.1981.3728.2924a.077.077 0 01-.0066.1276 12.2986 12.2986 0 01-1.873.8914.0766.0766 0 00-.0407.1067c.3604.698.7719 1.3628 1.225 1.9932a.076.076 0 00.0842.0286c1.961-.6067 3.9495-1.5219 6.0023-3.0294a.077.077 0 00.0313-.0552c.5004-5.177-.8382-9.6739-3.5485-13.6604a.061.061 0 00-.0312-.0286zM8.02 15.3312c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9555-2.4189 2.157-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.9555 2.4189-2.1569 2.4189zm7.9748 0c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9554-2.4189 2.1569-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.946 2.4189-2.1568 2.4189z" />
        </svg>
      );
    case "folder":
      return (
        <svg {...props}>
          <path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7z" />
        </svg>
      );
    case "arrow":
      return (
        <svg {...props}>
          <path d="M5 12h14M13 6l6 6-6 6" />
        </svg>
      );
    case "alert":
      return (
        <svg {...props}>
          <path d="M12 4 3 20h18L12 4z" />
          <path d="M12 10v4" />
          <circle cx="12" cy="17" r="0.7" fill="currentColor" />
        </svg>
      );
    case "chip":
      return (
        <svg {...props}>
          <rect x="7" y="7" width="10" height="10" rx="2" />
          <path d="M10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4" />
        </svg>
      );
    case "info":
      return (
        <svg {...props}>
          <circle cx="12" cy="12" r="9" />
          <path d="M12 11v5" />
          <circle cx="12" cy="8" r="0.7" fill="currentColor" />
        </svg>
      );
    case "usb":
      return (
        <svg {...props}>
          <path d="M8 9V3.5h8V9" />
          <path d="M10.7 6.2h.01M13.3 6.2h.01" />
          <path d="M6 9h12v9a3 3 0 0 1-3 3H9a3 3 0 0 1-3-3z" />
          <path d="M12 12v5.5M9.7 15.3l2.3 2.3 2.3-2.3" />
        </svg>
      );
    case "download":
      return (
        <svg {...props}>
          <path d="M12 4v11" />
          <path d="m7 11 5 5 5-5" />
          <path d="M5 20h14" />
        </svg>
      );
    case "link":
      return (
        <svg {...props}>
          <path d="M10 14a4 4 0 0 0 5.66 0l3-3a4 4 0 0 0-5.66-5.66l-1.2 1.2" />
          <path d="M14 10a4 4 0 0 0-5.66 0l-3 3a4 4 0 0 0 5.66 5.66l1.2-1.2" />
        </svg>
      );
  }
}

/** RX OS, the logo of the system. Used in the setup. */
export function OsLogo({ className = "" }: { className?: string }) {
  return <img src={osLogo} width={2052} height={1219} alt="RX OS" className={`os-logo ${className}`} draggable={false} />;
}

/** The RX OS logo turns while an ISO is made. Everywhere else waiting shows the normal circle (`spinner`). Only movement and opacity change, so it costs almost nothing. `big`: with a running ring around it. */
export function Loader({ big, done }: { big?: boolean; done?: boolean }) {
  return (
    <span className={`loader${big ? " is-big" : ""}${done ? " is-done" : ""}`} aria-hidden="true">
      <img src={osLogo} width={2052} height={1219} alt="" draggable={false} />
    </span>
  );
}

/** RX LAUNCHER, for the card under Get apps. */
export function LauncherLogo({ className = "" }: { className?: string }) {
  return <img src={launcherLogo} width={4992} height={1219} alt="RX Launcher" className={className} draggable={false} />;
}

/** The RX mark with MANAGER under the X, like the logo of the Launcher. */
export function Logo({ className = "" }: { className?: string }) {
  return <img src={logo} width={178} height={46} alt="Raspberry X Manager" className={`logo ${className}`} draggable={false} />;
}

/** The RX logo alone, without a background. It is the link to the website. */
export function Mark({ height }: { height: number }) {
  return <img src={mark} width={Math.round(height * 1.19)} height={height} alt="" draggable={false} />;
}

/** Window buttons. The first setup cannot be closed and hides the Start menu, so it has a power button instead. */
/* Moving the window like other apps: a click does nothing, only a real move with the button held drags it.
   The drag region of Tauri starts the move at the first click already. After a quick click the window then hung on the mouse or got big. */
const dragArea = (target: EventTarget | null) => target instanceof Element && target.closest("[data-drag]") !== null && !target.closest("button, input, a, .titlebar-search");
function useWindowDrag(on: boolean) {
  useEffect(() => {
    if (!on) return;
    let from: { x: number; y: number } | null = null;
    const down = (e: MouseEvent) => {
      from = e.button === 0 && dragArea(e.target) ? { x: e.screenX, y: e.screenY } : null;
      if (from) (document.activeElement as HTMLElement | null)?.blur?.();
    };
    const move = (e: MouseEvent) => {
      if (!from) return;
      if (!(e.buttons & 1)) from = null;
      else if (Math.hypot(e.screenX - from.x, e.screenY - from.y) >= 4) {
        from = null;
        void dragWindow();
      }
    };
    const up = () => {
      from = null;
    };
    const twice = (e: MouseEvent) => {
      if (e.button === 0 && dragArea(e.target)) void getCurrentWindow().toggleMaximize();
    };
    document.addEventListener("mousedown", down);
    document.addEventListener("mousemove", move);
    document.addEventListener("mouseup", up);
    document.addEventListener("dblclick", twice);
    return () => {
      document.removeEventListener("mousedown", down);
      document.removeEventListener("mousemove", move);
      document.removeEventListener("mouseup", up);
      document.removeEventListener("dblclick", twice);
    };
  }, [on]);
}

export function TitleBar({ children, setup, locked }: { children?: ReactNode; setup?: boolean; locked?: boolean }) {
  const [maximized, setMaximized] = useState(false);
  const [power, setPower] = useState(false);
  useWindowDrag(inTauri && !setup);

  useEffect(() => {
    if (!inTauri || setup) return;
    const win = getCurrentWindow();
    let timer = 0;
    const read = () => void win.isMaximized().then(setMaximized, () => undefined);
    read();
    // Resizing sends many events; ask once it settles.
    const stop = win.onResized(() => {
      window.clearTimeout(timer);
      timer = window.setTimeout(read, 120);
    });
    return () => {
      window.clearTimeout(timer);
      void stop.then((f) => f());
    };
  }, [setup]);

  const act = (action: "minimize" | "toggleMaximize" | "close") => () => {
    if (inTauri) void getCurrentWindow()[action]();
  };
  return (
    <header className="titlebar" data-drag={setup ? undefined : true}>
      {children}
      <div className="titlebar-fill" data-drag={setup ? undefined : true} />
      <div className="window-controls">
        {!setup && (
          <>
            <button type="button" aria-label="Minimize" title="Minimize" onClick={act("minimize")}>
              <Icon name="minus" size={16} />
            </button>
            <button type="button" aria-label={maximized ? "Restore" : "Maximize"} title={maximized ? "Restore" : "Maximize"} onClick={act("toggleMaximize")}>
              <Icon name="square" size={14} />
            </button>
          </>
        )}
        {!locked && setup && (
          <button type="button" aria-label="Shut down or restart" title="Shut down or restart" onClick={() => setPower(true)}>
            <Icon name="power" size={16} />
          </button>
        )}
        {!locked && !setup && (
          <button type="button" className="close" aria-label="Close" title="Close" onClick={act("close")}>
            <Icon name="x" size={16} />
          </button>
        )}
      </div>
      {power && (
        <Modal
          title="Turn off this PC?"
          onClose={() => setPower(false)}
          actions={
            <>
              <button type="button" className="btn btn-secondary" onClick={() => void setupPower(true)}>
                <Icon name="restart" /> Restart
              </button>
              <button type="button" className="btn btn-primary" onClick={() => void setupPower(false)}>
                <Icon name="power" /> Shut down
              </button>
            </>
          }
        >
          <p>The setup is not finished. It opens again after the next start.</p>
        </Modal>
      )}
    </header>
  );
}

export function Toggle({ checked, onChange, label, disabled }: { checked: boolean; onChange: (v: boolean) => void; label: string; disabled?: boolean }) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      title={label}
      disabled={disabled}
      className={`toggle ${checked ? "is-on" : ""}`}
      onClick={() => onChange(!checked)}
    >
      <span className="toggle-thumb" />
    </button>
  );
}

/** The steps of the ISO maker and of the first setup. One look for both. */
export function Steps({ labels, at }: { labels: string[]; at: number }) {
  return (
    <ol className="steps" aria-label="Steps">
      {labels.map((label, i) => (
        <li key={label} className={i === at ? "is-active" : i < at ? "is-done" : ""} aria-current={i === at ? "step" : undefined}>
          <span className="guide-number">{i < at ? <Icon name="check" size={14} /> : i + 1}</span>
          {label}
        </li>
      ))}
    </ol>
  );
}

export interface Choice<T extends string | number> {
  value: T;
  label: string;
  hint?: string;
}

export function Segmented<T extends string | number>({ value, options, onChange, label }: { value: T | null; options: Choice<T>[]; onChange: (v: T) => void; label: string }) {
  return (
    <div className="choice-seg" role="radiogroup" aria-label={label}>
      {options.map((o) => (
        <button key={o.value} type="button" role="radio" aria-checked={value === o.value} title={o.hint} className={value === o.value ? "is-active" : ""} onClick={() => value !== o.value && onChange(o.value)}>
          {o.label}
        </button>
      ))}
    </div>
  );
}

/** Dropdown in the style of the Launcher. The list is drawn by the app, not by Windows. */
export function Select<T extends string | number>({
  value,
  options,
  onChange,
  label,
  id,
  className = "",
  disabled,
}: {
  value: T | null;
  options: Choice<T>[];
  onChange: (v: T) => void;
  label: string;
  id?: string;
  className?: string;
  disabled?: boolean;
}) {
  const [open, setOpen] = useState(false);
  const [active, setActive] = useState(0);
  const [pos, setPos] = useState<{ top: number; left: number; width: number; maxHeight: number; up: boolean } | null>(null);
  const btn = useRef<HTMLButtonElement>(null);
  const list = useRef<HTMLUListElement>(null);
  const typed = useRef({ text: "", at: 0 });
  const listId = useId();
  const selectedIndex = Math.max(0, options.findIndex((o) => o.value === value));
  const current = options.find((o) => o.value === value);

  const place = useCallback(() => {
    const r = btn.current?.getBoundingClientRect();
    if (!r) return;
    const margin = 8;
    const below = window.innerHeight - r.bottom - margin;
    const above = r.top - margin;
    const wanted = Math.min(320, options.length * 34 + 10);
    const up = below < Math.min(wanted, 160) && above > below;
    setPos({ top: up ? r.top - 4 : r.bottom + 4, left: r.left, width: r.width, maxHeight: Math.max(120, Math.min(320, up ? above : below)), up });
  }, [options.length]);

  const openList = () => {
    if (disabled) return;
    setActive(selectedIndex);
    place();
    setOpen(true);
  };
  const close = (focus = true) => {
    setOpen(false);
    if (focus) btn.current?.focus();
  };
  const choose = (i: number) => {
    const o = options[i];
    if (o && o.value !== value) onChange(o.value);
    close();
  };

  useEffect(() => {
    if (!open) return;
    const onDown = (e: MouseEvent) => {
      if (!list.current?.contains(e.target as Node) && !btn.current?.contains(e.target as Node)) close(false);
    };
    const onScroll = (e: Event) => {
      if (!list.current?.contains(e.target as Node)) close(false);
    };
    const onBlur = () => close(false);
    window.addEventListener("mousedown", onDown);
    window.addEventListener("scroll", onScroll, true);
    window.addEventListener("resize", onBlur);
    window.addEventListener("blur", onBlur);
    return () => {
      window.removeEventListener("mousedown", onDown);
      window.removeEventListener("scroll", onScroll, true);
      window.removeEventListener("resize", onBlur);
      window.removeEventListener("blur", onBlur);
    };
  }, [open]);

  useLayoutEffect(() => {
    if (!open) return;
    list.current?.querySelector<HTMLElement>(`[data-index="${active}"]`)?.scrollIntoView({ block: "nearest" });
  }, [open, active]);

  const onKeyDown = (e: KeyEvent<HTMLButtonElement>) => {
    const last = options.length - 1;
    const move = (i: number) => {
      e.preventDefault();
      if (!open) openList();
      setActive(Math.max(0, Math.min(last, i)));
    };
    switch (e.key) {
      case "ArrowDown":
        return open ? move(active + 1) : move(selectedIndex);
      case "ArrowUp":
        return open ? move(active - 1) : move(selectedIndex);
      case "Home":
        return move(0);
      case "End":
        return move(last);
      case "PageDown":
        return move(active + 8);
      case "PageUp":
        return move(active - 8);
      case "Enter":
      case " ":
        e.preventDefault();
        if (open) choose(active);
        else openList();
        return;
      case "Escape":
        if (open) {
          e.preventDefault();
          e.stopPropagation();
          close();
        }
        return;
      case "Tab":
        if (open) close(false);
        return;
    }
    if (e.key.length === 1 && !e.ctrlKey && !e.metaKey && !e.altKey) {
      const now = Date.now();
      typed.current.text = now - typed.current.at > 700 ? e.key.toLowerCase() : typed.current.text + e.key.toLowerCase();
      typed.current.at = now;
      const from = open ? active : selectedIndex;
      const order = [...options.keys()].map((k) => (from + 1 + k) % options.length);
      const hit = order.find((i) => options[i].label.toLowerCase().startsWith(typed.current.text));
      if (hit === undefined) return;
      e.preventDefault();
      if (open) setActive(hit);
      else if (options[hit].value !== value) onChange(options[hit].value);
    }
  };

  return (
    <>
      <button
        ref={btn}
        id={id}
        type="button"
        className={`select ${open ? "is-open" : ""} ${className}`}
        role="combobox"
        aria-label={label}
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={open ? listId : undefined}
        aria-activedescendant={open ? `${listId}-${active}` : undefined}
        disabled={disabled}
        onClick={() => (open ? close() : openList())}
        onKeyDown={onKeyDown}
      >
        <span className="truncate">{current?.label ?? "Custom"}</span>
        <Icon name="chevron" size={14} />
      </button>
      {open &&
        pos &&
        createPortal(
          <ul
            ref={list}
            id={listId}
            role="listbox"
            aria-label={label}
            className={`select-list ${pos.up ? "is-up" : ""}`}
            style={{
              right: Math.max(8, window.innerWidth - pos.left - pos.width),
              minWidth: pos.width,
              maxHeight: pos.maxHeight,
              ...(pos.up ? { bottom: window.innerHeight - pos.top } : { top: pos.top }),
            }}
            onMouseDown={(e) => e.preventDefault()}
          >
            {options.map((o, i) => (
              <li
                key={String(o.value)}
                id={`${listId}-${i}`}
                data-index={i}
                role="option"
                aria-selected={o.value === value}
                className={`${i === active ? "is-active" : ""} ${o.value === value ? "is-selected" : ""}`}
                onMouseEnter={() => setActive(i)}
                onClick={() => choose(i)}
              >
                <span className="truncate">{o.label}</span>
                {o.value === value && <Icon name="check" size={14} />}
              </li>
            ))}
          </ul>,
          document.body,
        )}
    </>
  );
}

export function Tabs({ tabs, value, onChange, label }: { tabs: readonly { id: string; label: string; count?: number }[]; value: string; onChange: (id: string) => void; label: string }) {
  return (
    <div className="tabs" role="tablist" aria-label={label}>
      {tabs.map((t) => (
        <button key={t.id} type="button" role="tab" aria-selected={value === t.id} className={`tab ${value === t.id ? "is-active" : ""}`} onClick={() => onChange(t.id)}>
          {t.label}
          {t.count !== undefined && <span className="tab-count">{t.count}</span>}
        </button>
      ))}
    </div>
  );
}

export function Slider({ value, min, max, step = 1, unit = "", label, onChange }: { value: number; min: number; max: number; step?: number; unit?: string; label: string; onChange: (v: number) => void }) {
  return (
    <>
      <input type="range" className="slider" min={min} max={max} step={step} value={value} aria-label={label} style={{ backgroundSize: `${((value - min) / (max - min)) * 100}% 100%` }} onChange={(e) => onChange(Number(e.target.value))} />
      <output className="slider-value">
        {value}
        {unit}
      </output>
    </>
  );
}

/** A popup with a title. Escape, the X and a click outside close it. */
export function Modal({ title, sub, children, actions, onClose }: { title: string; sub?: string; children: ReactNode; actions?: ReactNode; onClose: () => void }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && !e.defaultPrevented && onClose();
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);
  return (
    <div className="modal-backdrop" role="presentation" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className="modal" role="dialog" aria-modal="true" aria-label={title}>
        <div className="modal-head">
          <div>
            <h2>{title}</h2>
            {sub && <span className="modal-sub">{sub}</span>}
          </div>
          <button type="button" className="icon-btn" aria-label="Close" onClick={onClose}>
            <Icon name="x" size={16} />
          </button>
        </div>
        <div className="modal-body">{children}</div>
        {actions && <div className="modal-actions">{actions}</div>}
      </div>
    </div>
  );
}

/** One setting: title, short text and its control on the right. */
export function Row({ title, text, info, badge, children }: { title: string; text?: ReactNode; info?: () => void; badge?: ReactNode; children?: ReactNode }) {
  return (
    <div className="setting-row">
      <div className="setting-text">
        <div className="setting-title">
          {title}
          {info && <InfoButton label={title} onClick={info} />}
          {badge}
        </div>
        {text && <div className="setting-desc">{text}</div>}
      </div>
      {children && <div className="setting-control">{children}</div>}
    </div>
  );
}

export function Card({ title, info, actions, children }: { title?: string; info?: () => void; actions?: ReactNode; children: ReactNode }) {
  return (
    <section className="settings-card">
      {title && (
        <div className="settings-card-head">
          <h2>
            {title}
            {info && <InfoButton label={title} onClick={info} />}
          </h2>
          {actions}
        </div>
      )}
      {children}
    </section>
  );
}

export function PageHead({ title, sub, children }: { title: string; sub?: string; children?: ReactNode }) {
  return (
    <div className="page-head">
      <h1>
        {title}
        {sub && <span className="count">{sub}</span>}
      </h1>
      {children && <div className="page-actions">{children}</div>}
    </div>
  );
}

export function Loading({ text }: { text: string }) {
  return (
    <div className="loading">
      <span className="spinner" /> {text}
    </div>
  );
}

export function InfoButton({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <button
      type="button"
      className="info-btn"
      aria-label={`More about ${label}`}
      title={`What is ${label}?`}
      onClick={onClick}
    >
      <Icon name="info" size={14} />
    </button>
  );
}

export interface DetailSection {
  label: string;
  text: string;
  mono?: boolean;
}

export interface TweakDetail {
  title: string;
  subtitle?: string;
  summary: string;
  description?: string;
  sections: DetailSection[];
  footer?: string;
}

export function InfoModal({ detail, onClose }: { detail: TweakDetail; onClose: () => void }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);

  return (
    <div
      className="modal-backdrop"
      role="presentation"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div className="modal" role="dialog" aria-modal="true" aria-label={detail.title}>
        <div className="modal-head">
          <span className="modal-icon">
            <Icon name="info" size={16} />
          </span>
          <div>
            <h2>{detail.title}</h2>
            {detail.subtitle && <span className="modal-sub">{detail.subtitle}</span>}
          </div>
          <button type="button" className="icon-btn" aria-label="Close" onClick={onClose}>
            <Icon name="x" size={16} />
          </button>
        </div>
        <div className="modal-body">
          <p className="modal-summary">{detail.summary}</p>
          {detail.description && <p className="modal-text">{detail.description}</p>}
          <div className="modal-sections">
            {detail.sections.map((section) => (
              <div className="modal-section" key={section.label}>
                <span className="modal-label">{section.label}</span>
                {section.mono ? <code className="modal-code">{section.text}</code> : <p>{section.text}</p>}
              </div>
            ))}
          </div>
        </div>
        {detail.footer && <div className="modal-foot">{detail.footer}</div>}
        <div className="modal-actions">
          <button type="button" className="btn btn-secondary" onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </div>
  );
}

export interface PictureTile { id: string; label: string; image: string; run: () => void }

/** Pictures to choose from, for the wallpaper and the lock screen. */
export function PictureTiles({ label, tiles, current, busy = false }: { label: string; tiles: PictureTile[]; current: unknown; busy?: boolean }) {
  return (
    <div className="wallpapers" role="radiogroup" aria-label={label}>
      {tiles.map((t) => (
        <button key={t.id} type="button" role="radio" aria-checked={current === t.id} disabled={busy} className={`wallpaper ${current === t.id ? "is-active" : ""}`} onClick={t.run}>
          <span className="wallpaper-view">{t.image ? <img src={t.image} alt="" draggable={false} /> : t.id === "custom" && <Icon name="image" size={26} />}</span>
          {t.label}
        </button>
      ))}
    </div>
  );
}

/** A question with one action. Escape and Cancel close it. */
export function Confirm({ title, children, action, cancel = "Cancel", onYes, onNo }: { title: string; children: ReactNode; action: string; cancel?: string; onYes: () => void; onNo: () => void }) {
  return (
    <div className="modal-backdrop" role="presentation" onKeyDown={(e) => e.key === "Escape" && onNo()}>
      <div className="modal modal-small" role="alertdialog" aria-modal="true" aria-label={title}>
        <div className="modal-body">
          <h2 className="confirm-title">{title}</h2>
          <div className="modal-text">{children}</div>
        </div>
        <div className="modal-actions">
          <button type="button" className="btn btn-secondary" autoFocus onClick={onNo}>
            {cancel}
          </button>
          <button type="button" className="btn btn-primary" onClick={onYes}>
            {action}
          </button>
        </div>
      </div>
    </div>
  );
}

/** The step of a Windows update, as in Settings. */
export function updateState({ state, percent }: WinUpdate): string {
  if (state === "restart") return "Ready, needs a restart";
  if (state === "waiting") return "Waiting";
  return `${state === "downloading" ? "Downloading" : "Installing"}${percent === null ? "" : ` ${percent}%`}`;
}

/** A list where one thing is chosen and everything can be seen at once. */
export function Radio<T extends string>({ name, value, options, disabled, onChange }: { name: string; value: T; options: { value: T; label: string; text?: string; badge?: string; disabled?: boolean }[]; disabled?: boolean; onChange: (v: T) => void }) {
  return (
    <div className="maker-radios" role="radiogroup" aria-label={name}>
      {options.map((o) => (
        <label key={o.value} className={o.disabled || disabled ? "is-disabled" : ""}>
          <input type="radio" name={name} checked={value === o.value} disabled={o.disabled || disabled} onChange={() => onChange(o.value)} />
          <span>
            <span className="setting-title">
              {o.label}
              {o.badge && <span className="maker-badge">{o.badge}</span>}
            </span>
            {o.text && <span className="setting-desc">{o.text}</span>}
          </span>
        </label>
      ))}
    </div>
  );
}

/** One app of the list of apps to remove. */
/** An app of the list. A tick means that it stays (user decision, the same everywhere). */
export function AppCheck({ name, checked, onChange }: { name: string; checked: boolean; onChange: (stays: boolean) => void }) {
  return (
    <label className={checked ? "is-kept" : ""}>
      <input type="checkbox" checked={checked} onChange={(e) => onChange(e.target.checked)} />
      <span>{name}</span>
      <small>{checked ? "Stays" : "Removed"}</small>
    </label>
  );
}
