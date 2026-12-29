// Settings that were only in the Settings app of Windows before. Each card shows one part of parts.rs.
import { useCallback, useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { changePart, isoDefaults, readPart } from "../api";
import wallpaper from "../assets/wallpaper.webp";
import { actions, errorText, useStore } from "../store";
import type { PartAnswer, PartData } from "../types";
import { Card, Confirm, Icon, Loading, Modal, PictureTiles, Row, Select, Slider, Toggle } from "../ui";

const day = (seconds: number) => new Date(seconds * 1000).toLocaleDateString();
const size = (bytes: number) => (bytes >= 1e9 ? `${(bytes / 1e9).toFixed(1)} GB` : `${Math.round(bytes / 1e6)} MB`);

/** Changes one thing. Null when it did not work or the user closed the file window. */
function useChange() {
  const { run, notify, restart } = useStore();
  return useCallback(async (part: string, action: string, data: object = {}, text = ""): Promise<PartAnswer | null> => {
    let answer: PartAnswer | null = null;
    const started = Date.now();
    const worked = await run(async () => (answer = await changePart(part, action, data)));
    const got = answer as PartAnswer | null;
    if (!worked || !got || got.canceled) return null;
    if (got.restart) notify({ kind: "ok", text: "Restart your PC to finish.", action: { label: "Restart now", run: restart } });
    // A change that was done at once shows on the page. Only long work says that it is finished.
    else if (text && Date.now() - started > 4000) notify({ kind: "ok", text });
    return got;
  }, [run, notify, restart]);
}

/** Reads one part. `every` follows changes made in Windows; only for parts that start no program. */
function usePart<K extends keyof PartData>(part: K, every = 0) {
  const [data, set] = useState<PartData[K] | null>(null);
  const [problem, setProblem] = useState("");
  const [busy, setBusy] = useState("");
  const change = useChange();
  const alive = useRef(true);
  const reload = useCallback(async () => {
    try {
      const now = await readPart(part);
      if (alive.current) { set(now); setProblem(""); }
    } catch (e) {
      if (alive.current) setProblem(errorText(e));
    }
  }, [part]);
  useEffect(() => {
    alive.current = true;
    void reload();
    if (!every) return () => { alive.current = false; };
    const timer = window.setInterval(() => !document.hidden && !actions.running && void reload(), every);
    return () => { alive.current = false; window.clearInterval(timer); };
  }, [reload, every]);
  /** `name` marks the row that works. */
  const act = async (action: string, body: object = {}, text = "", name = action) => {
    setBusy(name);
    const answer = await change(part, action, body, text);
    await reload();
    if (alive.current) setBusy("");
    return answer !== null;
  };
  const wait = !data && (problem ? <p className="setup-error wrap">{problem}</p> : <Loading text="Reading from Windows…" />);
  return { data, set, act, busy, wait, reload };
}

function Small({ children, onClick, disabled, kind = "secondary" }: { children: ReactNode; onClick: () => void; disabled?: boolean; kind?: "primary" | "secondary" | "ghost" }) {
  return <button type="button" className={`btn btn-${kind} btn-sm`} disabled={disabled} onClick={onClick}>{children}</button>;
}

function Field({ label, value, onChange, hint, type = "text", max = 200 }: { label: string; value: string; onChange: (v: string) => void; hint?: string; type?: string; max?: number }) {
  return (
    <label className="part-field">
      <span>{label}</span>
      <input className="text-field" type={type} value={value} placeholder={hint} maxLength={max} spellCheck={false} autoComplete="off" onChange={(e) => onChange(e.target.value)} />
    </label>
  );
}

/** A popup with fields. It closes when Windows took the values. */
function Form({ title, sub, action, busy, onSave, onClose, children }: { title: string; sub?: string; action: string; busy: boolean; onSave: () => Promise<boolean>; onClose: () => void; children: ReactNode }) {
  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (await onSave()) onClose();
  };
  return (
    <Modal title={title} sub={sub} onClose={onClose}>
      <form className="part-form" onSubmit={(e) => void save(e)}>
        {children}
        <button type="submit" className="btn btn-primary" disabled={busy}>{busy ? "Working…" : action}</button>
      </form>
    </Modal>
  );
}

/* ---------- updates ---------- */

export function RemoveUpdateCard({ onChanged }: { onChanged: () => void }) {
  const { data, act, busy, wait } = usePart("removable");
  const [ask, setAsk] = useState<{ id: string; name: string } | null>(null);
  const [pause, setPause] = useState(true);
  const remove = async (u: { id: string; name: string }) => {
    setAsk(null);
    await act("remove", { id: u.id, pause }, `${u.name} was removed.`, u.id);
    onChanged();
  };
  return (
    <Card title="Remove an update">
      {wait}
      {data?.list.length === 0 && <p className="empty">Windows has no update that can be removed</p>}
      {data?.list.map((u) => (
        <Row key={u.id} title={u.name} text={`Installed ${day(u.date)}`}>
          <Small disabled={busy !== ""} onClick={() => { setPause(true); setAsk(u); }}>{busy === u.id ? "Removing…" : "Remove"}</Small>
        </Row>
      ))}
      {busy && <Loading text="Windows removes the update. This can take several minutes, leave the PC on." />}
      {ask && (
        <Confirm title={`Remove ${ask.name}?`} action="Remove" onNo={() => setAsk(null)} onYes={() => void remove(ask)}>
          <p>Only do this when the update causes problems. Without it, this PC misses its security fixes.</p>
          <label className="security-check part-check">
            <input type="checkbox" checked={pause} onChange={(e) => setPause(e.target.checked)} />
            Pause updates for 1 week, so Windows does not install it again right away
          </label>
        </Confirm>
      )}
    </Card>
  );
}

export function PauseCard() {
  const { updates, readUpdates } = useStore();
  const change = useChange();
  const paused = updates?.paused;
  useEffect(() => void readUpdates(), [readUpdates]);
  const flip = async () => {
    await change("updates", paused ? "resume" : "pause", {}, paused ? "Updates are on again." : "Updates are paused for 1 week.");
    await readUpdates();
  };
  return (
    <Card title="Pause">
      <Row title="Pause updates" text={paused ? `Paused until ${day(paused)}. No security updates until then.` : "Windows installs nothing for 1 week."}>
        <button type="button" className="btn btn-secondary" disabled={!updates} onClick={() => void flip()}>{paused ? "Resume updates" : "Pause for 1 week"}</button>
      </Row>
    </Card>
  );
}

/* ---------- network ---------- */

const DNS: { value: string; label: string; servers: string[] }[] = [
  { value: "auto", label: "Automatic", servers: [] },
  { value: "cloudflare", label: "Cloudflare (1.1.1.1)", servers: ["1.1.1.1", "1.0.0.1"] },
  { value: "google", label: "Google (8.8.8.8)", servers: ["8.8.8.8", "8.8.4.4"] },
  { value: "quad9", label: "Quad9 (9.9.9.9)", servers: ["9.9.9.9", "149.112.112.112"] },
];

type Address = PartData["ip"]["list"][number];

export function AddressCard() {
  const { data, act, busy, wait } = usePart("ip", 5000);
  const [dns, setDns] = useState<{ id: string; text: string } | null>(null);
  const [own, setOwn] = useState<Address | null>(null);
  return (
    <Card title="DNS and IP address">
      {wait}
      {data?.list.length === 0 && <p className="empty">No network adapter found</p>}
      {data?.list.filter((a) => a.connected || !data.list.some((x) => x.connected)).map((a) => {
        const now = DNS.find((d) => d.servers.join() === a.servers.join())?.value ?? "own";
        return (
          <div key={a.id}>
            <Row title={`${a.id}: DNS`} text="DNS finds the address of a website. Automatic uses your router.">
              <Select
                label={`DNS of ${a.id}`}
                value={now}
                disabled={busy !== ""}
                options={[...DNS, { value: "own", label: now === "own" ? a.servers.join(", ") : "Own servers…" }]}
                onChange={(v) => (v === "own" ? setDns({ id: a.id, text: a.servers.join(", ") }) : void act("dns", { id: a.id, servers: DNS.find((d) => d.value === v)!.servers }, "The DNS server is changed."))}
              />
            </Row>
            <Row title={`${a.id}: IP address`} text={a.dhcp ? `Automatic${a.ip ? `, now ${a.ip}` : ""}` : `Always ${a.ip}`}>
              {!a.dhcp && <Small disabled={busy !== ""} onClick={() => void act("dhcp", { id: a.id }, "The IP address is automatic again.")}>Automatic</Small>}
              <Small disabled={busy !== ""} onClick={() => setOwn({ ...a })}>Own address</Small>
            </Row>
          </div>
        );
      })}
      {dns && (
        <Form title="Own DNS servers" sub={dns.id} action="Save" busy={busy !== ""} onClose={() => setDns(null)} onSave={() => act("dns", { id: dns.id, servers: dns.text.split(/[\s,]+/).filter(Boolean) }, "The DNS server is changed.")}>
          <Field label="Addresses, with a comma between them" value={dns.text} hint="1.1.1.1, 1.0.0.1" onChange={(text) => setDns({ ...dns, text })} />
        </Form>
      )}
      {own && (
        <Form title="Own IP address" sub={own.id} action="Save" busy={busy !== ""} onClose={() => setOwn(null)} onSave={() => act("static", { id: own.id, ip: own.ip, mask: own.mask, gateway: own.gateway }, "The IP address is saved.")}>
          <Field label="IP address" value={own.ip} hint="192.168.0.20" max={15} onChange={(ip) => setOwn({ ...own, ip })} />
          <Field label="Subnet mask" value={own.mask} hint="255.255.255.0" max={15} onChange={(mask) => setOwn({ ...own, mask })} />
          <Field label="Router" value={own.gateway} hint="192.168.0.1" max={15} onChange={(gateway) => setOwn({ ...own, gateway })} />
          <p className="part-note">The app asks your router after the change. Without an answer, the automatic address comes back.</p>
        </Form>
      )}
    </Card>
  );
}

/** Only wired cards with this driver setting. On other PCs there is no card at all. */
export function CardPowerCard() {
  const { data, act, busy } = usePart("eee", 5000);
  const [ask, setAsk] = useState<{ id: string; on: boolean } | null>(null);
  if (!data?.list.length) return null;
  const change = ({ id, on }: { id: string; on: boolean }) => {
    setAsk(null);
    void act("set", { id, on }, `Power saving of the network card is ${on ? "on" : "off"}.`);
  };
  return (
    <Card title="Network card power saving">
      {data.list.map((c) => (
        <Row key={c.id} title={data.list.length > 1 ? `${c.id}: power saving` : "Network card power saving"} text="Turn this off if your wired internet drops for a moment.">
          <Toggle label={`Power saving of ${c.id}`} checked={c.on} disabled={busy !== ""} onChange={(on) => setAsk({ id: c.id, on })} />
        </Row>
      ))}
      {ask && (
        <Confirm title={`Turn ${ask.on ? "on" : "off"} power saving?`} action={ask.on ? "Turn on" : "Turn off"} onNo={() => setAsk(null)} onYes={() => change(ask)}>
          The internet drops for a few seconds, because Windows restarts the network card. Do not do this during a game or a download.
        </Confirm>
      )}
    </Card>
  );
}

const VPN_KINDS = [{ value: "Automatic", label: "Automatic" }, { value: "Ikev2", label: "IKEv2" }, { value: "L2tp", label: "L2TP" }, { value: "Sstp", label: "SSTP" }];

export function VpnCard() {
  const { data, act, busy, wait, reload } = usePart("vpn");
  const [form, setForm] = useState<{ id: string; server: string; kind: string; secret: string } | null>(null);
  const [ask, setAsk] = useState("");
  // Windows asks for the password in its own window, so the page looks again when the user is back.
  useEffect(() => {
    const look = () => void reload();
    window.addEventListener("focus", look);
    return () => window.removeEventListener("focus", look);
  }, [reload]);
  return (
    <Card title="VPN" actions={<Small kind="primary" disabled={!data} onClick={() => setForm({ id: "", server: "", kind: "Automatic", secret: "" })}>Add a VPN</Small>}>
      {wait}
      {data?.list.length === 0 && <p className="empty">No VPN yet. An app of your VPN provider does not need this.</p>}
      {data?.list.map((v) => (
        <Row key={v.id} title={v.id} text={`${v.connected ? "Connected" : "Not connected"} · ${v.server}`}>
          <Small kind="ghost" disabled={busy !== ""} onClick={() => setAsk(v.id)}>Remove</Small>
          <Small kind={v.connected ? "secondary" : "primary"} disabled={busy !== ""} onClick={() => void act(v.connected ? "disconnect" : "connect", { id: v.id }, "", v.id)}>{v.connected ? "Disconnect" : "Connect"}</Small>
        </Row>
      ))}
      {form && (
        <Form title="Add a VPN" sub="Your VPN provider gives you these values" action="Add" busy={busy !== ""} onClose={() => setForm(null)} onSave={() => act("add", { ...form, connected: false }, `${form.id} is added.`)}>
          <Field label="Name" value={form.id} hint="Home" max={60} onChange={(id) => setForm({ ...form, id })} />
          <Field label="Server" value={form.server} hint="vpn.example.com" onChange={(server) => setForm({ ...form, server })} />
          <div className="part-field"><span>Kind</span><Select label="Kind of VPN" value={form.kind} options={VPN_KINDS} onChange={(kind) => setForm({ ...form, kind })} /></div>
          {form.kind === "L2tp" && <Field label="Shared key" type="password" value={form.secret} onChange={(secret) => setForm({ ...form, secret })} />}
          <p className="part-note">Windows asks for your user name and password when you connect.</p>
        </Form>
      )}
      {ask && <Confirm title={`Remove ${ask}?`} action="Remove" onNo={() => setAsk("")} onYes={() => { setAsk(""); void act("remove", { id: ask }, `${ask} is removed.`); }}>You can add it again later.</Confirm>}
    </Card>
  );
}

export function HotspotCard() {
  const { data, act, busy, wait } = usePart("hotspot", 4000);
  const [form, setForm] = useState<{ name: string; password: string } | null>(null);
  return (
    <Card title="Mobile hotspot">
      {wait}
      {data && !data.available && !data.on && <p className="empty">Needs Wi-Fi and an internet connection on this PC</p>}
      {data && (data.available || data.on) && (
        <>
          <Row title="Share your internet" text={data.on ? `Other devices see "${data.name}"` : "Other devices use the internet of this PC over Wi-Fi."}>
            <Toggle label="Mobile hotspot" checked={data.on} disabled={busy !== ""} onChange={(on) => void act("set", { on })} />
          </Row>
          <Row title="Name and password" text={data.name}>
            <Small disabled={busy !== ""} onClick={() => setForm({ name: data.name, password: data.password })}>Change</Small>
          </Row>
        </>
      )}
      {form && (
        <Form title="Name and password" sub="Mobile hotspot" action="Save" busy={busy !== ""} onClose={() => setForm(null)} onSave={() => act("set", form, "The hotspot is changed.")}>
          <Field label="Name" value={form.name} max={32} onChange={(name) => setForm({ ...form, name })} />
          <Field label="Password, at least 8 letters" value={form.password} max={63} onChange={(password) => setForm({ ...form, password })} />
        </Form>
      )}
    </Card>
  );
}

export function ProxyCard() {
  const { data, act, busy, wait } = usePart("proxy");
  const [form, setForm] = useState<{ address: string; bypass: string } | null>(null);
  const edit = () => data && setForm({ address: data.address, bypass: data.bypass });
  return (
    <Card title="Proxy">
      {wait}
      {data && (
        <Row title="Use a proxy server" text={data.address || "Most people do not need this. It can block your internet when it is wrong."}>
          <Small disabled={busy !== ""} onClick={edit}>Change</Small>
          <Toggle label="Use a proxy server" checked={data.on} disabled={busy !== ""} onChange={(on) => (on && !data.address ? edit() : void act("set", { ...data, on }))} />
        </Row>
      )}
      {form && (
        <Form title="Proxy server" action="Save and turn on" busy={busy !== ""} onClose={() => setForm(null)} onSave={() => act("set", { ...form, on: true }, "The proxy server is on.")}>
          <Field label="Address and port" value={form.address} hint="192.168.0.5:8080" onChange={(address) => setForm({ ...form, address })} />
          <Field label="Not for these addresses (optional)" value={form.bypass} hint="*.local;<local>" onChange={(bypass) => setForm({ ...form, bypass })} />
        </Form>
      )}
    </Card>
  );
}

/* ---------- apps ---------- */

const FEATURES: Record<string, [string, string]> = {
  NetFx3: [".NET Framework 3.5", "Some old programs need it."],
  DirectPlay: ["DirectPlay", "Some very old games need it."],
  WindowsMediaPlayer: ["Windows Media Player (old)", "The classic player. It is a separate program and stays next to the new Media Player app. Turn it off if you do not need it."],
  "Microsoft-Windows-Subsystem-Linux": ["Linux in Windows (WSL)", "For developers."],
  VirtualMachinePlatform: ["Virtual Machine Platform", "WSL and some Android emulators need it. Can slow down VirtualBox."],
  "Containers-DisposableClientVM": ["Windows Sandbox", "A clean Windows in a window, to test programs. Can slow down VirtualBox."],
  "Microsoft-Hyper-V-All": ["Hyper-V", "Virtual PCs by Microsoft. Can slow down VirtualBox."],
};

export function FeaturesCard() {
  const { data, act, busy, wait } = usePart("features");
  return (
    <Card title="Windows features">
      {wait}
      {Object.entries(FEATURES).map(([id, [name, text]]) => {
        const f = data?.list.find((x) => x.id === id);
        return f && (
          <Row key={id} title={name} text={busy === id ? "Windows is working on it. This can take a few minutes." : text}>
            <Toggle label={name} checked={f.on} disabled={busy !== ""} onChange={(on) => void act("set", { id, on }, `${name} is ${on ? "on" : "off"}.`, id)} />
          </Row>
        );
      })}
    </Card>
  );
}

/* ---------- display, look and sound ---------- */

export function ScaleCard() {
  const { data, act, busy, wait } = usePart("scale", 3000);
  const several = (data?.list.length ?? 0) > 1;
  return (
    <Card title="Size and HDR">
      {wait}
      {data?.list.length === 0 && <p className="empty">No display found</p>}
      {data?.list.map((s, i) => {
        const screen = several ? `Screen ${i + 1}: ` : "";
        return (
          <div key={s.id}>
            {s.scale !== null && (
              <Row title={several ? `${screen}size of text and apps` : "Size of text and apps"}>
                <Select label={`${screen}Size of text and apps`} value={s.scale} disabled={busy !== ""} options={s.scales.map((v) => ({ value: v, label: `${v}%` }))} onChange={(scale) => void act("set", { id: s.id, scale })} />
              </Row>
            )}
            {s.hdr !== null && (
              <Row title={`${screen}HDR`} text="Brighter colors in HDR games and videos.">
                <Toggle label={`${screen}HDR`} checked={s.hdr} disabled={busy !== ""} onChange={(hdr) => void act("set", { id: s.id, hdr })} />
              </Row>
            )}
          </div>
        );
      })}
    </Card>
  );
}

const COLORS: [string, string][] = [
  ["Raspberry", "#e3114b"], ["Red", "#e81123"], ["Orange", "#f7630c"], ["Gold", "#ffb900"], ["Lime", "#8cbd18"], ["Green", "#10893e"], ["Mint", "#00b294"], ["Teal", "#038387"],
  ["Sky", "#0099bc"], ["Blue", "#0078d4"], ["Indigo", "#4f55d5"], ["Purple", "#744da9"], ["Pink", "#e3008c"], ["Rose", "#ea5e8a"], ["Gray", "#7a7574"], ["Steel", "#515c6b"],
];

export function AccentCard() {
  const { data, act, busy, wait } = usePart("accent", 3000);
  const own = data && !COLORS.some(([, c]) => c === data.color);
  const [picked, setPicked] = useState("");
  return (
    <Card title="Accent color">
      {wait}
      {data && (
        <div className="swatches" role="radiogroup" aria-label="Accent color">
          {COLORS.map(([name, color]) => (
            <button key={color} type="button" role="radio" aria-checked={data.color === color} aria-label={name} title={name} disabled={busy !== ""} className="swatch" style={{ background: color }} onClick={() => void act("set", { color })}>
              {data.color === color && <Icon name="check" size={16} />}
            </button>
          ))}
          <label className={`swatch is-own ${own ? "is-active" : ""}`} title="Own color" style={own ? { background: data.color } : undefined}>
            {own ? <Icon name="check" size={16} /> : <Icon name="palette" size={16} />}
            <input type="color" aria-label="Own color" value={picked || data.color} onChange={(e) => setPicked(e.target.value)} onBlur={() => { if (picked && picked !== data.color) void act("set", { color: picked }); setPicked(""); }} />
          </label>
        </div>
      )}
    </Card>
  );
}

export function LockScreenCard() {
  const { data, act, busy, wait } = usePart("lock");
  if (!data) return <Card title="Lock screen">{wait}</Card>;
  const own = data.kind === "custom" ? data.picture : "";
  const tiles = [
    { id: "raspberry", label: "Raspberry X", image: wallpaper, run: () => void act("raspberry") },
    { id: "custom", label: own ? "My picture" : "Choose a picture", image: own, run: () => void act("pick") },
    { id: "black", label: "Black", image: "", run: () => void act("black") },
  ];
  return (
    <Card title="Lock screen">
      <PictureTiles label="Lock screen" tiles={tiles} current={data.kind} busy={busy !== ""} />
    </Card>
  );
}

export function FontsCard() {
  const { data, act, busy, wait } = usePart("fonts");
  return (
    <Card title="Your fonts" actions={<Small kind="primary" disabled={!data || busy !== ""} onClick={() => void act("add", {}, "The font is installed.")}>Install a font</Small>}>
      {wait}
      {data?.list.length === 0 && <p className="empty">You have not installed a font yet</p>}
      {data?.list.map((f) => (
        <Row key={f.id} title={f.id}>
          <Small kind="ghost" disabled={busy !== ""} onClick={() => void act("remove", { id: f.id }, "The font is removed.")}>Remove</Small>
        </Row>
      ))}
    </Card>
  );
}

function AppVolume({ app, onChange }: { app: PartData["mixer"]["list"][number]; onChange: (change: object) => void }) {
  const [volume, setVolume] = useState(app.volume);
  const touched = useRef(0);
  const timer = useRef(0);
  useEffect(() => { if (Date.now() - touched.current > 2500) setVolume(app.volume); }, [app.volume]);
  return (
    <Row title={app.id}>
      <button type="button" className={`btn btn-sm ${app.muted ? "btn-primary" : "btn-secondary"}`} aria-pressed={app.muted} onClick={() => onChange({ id: app.id, muted: !app.muted })}>{app.muted ? "Muted" : "Mute"}</button>
      <Slider
        label={`Volume of ${app.id}`}
        min={0}
        max={100}
        value={volume}
        onChange={(v) => {
          touched.current = Date.now();
          setVolume(v);
          window.clearTimeout(timer.current);
          timer.current = window.setTimeout(() => onChange({ id: app.id, volume: v }), 80);
        }}
      />
    </Row>
  );
}

export function MixerCard() {
  const { data, act, wait } = usePart("mixer", 2000);
  return (
    <>
      <Card title="Volume per app">
        {wait}
        {data?.list.length === 0 && <p className="empty">No app plays sound now</p>}
        {data?.list.map((a) => <AppVolume key={a.id} app={a} onChange={(change) => void act("set", change)} />)}
      </Card>
      {data && (
        <Card title="Windows sounds">
          <Row title="Play sounds for messages and errors" text="The sound scheme of Windows">
            <Toggle label="Windows sounds" checked={data.sounds} onChange={(sounds) => void act("set", { sounds })} />
          </Row>
        </Card>
      )}
    </>
  );
}

/* ---------- pointer, touchpad, accessibility ---------- */

export function PointerCard() {
  const { data, act, busy, wait } = usePart("pointer");
  const sizes = [1, 2, 3, 4, 5, 6, 8, 10, 15];
  return (
    <Card title="Mouse pointer">
      {wait}
      {data && (
        <>
          <Row title="Size">
            <Select label="Pointer size" value={data.size} disabled={busy !== ""} options={[...new Set([...sizes, data.size])].sort((a, b) => a - b).map((s) => ({ value: s, label: s === 1 ? "Normal" : `Size ${s}` }))} onChange={(v) => void act("set", { size: v })} />
          </Row>
          <Row title="Black pointer" text="Easier to see on white pages">
            <Toggle label="Black pointer" checked={data.black} disabled={busy !== ""} onChange={(black) => void act("set", { black })} />
          </Row>
        </>
      )}
    </Card>
  );
}

export function ToolsCard() {
  const { data, act, busy, wait } = usePart("tools", 3000);
  return (
    <Card title="Tools">
      {wait}
      {data && (
        <>
          <Row title="Magnifier" text="Makes a part of the screen bigger. Windows + Plus opens it, Windows + Esc closes it.">
            <Toggle label="Magnifier" checked={data.magnifier} disabled={busy !== ""} onChange={(magnifier) => void act("set", { magnifier })} />
          </Row>
          <Row title="Narrator" text="Reads the screen aloud. Ctrl + Windows + Enter turns it on and off.">
            <Toggle label="Narrator" checked={data.narrator} disabled={busy !== ""} onChange={(narrator) => void act("set", { narrator })} />
          </Row>
        </>
      )}
    </Card>
  );
}

export function TouchpadCard() {
  const { data, act, busy, wait } = usePart("touchpad");
  const { notify } = useStore();
  const set = async (change: object) => {
    if (await act("set", change)) notify({ kind: "ok", text: "Sign out to finish." });
  };
  return (
    <Card title="Touchpad">
      {wait}
      {data && (
        <>
          <Row title="Tap to click"><Toggle label="Tap to click" checked={data.tap} disabled={busy !== ""} onChange={(tap) => void set({ tap })} /></Row>
          <Row title="The page follows your fingers" text="Off scrolls like a mouse wheel."><Toggle label="The page follows your fingers" checked={data.reverse} disabled={busy !== ""} onChange={(reverse) => void set({ reverse })} /></Row>
          <Row title="Pointer speed">
            <Select label="Touchpad speed" value={data.speed} options={[...new Set([4, 7, 10, 13, 16, 20, data.speed])].sort((a, b) => a - b).map((v) => ({ value: v, label: v === 10 ? "Normal" : `${v} of 20` }))} onChange={(speed) => void set({ speed })} />
          </Row>
          <Row title="Sensitivity" text="Low helps when your palm moves the pointer.">
            <Select label="Touchpad sensitivity" value={data.sensitivity} options={[{ value: 0, label: "Highest" }, { value: 1, label: "High" }, { value: 2, label: "Normal" }, { value: 3, label: "Low" }]} onChange={(sensitivity) => void set({ sensitivity })} />
          </Row>
        </>
      )}
    </Card>
  );
}

/* ---------- languages ---------- */

const LANGUAGES = "ar-SA bg-BG cs-CZ da-DK de-DE el-GR en-GB en-US es-ES es-MX et-EE fi-FI fr-CA fr-FR he-IL hr-HR hu-HU it-IT ja-JP ko-KR lt-LT lv-LV nb-NO nl-NL pl-PL pt-BR pt-PT ro-RO ru-RU sk-SK sl-SI sr-Latn-RS sv-SE th-TH tr-TR uk-UA zh-CN zh-TW".split(" ");
const spoken = new Intl.DisplayNames(["en"], { type: "language" });
const languageName = (id: string) => { try { return spoken.of(id) ?? id; } catch { return id; } };

export function LanguageCards() {
  const languages = usePart("languages");
  const keyboards = usePart("keyboards");
  const { notify } = useStore();
  const [names, setNames] = useState<{ id: string; name: string }[]>([]);
  useEffect(() => void isoDefaults().then((d) => setNames(d.keyboards), () => undefined), []);
  const missing = LANGUAGES.filter((l) => !languages.data?.list.some((x) => x.id === l)).map((l) => ({ value: l, label: languageName(l) })).sort((a, b) => a.label.localeCompare(b.label));
  const free = names.filter((k) => !keyboards.data?.list.some((x) => x.id.slice(5) === k.id.slice(5)));
  const nameOf = (id: string) => {
    const layout = id.slice(5);
    return names.find((k) => k.id === id)?.name ?? names.find((k) => k.id.endsWith(layout))?.name ?? id;
  };
  const use = async (id: string) => {
    if (await languages.act("use", { id }, "", id)) notify({ kind: "ok", text: "Sign out to finish." });
  };
  const working = languages.busy !== "";
  return (
    <>
      <Card title="Windows language">
        {languages.wait}
        {languages.data?.list.map((l) => (
          <Row key={l.id} title={languageName(l.id)} text={l.display ? "Used for menus and windows" : undefined}>
            {l.display ? <span className="chip chip-ok"><Icon name="check" size={12} /> In use</span> : (
              <>
                <Small kind="ghost" disabled={working} onClick={() => void languages.act("remove", { id: l.id }, `${languageName(l.id)} is removed.`)}>Remove</Small>
                <Small disabled={working} onClick={() => void use(l.id)}>Use</Small>
              </>
            )}
          </Row>
        ))}
        {languages.data && (
          <Row title="Add a language" text="Downloaded from Microsoft">
            <Select label="Add a language" value="" disabled={working} options={[{ value: "", label: "Choose…" }, ...missing]} onChange={(id) => id && void languages.act("add", { id, display: false }, `${languageName(id)} is installed.`)} />
          </Row>
        )}
        {(languages.busy === "add" || languages.busy === "remove") && <Loading text="Windows is working on the language. This can take several minutes." />}
      </Card>
      <Card title="Keyboards">
        {keyboards.wait}
        {keyboards.data?.list.map((k) => (
          <Row key={k.id} title={nameOf(k.id)}>
            {keyboards.data!.list.length > 1 && /^[0-9a-f]{4}:[0-9a-f]{8}$/.test(k.id) && <Small kind="ghost" disabled={keyboards.busy !== ""} onClick={() => void keyboards.act("remove", { id: k.id }, "The keyboard is removed.")}>Remove</Small>}
          </Row>
        ))}
        {keyboards.data && names.length > 0 && (
          <Row title="Add a keyboard" text="Switch with Windows + Space">
            <Select label="Add a keyboard" value="" disabled={keyboards.busy !== ""} options={[{ value: "", label: "Choose…" }, ...free.map((k) => ({ value: k.id, label: k.name }))]} onChange={(id) => id && void keyboards.act("add", { id }, "The keyboard is added.")} />
          </Row>
        )}
      </Card>
    </>
  );
}

/* ---------- storage, license, repair, security ---------- */

const TRASH: Record<string, [string, string]> = {
  temp: ["Temporary files", "Files that programs left behind, older than one day"],
  bin: ["Recycle Bin", "Everything in it is deleted for good"],
  crashes: ["Crash reports", "Only useful to find the reason of a crash"],
};

export function CleanCard() {
  const { data, act, busy, wait } = usePart("cleanup");
  const change = useChange();
  const [on, setOn] = useState<string[]>(["temp", "crashes"]);
  const [ask, setAsk] = useState(false);
  const [updating, setUpdating] = useState(false);
  const list = data?.list ?? [];
  const total = list.filter((x) => on.includes(x.id)).reduce((sum, x) => sum + x.bytes, 0);
  const old = async () => {
    setUpdating(true);
    await change("cleanup", "clean", { ids: ["updates"] }, "The old update files are gone.");
    setUpdating(false);
  };
  return (
    <Card title="Clean up">
      {wait}
      {list.map((x) => (
        <Row key={x.id} title={TRASH[x.id][0]} text={TRASH[x.id][1]}>
          <span className="setting-desc">{size(x.bytes)}</span>
          <Toggle label={TRASH[x.id][0]} checked={on.includes(x.id)} onChange={(v) => setOn(v ? [...on, x.id] : on.filter((i) => i !== x.id))} />
        </Row>
      ))}
      {data && (
        <>
          <Row title={`${size(total)} can be freed`}>
            <button type="button" className="btn btn-primary" disabled={busy !== "" || updating || total === 0} onClick={() => setAsk(true)}>{busy ? "Cleaning…" : "Clean up"}</button>
          </Row>
          <Row title="Old update files" text="Windows removes replaced versions of its files. This can take several minutes.">
            <button type="button" className="btn btn-secondary" disabled={busy !== "" || updating} onClick={() => void old()}>{updating ? "Removing…" : "Remove"}</button>
          </Row>
        </>
      )}
      {ask && (
        <Confirm title={`Delete ${size(total)}?`} action="Delete" onNo={() => setAsk(false)} onYes={() => { setAsk(false); void act("clean", { ids: on }, "Clean up is finished."); }}>
          {on.map((id) => TRASH[id][0]).join(", ")}. This cannot be undone.
        </Confirm>
      )}
    </Card>
  );
}

export function LicenseCard() {
  const { data, act, busy, wait } = usePart("license");
  const [key, setKey] = useState<string | null>(null);
  return (
    <Card title="Activation">
      {wait}
      {data && (
        <Row title={data.active ? "Windows is activated" : "Windows is not activated"} text={data.key ? `Your product key ends with ${data.key}` : "Windows has no product key"}>
          {!data.active && <button type="button" className="btn btn-secondary" disabled={busy !== ""} onClick={() => void act("activate", {}, "Windows is activated.")}>{busy === "activate" ? "Activating…" : "Try again"}</button>}
          <button type="button" className="btn btn-secondary" disabled={busy !== ""} onClick={() => setKey("")}>Change key</button>
        </Row>
      )}
      {key !== null && (
        <Form title="Product key" sub="Windows checks it with Microsoft" action="Activate" busy={busy !== ""} onClose={() => setKey(null)} onSave={() => act("key", { key }, "Windows is activated.")}>
          <Field label="Your key" value={key} hint="XXXXX-XXXXX-XXXXX-XXXXX-XXXXX" max={29} onChange={(v) => setKey((v.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 25).match(/.{1,5}/g) ?? []).join("-"))} />
        </Form>
      )}
    </Card>
  );
}

export function AccountCard() {
  const { data, act, busy, wait } = usePart("account");
  const [name, setName] = useState<string | null>(null);
  const shown = name ?? data?.name ?? "";
  const clean = shown.trim();
  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (clean && (await act("set", { name: clean }))) setName(null);
  };
  return (
    <Card title="Account name">
      {wait}
      {data && !data.local && <Row title={data.name} text="This name belongs to your Microsoft account. You can change it at account.microsoft.com." />}
      {data?.local && (
        <form className="setting-row" onSubmit={(e) => void save(e)}>
          <div className="setting-text">
            <div className="setting-title">{data.name}</div>
            <div className="setting-desc">The name in Start and on the sign-in page. Your folder stays C:\Users\{data.login}.</div>
          </div>
          <div className="setting-control">
            <input className="text-field" aria-label="Account name" value={shown} maxLength={64} spellCheck={false} onChange={(e) => setName(e.target.value)} />
            <button type="submit" className="btn btn-primary" disabled={busy !== "" || !clean || clean === data.name}>Rename</button>
          </div>
        </form>
      )}
    </Card>
  );
}

/** Two ways back: the restore point of Windows and only the changes of Raspberry X. */
export function UndoCard() {
  const { data, act, busy, wait } = usePart("undo");
  const { restart } = useStore();
  const [step, setStep] = useState<"ask" | "done" | null>(null);
  const revert = async () => {
    setStep(null);
    if (await act("revert")) setStep("done");
  };
  const again = () => window.location.reload();
  return (
    <Card title="Undo">
      {wait}
      {data && (
        <>
          <Row title="Restore point" text="Windows saves its system files and settings, so you can go back to today.">
            <button type="button" className="btn btn-secondary" disabled={busy !== ""} onClick={() => void act("point", {}, "The restore point is made.")}>{busy === "point" ? "Creating…" : "Create"}</button>
          </Row>
          <Row title="Revert changes" text={!data.saved ? "Nothing is saved yet. The app saves the old values before its first change." : data.late ? "Goes back to the values from before this version. Older changes were not saved. Use a restore point for them." : "Takes back only what Raspberry X changed. Your files and apps stay."}>
            <button type="button" className="btn btn-secondary" disabled={busy !== "" || !data.saved} onClick={() => setStep("ask")}>{busy === "revert" ? "Reverting…" : "Revert"}</button>
          </Row>
        </>
      )}
      {step === "ask" && (
        <Confirm title="Revert all changes?" action="Revert" onNo={() => setStep(null)} onYes={() => void revert()}>
          Every Windows setting that Raspberry X changed goes back to its old value, also the ones you changed in this app. Apps that were removed do not come back. You can install them from the Microsoft Store. The PC needs a restart.
        </Confirm>
      )}
      {step === "done" && (
        <Confirm title="Your old settings are back" action="Restart now" cancel="Later" onNo={again} onYes={() => { setStep(null); restart(); }}>
          Restart your PC to finish.
        </Confirm>
      )}
    </Card>
  );
}

export function CompactCard() {
  const { data, act, busy, wait } = usePart("compact");
  return (
    <Card title="Windows files">
      {wait}
      {data && (
        <Row title="Compress Windows" text={busy ? "This can take 20 minutes. You can go on working." : "Saves about 2 GB. Good for small drives, but opening programs can take a little longer."}>
          <Toggle label="Compress Windows" checked={data.on} disabled={busy !== ""} onChange={(on) => void act("set", { on }, on ? "Windows is compressed." : "Windows is not compressed any more.")} />
        </Row>
      )}
    </Card>
  );
}

export function SpatialCard() {
  const { data, act, busy } = usePart("spatial");
  if (!data?.available) return null;
  return (
    <Card title="Spatial sound">
      <Row title="Windows Sonic for headphones" text="Sound comes from all around you. Only for headphones.">
        <Toggle label="Windows Sonic for headphones" checked={data.on} disabled={busy !== ""} onChange={(on) => void act("set", { on })} />
      </Row>
    </Card>
  );
}

export function RepairCard() {
  const change = useChange();
  const [busy, setBusy] = useState(false);
  const { notify } = useStore();
  const [counting, setCounting] = useState(false);
  const [ask, setAsk] = useState<"start" | "reset" | null>(null);
  const counters = async () => {
    setCounting(true);
    await change("repair", "counters", {}, "The counters are repaired.");
    setCounting(false);
  };
  const repair = async () => {
    setBusy(true);
    await change("repair", "run", {}, "The Windows files are fine.");
    setBusy(false);
  };
  return (
    <Card title="Repair and recovery">
      <Row title="Repair Windows files" text={busy ? "Windows checks all of its files. This can take 20 minutes, you can go on working." : "Checks the files of Windows and replaces damaged ones."}>
        <button type="button" className="btn btn-secondary" disabled={busy} onClick={() => void repair()}>{busy ? "Repairing…" : "Repair"}</button>
      </Row>
      <Row title="Performance counters" text="Builds the counters again that Task Manager and other tools read. Helps when they show nothing.">
        <button type="button" className="btn btn-secondary" disabled={counting} onClick={() => void counters()}>{counting ? "Repairing…" : "Repair"}</button>
      </Row>
      <Row title="All Windows settings" text="Puts a folder on your desktop with every page of the old Control Panel. Some call it God Mode.">
        <button type="button" className="btn btn-secondary" onClick={() => void change("repair", "allSettings").then((a) => a && notify({ kind: "ok", text: "The folder is on your desktop." }))}>Create</button>
      </Row>
      <Row title="Recovery menu" text="Restarts the PC into the blue menu with Safe Mode, Startup Repair and more.">
        <button type="button" className="btn btn-secondary" onClick={() => setAsk("start")}>Restart</button>
      </Row>
      <Row title="Reset this PC" text="Installs Windows again. Windows asks what you want to keep.">
        <button type="button" className="btn btn-secondary" onClick={() => setAsk("reset")}>Reset</button>
      </Row>
      {ask === "start" && <Confirm title="Restart into the recovery menu?" action="Restart now" onNo={() => setAsk(null)} onYes={() => { setAsk(null); void change("recovery", "start"); }}>Save your work first. The PC restarts right away.</Confirm>}
      {ask === "reset" && <Confirm title="Reset this PC?" action="Go on" onNo={() => setAsk(null)} onYes={() => { setAsk(null); void change("recovery", "reset"); }}>Windows opens its reset window. Your apps and the Raspberry X settings are removed. Nothing happens before you confirm it there.</Confirm>}
    </Card>
  );
}

export function ScanCard() {
  const change = useChange();
  const [busy, setBusy] = useState("");
  const work = async (action: string, text: string) => {
    setBusy(action);
    await change("scan", action, {}, text);
    setBusy("");
  };
  return (
    <Card title="Virus check">
      <Row title="Quick check" text={busy === "quick" ? "Microsoft Defender looks for viruses. You can go on working." : "Looks where viruses usually hide. Needs Microsoft Defender."}>
        <button type="button" className="btn btn-secondary" disabled={busy !== ""} onClick={() => void work("quick", "The check is finished. Windows Security shows it when something was found.")}>{busy === "quick" ? "Checking…" : "Check now"}</button>
      </Row>
      <Row title="Virus list" text="The newest list finds the newest viruses.">
        <button type="button" className="btn btn-secondary" disabled={busy !== ""} onClick={() => void work("update", "The virus list is up to date.")}>{busy === "update" ? "Updating…" : "Update"}</button>
      </Row>
    </Card>
  );
}
