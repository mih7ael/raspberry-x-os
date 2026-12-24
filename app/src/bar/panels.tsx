// Panels above the taskbar: volume, quick settings, notifications, background apps and open windows.
import { useCallback, useEffect, useRef, useState, type CSSProperties, type ReactNode } from "react";
import { barAction, barLive, barWindow, bluetoothPower, getSystem, removeNotice, setSound, setSoundDevice, wifiRadio } from "../api";
import type { ActionResult, Notice, SystemData } from "../types";
import { Icon, Slider, type IconName } from "../ui";
import { Month, useToday } from "./desk";
import type { BarConfig, BarWindow, DeviceBattery, QuickPart, TrayIcon } from "./model";
import { AppIcon, background, DEVICE_ICON, lookVars } from "./view";

export type PanelMode = "volume" | "quick" | "notifications" | "tray" | "taskview";
export const PANEL_MODES: string[] = ["volume", "quick", "notifications", "tray", "taskview"];
type Act = (name: string, value?: string) => void;

export const surface = ({ look, menu }: BarConfig) => ({
  ...lookVars(look), color: look.textColor, borderRadius: menu.radius, "--accent": look.accent, background: background(look, menu.opacity),
}) as CSSProperties;

/** Sends one change at a time: while dragging a slider, only the newest value is sent. */
function useNewest(send: (value: number) => Promise<unknown>) {
  const next = useRef<number | null>(null);
  const busy = useRef(false);
  return useCallback(async (value: number) => {
    next.current = value;
    if (busy.current) return;
    busy.current = true;
    while (next.current !== null) {
      const now: number = next.current;
      next.current = null;
      await send(now).catch(() => undefined);
    }
    busy.current = false;
  }, [send]);
}
const sendVolume = (value: number) => barAction("setVolume", String(value));

function VolumeRow() {
  const [level, setLevel] = useState<number | null>(null);
  const [muted, setMuted] = useState(false);
  const [output, setOutput] = useState("Volume");
  const send = useNewest(sendVolume);
  useEffect(() => {
    void barLive(["stats"]).then(({ stats }) => {
      setLevel(stats?.volume ?? null);
      setMuted(stats?.muted === true);
      setOutput(stats?.volume == null ? "No sound device" : (stats.output ?? "Volume"));
    }, () => undefined);
  }, []);
  const change = (value: number) => {
    setLevel(value);
    if (value > 0) setMuted(false);
    void send(value);
  };
  return (
    <div className="panel-volume" onWheel={(e) => level !== null && change(Math.max(0, Math.min(100, level + (e.deltaY < 0 ? 2 : -2))))}>
      <span className="panel-small">{output}</span>
      {level !== null && (
        <div>
          <button type="button" className={`panel-icon ${muted ? "is-muted" : ""}`} aria-pressed={muted} aria-label="Mute" title={muted ? "Turn sound on" : "Mute"} onClick={() => { void barAction("mute", "").catch(() => undefined); setMuted(!muted); }}>
            <Icon name="sound" size={20} />
          </button>
          <Slider label="Volume" min={0} max={100} unit="%" value={level} onChange={change} />
        </div>
      )}
    </div>
  );
}

function Tile({ icon, name, state, on, onClick }: { icon: IconName; name: string; state: string; on: boolean; onClick?: () => void }) {
  return (
    <button type="button" className={`quick-tile ${on ? "is-on" : ""}`} aria-pressed={on} disabled={!onClick} onClick={onClick}>
      <Icon name={icon} size={18} />
      <span>
        <strong>{name}</strong>
        <small>{state}</small>
      </span>
    </button>
  );
}

function Quick({ parts, act }: { parts: QuickPart[]; act: Act }) {
  const [wifi, setWifi] = useState<SystemData["wifi"] | null>(null);
  const [bluetooth, setBluetooth] = useState<SystemData["bluetooth"] | null>(null);
  const [sound, setSoundState] = useState<SystemData["sound"] | null>(null);
  const [devices, setDevices] = useState<DeviceBattery[]>([]);
  const [error, setError] = useState("");
  const has = (part: QuickPart) => parts.includes(part);
  const readSound = () => void getSystem("sound").then(setSoundState, () => undefined);
  useEffect(() => {
    if (has("wifi")) void getSystem("wifi").then(setWifi, () => undefined);
    if (has("bluetooth")) void getSystem("bluetooth").then(setBluetooth, () => undefined);
    if (has("mute") || has("mic") || has("output")) readSound();
    if (has("devices")) void barLive(["devices"]).then((l) => setDevices(l.devices ?? []), () => undefined);
    // Read once for every time the panel opens.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  // Shown at once and taken back when Windows says no.
  const flip = async (show: (on: boolean) => void, on: boolean, change: () => Promise<ActionResult>) => {
    show(on);
    setError("");
    const result = await change().catch((e: unknown) => ({ ok: false, message: String(e) }));
    if (result.ok) return;
    show(!on);
    setError(result.message || "Windows did not accept this change.");
  };
  const mute = (input: boolean) => {
    const key = input ? "input" : "output";
    const now = sound?.[key];
    if (!now) return undefined;
    return () => void flip((muted) => setSoundState((s) => s && { ...s, [key]: { ...s[key]!, muted } }), !now.muted, () => setSound(input, { muted: !now.muted }));
  };
  const network = wifi?.networks.find((n) => n.connected);
  const connected = bluetooth?.devices.filter((d) => d.connected) ?? [];
  return (
    <>
      <div className="quick-tiles">
        {has("wifi") && <Tile icon="wifi" name="Wi-Fi" on={wifi?.on === true} state={!wifi ? "…" : !wifi.available ? "No adapter" : !wifi.on ? "Off" : (network?.ssid ?? "On")} onClick={wifi?.available ? () => void flip((on) => setWifi((w) => w && { ...w, on }), !wifi.on, () => wifiRadio(!wifi.on)) : undefined} />}
        {has("bluetooth") && <Tile icon="bluetooth" name="Bluetooth" on={bluetooth?.on === true} state={!bluetooth ? "…" : !bluetooth.available ? "No adapter" : !bluetooth.on ? "Off" : (connected.map((d) => d.name).join(", ") || "On")} onClick={bluetooth?.available ? () => void flip((on) => setBluetooth((b) => b && { ...b, on }), !bluetooth.on, () => bluetoothPower(!bluetooth.on)) : undefined} />}
        {has("mute") && <Tile icon="sound" name="Sound" on={sound?.output?.muted === false} state={!sound ? "…" : !sound.output ? "No device" : sound.output.muted ? "Muted" : "On"} onClick={mute(false)} />}
        {has("mic") && <Tile icon="mic" name="Microphone" on={sound?.input?.muted === false} state={!sound ? "…" : !sound.input ? "No device" : sound.input.muted ? "Muted" : "On"} onClick={mute(true)} />}
      </div>
      {error && <p className="panel-error">{error}</p>}
      {has("volume") && <VolumeRow key={`${sound?.output?.name}${sound?.output?.muted}`} />}
      {has("output") && sound && sound.outputs.length > 1 && (
        <div className="panel-list" role="radiogroup" aria-label="Speakers and headphones">
          {sound.outputs.map((o) => (
            <button key={o.id} type="button" role="radio" aria-checked={o.active} className="menu-row is-low" onClick={() => void setSoundDevice(false, o.id).then((r) => (r.ok ? readSound() : setError(r.message ?? "")), () => undefined)}>
              <Icon name={o.active ? "check" : "sound"} size={16} />
              <span><strong>{o.name}</strong></span>
            </button>
          ))}
        </div>
      )}
      {has("devices") && devices.length > 0 && (
        <div className="panel-list">
          {devices.map((d) => (
            <div key={d.name} className="menu-row is-low">
              <Icon name={DEVICE_ICON[d.kind]} size={16} />
              <span><strong>{d.name}</strong></span>
              <b>{d.battery}%{d.charging ? "+" : ""}</b>
            </div>
          ))}
        </div>
      )}
      <div className="menu-foot">
        <span />
        <button type="button" onClick={() => act("raspberry")}>All settings</button>
      </div>
    </>
  );
}

function ago(at: number): string {
  const minutes = Math.max(0, Math.round((Date.now() - at) / 60_000));
  if (minutes < 1) return "now";
  if (minutes < 60) return `${minutes} min`;
  return minutes < 60 * 24 ? `${Math.round(minutes / 60)} h` : new Date(at).toLocaleDateString(undefined, { day: "numeric", month: "short" });
}

function Notifications({ act }: { act: Act }) {
  const [data, setData] = useState<SystemData["notices"] | null>(null);
  const today = useToday();
  useEffect(() => {
    const read = () => void getSystem("notices").then(setData, () => setData({ allowed: false, list: [] }));
    read();
    // Only while the panel is open.
    const timer = window.setInterval(read, 4000);
    return () => window.clearInterval(timer);
  }, []);
  const remove = (n: Notice | null) => {
    setData((d) => d && { ...d, list: n ? d.list.filter((x) => x.id !== n.id) : [] });
    void removeNotice(n?.id ?? null).catch(() => undefined);
  };
  return (
    <>
      <div className="panel-head">
        <h2>Notifications</h2>
        {data && data.list.length > 0 && <button type="button" onClick={() => remove(null)}>Clear all</button>}
      </div>
      <div className="panel-scroll">
        {data?.allowed === false && (
          <div className="panel-empty">
            <p>Windows does not let apps read notifications right now. Turn it on in Raspberry X under Customization, Taskbar.</p>
            <button type="button" onClick={() => act("raspberry")}>Open Raspberry X</button>
          </div>
        )}
        {data?.allowed && data.list.length === 0 && <p className="panel-empty">No new notifications</p>}
        {data?.list.map((n) => (
          <div key={n.id} className="notice-row">
            <button type="button" disabled={!n.appId} onClick={() => { act("launch", n.appId); remove(n); }}>
              <small>{n.appId && <AppIcon source={n.appId} size={16} />}{n.app}<i>{ago(n.at)}</i></small>
              <strong>{n.title}</strong>
              {n.text && <span>{n.text}</span>}
            </button>
            <button type="button" className="panel-icon" aria-label={`Remove: ${n.title}`} title="Remove" onClick={() => remove(n)}><Icon name="x" size={14} /></button>
          </div>
        ))}
      </div>
      <div className="panel-month"><Month now={today} /></div>
    </>
  );
}

function BackgroundApps({ act }: { act: Act }) {
  const [icons, setIcons] = useState<TrayIcon[] | null>(null);
  useEffect(() => {
    const read = () => void barLive(["tray"]).then((l) => setIcons(l.tray ?? []), () => setIcons([]));
    read();
    const timer = window.setInterval(read, 1500);
    return () => window.clearInterval(timer);
  }, []);
  return (
    <div className="panel-scroll">
      {icons?.length === 0 && <p className="panel-empty">No background apps</p>}
      <div className="tray-grid">
        {icons?.map((t) => (
          <button key={t.id} type="button" title={t.tip} aria-label={t.tip} onClick={() => act("trayLeft", t.id)} onContextMenu={(e) => { e.preventDefault(); act("trayRight", t.id); }}>
            <img src={t.picture} width={22} height={22} alt="" draggable={false} />
          </button>
        ))}
      </div>
    </div>
  );
}

function OpenWindows({ act }: { act: Act }) {
  const [list, setList] = useState<BarWindow[] | null>(null);
  const read = () => void barLive(["windows"]).then((l) => setList(l.windows ?? []), () => setList([]));
  useEffect(read, []);
  return (
    <>
      <div className="panel-head"><h2>Open windows</h2></div>
      <div className="panel-scroll">
        {list?.length === 0 && <p className="panel-empty">No open windows</p>}
        {list?.map((w) => (
          <div key={w.id} className="notice-row">
            <button type="button" className="menu-row" onClick={() => act("focusWindow", String(w.id))}>
              <AppIcon source={w.icon} size={26} />
              <span><strong>{w.title}</strong></span>
            </button>
            <button type="button" className="panel-icon" aria-label={`Close ${w.title}`} title="Close" onClick={() => { setList((l) => l && l.filter((x) => x.id !== w.id)); void barWindow(w.id, true).catch(() => undefined); }}><Icon name="x" size={14} /></button>
          </div>
        ))}
      </div>
    </>
  );
}

export function Panel({ mode, config, act }: { mode: PanelMode; config: BarConfig; act: Act }) {
  const content: Record<PanelMode, ReactNode> = {
    volume: <VolumeRow />,
    quick: <Quick parts={config.menu.quick} act={act} />,
    notifications: <Notifications act={act} />,
    tray: <BackgroundApps act={act} />,
    taskview: <OpenWindows act={act} />,
  };
  return (
    <div className={`menu panel is-${mode}`} tabIndex={-1} style={surface(config)} onKeyDown={(e) => e.key === "Escape" && act("closeMenu")}>
      {content[mode]}
    </div>
  );
}
