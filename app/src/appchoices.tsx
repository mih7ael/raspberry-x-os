// RX Launcher, the browser and the apps that stay. "Create an ISO" and "Install on this PC" show the same (user decision), so it
// exists only once. A tick always means that the app stays.
import { openLink } from "./api";
import { KEPT_APPS, appName } from "./apps";
import { useStore } from "./store";
import type { IsoDefaults } from "./types";
import { AppCheck, Card, Icon, LauncherLogo, Row, Select } from "./ui";

type IsoApp = { id: string; group: string; here: boolean };

/** The Store is two packages. One tick keeps both. */
export const STORE = "Microsoft.WindowsStore";
const STORE_PART = "Microsoft.StorePurchaseApp";
export const ONEDRIVE = "Microsoft.OneDriveSync";
const LABELS: Record<string, string> = { [ONEDRIVE]: "OneDrive" };

export interface AppChoice {
  launcher: boolean;
  browser: string;
  removeEdge: boolean;
  /** Apps that stay. */
  keep: string[];
}

/** The apps of the list that are in this Windows, and how many of them stay. */
export function countApps(all: IsoApp[], own: AppChoice) {
  const here = all.filter((a) => a.here && a.id !== STORE_PART);
  return { here, total: here.length + 1, stay: here.filter((a) => own.keep.includes(a.id)).length + Number(!own.removeEdge) };
}

export function AppChoices({ apps, browsers, own, change, hint }: { apps: IsoApp[]; browsers: IsoDefaults["browsers"]; own: AppChoice; change: (part: Partial<AppChoice>) => void; hint: string }) {
  const { run } = useStore();
  const { here, total, stay } = countApps(apps, own);
  const parts = (id: string) => (id === STORE ? KEPT_APPS : [id]);
  const setApp = (id: string, stays: boolean) => change({ keep: stays ? [...own.keep, ...parts(id)] : own.keep.filter((k) => !parts(id).includes(k)) });
  return (
    <>
      <section className={`store-app is-launcher maker-launcher${own.launcher ? "" : " is-off"}`} aria-label="RX Launcher">
        <LauncherLogo />
        <div>
          <label>
            <input type="checkbox" checked={own.launcher} onChange={(e) => change({ launcher: e.target.checked })} />
            <strong>Install RX Launcher</strong>
          </label>
          <span>Shows all your games in one library. The first setup installs it.</span>
        </div>
        <button type="button" className="btn btn-secondary btn-square" aria-label="RX Launcher on GitHub" title="RX Launcher on GitHub" onClick={() => void run(() => openLink("launcher"))}>
          <Icon name="github" size={18} />
        </button>
      </section>
      <Card title="Your browser">
        <Row title="Install a browser" text={own.removeEdge && !own.browser ? "Edge is removed. If you have no other browser, choose one here." : "The first setup installs it when the PC is online."}>
          <Select label="Your browser" className="maker-select" value={own.browser} options={[{ value: "", label: "None" }, ...browsers.map((b) => ({ value: b.id, label: b.name }))]} onChange={(browser) => change({ browser })} />
        </Row>
      </Card>
      <Card
        title="Apps to keep"
        actions={
          <div className="card-actions">
            <span className="maker-count">{stay} of {total} stay</span>
            <button type="button" className="btn btn-secondary btn-sm" onClick={() => change({ keep: [], removeEdge: true })}>
              Remove all
            </button>
            <button type="button" className="btn btn-secondary btn-sm" onClick={() => change({ keep: apps.map((a) => a.id), removeEdge: false })}>
              Keep all
            </button>
          </div>
        }
      >
        <p className="maker-hint">{hint} Settings, Paint and Windows Security always stay.</p>
        <h3 className="maker-group">Browser</h3>
        <div className="maker-apps">
          <AppCheck name="Microsoft Edge" checked={!own.removeEdge} onChange={(stays) => change({ removeEdge: !stays })} />
        </div>
        {[...new Set(here.map((a) => a.group))].map((g) => (
          <div key={g}>
            <h3 className="maker-group">{g}</h3>
            <div className="maker-apps">
              {here.filter((a) => a.group === g).map((a) => (
                <AppCheck key={a.id} name={LABELS[a.id] ?? appName(a.id)} checked={own.keep.includes(a.id)} onChange={(stays) => setApp(a.id, stays)} />
              ))}
            </div>
          </div>
        ))}
      </Card>
    </>
  );
}
