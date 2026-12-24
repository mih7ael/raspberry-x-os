// The switches of Windows Security. The app only reads them and opens the page: nobody but the user can change them.
import { useEffect, useRef, useState } from "react";
import { getProtection, openWindowsSecurity, windowReady } from "./api";
import { useStore } from "./store";
import type { Protection } from "./types";
import { Icon } from "./ui";

type Switch = "tamper" | "realtime" | "cloud" | "samples";
const SWITCHES: [Switch, string][] = [
  ["realtime", "Real-time protection"],
  ["cloud", "Cloud-delivered protection"],
  ["samples", "Automatic sample submission"],
  ["tamper", "Tamper Protection"],
];

/** The user turned Defender off in the app. The switch alone can also be off because of Windows Security. */
export const useDefenderOff = () => useStore().state.config.windows["win|defender"] === false;

/** Reads the switches again every second while the page is open. Almost always this only reads the registry. */
function useProtection() {
  const [now, setNow] = useState<Protection | null>(null);
  useEffect(() => {
    let alive = true;
    let timer = 0;
    const look = async () => {
      const read = await getProtection().catch(() => null);
      if (!alive) return;
      if (read) setNow(read);
      timer = window.setTimeout(() => void look(), 1000);
    };
    void look();
    return () => {
      alive = false;
      window.clearTimeout(timer);
    };
  }, []);
  return now;
}

function SwitchList({ now }: { now: Protection }) {
  return (
    <div className="settings-card ready-list">
      {SWITCHES.map(([id, label]) => (
        <div key={id} className="setting-row is-compact">
          <div className="setting-text">
            <div className="setting-title is-plain">{label}</div>
          </div>
          <span className="update-stage">{now[id] ? "On" : "Off"}</span>
        </div>
      ))}
    </div>
  );
}

/** Setup step before the tweaks: Defender can block or remove parts of an app that is not signed. */
export function SecurityStep({ onOff, onBack }: { onOff: () => void; onBack: () => void }) {
  const { run } = useStore();
  const now = useProtection();
  const [checked, setChecked] = useState(false);
  const opened = useRef(false);
  const finished = useRef(false);
  const off = now !== null && (!now.active || (now.ok && SWITCHES.every(([id]) => !now[id])));

  useEffect(() => {
    if (!now || finished.current) return;
    if (off) {
      finished.current = true;
      // Back in front of the Windows Security window.
      if (opened.current) void windowReady().catch(() => undefined);
      onOff();
    } else if (!opened.current) {
      opened.current = true;
      void run(openWindowsSecurity);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [now, off]);

  if (!now || off) {
    return (
      <section className="setup-state" aria-live="polite">
        <span className="spinner spinner-lg" />
        <h1>Checking Windows Security</h1>
      </section>
    );
  }
  return (
    <section className="setup-state is-wide" aria-live="polite">
      <h1>Turn off four switches</h1>
      <p className="setup-lead">Defender can block the tweaks. Turn these off in Windows Security, the setup then goes on by itself. If you stop here, turn them back on.</p>
      {now.ok ? (
        <SwitchList now={now} />
      ) : (
        <label className="security-check">
          <input type="checkbox" checked={checked} onChange={(e) => setChecked(e.target.checked)} />
          Windows does not show the app its switches. I turned off Real-time protection, Cloud-delivered protection, Automatic sample submission and Tamper Protection.
        </label>
      )}
      <div className="center-actions">
        <button type="button" className="btn btn-primary btn-lg" onClick={() => void run(openWindowsSecurity)}>
          <Icon name="shield" /> Open Windows Security
        </button>
        {!now.ok && (
          <button type="button" className="btn btn-secondary btn-lg" disabled={!checked} onClick={onOff}>
            Go on
          </button>
        )}
        <button type="button" className="btn btn-ghost btn-lg" onClick={onBack}>
          Back
        </button>
      </div>
    </section>
  );
}

/** Shown while a user who keeps Defender still has switches off. */
export function ProtectionReminder() {
  const { options, run } = useStore();
  const keep = !useDefenderOff();
  const now = useProtection();
  if (!keep || !now?.ok || !now.active) return null;
  const noSamples = options?.find((o) => o.Key === "win|defenderSamples")?.Current === false;
  const off = SWITCHES.filter(([id]) => !now[id] && !(id === "samples" && noSamples)).map(([, label]) => label);
  if (off.length === 0) return null;
  return (
    <div className="notice" role="status">
      <span>Turn your protection back on. Still off: {off.join(", ")}.</span>
      <button type="button" className="btn btn-primary btn-sm" onClick={() => void run(openWindowsSecurity)}>
        Open Windows Security
      </button>
    </div>
  );
}

/** The user turned Defender off in the app, but it runs. Windows ignores the choice while Tamper Protection is on. */
export function DefenderBack() {
  const { run, restart } = useStore();
  const chosenOff = useDefenderOff();
  return chosenOff ? <DefenderState open={() => void run(openWindowsSecurity)} restart={restart} /> : null;
}

function DefenderState({ open, restart }: { open: () => void; restart: () => void }) {
  const now = useProtection();
  if (!now?.ok || !now.active || !now.realtime) return null;
  return (
    <div className="notice" role="status">
      <span>{now.tamper ? "You turned Microsoft Defender off, but it is on. Turn off Tamper Protection and restart the PC, then it stays off." : "Microsoft Defender turns off after a restart."}</span>
      <button type="button" className="btn btn-primary btn-sm" onClick={now.tamper ? open : restart}>
        {now.tamper ? "Open Windows Security" : "Restart now"}
      </button>
    </div>
  );
}
