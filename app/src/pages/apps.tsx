// Install, uninstall, startup and the Microsoft apps that a profile removes.
import { useState } from "react";
import { cancelInstall, installApp, setStartupApp, uninstallApp } from "../api";
import { useStore } from "../store";
import { Card, Confirm, Icon, LauncherLogo, Loading, Row, Toggle } from "../ui";
import { FeaturesCard } from "./parts";
import { useSystem } from "./system";
import { TweakList } from "./tweaks";
import { WindowsLinks } from "./windows";

const LAUNCHER = "RaspberryX.Launcher";
/** The driver app of the maker. The app only sends the ones for the graphics cards in this PC. */
const GRAPHICS = "Graphics";

function SearchField({ value, onChange }: { value: string; onChange: (v: string) => void }) {
  return (
    <label className="search">
      <Icon name="search" size={15} />
      <input type="search" placeholder="Search apps" aria-label="Search apps" spellCheck={false} value={value} onChange={(e) => onChange(e.target.value)} />
    </label>
  );
}

function GetApps() {
  const { data, set } = useSystem("store");
  const { run, notify, installs, setInstalls } = useStore();
  const [group, setGroup] = useState("All");
  const [query, setQuery] = useState("");
  const [stopping, setStopping] = useState<string[]>([]);
  if (!data) return <Card title="Get apps"><Loading text="Looking which apps you have…" /></Card>;

  const launcher = data.apps.find((a) => a.id === LAUNCHER);
  const graphics = data.apps.filter((a) => a.group === GRAPHICS);
  const others = data.apps.filter((a) => a !== launcher && a.group !== GRAPHICS);
  const groups = ["All", ...new Set(others.map((a) => a.group))];
  const q = query.trim().toLowerCase();
  const shown = others.filter((a) => (q ? `${a.name} ${a.about}`.toLowerCase().includes(q) : group === "All" || a.group === group));
  const install = async (id: string, name: string) => {
    setInstalls((list) => [...list, id]);
    let cancelled = false;
    const installed = await run(async () => {
      const result = await installApp(id);
      cancelled = result.cancelled === true;
      return cancelled ? { ok: true } : result;
    });
    if (cancelled) {
      notify({ kind: "ok", text: `${name} was cancelled.` });
    } else if (installed) {
      set((d) => d && { ...d, apps: d.apps.map((a) => (a.id === id ? { ...a, installed: true } : a)) });
      notify({ kind: "ok", text: `${name} is installed.` });
    }
    setInstalls((list) => list.filter((x) => x !== id));
    setStopping((list) => list.filter((x) => x !== id));
  };
  const cancel = async (id: string) => {
    setStopping((list) => [...list, id]);
    if (!(await run(() => cancelInstall(id)))) setStopping((list) => list.filter((x) => x !== id));
  };
  const button = (a: typeof others[number], ready: boolean) =>
    a.installed ? (
      <span className="chip chip-ok"><Icon name="check" size={12} /> Installed</span>
    ) : installs.includes(a.id) ? (
      <span className="store-progress" role="status">
        {installs[0] === a.id && <span className="spinner" aria-hidden="true" />}
        {installs[0] === a.id ? "Installing…" : "Waiting…"}
        <button type="button" className="btn btn-secondary btn-sm" aria-label={`Cancel ${a.name}`} disabled={stopping.includes(a.id)} onClick={() => void cancel(a.id)}>
          Cancel
        </button>
      </span>
    ) : (
      <button type="button" className="btn btn-primary btn-sm" disabled={!ready} onClick={() => void install(a.id, a.name)}>
        Install
      </button>
    );
  return (
    <>
      {launcher && (
        <section className="store-app is-launcher" aria-label={launcher.name}>
          <LauncherLogo />
          <div>
            <strong>{launcher.name}</strong>
            <span>{launcher.about}</span>
          </div>
          {button(launcher, true)}
        </section>
      )}
      {graphics.map((a) => (
        <section key={a.id} className={`store-app is-graphics is-${a.id.split(".")[0].toLowerCase()}`} aria-label={a.name}>
          <span className="store-icon"><Icon name="gpu" size={24} /></span>
          <div>
            <strong>{a.name}</strong>
            <span>{a.about}</span>
          </div>
          {a.page && !a.installed ? (
            <button type="button" className="btn btn-primary btn-sm" onClick={() => void run(() => installApp(a.id))}>
              Open page <Icon name="link" size={12} />
            </button>
          ) : (
            button(a, a.id === "Nvidia.App" || data.ready)
          )}
        </section>
      ))}
      <div className="filter-bar">
        <div className="chips" role="radiogroup" aria-label="Kind of app">
          {groups.map((g) => (
            <button key={g} type="button" role="radio" aria-checked={!q && group === g} className={`add-chip ${!q && group === g ? "is-main" : ""}`} onClick={() => { setQuery(""); setGroup(g); }}>
              {g}
            </button>
          ))}
        </div>
        <SearchField value={query} onChange={setQuery} />
      </div>
      {!data.ready && <div className="notice"><span>App Installer is missing. Install "App Installer" from Microsoft's website, then open Get apps again.</span></div>}
      <div className="store-grid">
        {shown.map((a) => (
          <div key={a.id} className="store-app">
            <div>
              <strong>{a.name}</strong>
              <span>{a.about}</span>
            </div>
            {button(a, data.ready)}
          </div>
        ))}
      </div>
      {shown.length === 0 && <p className="empty">No apps found</p>}
      <p className="page-note">Windows downloads every app from its maker. By installing an app you accept its license.</p>
    </>
  );
}

function Installed() {
  const { run, notify } = useStore();
  const { data, reload } = useSystem("apps");
  const [query, setQuery] = useState("");
  const [ask, setAsk] = useState<{ id: string; name: string } | null>(null);
  const shown = data?.apps.filter((a) => `${a.name} ${a.publisher}`.toLowerCase().includes(query.trim().toLowerCase()));
  const remove = async (id: string, name: string) => {
    setAsk(null);
    if (!(await run(() => uninstallApp(id)))) return;
    notify({ kind: "ok", text: id.startsWith("s|") ? `${name} was removed.` : `The uninstaller of ${name} was started.` });
    await reload();
  };
  return (
    <>
      <Card
        title="Installed apps"
        actions={
          <div className="card-actions">
            <SearchField value={query} onChange={setQuery} />
            <button type="button" className="icon-btn" title="Read the list again" aria-label="Read the list again" onClick={() => void reload()}>
              <Icon name="restart" />
            </button>
          </div>
        }
      >
        {!shown && <Loading text="Reading your apps…" />}
        {shown?.length === 0 && <p className="empty">No apps found</p>}
        {shown?.map((a) => (
          <Row key={a.id} title={a.name} text={[a.publisher, a.version, a.sizeMb > 0 ? `${a.sizeMb} MB` : ""].filter(Boolean).join(" · ")}>
            <button type="button" className="btn btn-secondary btn-sm" onClick={() => setAsk(a)}>
              Uninstall
            </button>
          </Row>
        ))}
      </Card>
      <FeaturesCard />
      <WindowsLinks pages={["defaultapps"]} />
      {ask && (
        <Confirm title={`Uninstall ${ask.name}?`} action="Uninstall" onNo={() => setAsk(null)} onYes={() => void remove(ask.id, ask.name)}>
          {ask.id.startsWith("s|") ? "Windows removes the app and its data at once. You can install it again from the Microsoft Store." : "Raspberry X Manager opens the uninstaller of the app."}
        </Confirm>
      )}
    </>
  );
}

function Startup() {
  const { run } = useStore();
  const { data, set } = useSystem("startup");
  const flip = async (id: string, enabled: boolean) => {
    const show = (on: boolean) => set((d) => d && { apps: d.apps.map((a) => (a.id === id ? { ...a, enabled: on } : a)) });
    show(enabled);
    if (!(await run(() => setStartupApp(id, enabled)))) show(!enabled);
  };
  return (
    <Card title="Apps that start with Windows">
      {!data && <Loading text="Reading your startup apps…" />}
      {data?.apps.length === 0 && <p className="empty">No apps start with Windows</p>}
      {data?.apps.map((a) => (
        <Row key={a.id} title={a.name} text={<span className="one-line" title={a.command}>{a.command}</span>}>
          <Toggle checked={a.enabled} label={`Start ${a.name} with Windows`} onChange={(v) => void flip(a.id, v)} />
        </Row>
      ))}
    </Card>
  );
}

export function AppsPage({ tab }: { tab: string }) {
  const { state } = useStore();
  if (tab === "installed") return <Installed />;
  if (tab === "startup") return <Startup />;
  if (tab === "preinstalled") return <TweakList key={state.appliedAt} kind="apps" query="" note="Turn on the apps you want to keep. The others are removed when you click Apply. Settings, Paint, WebView2 and App Installer (winget) always stay. An app that is already removed does not come back, install it again under Get apps or from the Store." />;
  return <GetApps />;
}
