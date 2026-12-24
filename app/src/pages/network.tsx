// Wi-Fi, Bluetooth and the current connection.
import { useCallback, useEffect, useState } from "react";
import {
  bluetoothAnswer, bluetoothPair, bluetoothPower, bluetoothRemove, bluetoothSearch, onBluetoothCode, wifiConnect, wifiDisconnect, wifiForget, wifiRadio, wifiScan,
} from "../api";
import type { Go } from "../sections";
import { errorText, useStore } from "../store";
import type { SystemData, WifiNetwork } from "../types";
import { Card, Confirm, Icon, Loading, Row, Toggle } from "../ui";
import { useSystem } from "./system";

const strength = (signal: number) => (signal >= 75 ? "Strong" : signal >= 45 ? "Good" : signal > 0 ? "Weak" : "");

/** Without `go` it is part of the setup, where no other page can be opened. */
export function WifiTab({ go }: { go?: Go }) {
  const { data, set, reload } = useSystem("wifi");
  const { run, notify, options, changeOption } = useStore();
  const [busy, setBusy] = useState("");
  const [scanning, setScanning] = useState(false);
  const [asking, setAsking] = useState("");
  const [password, setPassword] = useState("");
  const [visible, setVisible] = useState(false);

  const scan = useCallback(async () => {
    setScanning(true);
    await wifiScan().then(set, (e) => notify({ kind: "err", text: errorText(e) }));
    setScanning(false);
  }, [set, notify]);
  useEffect(() => void scan(), [scan]);

  if (!data) return <Card title="Wi-Fi"><Loading text="Reading your networks…" /></Card>;
  if (!data.available) {
    return (
      <Card title="Wi-Fi"><p className="empty">{options?.find((o) => o.Key === "win|wifi")?.Current === false ? "Wi-Fi is turned off completely." : "This PC has no Wi-Fi adapter, or its driver is missing."}</p></Card>
    );
  }

  const work = async (name: string, action: () => Promise<{ ok: boolean; message?: string }>) => {
    setBusy(name);
    const done = await run(action);
    await reload();
    setBusy("");
    return done;
  };
  const join = async (n: WifiNetwork, key: string) => {
    if (await work(n.ssid, () => wifiConnect(n.ssid, key))) {
      setAsking("");
      setPassword("");
    }
  };
  const location = options?.find((o) => o.Key === "win|location");

  return (
    <>
      <Card>
        <Row title="Wi-Fi" text={data.networks.find((n) => n.connected)?.ssid}>
          <Toggle label="Wi-Fi" checked={data.on} disabled={busy !== ""} onChange={(on) => void work("radio", () => wifiRadio(on)).then((ok) => { if (ok && on) void scan(); })} />
        </Row>
      </Card>
      {data.on && data.blocked && (
        <div className="notice">
          <span>Windows only shows networks nearby while location access is on.</span>
          {location && (
            <button type="button" className="btn btn-primary btn-sm" onClick={() => void changeOption(location, true).then(scan)}>
              Turn on location
            </button>
          )}
          {go && (
            <button type="button" className="btn btn-ghost btn-sm" onClick={() => go("privacy", "permissions")}>
              Privacy
            </button>
          )}
        </div>
      )}
      {data.on && (
        <Card
          title={data.blocked ? "Saved networks" : "Networks"}
          actions={
            <button type="button" className="btn btn-secondary btn-sm" disabled={scanning} onClick={() => void scan()}>
              <Icon name="restart" size={14} /> {scanning ? "Searching…" : "Search"}
            </button>
          }
        >
          {data.networks.length === 0 && (scanning ? <Loading text="Looking for networks…" /> : <p className="empty">No networks found</p>)}
          {data.networks.map((n) => (
            <div key={n.ssid} className="net">
              <Row
                title={n.ssid}
                text={[n.connected ? "Connected" : n.saved ? "Saved" : "", strength(n.signal), n.secure ? "Password" : "Open, not protected"].filter(Boolean).join(" · ")}
              >
                {n.saved && (
                  <button type="button" className="btn btn-ghost btn-sm" disabled={busy !== ""} onClick={() => void work(n.ssid, () => wifiForget(n.ssid))}>
                    Forget
                  </button>
                )}
                {n.connected ? (
                  <button type="button" className="btn btn-secondary btn-sm" disabled={busy !== ""} onClick={() => void work(n.ssid, wifiDisconnect)}>
                    Disconnect
                  </button>
                ) : n.supported ? (
                  <button
                    type="button"
                    className={`btn btn-sm ${asking === n.ssid ? "btn-secondary" : "btn-primary"}`}
                    disabled={busy !== ""}
                    onClick={() => {
                      if (n.saved || !n.secure) return void join(n, "");
                      setPassword("");
                      setAsking(asking === n.ssid ? "" : n.ssid);
                    }}
                  >
                    {asking === n.ssid ? "Cancel" : busy === n.ssid ? "Connecting…" : "Connect"}
                  </button>
                ) : (
                  <span className="setting-desc">Company sign-in, use Windows</span>
                )}
              </Row>
              {asking === n.ssid && (
                <form
                  className="net-password"
                  onSubmit={(e) => {
                    e.preventDefault();
                    void join(n, password);
                  }}
                >
                  <input className="text-field" type={visible ? "text" : "password"} autoFocus autoComplete="off" placeholder="Wi-Fi password" aria-label={`Password for ${n.ssid}`} maxLength={63} value={password} onChange={(e) => setPassword(e.target.value)} />
                  <button type="button" className="btn btn-ghost btn-sm" aria-pressed={visible} onClick={() => setVisible(!visible)}>
                    {visible ? "Hide" : "Show"}
                  </button>
                  <button type="submit" className="btn btn-primary btn-sm" disabled={busy !== "" || password.length < 8}>
                    {busy === n.ssid ? "Connecting…" : "Connect"}
                  </button>
                </form>
              )}
            </div>
          ))}
        </Card>
      )}
    </>
  );
}

/** Windows only names its own devices. The ones that the search has found stay in the list. */
const withFound = (now: SystemData["bluetooth"], old: SystemData["bluetooth"]) => ({
  ...now,
  devices: [...now.devices, ...old.devices.filter((d) => !d.paired && !now.devices.some((x) => x.id === d.id))],
});

export function BluetoothTab() {
  const { data, set, reload } = useSystem("bluetooth", withFound);
  const { run, notify, options } = useStore();
  const [busy, setBusy] = useState("");
  const [searching, setSearching] = useState(false);
  const [code, setCode] = useState<{ code: string; confirm: boolean } | null>(null);
  useEffect(() => onBluetoothCode(setCode), []);

  if (!data) return <Card title="Bluetooth"><Loading text="Reading your devices…" /></Card>;
  if (!data.available) return <Card title="Bluetooth"><p className="empty">{options?.find((o) => o.Key === "win|bluetooth")?.Current === false ? "Bluetooth is turned off completely." : "This PC has no Bluetooth, or its driver is missing."}</p></Card>;

  const search = async () => {
    setSearching(true);
    await bluetoothSearch().then(set, (e) => notify({ kind: "err", text: errorText(e) }));
    setSearching(false);
  };
  const work = async (name: string, action: () => Promise<{ ok: boolean; message?: string }>, change: (d: SystemData["bluetooth"]) => SystemData["bluetooth"]) => {
    setBusy(name);
    if (await run(action)) set((d) => d && change(d));
    setCode(null);
    setBusy("");
  };
  const mark = (id: string, paired: boolean) => (d: SystemData["bluetooth"]) => ({ ...d, devices: d.devices.map((x) => (x.id === id ? { ...x, paired, connected: paired } : x)) });
  const list = (paired: boolean) => data.devices.filter((d) => d.paired === paired);

  return (
    <>
      <Card>
        <Row title="Bluetooth">
          <Toggle label="Bluetooth" checked={data.on} disabled={busy !== ""} onChange={(on) => void work("radio", () => bluetoothPower(on), (d) => ({ ...d, on })).then(reload)} />
        </Row>
      </Card>
      {data.on && (
        <>
          <Card title="Your devices">
            {list(true).length === 0 && <p className="empty">No devices yet</p>}
            {list(true).map((d) => (
              <Row key={d.id} title={d.name} text={d.connected ? "Connected" : "Turn the device on to connect it"}>
                <button type="button" className="btn btn-ghost btn-sm" disabled={busy !== ""} onClick={() => void work(d.id, () => bluetoothRemove(d.id), mark(d.id, false))}>
                  Remove
                </button>
              </Row>
            ))}
          </Card>
          <Card
            title="Add a device"
            actions={
              <button type="button" className="btn btn-primary btn-sm" disabled={searching || busy !== ""} onClick={() => void search()}>
                <Icon name="search" size={14} /> {searching ? "Searching…" : "Search"}
              </button>
            }
          >
            {searching && <Loading text="Put your device in pairing mode. This can take 30 seconds." />}
            {!searching && list(false).length === 0 && <p className="empty">Put your device in pairing mode, then search.</p>}
            {!searching &&
              list(false).map((d) => (
                <Row key={d.id} title={d.name}>
                  <button type="button" className="btn btn-secondary btn-sm" disabled={busy !== ""} onClick={() => void work(d.id, () => bluetoothPair(d.id), mark(d.id, true))}>
                    {busy === d.id ? "Pairing…" : "Pair"}
                  </button>
                </Row>
              ))}
          </Card>
        </>
      )}
      {code?.confirm && (
        <Confirm title={`Does the device show ${code.code}?`} action="Yes, pair" cancel="No" onNo={() => { setCode(null); void bluetoothAnswer(false); }} onYes={() => { setCode(null); void bluetoothAnswer(true); }}>
          Pair only when both codes are the same.
        </Confirm>
      )}
      {code && !code.confirm && <div className="notice"><span>Type <strong>{code.code}</strong> on the device and press Enter.</span></div>}
    </>
  );
}

export function ConnectionTab() {
  const { data, reload } = useSystem("network");
  if (!data) return <Card title="Connection"><Loading text="Reading your connection…" /></Card>;
  return (
    <>
      {data.adapters.length === 0 && <Card title="Connection"><p className="empty">No network adapter found</p></Card>}
      {data.adapters.map((a, i) => (
        <Card
          key={a.mac + a.name}
          title={a.name}
          actions={
            <div className="card-actions">
              <span className={`chip ${a.connected ? "chip-ok" : ""}`}>{a.connected ? "Connected" : "Not connected"}</span>
              {i === 0 && (
                <button type="button" className="icon-btn" title="Read again" aria-label="Read again" onClick={() => void reload()}>
                  <Icon name="restart" />
                </button>
              )}
            </div>
          }
        >
          {[
            ["Adapter", a.device],
            ["Speed", a.speed > 0 ? (a.speed >= 1000 ? `${a.speed / 1000} Gbit/s` : `${a.speed} Mbit/s`) : ""],
            ["IP address", a.connected ? a.ip || a.ip6 : ""],
            ["Router", a.gateway],
            ["DNS", a.connected ? a.dns : ""],
            ["MAC address", a.mac],
          ].map(([label, value]) => value && (
            <div key={label} className="kv">
              <span>{label}</span>
              <strong className="is-copy">{value}</strong>
            </div>
          ))}
        </Card>
      ))}
    </>
  );
}
