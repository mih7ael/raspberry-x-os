// The page inside the real taskbar window (RaspberryX-Taskbar.exe).
import { useEffect, useMemo, useRef, useState } from "react";
import { barAction, barConfig, barLive, barWindow, onBarEvent, windowArea } from "../api";
import { readConfig, ZONES, type BarConfig, type ItemType, type Live, type LivePart } from "./model";
import { BarView, type BarActions } from "./view";

const NEEDS: Partial<Record<ItemType, LivePart>> = { cpu: "stats", ram: "stats", volume: "stats", battery: "stats", devices: "devices" };

/** Asks for the live values again and again. Unchanged parts keep their object, so nothing is drawn for nothing. */
export function useLive(parts: LivePart[], event: string, onConfig: () => void) {
  const [live, setLive] = useState<Live>({ config: -1 });
  const poke = useRef<() => void>(() => undefined);
  const config = useRef(onConfig);
  config.current = onConfig;
  const key = parts.join();
  useEffect(() => {
    let timer = 0;
    let stopped = false;
    let seen = -1;
    let turn = 0;
    const tick = async () => {
      window.clearTimeout(timer);
      const mine = ++turn;
      try {
        const now = await barLive(key ? (key.split(",") as LivePart[]) : []);
        if (stopped || mine !== turn) return;
        setLive((old) => (JSON.stringify(old) === JSON.stringify(now) ? old : now));
        if (now.config !== seen) {
          seen = now.config;
          config.current();
        }
      } catch {
        // The next round tries again.
      }
      if (!stopped && mine === turn) timer = window.setTimeout(() => void tick(), 2000);
    };
    poke.current = () => void window.setTimeout(() => void tick(), 120);
    void tick();
    // Opened, closed and activated windows are shown at once. The timer is for the widgets.
    const off = onBarEvent(event, () => void tick());
    return () => {
      off();
      stopped = true;
      window.clearTimeout(timer);
    };
  }, [key, event]);
  return { live, poke };
}

export function BarApp() {
  const [config, setConfig] = useState<BarConfig | null>(null);
  const box = useRef<HTMLDivElement>(null);
  const parts = useMemo(() => {
    const items = config ? ZONES.flatMap((z) => config.zones[z]) : [];
    const all = new Set<LivePart>(["windows"]);
    for (const i of items) {
      const part = NEEDS[i.type];
      if (part) all.add(part);
      if (i.type === "tray" && i.inline) all.add("tray");
      if (i.type === "media" && i.title) all.add("song");
    }
    return [...all];
  }, [config]);
  const { live, poke } = useLive(parts, "bar-changed", () => void barConfig().then((c) => setConfig(readConfig(c)), () => undefined));

  // A taskbar that is only as wide as its content lets clicks next to it through.
  const fit = config?.look.fit === true;
  useEffect(() => {
    const bar = box.current?.firstElementChild;
    if (!bar || !fit) return void windowArea([]).catch(() => undefined);
    const send = () => {
      const r = bar.getBoundingClientRect();
      void windowArea([[r.left, r.top, r.width, r.height]]).catch(() => undefined);
    };
    const watch = new ResizeObserver(send);
    watch.observe(bar);
    return () => watch.disconnect();
  }, [fit, config]);

  const actions = useMemo<BarActions>(() => ({
    act: (name, value = "") => void barAction(name, value).then(() => poke.current(), () => undefined),
    use: (id, close = false) => void barWindow(id, close).then(() => poke.current(), () => undefined),
  }), [poke]);
  return config && <div ref={box}><BarView config={config} live={live} actions={actions} /></div>;
}
