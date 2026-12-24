// Turned off for now: no page shows this editor and bar.rs never starts the widgets. Kept for a later version.
// Editor of the desktop widgets: a small copy of the screen where everything can be moved.
import { useCallback, useEffect, useRef, useState, type PointerEvent as Pointer } from "react";
import { deviceBatteries, enableDesk, getTaskbar, pickIcon, saveTaskbar } from "../api";
import wallpaper from "../assets/wallpaper.webp";
import { DeskView, newWidget, readDesk, WIDGETS, type Desk, type Widget, type WidgetType } from "../bar/desk";
import { FONTS, type DeviceBattery, type Live } from "../bar/model";
import { errorText, useStore } from "../store";
import { Card, Icon, Loading, Row, Select, Slider, Toggle } from "../ui";
import { AppPicker, ClockRows } from "./taskbar";

const SAMPLE: Live = { config: 0, stats: { cpu: 12, ram: 41, ramGb: 13.1, battery: 86, charging: false, volume: 60, muted: false }, song: { title: "Song name", artist: "Artist", playing: true } };
const SAMPLE_DEVICE: DeviceBattery = { name: "Wireless mouse", kind: "mouse", battery: 87, charging: false };
const STARTER = () => [newWidget("clock", { x: 50, y: 12 }), newWidget("devices", { x: 97, y: 5 }), newWidget("media", { x: 97, y: 22 })];

/** Large pictures would make the settings file slow, so they are saved in the size that is shown. */
async function smaller(url: string): Promise<string> {
  const image = new Image();
  image.src = url;
  await image.decode();
  const scale = Math.min(1, 720 / Math.max(image.naturalWidth, 1));
  const canvas = document.createElement("canvas");
  canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
  canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
  canvas.getContext("2d")!.drawImage(image, 0, 0, canvas.width, canvas.height);
  return canvas.toDataURL("image/webp", 0.88);
}

const between = (n: number) => Math.round(Math.max(0, Math.min(100, n)) * 10) / 10;
/** Edges and the middle catch a widget that is close to them. */
const snap = (n: number) => [0, 50, 100].find((edge) => Math.abs(edge - n) < 1.4) ?? between(n);

export function WidgetsEditor() {
  const { notify, run } = useStore();
  const [desk, setDesk] = useState<Desk | null>(null);
  const [picked, setPicked] = useState("");
  const [adding, setAdding] = useState(false);
  const [live, setLive] = useState<Live>({ ...SAMPLE, devices: [SAMPLE_DEVICE] });
  const [scale, setScale] = useState(0.5);
  const stage = useRef<HTMLDivElement>(null);
  const drag = useRef<{ id: string; dx: number; dy: number } | null>(null);
  const timer = useRef(0);
  const unsaved = useRef<Desk | null>(null);
  const screen = { width: window.screen.width || 1920, height: window.screen.height || 1080 };

  useEffect(() => {
    void getTaskbar().then((c) => setDesk(readDesk(c)), (e) => notify({ kind: "err", text: errorText(e) }));
    void deviceBatteries().then((devices) => devices.length > 0 && setLive({ ...SAMPLE, devices }), () => undefined);
  }, [notify]);
  const ready = desk !== null;
  useEffect(() => {
    if (!stage.current) return;
    const watch = new ResizeObserver(([e]) => setScale(e.contentRect.width / screen.width));
    watch.observe(stage.current);
    return () => watch.disconnect();
  }, [ready, screen.width]);

  const save = useCallback(async () => {
    window.clearTimeout(timer.current);
    const next = unsaved.current;
    unsaved.current = null;
    return next ? run(() => saveTaskbar({ desk: next })) : true;
  }, [run]);
  useEffect(() => () => void save(), [save]);

  if (!desk) return <Loading text="Reading your widgets…" />;

  const change = (widgets: Widget[]) => {
    const next = { ...desk, widgets };
    setDesk(next);
    unsaved.current = next;
    window.clearTimeout(timer.current);
    timer.current = window.setTimeout(() => void save(), 250);
  };
  const set = (id: string, more: Partial<Widget>) => change(desk.widgets.map((w) => (w.id === id ? { ...w, ...more } : w)));
  const add = (w: Widget) => {
    change([...desk.widgets, w]);
    setPicked(w.id);
  };
  const remove = (id: string) => {
    change(desk.widgets.filter((w) => w.id !== id));
    setPicked("");
  };
  const turn = async (on: boolean) => {
    // The first time there is something to see at once.
    const widgets = on && desk.widgets.length === 0 ? STARTER() : desk.widgets;
    unsaved.current = { ...desk, widgets };
    if ((await save()) && (await run(() => enableDesk(on)))) setDesk((d) => d && { enabled: on, widgets });
  };
  const choosePicture = async (): Promise<string> => {
    try {
      const result = await pickIcon();
      if (!result.ok) notify({ kind: "err", text: result.message || "This picture cannot be used." });
      return result.ok && result.url ? await smaller(result.url) : "";
    } catch (e) {
      notify({ kind: "err", text: errorText(e) });
      return "";
    }
  };
  const addType = async (type: WidgetType) => {
    if (type === "app") return setAdding(true);
    if (type !== "picture") return add(newWidget(type));
    const picture = await choosePicture();
    if (picture) add(newWidget(type, { picture, opacity: 0, border: false }));
  };

  const down = (e: Pointer<HTMLElement>, w: Widget) => {
    if (e.button !== 0) return;
    const box = e.currentTarget.getBoundingClientRect();
    e.currentTarget.setPointerCapture(e.pointerId);
    setPicked(w.id);
    drag.current = { id: w.id, dx: e.clientX - box.left, dy: e.clientY - box.top };
  };
  const move = (e: Pointer<HTMLElement>, w: Widget) => {
    if (drag.current?.id !== w.id || !stage.current) return;
    const area = stage.current.getBoundingClientRect();
    const box = e.currentTarget.getBoundingClientRect();
    const place = (at: number, start: number, room: number) => (room <= 1 ? 50 : snap(((at - start) / room) * 100));
    set(w.id, { x: place(e.clientX - drag.current.dx, area.left, area.width - box.width), y: place(e.clientY - drag.current.dy, area.top, area.height - box.height) });
  };

  const w = desk.widgets.find((x) => x.id === picked);
  return (
    <>
      <Card>
        <Row title="Show widgets on the desktop" text="They sit behind your windows, on your main screen, and stay there when Raspberry X is closed. They work with the normal Windows taskbar.">
          <Toggle label="Show widgets on the desktop" checked={desk.enabled} onChange={(v) => void turn(v)} />
        </Row>
      </Card>

      <div className="desk-stage" ref={stage} style={{ aspectRatio: `${screen.width} / ${screen.height}`, backgroundImage: `url(${wallpaper})` }}>
        <div style={{ width: screen.width, height: screen.height, transform: `scale(${scale})` }}>
          <DeskView
            widgets={desk.widgets}
            live={live}
            act={() => undefined}
            wrap={(x, content, style) => (
              <div
                key={x.id}
                className={`desk-place desk-edit ${picked === x.id ? "is-picked" : ""}`}
                style={style}
                role="button"
                tabIndex={0}
                aria-label={x.name ?? WIDGETS[x.type].name}
                aria-pressed={picked === x.id}
                onPointerDown={(e) => down(e, x)}
                onPointerMove={(e) => move(e, x)}
                onPointerUp={() => (drag.current = null)}
                onPointerCancel={() => (drag.current = null)}
                onKeyDown={(e) => {
                  const step = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
                  if (step) set(x.id, { x: between(x.x + step[0]), y: between(x.y + step[1]) });
                  else if (e.key === "Delete") remove(x.id);
                  else if (e.key === "Enter" || e.key === " ") setPicked(x.id);
                  else return;
                  e.preventDefault();
                }}
              >
                <div inert>{content}</div>
              </div>
            )}
          />
        </div>
        {desk.widgets.length === 0 && <p>Add your first widget below</p>}
      </div>
      <p className="page-note">Drag widgets to move them. Click one to change it.</p>

      {w && (
        <Card
          title={w.name ?? WIDGETS[w.type].name}
          actions={
            <button type="button" className="btn btn-secondary btn-sm" onClick={() => remove(w.id)}>
              <Icon name="trash" size={14} /> Remove
            </button>
          }
        >
          {w.type === "clock" && w.clock && <ClockRows look={w.clock} onChange={(c) => set(w.id, { clock: { ...w.clock!, ...c } })} />}
          {w.type === "text" && (
            <Row title="Text">
              <input className="text-field" aria-label="Text" maxLength={120} value={w.text ?? ""} onChange={(e) => set(w.id, { text: e.target.value })} />
            </Row>
          )}
          {(w.type === "picture" || w.type === "app") && (
            <Row title={w.type === "app" ? "Icon" : "Picture"}>
              {w.type === "app" && w.picture && (
                <button type="button" className="btn btn-ghost btn-sm" onClick={() => set(w.id, { picture: undefined })}>
                  Original
                </button>
              )}
              <button type="button" className="btn btn-secondary btn-sm" onClick={() => void choosePicture().then((picture) => picture && set(w.id, { picture }))}>
                Change
              </button>
            </Row>
          )}
          {w.type === "devices" && <p className="empty">Reads Logitech devices from G HUB and the battery that Windows knows of Bluetooth devices. Devices with a cable have no battery to show.</p>}
          <Row title="Size">
            <Slider label="Size" min={50} max={500} step={5} unit="%" value={w.size} onChange={(size) => set(w.id, { size })} />
          </Row>
          <Row title="Background" text="0% is fully transparent">
            <Slider label="Background" min={0} max={100} unit="%" value={w.opacity} onChange={(opacity) => set(w.id, { opacity })} />
          </Row>
          <Row title="Colors" text="Background, text and highlights">
            {(["color", "textColor", "accent"] as const).map((key, i) => (
              <input key={key} type="color" className="color" aria-label={["Background color", "Text color", "Highlight color"][i]} title={["Background color", "Text color", "Highlight color"][i]} value={w[key]} onChange={(e) => set(w.id, { [key]: e.target.value })} />
            ))}
          </Row>
          <Row title="Font">
            <Select label="Font" value={w.font} options={FONTS.map((f) => ({ value: f, label: f }))} onChange={(font) => set(w.id, { font })} />
          </Row>
          <Row title="Round corners">
            <Slider label="Round corners" min={0} max={60} unit=" px" value={w.radius} onChange={(radius) => set(w.id, { radius })} />
          </Row>
          <Row title="Border">
            <Toggle label="Border" checked={w.border} onChange={(border) => set(w.id, { border })} />
          </Row>
        </Card>
      )}

      <Card title="Add a widget">
        <div className="chips">
          {(Object.keys(WIDGETS) as WidgetType[]).map((type) => (
            <button key={type} type="button" className="add-chip" title={WIDGETS[type].about} onClick={() => void addType(type)}>
              <Icon name={WIDGETS[type].icon} size={16} /> {WIDGETS[type].name}
            </button>
          ))}
        </div>
      </Card>
      {adding && <AppPicker onClose={() => setAdding(false)} onPick={(a) => { setAdding(false); add(newWidget("app", { appId: a.id, name: a.name })); }} />}
    </>
  );
}
