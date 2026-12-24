// Widgets on the desktop. The real desktop and the preview in the app use the same code.
import { useEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react";
import { barAction, barConfig, onBarEvent, windowArea } from "../api";
import { Icon, type IconName } from "../ui";
import type { ClockLook, Live, LivePart } from "./model";
import { AppIcon, Clock, DEVICE_ICON } from "./view";
import { useLive } from "./window";

export type WidgetType = "clock" | "calendar" | "cpu" | "ram" | "devices" | "media" | "app" | "text" | "picture";

export interface Widget {
  id: string;
  type: WidgetType;
  /** Place in percent: 0 is the left or top edge, 100 the right or bottom edge, so it is never outside the screen. */
  x: number;
  y: number;
  /** Percent. */
  size: number;
  color: string;
  opacity: number;
  textColor: string;
  accent: string;
  radius: number;
  border: boolean;
  font: string;
  clock?: ClockLook;
  text?: string;
  picture?: string;
  appId?: string;
  name?: string;
}

export interface Desk {
  enabled: boolean;
  widgets: Widget[];
}

export const WIDGETS: Record<WidgetType, { name: string; about: string; icon: IconName }> = {
  clock: { name: "Clock", about: "Time and date", icon: "clock" },
  calendar: { name: "Calendar", about: "The current month", icon: "calendar" },
  cpu: { name: "Processor", about: "How busy the processor is", icon: "chip" },
  ram: { name: "Memory", about: "How full the memory is", icon: "profiles" },
  devices: { name: "Device battery", about: "Battery of your wireless mouse, keyboard or headset", icon: "mouse" },
  media: { name: "Music", about: "The current song with back, play and next", icon: "play" },
  app: { name: "App", about: "Opens an app", icon: "apps" },
  text: { name: "Text", about: "Your own words", icon: "text" },
  picture: { name: "Picture", about: "An image file from this PC", icon: "image" },
};

let counter = 0;
export const newWidget = (type: WidgetType, more: Partial<Widget> = {}): Widget => ({
  id: `${type}-${Date.now().toString(36)}-${counter++}`, type, x: 50, y: 40, size: 100, color: "#0a0607", opacity: 78, textColor: "#ffffff", accent: "#da1340", radius: 16, border: true, font: "Segoe UI",
  ...(type === "clock" ? { size: 180, clock: { hours: "24", seconds: false, date: "weekday", layout: "stack", bold: true } } : {}),
  ...(type === "text" ? { text: "Raspberry X", size: 160 } : {}),
  ...more,
});

/** Every part is checked, like the taskbar file. */
export function readDesk(raw: unknown): Desk {
  const saved = ((raw as { desk?: Partial<Desk> } | null)?.desk ?? {}) as Partial<Desk>;
  const list = Array.isArray(saved.widgets) ? saved.widgets.filter((w) => w && w.id && w.type in WIDGETS) : [];
  return { enabled: saved.enabled === true, widgets: list.map((w) => ({ ...newWidget(w.type), ...w })) };
}

const NEEDS: Partial<Record<WidgetType, LivePart>> = { cpu: "stats", ram: "stats", devices: "devices", media: "song" };

function Ring({ value, label, sub }: { value: number; label: string; sub: string }) {
  return (
    <span className="ring">
      <svg viewBox="0 0 40 40" aria-hidden="true">
        <circle cx="20" cy="20" r="17" className="ring-back" />
        <circle cx="20" cy="20" r="17" pathLength={100} strokeDasharray={`${value} 100`} className="ring-value" />
      </svg>
      <span>
        <strong>{label}</strong>
        <small>{sub}</small>
      </span>
    </span>
  );
}

/** The days of a month, starting on Monday or Sunday as the language of Windows does. */
export function Month({ now }: { now: Date }) {
  const locale = new Intl.Locale(navigator.language) as Intl.Locale & { getWeekInfo?: () => { firstDay: number }; weekInfo?: { firstDay: number } };
  const start = (locale.getWeekInfo?.() ?? locale.weekInfo)?.firstDay ?? 1;
  const first = new Date(now.getFullYear(), now.getMonth(), 1);
  const empty = (first.getDay() - (start % 7) + 7) % 7;
  const days = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
  return (
    <div className="month">
      <strong>{now.toLocaleDateString(undefined, { month: "long", year: "numeric" })}</strong>
      <div>
        {Array.from({ length: 7 }, (_, i) => <small key={`n${i}`}>{new Date(2024, 0, 7 + ((start % 7) + i)).toLocaleDateString(undefined, { weekday: "narrow" })}</small>)}
        {Array.from({ length: empty }, (_, i) => <span key={`e${i}`} />)}
        {Array.from({ length: days }, (_, i) => <span key={i} className={i + 1 === now.getDate() ? "is-today" : ""}>{i + 1}</span>)}
      </div>
    </div>
  );
}

export function useToday() {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const timer = window.setInterval(() => setNow((old) => (old.toDateString() === new Date().toDateString() ? old : new Date())), 30_000);
    return () => window.clearInterval(timer);
  }, []);
  return now;
}

function Content({ widget: w, live, act }: { widget: Widget; live: Live; act: (name: string, value?: string) => void }) {
  const today = useToday();
  switch (w.type) {
    case "clock": return <Clock look={w.clock!} />;
    case "calendar": return <Month now={today} />;
    case "cpu": return <Ring value={live.stats?.cpu ?? 0} label={live.stats ? `${live.stats.cpu}%` : "–"} sub="Processor" />;
    case "ram": return <Ring value={live.stats?.ram ?? 0} label={live.stats ? `${live.stats.ram}%` : "–"} sub={live.stats ? `${live.stats.ramGb.toFixed(1)} GB in use` : "Memory"} />;
    case "devices":
      return (
        <div className="desk-devices">
          {(live.devices ?? []).map((d) => (
            <div key={d.name}>
              <Icon name={DEVICE_ICON[d.kind]} size={18} />
              <span>{d.name}</span>
              <strong>{d.battery}%{d.charging ? "+" : ""}</strong>
              <i><i style={{ width: `${d.battery}%` }} /></i>
            </div>
          ))}
          {live.devices?.length === 0 && <span>No wireless device found</span>}
        </div>
      );
    case "media":
      return (
        <div className="desk-song">
          <strong>{live.song?.title || "Nothing is playing"}</strong>
          {live.song?.artist && <small>{live.song.artist}</small>}
          <span>
            {(["previous", "play", "next"] as const).map((name) => (
              <button key={name} type="button" aria-label={{ previous: "Back", play: "Play or pause", next: "Next" }[name]} onClick={() => act(name)}>
                {name === "play" && live.song?.playing ? <span className="pause" /> : <Icon name={name} size={18} />}
              </button>
            ))}
          </span>
        </div>
      );
    case "app":
      return (
        <button type="button" className="desk-app" title={w.name} onClick={() => act("launch", w.appId)}>
          <AppIcon source={w.appId ?? ""} own={w.picture} size={48} />
          <span>{w.name}</span>
        </button>
      );
    case "text": return <span className="desk-text">{w.text}</span>;
    case "picture": return w.picture ? <img src={w.picture} width={240} alt="" draggable={false} /> : <Icon name="image" size={48} />;
  }
}

export function DeskView({ widgets, live, act, wrap }: { widgets: Widget[]; live: Live; act: (name: string, value?: string) => void; wrap?: (w: Widget, content: ReactNode, style: CSSProperties) => ReactNode }) {
  return (
    <>
      {widgets.map((w) => {
        const place = { left: `${w.x}%`, top: `${w.y}%`, transform: `translate(${-w.x}%, ${-w.y}%)` };
        const style = {
          // zoom and not scale, so the size on the screen is the real size of the element.
          zoom: w.size / 100, borderRadius: w.radius, color: w.textColor, "--bar-accent": w.accent, fontFamily: `"${w.font}", "Segoe UI", sans-serif`,
          background: `color-mix(in srgb, ${w.color} ${w.opacity}%, transparent)`, border: `1px solid ${w.border ? "color-mix(in srgb, currentColor 16%, transparent)" : "transparent"}`,
        } as CSSProperties;
        const content = <div className={`desk-widget is-${w.type}`} style={style}><Content widget={w} live={live} act={act} /></div>;
        return wrap ? wrap(w, content, place) : <div key={w.id} className="desk-place" style={place}>{content}</div>;
      })}
    </>
  );
}

export const deskParts = (widgets: Widget[]): LivePart[] => [...new Set(widgets.map((w) => NEEDS[w.type]).filter((p) => p !== undefined))];

/** The page of the window on the desktop. */
export function DeskApp() {
  const [desk, setDesk] = useState<Desk>({ enabled: false, widgets: [] });
  const box = useRef<HTMLDivElement>(null);
  const read = () => void barConfig().then((c) => setDesk(readDesk(c)), () => undefined);
  const parts = useMemo(() => deskParts(desk.widgets), [desk]);
  const { live } = useLive(parts, "desk-config", read);
  useEffect(() => onBarEvent("desk-config", read), []);

  // The window is cut to the widgets, so the desktop between them can be clicked.
  useEffect(() => {
    const items = [...(box.current?.children ?? [])];
    const send = () => {
      const areas = items.map((el) => el.getBoundingClientRect()).map((r) => [r.left, r.top, r.width, r.height]);
      // A cut of nothing would show the whole window, so an empty desktop keeps one empty corner.
      void windowArea(areas.length > 0 ? areas : [[0, 0, 0, 0]]).catch(() => undefined);
    };
    send();
    const watch = new ResizeObserver(send);
    items.forEach((el) => watch.observe(el));
    window.addEventListener("resize", send);
    return () => {
      watch.disconnect();
      window.removeEventListener("resize", send);
    };
  }, [desk]);
  return <div ref={box} className="desk"><DeskView widgets={desk.widgets} live={live} act={(name, value = "") => void barAction(name, value).catch(() => undefined)} /></div>;
}
