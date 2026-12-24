// The own Start menu and search of the Raspberry X taskbar.
import { useEffect, useLayoutEffect, useMemo, useRef, useState, type CSSProperties } from "react";
import { barAction, barConfig, getSystem, inTauri, onBarEvent, windowArea } from "../api";
import mark from "../assets/mark.svg";
import type { StartApp } from "../types";
import { Icon } from "../ui";
import { readConfig, type BarConfig } from "./model";
import { Panel, PANEL_MODES, surface, type PanelMode } from "./panels";
import { AppIcon } from "./view";

type Mode = "start" | "search";
type Act = (name: string, value?: string) => void;
type PinnedApp = { id: string; name: string };

const POWER = [["lock", "Lock"], ["sleep", "Sleep"], ["signout", "Sign out"], ["restart", "Restart"], ["shutdown", "Shut down"]] as const;

/** Names that start with the words come first, then names with a word that starts with them. */
export function findApps(apps: StartApp[], query: string): StartApp[] {
  const q = query.trim().toLowerCase();
  const rank = (name: string) => (name.startsWith(q) ? 0 : name.includes(` ${q}`) ? 1 : name.includes(q) ? 2 : 3);
  return apps.map((a) => ({ a, r: rank(a.name.toLowerCase()) })).filter((x) => x.r < 3).sort((x, y) => x.r - y.r).slice(0, 8).map((x) => x.a);
}

export function MenuView({ config, apps, mode, act }: { config: BarConfig; apps: StartApp[]; mode: Mode; act: Act }) {
  const { menu } = config;
  const [query, setQuery] = useState("");
  const [index, setIndex] = useState(0);
  const [power, setPower] = useState(false);
  const words = encodeURIComponent(query.trim());
  const searching = mode === "search" || query.trim() !== "";
  const pins = menu.pins.filter((p) => apps.length === 0 || apps.some((a) => a.id === p.id));

  const rows = useMemo(() => {
    const row = (a: PinnedApp) => ({ key: a.id, title: a.name, sub: "App", source: a.id, run: () => act("launch", a.id) });
    if (!query.trim()) return (menu.pins.length > 0 ? menu.pins : apps).slice(0, 8).map(row);
    return [
      ...findApps(apps, query).map(row),
      { key: "files", title: `Find "${query.trim()}" in your files`, sub: "File Explorer", source: "", run: () => act("files", words) },
      { key: "web", title: `Search the web for "${query.trim()}"`, sub: "Google", source: "", run: () => act("web", words) },
    ];
  }, [query, words, apps, menu.pins, act]);

  const tile = (a: PinnedApp) => (
    <button key={a.id} type="button" className="menu-tile" title={a.name} onClick={() => act("launch", a.id)}>
      <AppIcon source={a.id} size={menu.iconSize} />
      <span>{a.name}</span>
    </button>
  );
  const style = { ...surface(config), "--menu-columns": menu.columns } as CSSProperties;

  return (
    <div
      className="menu"
      style={style}
      onKeyDown={(e) => {
        if (e.key === "Escape") act("closeMenu");
        else if (searching && e.key === "ArrowDown") setIndex((i) => Math.min(i + 1, rows.length - 1));
        else if (searching && e.key === "ArrowUp") setIndex((i) => Math.max(i - 1, 0));
        else if (searching && e.key === "Enter" && e.target instanceof HTMLInputElement) rows[index]?.run();
        else return;
        e.preventDefault();
      }}
    >
      <label className="menu-search">
        <Icon name="search" size={16} />
        <input type="search" spellCheck={false} placeholder="Search apps, files and the web" aria-label="Search" value={query} onChange={(e) => { setQuery(e.target.value); setIndex(0); }} />
      </label>
      {searching ? (
        <div className="menu-scroll">
          {rows.map((r, i) => (
            <button key={r.key} type="button" className={`menu-row ${i === index ? "is-active" : ""}`} onMouseMove={() => setIndex(i)} onClick={r.run}>
              {r.source ? <AppIcon source={r.source} size={28} /> : <span className="menu-symbol"><Icon name={r.key === "web" ? "link" : "search"} size={16} /></span>}
              <span>
                <strong>{r.title}</strong>
                <small>{r.sub}</small>
              </span>
            </button>
          ))}
        </div>
      ) : (
        <div className="menu-scroll">
          {pins.length > 0 && <h2>Pinned</h2>}
          {pins.length > 0 && <div className="menu-grid">{pins.map(tile)}</div>}
          {(menu.allApps || pins.length === 0) && <h2>All apps</h2>}
          {(menu.allApps || pins.length === 0) && <div className="menu-grid">{apps.map(tile)}</div>}
        </div>
      )}
      <div className="menu-foot">
        <button type="button" title="Open Raspberry X" onClick={() => act("raspberry")}>
          <img src={mark} height={24} alt="Raspberry X" draggable={false} />
        </button>
        <span />
        {power && POWER.map(([id, label]) => (
          <button key={id} type="button" onClick={() => act(id)}>
            {label}
          </button>
        ))}
        <button type="button" aria-label="Power" title="Power" aria-expanded={power} onClick={() => setPower(!power)}>
          <Icon name={power ? "x" : "power"} size={17} />
        </button>
      </div>
    </div>
  );
}

const act: Act = (name, value = "") => void barAction(name, value).catch(() => undefined);

const asMode = (mode: string | null) => (mode === "search" || PANEL_MODES.includes(mode ?? "") ? (mode as Mode | PanelMode) : "start");

/** The page inside the menu window. It is loaded once and only shown and hidden. */
export function MenuApp() {
  const [config, setConfig] = useState<BarConfig | null>(null);
  const [apps, setApps] = useState<StartApp[]>([]);
  const [opened, setOpened] = useState<{ mode: Mode | PanelMode; count: number; open: boolean }>({ mode: asMode(new URLSearchParams(location.search).get("mode")), count: 0, open: !inTauri });
  const box = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const read = () => void barConfig().then((c) => setConfig(readConfig(c)), () => undefined);
    const readApps = () => void getSystem("startMenu").then((d) => setApps((old) => (JSON.stringify(old) === JSON.stringify(d.apps) ? old : d.apps)), () => undefined);
    read();
    readApps();
    const stops = [
      onBarEvent("menu-config", read),
      onBarEvent("menu-open", (mode) => {
        setOpened((o) => ({ mode: asMode(mode), count: o.count + 1, open: true }));
        // New apps are found while the menu is already on the screen.
        if (!PANEL_MODES.includes(mode)) window.setTimeout(readApps, 300);
      }),
      onBarEvent("menu-close", () => setOpened((o) => ({ ...o, open: false }))),
    ];
    return () => stops.forEach((stop) => stop());
  }, []);
  // The window is as large as the largest panel. It is cut to the real one, so clicks next to it close it.
  useLayoutEffect(() => {
    const view = box.current?.firstElementChild as HTMLElement | null | undefined;
    if (!view) return;
    // An empty search field that is ready to type every time.
    (view.querySelector<HTMLElement>(".menu-search input") ?? view).focus();
    const send = () => void windowArea([[view.offsetLeft, view.offsetTop, view.offsetWidth, view.offsetHeight]]).catch(() => undefined);
    send();
    const watch = new ResizeObserver(send);
    watch.observe(view);
    return () => watch.disconnect();
  }, [opened, config]);
  if (!config) return null;
  const { mode, count, open } = opened;
  return (
    <div ref={box} className={`menu-window is-${config.look.position} is-motion-${config.look.motion}`}>
      {open && (PANEL_MODES.includes(mode) ? <Panel key={count} mode={mode as PanelMode} config={config} act={act} /> : <MenuView key={count} config={config} apps={apps} mode={mode as Mode} act={act} />)}
    </div>
  );
}
