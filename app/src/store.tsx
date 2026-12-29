// App state that more than one page needs.
import { createContext, useCallback, useContext, useEffect, useRef, useState, type Dispatch, type ReactNode, type SetStateAction } from "react";
import { applyProfile, checkUpdate, getBoot, getOptions, getState, installUpdate as startUpdate, onIsoStep, onWindowsChange, restartExplorer, restartPc, setOptions, windowsUpdateStatus } from "./api";
import { profileShort } from "./profiles";
import type { AppState, IsoMade, IsoStep, OptionValues, OptionsConfig, ProfileKey, UpdateInfo, WindowsOption, WinUpdateStatus } from "./types";

export interface Toast {
  kind: "ok" | "err";
  text: string;
  action?: { label: string; run: () => void };
}

export interface MediaState {
  job: "iso" | "usb" | null;
  step: IsoStep | null;
  /** The new ISO, ready for the USB stick. */
  iso: string;
  result: { job: "iso" | "usb"; ok: boolean; text: string; ejected?: boolean } | null;
}

interface Store {
  state: AppState;
  setState: (change: Partial<AppState>) => void;
  /** Read the saved setup and the tweak plan again. */
  refresh: () => Promise<AppState>;
  options: WindowsOption[] | null;
  reloadOptions: () => Promise<OptionsConfig>;
  changeOption: (option: WindowsOption, value: boolean | string, extra?: OptionValues) => Promise<void>;
  toast: Toast | null;
  notify: (toast: Toast | null) => void;
  /** Run an action and show its error message. True when it worked. */
  run: (action: () => Promise<{ ok: boolean; message?: string }>) => Promise<boolean>;
  /** A profile is being applied. The app waits until it is finished. */
  applying: boolean;
  /** `extra` holds the option values of an own profile. Options that it does not name stay as they are. */
  apply: (profile: ProfileKey, removeEdge: boolean, disabled: string[], extra?: OptionValues, name?: string) => Promise<boolean>;
  restart: () => void;
  /** What Windows Update says. Null until the Updates page has read it. */
  updates: WinUpdateStatus | null;
  readUpdates: () => Promise<void>;
  /** Apps that are being installed, in order. They go on while another page is open. */
  installs: string[];
  setInstalls: Dispatch<SetStateAction<string[]>>;
  /** The ISO or the USB stick that is being made. It goes on while another page is open. */
  media: MediaState;
  runMedia: (job: "iso" | "usb", work: () => Promise<IsoMade>) => Promise<void>;
  setMedia: (change: Partial<MediaState>) => void;
  /** A new version of the app, not of Windows. */
  update: UpdateInfo | null;
  lookForUpdate: (force?: boolean, wait?: number) => Promise<UpdateInfo>;
  updating: boolean;
  installUpdate: () => Promise<void>;
}

const Context = createContext<Store | null>(null);

export function useStore(): Store {
  const store = useContext(Context);
  if (!store) throw new Error("Store is missing");
  return store;
}

/** Actions that run now, and how many there were. An answer of Windows from before an action is old. */
export const actions = { running: 0, count: 0 };

export const errorText = (e: unknown) => (e instanceof Error ? e.message : String(e));

export function StoreProvider({ children, onFatal }: { children: ReactNode; onFatal: (message: string) => void }) {
  const [state, setFull] = useState<AppState | null>(null);
  const [options, setOptionList] = useState<WindowsOption[] | null>(null);
  const [toast, notify] = useState<Toast | null>(null);
  const [updates, setUpdates] = useState<WinUpdateStatus | null>(null);
  const [applying, setApplying] = useState(false);
  const [installs, setInstalls] = useState<string[]>([]);
  const [media, setMediaState] = useState<MediaState>({ job: null, step: null, iso: "", result: null });
  const [update, setUpdate] = useState<UpdateInfo | null>(null);
  const [updating, setUpdating] = useState(false);
  /** Options that are being saved right now. */
  const saving = useRef(0);

  const setState = useCallback((change: Partial<AppState>) => setFull((s) => (s ? { ...s, ...change } : s)), []);

  const refresh = useCallback(async () => {
    const fresh = await getState();
    setFull(fresh);
    return fresh;
  }, []);

  // Goes up with every change in the app, so an older answer of Windows never replaces it.
  const optionTurn = useRef(0);
  const reloadOptions = useCallback(async () => {
    const turn = ++optionTurn.current;
    const fresh = await getOptions();
    if (turn === optionTurn.current) {
      setOptionList(fresh.options);
      setState({ config: fresh.config });
    }
    return fresh.config;
  }, [setState]);

  // Settings can be changed in Windows too. The app hears of it at once, and looks again when the user comes back.
  const loaded = options !== null;
  const missed = useRef(false);
  useEffect(() => {
    if (!loaded || applying) return;
    return onWindowsChange(
      () => (saving.current ? (missed.current = true) : void reloadOptions().catch(() => undefined)),
      (powerPlans) => setState({ powerPlans }),
    );
  }, [loaded, applying, reloadOptions, setState]);
  useEffect(() => {
    if (!loaded || applying) return;
    let last = 0;
    let timer = 0;
    // The click that brings the window back can be on a switch. The switch goes first, reading everything can wait.
    const look = () => {
      if (saving.current) return void (missed.current = true);
      last = Date.now();
      reloadOptions().catch(() => undefined);
    };
    const onFocus = () => {
      if (Date.now() - last < 3000) return;
      window.clearTimeout(timer);
      timer = window.setTimeout(look, 400);
    };
    window.addEventListener("focus", onFocus);
    return () => {
      window.clearTimeout(timer);
      window.removeEventListener("focus", onFocus);
    };
  }, [loaded, applying, reloadOptions]);

  // The saved setup is there at once. The hardware check and the live settings follow.
  useEffect(() => {
    getBoot().then((boot) => {
      setFull(boot);
      const failed = (e: unknown) => notify({ kind: "err", text: errorText(e) });
      refresh().catch(failed);
      reloadOptions().catch(failed);
    }, (e) => onFatal(errorText(e)));
  }, [refresh, reloadOptions, onFatal]);

  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => notify(null), toast.action || toast.kind === "err" ? 9000 : 3500);
    return () => window.clearTimeout(timer);
  }, [toast]);

  const setMedia = useCallback((change: Partial<MediaState>) => setMediaState((m) => ({ ...m, ...change })), []);
  useEffect(() => onIsoStep((step) => setMediaState((m) => (m.job ? { ...m, step } : m))), []);
  const runMedia: Store["runMedia"] = useCallback(async (job, work) => {
    setMediaState((m) => ({ ...m, job, step: null, result: null }));
    const made = await work().catch((e: unknown): IsoMade => ({ ok: false, message: errorText(e) }));
    setMediaState((m) => ({
      job: null,
      step: null,
      iso: job === "iso" && made.ok && made.path ? made.path : m.iso,
      // No path: the user closed the window for the file name.
      result: made.ok && !made.path ? null : { job, ok: made.ok, ejected: made.ejected, text: made.ok ? (made.path ?? "") : made.message || "It did not work." },
    }));
  }, []);

  const run: Store["run"] = useCallback(async (action) => {
    actions.running++;
    try {
      const result = await action();
      if (!result.ok) notify({ kind: "err", text: result.message || "Windows did not accept this change." });
      return result.ok;
    } catch (e) {
      notify({ kind: "err", text: errorText(e) });
      return false;
    } finally {
      actions.running--;
      actions.count++;
    }
  }, []);

  /** The last thing the app asked for after a change, so it does not ask again for each switch. */
  const told = useRef<{ need: string; at: number }>({ need: "", at: 0 });
  const restartRef = useRef<() => void>(() => undefined);

  const changeOption: Store["changeOption"] = useCallback(async (option, value, extra) => {
    const show = (current: WindowsOption["Current"]) => setOptionList((list) => list && list.map((o) => (o.Key === option.Key ? { ...o, Current: current } : o)));
    const before = option.Current;
    let later = false;
    show(value);
    optionTurn.current++;
    saving.current++;
    const saved = await run(async () => {
      const result = await setOptions({ [option.Key]: value, ...extra });
      if (result.config) setState({ config: result.config });
      later = result.restart === true;
      return result;
    });
    saving.current--;
    if (missed.current && !saving.current) {
      missed.current = false;
      void reloadOptions().catch(() => undefined);
    }
    if (!saved) return show(before);
    // Most changes work at once and need no message. The biggest need wins, and several changes give one message.
    const need = later ? "restart" : option.Restart;
    if (!need) return;
    const order = ["explorer", "signout", "restart"];
    const now = Date.now();
    if (order.indexOf(need) < order.indexOf(told.current.need) || (need === told.current.need && now - told.current.at < 60_000)) return;
    told.current = { need, at: now };
    if (need === "restart") notify({ kind: "ok", text: "Restart your PC to finish.", action: { label: "Restart now", run: () => restartRef.current() } });
    else if (need === "signout") notify({ kind: "ok", text: "Sign out to finish." });
    else notify({ kind: "ok", text: "Restart Explorer to finish.", action: { label: "Restart Explorer", run: () => void run(restartExplorer).then(() => { told.current = { need: "", at: 0 }; notify(null); }) } });
  }, [run, setState, reloadOptions]);

  const restart = useCallback(() => {
    void run(restartPc).then((ok) => ok && notify({ kind: "ok", text: "Windows restarts in 10 seconds." }));
  }, [run]);

  restartRef.current = restart;

  const windows = state?.config.windows;
  const apply: Store["apply"] = useCallback(async (profile, removeEdge, disabled, extra, name) => {
    setApplying(true);
    // Changes that were made in Windows a moment ago are kept too.
    const latest = await reloadOptions().then((c) => c.windows, () => windows);
    const done = await run(() => applyProfile(profile, removeEdge, disabled, { ...latest, ...extra }));
    if (done) {
      await Promise.all([refresh(), reloadOptions()]).catch(() => undefined);
      notify({ kind: "ok", text: `${name ?? profileShort(profile)} is applied. Restart to finish.`, action: { label: "Restart now", run: restart } });
    }
    setApplying(false);
    return done;
  }, [run, refresh, reloadOptions, restart, windows]);

  const readUpdates = useCallback(async () => {
    setUpdates(await windowsUpdateStatus().catch((e: unknown): WinUpdateStatus => ({ ok: false, message: errorText(e) })));
  }, []);

  // In the background the app keeps asking for 10 minutes. A click on "Check for updates" gets its answer soon.
  const lookForUpdate = useCallback(async (force = false, wait = force ? 8 : 600) => {
    const info = await checkUpdate(force, wait);
    setUpdate(info);
    return info;
  }, []);
  // When it works, the app closes and the new version opens.
  const installUpdate = useCallback(async () => {
    setUpdating(true);
    if (!(await run(startUpdate))) setUpdating(false);
  }, [run]);

  // The same as in index.html, until the saved setup is read.
  if (!state) {
    return (
      <div className="boot">
        <span className="spinner spinner-lg" />
      </div>
    );
  }
  return (
    <Context.Provider value={{ state, setState, refresh, options, reloadOptions, changeOption, toast, notify, run, applying, apply, restart, updates, readUpdates, installs, setInstalls, media, setMedia, runMedia, update, lookForUpdate, updating, installUpdate }}>
      {children}
    </Context.Provider>
  );
}
