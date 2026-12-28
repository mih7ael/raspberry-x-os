// First step of the setup. It installs the Windows updates by itself, restarts when they need it and goes on when they
// are in. It cannot be skipped.
import { useEffect, useRef, useState } from "react";
import { changePart, getSystem, installWindowsUpdates, openLink, setupReady, setupRestart, setupWatch, updateStoreApps, windowsUpdateStatus } from "./api";
import { WifiTab } from "./pages/network";
import { useStore } from "./store";
import type { WinUpdateStatus } from "./types";
import { Icon, updateState } from "./ui";
import { UpdateButton, updateTitle } from "./update";

type Phase = "check" | "offline" | "app" | "windows";

/** So long without any change before the page offers "Try again". */
const QUIET_MS = 10 * 60 * 1000;
/** More restarts than this need a click, so a PC never restarts again and again by itself. */
const AUTO_RESTARTS = 5;

const pause = (seconds: number) => new Promise((r) => window.setTimeout(r, seconds * 1000));
const connected = async () => {
  const net = await getSystem("network").catch(() => null);
  return !net || net.adapters.some((a) => a.connected && a.gateway);
};
/** Right after the sign-in the network can need a moment. */
const online = async () => {
  for (let i = 0; i < 5; i++) {
    if (await connected()) return true;
    await pause(2);
  }
  return false;
};

/** `afterUpdate`: the app itself was updated, so the PC is already set up. */
export function GetReady({ onDone, onLater, afterUpdate = false }: { onDone: () => void; onLater: () => void; afterUpdate?: boolean }) {
  const { state, run, lookForUpdate, update, updating } = useStore();
  const [phase, setPhase] = useState<Phase>("check");
  const [now, setNow] = useState<WinUpdateStatus | null>(null);
  const [restarting, setRestarting] = useState(false);
  const [left, setLeft] = useState(30);
  const [quiet, setQuiet] = useState(false);
  const change = useRef({ text: "", at: 0 });
  const running = useRef(false);
  const alive = useRef(true);
  const appAsked = useRef(afterUpdate);

  const tryAgain = () => {
    setNow((n) => n && { ...n, problem: null });
    void run(installWindowsUpdates);
  };

  const begin = async () => {
    if (running.current) return;
    running.current = true;
    setPhase("check");
    const net = await online();
    // The newest Manager first: its setup and tweaks can be better. The network can be there before the internet works,
    // so it asks for 45 seconds. Without an answer the setup goes on, and the app asks again when the setup is done.
    const ask = net && !appAsked.current;
    const newer = ask ? await lookForUpdate(true, 45).catch(() => null) : null;
    if (newer?.ok) appAsked.current = true;
    running.current = false;
    if (!alive.current) return;
    setPhase(!net ? "offline" : newer?.updateAvailable && newer.latest ? "app" : "windows");
  };

  useEffect(() => {
    alive.current = true;
    void begin();
    return () => {
      alive.current = false;
    };
    // Runs once. The step starts by itself.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // The network is there now, for example after its driver was installed: go on without a click.
  useEffect(() => {
    if (phase !== "offline") return;
    const timer = window.setInterval(() => void connected().then((yes) => yes && alive.current && void begin()), 4000);
    return () => window.clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [phase]);

  // Windows can restart by itself too. The setup opens again after the sign-in.
  useEffect(() => {
    if (phase !== "windows") return;
    let on = true;
    let timer = 0;
    const look = async () => {
      const read = await windowsUpdateStatus().catch((): WinUpdateStatus => ({ ok: false }));
      if (!on) return;
      setNow(read);
      const text = JSON.stringify([read.searching, read.waiting]);
      if (text !== change.current.text) change.current = { text, at: Date.now() };
      setQuiet(Date.now() - change.current.at > QUIET_MS);
      if (read.upToDate) {
        await setupReady().catch(() => undefined);
        if (!afterUpdate) void updateStoreApps().catch(() => undefined);
        if (on) onDone();
        return;
      }
      if (read.ok && !read.reboot && !read.paused && !read.running && !read.problem) {
        const started = await installWindowsUpdates().catch(() => null);
        if (on && started && !started.ok) setNow({ ...read, problem: started.message });
      }
      timer = window.setTimeout(() => void look(), 3000);
    };
    void setupWatch().catch(() => undefined).then(look);
    return () => {
      on = false;
      window.clearTimeout(timer);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [phase]);

  const restartNow = () => {
    setRestarting(true);
    void run(setupRestart).then((ok) => setRestarting(ok));
  };
  // The first setup restarts by itself. On a PC that is in use, open files could get lost, so there it waits for a click.
  const reboot = phase === "windows" && !!now?.reboot;
  const auto = reboot && !afterUpdate && !state?.ownPc && (state?.setupResume ?? 0) <= AUTO_RESTARTS;
  useEffect(() => {
    if (!auto) {
      setLeft(30);
      return;
    }
    if (restarting) return;
    if (left <= 0) {
      setLeft(30);
      restartNow();
      return;
    }
    const timer = window.setTimeout(() => setLeft((s) => s - 1), 1000);
    return () => window.clearTimeout(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auto, left, restarting]);

  const later = () => {
    void setupReady().catch(() => undefined);
    onLater();
  };
  const laterButton = afterUpdate && (
    <button type="button" className="btn btn-ghost btn-lg" onClick={later}>
      Later
    </button>
  );

  if (phase === "app") {
    return (
      <section className="setup-state" aria-live="polite">
        <span className="done-mark">
          <Icon name="download" size={26} />
        </span>
        <h1>{updateTitle(update, state.version)}</h1>
        <p className="setup-lead">Update Raspberry X Manager first. It closes, opens again and the setup goes on.</p>
        <div className="center-actions">
          <UpdateButton large />
          <button type="button" className="btn btn-secondary btn-lg" disabled={updating} onClick={() => setPhase("windows")}>
            Not now
          </button>
        </div>
      </section>
    );
  }
  if (phase === "offline") {
    return (
      <section className="setup-state is-wide">
        <h1>Connect to the internet</h1>
        <p className="setup-lead">The setup needs it for updates and drivers. Choose your Wi-Fi or plug in a network cable.</p>
        <div className="ready-list">
          <WifiTab />
        </div>
        <div className="center-actions">
          <button type="button" className="btn btn-primary btn-lg" onClick={() => void begin()}>
            Go on <Icon name="arrow" />
          </button>
          {!afterUpdate && (
            <button type="button" className="btn btn-secondary btn-lg" onClick={() => void run(() => openLink("files"))}>
              Open files
            </button>
          )}
          {laterButton}
        </div>
        {!afterUpdate && <p className="setup-lead">No Wi-Fi in the list? Download the network driver on another PC, copy it to a USB stick and open it here.</p>}
      </section>
    );
  }
  if (phase === "check" || !now) {
    return (
      <section className="setup-state" aria-live="polite">
        <span className="spinner spinner-lg" />
        <h1>Checking Windows</h1>
      </section>
    );
  }
  if (now.reboot) {
    return (
      <section className="setup-state" aria-live="polite">
        <span className="done-mark">
          <Icon name="restart" size={26} />
        </span>
        <h1>{restarting ? "Restarting…" : auto ? `Restart in ${left} seconds` : "Restart to finish the updates"}</h1>
        <p className="setup-lead">The updates need it. {afterUpdate ? "Raspberry X Manager" : "The setup"} opens again after you sign in.</p>
        <div className="center-actions">
          <button type="button" className="btn btn-primary btn-lg" disabled={restarting} onClick={restartNow}>
            <Icon name="restart" /> Restart now
          </button>
          {laterButton}
        </div>
      </section>
    );
  }
  if (now.ok && now.paused) {
    return (
      <section className="setup-state" aria-live="polite">
        <span className="done-mark">
          <Icon name="updates" size={26} />
        </span>
        <h1>Windows updates are paused</h1>
        <p className="setup-lead">
          Turn them on again. {afterUpdate ? "Raspberry X Manager" : "The setup"} continues when the updates are installed.
        </p>
        <div className="center-actions">
          <button type="button" className="btn btn-primary btn-lg" onClick={() => void run(() => changePart("updates", "resume", {})).then((ok) => ok && tryAgain())}>
            <Icon name="updates" /> Resume updates
          </button>
          {laterButton}
        </div>
      </section>
    );
  }
  const waiting = now.waiting ?? [];
  return (
    <section className="setup-state is-wide" aria-live="polite">
      {now.problem ? (
        <span className="error-mark">
          <Icon name="alert" size={24} />
        </span>
      ) : (
        <span className="spinner spinner-lg" />
      )}
      <h1>{now.problem ? "Updates are not finished" : waiting.length > 0 ? "Installing Windows updates" : "Looking for Windows updates"}</h1>
      {now.problem ? <p className="setup-error wrap">{now.problem}</p> : <p className="setup-lead">You don't have to do anything. This can take a while. {afterUpdate ? "Raspberry X Manager" : "The setup"} goes on by itself.</p>}
      {!now.ok && <p className="setup-error wrap">{now.message || "Windows Update did not answer."}</p>}
      {waiting.length > 0 && (
        <div className="settings-card ready-list" aria-live="off">
          {waiting.map((u) => (
            <div key={u.title} className="setting-row is-compact">
              <div className="setting-text">
                <div className="setting-title is-plain">{u.title}</div>
              </div>
              <span className="setting-desc">{updateState(u)}</span>
            </div>
          ))}
        </div>
      )}
      <div className="center-actions">
        {(now.problem || !now.ok || quiet) && (
          <button type="button" className="btn btn-primary btn-lg" onClick={tryAgain}>
            <Icon name="restart" /> Try again
          </button>
        )}
        {laterButton}
      </div>
    </section>
  );
}
