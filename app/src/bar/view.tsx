// Draws the taskbar. The real bar and the preview in the app use the same code.
import { useEffect, useState, type CSSProperties, type MouseEvent, type ReactNode } from "react";
import { appIcon } from "../api";
import mark from "../assets/mark.svg";
import { Icon, type IconName } from "../ui";
import { belongsTo, ITEMS, ZONES, type BarConfig, type BarItem, type BarStats, type BarWindow, type ClockLook, type DeviceBattery, type Live, type Zone } from "./model";

const icons = new Map<string, Promise<string>>();

/** The picture of a program or Start menu app. Empty until it is read. */
export function useAppIcon(source: string): string {
  const [url, setUrl] = useState("");
  useEffect(() => {
    let here = true;
    setUrl("");
    if (!source) return;
    let timer = 0;
    const read = (tries: number) => {
      if (!icons.has(source)) icons.set(source, appIcon(source).catch(() => ""));
      void icons.get(source)!.then((u) => {
        if (!here) return;
        if (u) return setUrl(u);
        // Windows was too busy to draw it: ask again a little later.
        if (tries > 0) timer = window.setTimeout(() => { icons.delete(source); read(tries - 1); }, 1500);
      });
    };
    read(3);
    return () => {
      here = false;
      window.clearTimeout(timer);
    };
  }, [source]);
  return url;
}

export function AppIcon({ source, own, size }: { source: string; own?: string; size: number }) {
  const found = useAppIcon(own ? "" : source);
  const url = own || found;
  return url ? <img src={url} width={size} height={size} alt="" draggable={false} /> : <span className="app-blank" style={{ width: size, height: size }} />;
}

function useNow(seconds: boolean) {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const timer = window.setInterval(() => setNow(new Date()), seconds ? 1000 : 5000);
    return () => window.clearInterval(timer);
  }, [seconds]);
  return now;
}

export function clockText(now: Date, c: ClockLook): { time: string; date: string } {
  const time = now.toLocaleTimeString(undefined, { hour: c.hours === "24" ? "2-digit" : "numeric", minute: "2-digit", second: c.seconds ? "2-digit" : undefined, hourCycle: c.hours === "24" ? "h23" : "h12" });
  const two = (n: number) => String(n).padStart(2, "0");
  const date = {
    none: "",
    short: now.toLocaleDateString(undefined, { day: "2-digit", month: "2-digit", year: "numeric" }),
    long: now.toLocaleDateString(undefined, { day: "numeric", month: "long" }),
    weekday: now.toLocaleDateString(undefined, { weekday: "short", day: "numeric", month: "short" }),
    iso: `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}`,
  }[c.date];
  return { time, date };
}

export function Clock({ look }: { look: ClockLook }) {
  const { time, date } = clockText(useNow(look.seconds), look);
  const parts = [<span key="t" className={look.bold ? "is-bold" : ""}>{time}</span>, date && <span key="d">{date}</span>];
  return <span className={`bar-clock ${look.layout === "line" ? "is-line" : ""}`}>{look.layout === "dateFirst" ? parts.reverse() : parts}</span>;
}

// A press takes the focus from an open menu, which closes it. With the length of the press, Windows
// can tell a click that closed the menu from one that should open it.
let pressed = 0;
window.addEventListener("pointerdown", () => (pressed = performance.now()), true);

/** The menu opens above the button. */
const middle = (e: MouseEvent<HTMLElement>) => {
  const box = e.currentTarget.getBoundingClientRect();
  return `${Math.round(box.left + box.width / 2)},${e.detail > 0 ? Math.round(performance.now() - pressed) : 0}`;
};

export const DEVICE_ICON: Record<DeviceBattery["kind"], IconName> = { mouse: "mouse", keyboard: "keyboard", headset: "sound", device: "bluetooth" };

const MENUS = ["start", "search", "tray", "quick", "notifications", "taskview", "volume"];

export interface BarActions {
  act: (name: string, value?: string) => void;
  use: (id: number, close?: boolean) => void;
}

function Item({ item, config, live, actions }: { item: BarItem; config: BarConfig; live: Live; actions: BarActions }) {
  const windows: BarWindow[] = live.windows ?? [];
  const stats: BarStats | null = live.stats ?? null;
  const { look } = config;
  const size = Math.round((look.iconSize * (item.size ?? 100)) / 100);
  const style: CSSProperties = {
    ...(item.size ? { fontSize: `${(look.fontSize * item.size) / 100}px` } : {}),
    ...(item.color ? { color: item.color } : {}),
    ...(item.back ? { "--item-back": item.back } : {}),
    ...(item.pad ? { paddingInline: 7 + item.pad } : {}),
  } as CSSProperties;
  const picture = item.icon ? <img src={item.icon} width={size} height={size} alt="" draggable={false} /> : null;
  const symbol = picture ?? <Icon name={ITEMS[item.type].icon} size={Math.round(size * 0.78)} />;
  const button = (title: string, name: string, content: ReactNode, extra = "") => (
    <button type="button" className={`bar-btn ${extra}`} style={style} title={title} onClick={(e) => actions.act(name, MENUS.includes(name) ? middle(e) : "")}>
      {content}
    </button>
  );
  const openWindow = (list: BarWindow[], key: string, title: string, icon: ReactNode, launch?: string) => {
    const front = list.findIndex((w) => w.active);
    return (
      <button
        key={key}
        type="button"
        style={style}
        className={`bar-btn ${front >= 0 ? "is-front" : ""} ${list.length > 0 ? "is-open" : ""}`}
        title={title}
        onClick={() => {
          if (list.length === 0) return launch !== undefined && actions.act("launch", launch);
          // More clicks go through all windows of the app.
          actions.use(list[list.length > 1 ? (front + 1) % list.length : 0].id);
        }}
        onAuxClick={(e) => e.button === 1 && list.length > 0 && actions.use(list[Math.max(0, front)].id, true)}
      >
        {icon}
        {look.titles && list.length > 0 && <span className="bar-title">{list[Math.max(0, front)].title}</span>}
        {list.length > 0 && look.indicator !== "none" && <i className={`bar-mark is-${look.indicator}`} />}
      </button>
    );
  };

  switch (item.type) {
    case "app":
      return openWindow(windows.filter((w) => belongsTo(w, item)), item.id, item.name ?? "App", <AppIcon source={item.appId ?? ""} own={item.icon} size={size} />, item.appId);
    case "windows": {
      const pinned = ZONES.flatMap((z) => config.zones[z]).filter((i) => i.type === "app" || i.type === "raspberry");
      const groups = new Map<string, BarWindow[]>();
      for (const w of windows) if (!pinned.some((p) => belongsTo(w, p))) groups.set(w.icon, [...(groups.get(w.icon) ?? []), w]);
      return <>{[...groups].map(([icon, list]) => openWindow(list, icon, list[0].title, <AppIcon source={icon} size={size} />))}</>;
    }
    case "clock":
      return (
        <button type="button" className="bar-btn" style={style} title="Notifications and calendar" onClick={(e) => actions.act("notifications", middle(e))}>
          <Clock look={item.clock ?? { hours: "24", seconds: false, date: "short", layout: "stack", bold: false }} />
        </button>
      );
    case "cpu":
      return <span className="bar-stat" style={style} title="Processor">{symbol} {stats ? `${stats.cpu}%` : "–"}</span>;
    case "ram":
      return <span className="bar-stat" style={style} title={stats ? `${stats.ramGb.toFixed(1)} GB in use` : "Memory"}>{symbol} {stats ? `${stats.ram}%` : "–"}</span>;
    case "volume":
      return (
        <button type="button" className="bar-btn" style={style} title={stats?.output ?? "Volume"} onClick={(e) => actions.act("volume", middle(e))} onWheel={(e) => actions.act(e.deltaY < 0 ? "volumeUp" : "volumeDown")}>
          {symbol} {stats?.muted ? "Mute" : stats?.volume != null ? `${stats.volume}%` : ""}
        </button>
      );
    case "battery":
      if (stats?.battery == null) return null;
      return <span className="bar-stat" style={style} title={stats.charging ? "Charging" : "Battery"}>{symbol} {stats.battery}%{stats.charging ? "+" : ""}</span>;
    case "devices": {
      const devices = live.devices ?? [];
      return (
        <>
          {devices.map((d) => (
            <span key={d.name} className="bar-stat" style={style} title={`${d.name}: ${d.battery}%${d.charging ? ", charging" : ""}`}>
              {picture ?? <Icon name={DEVICE_ICON[d.kind]} size={Math.round(size * 0.78)} />} {d.battery}%{d.charging ? "+" : ""}
            </span>
          ))}
        </>
      );
    }
    case "media":
      return (
        <span className="bar-group" style={style}>
          {item.title && live.song?.title && <span className="bar-title" title={`${live.song.title} – ${live.song.artist}`}>{live.song.title}</span>}
          {button("Back", "previous", <Icon name="previous" size={Math.round(size * 0.62)} />, "is-small")}
          {button("Play or pause", "play", picture || (item.title && live.song?.playing) ? (picture ?? <span className="pause" />) : <Icon name="play" size={Math.round(size * 0.68)} />, "is-small")}
          {button("Next", "next", <Icon name="next" size={Math.round(size * 0.62)} />, "is-small")}
        </span>
      );
    case "raspberry":
      return button("Open Raspberry X", "raspberry", <>
        {picture ?? <img src={mark} height={Math.round(size * 0.8)} alt="" draggable={false} />}
        {windows.some((w) => belongsTo(w, item)) && look.indicator !== "none" && <i className={`bar-mark is-${look.indicator}`} />}
      </>);
    case "tray":
      if (item.inline) {
        return (
          <span className="bar-group">
            {(live.tray ?? []).map((t) => (
              <button key={t.id} type="button" className="bar-btn" style={style} title={t.tip} onClick={() => actions.act("trayLeft", t.id)} onDoubleClick={() => actions.act("trayDouble", t.id)} onContextMenu={(e) => { e.preventDefault(); actions.act("trayRight", t.id); }}>
                <img src={t.picture} width={Math.round(size * 0.68)} height={Math.round(size * 0.68)} alt="" draggable={false} />
              </button>
            ))}
          </span>
        );
      }
      return button(ITEMS.tray.about, "tray", picture ?? <Icon name="chevron" size={Math.round(size * 0.7)} className="is-up" />);
    case "text":
      return <span className="bar-stat" style={style}>{picture}{item.text}</span>;
    case "line":
      return <span className="bar-line" />;
    case "space":
      return <span style={{ width: item.width ?? 24 }} />;
    default:
      return button(ITEMS[item.type].about, item.type, symbol);
  }
}

/** Colors and movement that the taskbar, its menu and its panels share. */
export const lookVars = (look: BarConfig["look"]) => ({ "--bar-accent": look.accent, "--bar-speed": `${look.speed}ms`, "--bar-radius": `${look.buttonRadius}px`, fontFamily: `"${look.font}", "Segoe UI", sans-serif` }) as CSSProperties;

export const background = (look: BarConfig["look"], opacity: number) => {
  const part = (color: string) => `color-mix(in srgb, ${color} ${opacity}%, transparent)`;
  return look.color2 ? `linear-gradient(90deg, ${part(look.color)}, ${part(look.color2)})` : part(look.color);
};

export function BarView({ config, live, actions, wrap }: {
  config: BarConfig;
  live: Live;
  actions: BarActions;
  /** The preview puts something around every item to move and choose it. */
  wrap?: (item: BarItem, zone: Zone, content: ReactNode) => ReactNode;
}) {
  const { look } = config;
  const style = {
    ...lookVars(look),
    height: look.height, margin: look.margin, borderRadius: look.radius, color: look.textColor, fontSize: look.fontSize, gap: look.gap,
    background: background(look, look.opacity),
    border: `${look.borderWidth}px solid ${look.border ? look.borderColor : "transparent"}`,
    "--bar-gap": `${look.gap}px`,
  } as CSSProperties;
  return (
    <div className={`bar is-hover-${look.hover} ${look.fit ? "is-fit" : ""}`} style={style}>
      {ZONES.map((zone) => (
        <div key={zone} className={`bar-zone is-${zone}`} data-zone={zone}>
          {config.zones[zone].map((item) => {
            const content = <Item key={item.id} item={item} config={config} live={live} actions={actions} />;
            return wrap ? wrap(item, zone, content) : content;
          })}
        </div>
      ))}
    </div>
  );
}
