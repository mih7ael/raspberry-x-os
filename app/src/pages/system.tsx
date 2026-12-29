// Settings that Windows itself owns: display, sound, power, apps, time zone and PC name.
import { useCallback, useEffect, useRef, useState } from "react";
import {
  getSystem, installPowerPlan, projectDisplay, renamePc, revertDisplayMode, setActivePowerPlan, setDisplayMode, setPowerTimeout, setSound, setSoundDevice, setTimeZone,
} from "../api";
import { actions, errorText, useStore } from "../store";
import type { Display, DisplayMode, ProfileKey, SoundDevice, SystemData } from "../types";
import { Card, Confirm, Loading, Row, Select, Slider } from "../ui";

/** How often a page looks for changes made in Windows, in ms. Parts that are not here are read once. */
const LOOK: Partial<Record<keyof SystemData, number>> = { sound: 700, power: 1000, display: 1500, startup: 1500, apps: 2000, wifi: 3000, bluetooth: 3000, network: 3000, time: 3000, about: 3000 };

/**
 * Reads one part of Windows and follows changes made there. `set` changes the shown value without reading again.
 * `merge` keeps what only the page knows.
 */
export function useSystem<K extends keyof SystemData>(section: K, merge?: (now: SystemData[K], old: SystemData[K]) => SystemData[K]) {
  const { notify } = useStore();
  const [data, set] = useState<SystemData[K] | null>(null);
  const reload = useCallback(() => getSystem(section).then(set, (e) => notify({ kind: "err", text: errorText(e) })), [section, notify]);
  useEffect(() => void reload(), [reload]);
  const join = useRef(merge);
  useEffect(() => {
    const pause = LOOK[section];
    if (!pause) return;
    let busy = false;
    const timer = window.setInterval(async () => {
      if (busy || actions.running || document.hidden) return;
      busy = true;
      const turn = actions.count;
      const now = await getSystem(section).catch(() => null);
      busy = false;
      if (!now || actions.running || turn !== actions.count) return;
      set((old) => {
        const next = old && join.current ? join.current(now, old) : now;
        return JSON.stringify(old) === JSON.stringify(next) ? old : next;
      });
    }, pause);
    return () => window.clearInterval(timer);
  }, [section]);
  return { data, set, reload };
}

const sizeOf = (m: DisplayMode) => `${m.width}x${m.height}`;

export function DisplayCard() {
  const { data, reload } = useSystem("display");
  const { run } = useStore();
  const [trial, setTrial] = useState<{ device: string; mode: DisplayMode; left: number } | null>(null);

  const undo = useCallback(async (device: string) => {
    setTrial(null);
    await run(() => revertDisplayMode(device));
    await reload();
  }, [run, reload]);

  useEffect(() => {
    if (!trial) return;
    const timer = window.setTimeout(() => (trial.left <= 1 ? void undo(trial.device) : setTrial({ ...trial, left: trial.left - 1 })), 1000);
    return () => window.clearTimeout(timer);
  }, [trial, undo]);

  const change = async (d: Display, mode: DisplayMode) => {
    if (!(await run(() => setDisplayMode(d.device, mode.width, mode.height, mode.hz, false)))) return;
    setTrial({ device: d.device, mode, left: 15 });
    await reload();
  };
  const keep = async () => {
    if (!trial) return;
    const { device, mode } = trial;
    setTrial(null);
    await run(() => setDisplayMode(device, mode.width, mode.height, mode.hz, true));
    await reload();
  };

  if (!data) return <Card title="Display"><Loading text="Reading your displays…" /></Card>;
  return (
    <>
      {data.displays.map((d) => {
        const sizes = [...new Map(d.modes.map((m) => [sizeOf(m), m])).values()];
        const rates = d.modes.filter((m) => sizeOf(m) === sizeOf(d)).map((m) => m.hz);
        // The new resolution keeps the refresh rate when the monitor allows it, otherwise it uses the fastest.
        const best = (size: string) => {
          const fits = d.modes.filter((m) => sizeOf(m) === size);
          return fits.find((m) => m.hz === d.hz) ?? fits.reduce((a, b) => (b.hz > a.hz ? b : a));
        };
        return (
          <Card key={d.device} title={data.displays.length > 1 && d.primary ? `${d.name} (main)` : d.name}>
            <Row title="Resolution">
              <Select label="Resolution" value={sizeOf(d)} options={sizes.map((m) => ({ value: sizeOf(m), label: `${m.width} × ${m.height}` }))} onChange={(v) => void change(d, best(v))} />
            </Row>
            <Row title="Refresh rate" text={d.hz < Math.max(...rates) ? `Your monitor can do ${Math.max(...rates)} Hz.` : undefined}>
              <Select label="Refresh rate" value={d.hz} options={rates.map((hz) => ({ value: hz, label: `${hz} Hz` }))} onChange={(hz) => void change(d, { width: d.width, height: d.height, hz })} />
            </Row>
          </Card>
        );
      })}
      {data.displays.length === 0 && <Card title="Display"><p className="empty">No display found</p></Card>}
      <Card title="Second screen">
        <Row title="Show on" text="The same as Windows + P">
          <div className="button-row">
            {([["first", "Main screen only"], ["duplicate", "Duplicate"], ["extend", "Extend"]] as const).map(([mode, label]) => (
              <button key={mode} type="button" className="btn btn-secondary btn-sm" onClick={() => void run(() => projectDisplay(mode)).then(reload)}>
                {label}
              </button>
            ))}
          </div>
        </Row>
      </Card>
      {trial && (
        <Confirm title="Keep this display setting?" action="Keep" cancel="Go back" onYes={() => void keep()} onNo={() => void undo(trial.device)}>
          The old setting comes back in {trial.left} seconds.
        </Confirm>
      )}
    </>
  );
}

function Volume({ title, input, device }: { title: string; input: boolean; device: SoundDevice }) {
  const { run } = useStore();
  const [volume, setVolume] = useState(device.volume);
  const [muted, setMuted] = useState(device.muted);
  const timer = useRef(0);
  // The volume can change outside the app. While the user moves the slider, the slider is right.
  const touched = useRef(0);
  useEffect(() => {
    if (Date.now() - touched.current < 1000) return;
    setVolume(device.volume);
    setMuted(device.muted);
  }, [device.volume, device.muted]);
  return (
    <Row title={title} text={device.name}>
      <button
        type="button"
        className={`btn btn-sm ${muted ? "btn-primary" : "btn-secondary"}`}
        aria-pressed={muted}
        onClick={() => {
          touched.current = Date.now();
          setMuted(!muted);
          void run(() => setSound(input, { muted: !muted })).then((ok) => !ok && setMuted(muted));
        }}
      >
        {muted ? "Muted" : "Mute"}
      </button>
      <Slider
        label={title}
        min={0}
        max={100}
        value={volume}
        onChange={(next) => {
          touched.current = Date.now();
          setVolume(next);
          window.clearTimeout(timer.current);
          timer.current = window.setTimeout(() => void run(() => setSound(input, { volume: next })), 60);
        }}
      />
    </Row>
  );
}

export function SoundCard() {
  const { data, reload } = useSystem("sound");
  const { run } = useStore();
  const chooser = (input: boolean) => {
    const list = (input ? data?.inputs : data?.outputs) ?? [];
    const title = input ? "Microphone" : "Play sound on";
    return (
      list.length > 0 && (
        <Row title={title}>
          <Select label={title} value={list.find((d) => d.active)?.id ?? null} options={list.map((d) => ({ value: d.id, label: d.name }))} onChange={(id) => void run(() => setSoundDevice(input, id)).then(reload)} />
        </Row>
      )
    );
  };
  return (
    <Card title="Sound">
      {!data && <Loading text="Reading your sound devices…" />}
      {chooser(false)}
      {data?.output && <Volume key={data.output.name} title="Volume" input={false} device={data.output} />}
      {chooser(true)}
      {data?.input && <Volume key={data.input.name} title="Microphone volume" input device={data.input} />}
      {data && !data.output && !data.input && <p className="empty">No sound device found</p>}
    </Card>
  );
}

const POWER_PLANS: { key: ProfileKey; name: string; text: string }[] = [
  { key: "Low", name: "Raspberry X Low", text: "Cool and quiet, for older PCs. Uses the least power." },
  { key: "Balanced", name: "Raspberry X Balanced", text: "Fast when needed and saves power the rest of the time." },
  { key: "High", name: "Raspberry X Ultimate", text: "Always at full speed when plugged in, for gaming PCs. Uses the most power." },
];

type Timer = "monitorAc" | "monitorDc" | "sleepAc" | "sleepDc";

export function PowerCards() {
  const [installing, setInstalling] = useState<ProfileKey | null>(null);
  const { state, setState, run } = useStore();
  const { data, set } = useSystem("power");
  const laptop = state.plan?.Hardware.IsLaptop ?? false;
  const minutes = [1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 120, 180, 300, 0];
  const name = (m: number) => (m === 0 ? "Never" : m < 60 ? `${m} min` : m === 60 ? "1 hour" : `${+(m / 60).toFixed(1)} hours`);
  const keyRows: ["button" | "sleepButton" | "lid", string][] = [["button", "Power button"], ["sleepButton", "Sleep button"], ...(laptop ? ([["lid", "Closing the lid"]] as ["lid", string][]) : [])];
  const rows: [Timer, string][] = [
    ["monitorAc", laptop ? "Turn off screen, plugged in" : "Turn off screen after"],
    ["sleepAc", laptop ? "Sleep, plugged in" : "Sleep after"],
    ...(laptop ? ([["monitorDc", "Turn off screen, on battery"], ["sleepDc", "Sleep, on battery"]] as [Timer, string][]) : []),
  ];

  const activate = async (id: string) => {
    if (await run(() => setActivePowerPlan(id))) setState({ powerPlans: state.powerPlans.map((p) => ({ ...p, active: p.id === id })) });
  };
  // Installed plans are in the list above. The names are the same in every Windows language.
  const missing = POWER_PLANS.filter((p) => !state.powerPlans.some((x) => x.name === p.name));
  const install = async (key: ProfileKey) => {
    setInstalling(key);
    await run(async () => {
      const result = await installPowerPlan(key);
      if (result.powerPlans) setState({ powerPlans: result.powerPlans });
      return result;
    });
    setInstalling(null);
  };
  return (
    <>
      <Card title="Power plan">
        <div role="radiogroup" aria-label="Power plan">
          {state.powerPlans.map((p) => (
            <button key={p.id} type="button" role="radio" aria-checked={p.active} className="radio-row" onClick={() => !p.active && void activate(p.id)}>
              <span className="radio-dot" />
              {p.name}
            </button>
          ))}
        </div>
        {state.powerPlans.length === 0 && <Loading text="Reading your power plans…" />}
      </Card>
      {missing.length > 0 && state.powerPlans.length > 0 && (
        <Card title="Raspberry X power plans">
          {missing.map((p) => (
            <Row key={p.key} title={p.name} text={p.text}>
              <button type="button" className="btn btn-secondary" disabled={installing !== null} onClick={() => void install(p.key)}>
                {installing === p.key ? "Installing…" : "Install"}
              </button>
            </Row>
          ))}
        </Card>
      )}
      {data?.mode != null && (
        <Card title="Power mode">
          <Row title="Power mode" text={data.modeWorks ? "More speed or a longer battery life." : "Works only with the Balanced plan of Windows. The Raspberry X plans have their own values."}>
            <Select
              label="Power mode"
              value={data.mode}
              disabled={!data.modeWorks}
              options={["Best power efficiency", "Balanced", "Best performance"].map((label, value) => ({ value, label }))}
              onChange={(mode) => void run(() => setPowerTimeout("mode", mode)).then((ok) => ok && set({ ...data, mode }))}
            />
          </Row>
        </Card>
      )}
      {data && (
        <Card title="Buttons">
          {keyRows.map(([key, label]) => (
            <Row key={key} title={label}>
              <Select
                label={label}
                value={data[key]}
                options={["Do nothing", "Sleep", "Hibernate", "Shut down"].map((name, i) => ({ value: i, label: name })).filter((o) => o.value !== 2 || laptop || data[key] === 2)}
                onChange={(v) => void run(() => setPowerTimeout(key, v)).then((ok) => ok && set({ ...data, [key]: v }))}
              />
            </Row>
          ))}
        </Card>
      )}
      <Card title="Screen and sleep">
        {!data && <Loading text="Reading the timers…" />}
        {data &&
          rows.map(([key, label]) => (
            <Row key={key} title={label}>
              <Select
                label={label}
                value={data[key]}
                options={[...new Set([...minutes, data[key]])].sort((a, b) => (a || Infinity) - (b || Infinity)).map((m) => ({ value: m, label: name(m) }))}
                onChange={(m) => void run(() => setPowerTimeout(key, m)).then((ok) => ok && set({ ...data, [key]: m }))}
              />
            </Row>
          ))}
      </Card>
    </>
  );
}

export function TimeZoneCard() {
  const { data, set } = useSystem("time");
  const { run } = useStore();
  return (
    <Card title="Time zone">
      {!data && <Loading text="Reading the time zone…" />}
      {data && (
        <Row title="Time zone">
          <Select label="Time zone" value={data.current} options={data.zones.map((z) => ({ value: z.id, label: z.name }))} onChange={(id) => void run(() => setTimeZone(id)).then((ok) => ok && set({ ...data, current: id }))} />
        </Row>
      )}
    </Card>
  );
}

export function Hardware() {
  const { state } = useStore();
  const hw = state.plan?.Hardware;
  const rows = hw && [
    ["Processor", hw.CPUName],
    ["Graphics", hw.GPUNames.join(", ") || hw.GPUName],
    ["Memory", `${hw.RAMGB} GB`],
    ["Drive", `${hw.DiskName} (${hw.DiskClass})`],
    ["Windows", `${hw.OSName}, build ${hw.OSBuild}`],
  ];
  return (
    <Card title="This PC">
      {!rows && <Loading text="Checking your hardware…" />}
      {rows?.map(([label, value]) => (
        <div key={label} className="kv">
          <span>{label}</span>
          <strong>{value}</strong>
        </div>
      ))}
    </Card>
  );
}

export function PcCards() {
  const { data, reload } = useSystem("about");
  const { run, notify, restart } = useStore();
  const [name, setName] = useState<string | null>(null);
  const shown = name ?? (data ? data.pendingName || data.pcName : "");
  const valid = /^(?!\d+$)[A-Za-z0-9](?:[A-Za-z0-9-]{0,13}[A-Za-z0-9])?$/.test(shown);
  const changed = data !== null && shown !== (data.pendingName || data.pcName);

  const save = async () => {
    if (!valid || !(await run(() => renamePc(shown)))) return;
    setName(null);
    await reload();
    notify({ kind: "ok", text: "Restart your PC to finish.", action: { label: "Restart now", run: restart } });
  };
  return (
    <>
      <Hardware />
      <Card title="PC name">
        {!data && <Loading text="Reading the name…" />}
        {data && (
          <form
            className="setting-row"
            onSubmit={(e) => {
              e.preventDefault();
              void save();
            }}
          >
            <div className="setting-text">
              <div className="setting-title">{data.pcName}</div>
              <div className="setting-desc">
                {changed && !valid ? "Use up to 15 letters, numbers or hyphens, not only numbers." : data.pendingName ? `Changes to ${data.pendingName} after a restart.` : "The name other devices see."}
              </div>
            </div>
            <div className="setting-control">
              <input className="text-field" aria-label="PC name" value={shown} maxLength={15} spellCheck={false} onChange={(e) => setName(e.target.value)} />
              <button type="submit" className="btn btn-primary" disabled={!changed || !valid}>
                Rename
              </button>
            </div>
          </form>
        )}
      </Card>
    </>
  );
}

export function DrivesCard() {
  const { data } = useSystem("about");
  if (!data) return <Card title="Drives"><Loading text="Reading your drives…" /></Card>;
  return (
    <>
      {data.drives.length > 0 && (
        <Card title="Drives">
          {data.drives.map((d) => {
            const used = d.totalGb > 0 ? Math.round((1 - d.freeGb / d.totalGb) * 100) : 0;
            return (
              <div key={d.letter} className="drive">
                <div>
                  <strong>{d.label ? `${d.label} (${d.letter})` : d.letter}</strong>
                  <span>
                    {d.freeGb} GB free of {d.totalGb} GB
                  </span>
                </div>
                <div className={`meter ${used > 90 ? "is-full" : ""}`} role="meter" aria-label={`${d.letter} used`} aria-valuenow={used} aria-valuemin={0} aria-valuemax={100}>
                  <span style={{ width: `${used}%` }} />
                </div>
              </div>
            );
          })}
        </Card>
      )}
    </>
  );
}
