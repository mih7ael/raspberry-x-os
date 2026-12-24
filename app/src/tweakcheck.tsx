// After a Windows update: shows which tweaks are different now. Nothing changes without a click.
import { useEffect, useMemo, useState } from "react";
import { checkTweaks, keepTweaks, repairTweaks } from "./api";
import { useStore } from "./store";
import type { ChangedTweak } from "./types";
import { Icon, Modal } from "./ui";

interface Group {
  title: string;
  warning: string;
  names: string[];
  keys: string[];
}

/** One setting can have several values in Windows. The user sees it once. */
function groupsOf(list: ChangedTweak[]): Group[] {
  const groups = new Map<string, Group>();
  for (const t of list) {
    const group = groups.get(t.Title) ?? { title: t.Title, warning: t.Warning, names: [], keys: [] };
    group.names.push(t.Name);
    group.keys.push(t.Key);
    groups.set(t.Title, group);
  }
  return [...groups.values()];
}

export function TweakCheck() {
  const { state, applying, notify, run, refresh, reloadOptions, restart } = useStore();
  const [list, setList] = useState<ChangedTweak[]>([]);
  const [off, setOff] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const ready = state.rxOs && state.setupDone && !state.newTweaks && !state.appUpdated;

  useEffect(() => {
    if (!ready) return;
    let alive = true;
    void checkTweaks().then((r) => {
      if (!alive || !r.ok) return;
      const changed = r.changed ?? [];
      setList(changed);
      // A less safe value never comes back by itself.
      setOff(changed.filter((t) => t.Warning).map((t) => t.Title));
    }, () => undefined);
    return () => {
      alive = false;
    };
  }, [ready]);

  const groups = useMemo(() => groupsOf(list), [list]);
  if (groups.length === 0 || applying) return null;
  const chosen = groups.filter((g) => !off.includes(g.title));

  const putBack = async () => {
    setBusy(true);
    let failed = 0;
    const done = await run(async () => {
      const result = await repairTweaks(chosen.flatMap((g) => g.keys));
      failed = result.failed ?? 0;
      return result;
    });
    setBusy(false);
    if (!done) return;
    setList([]);
    if (failed > 0) notify({ kind: "err", text: `Windows blocked ${failed} ${failed === 1 ? "value" : "values"}. The others are back.` });
    else notify({ kind: "ok", text: "Your tweaks are back. Restart to finish.", action: { label: "Restart now", run: restart } });
    void refresh().catch(() => undefined);
    void reloadOptions().catch(() => undefined);
  };
  const leave = () => {
    setList([]);
    void run(keepTweaks);
  };

  return (
    <Modal
      title={`Windows was updated and changed ${groups.length} ${groups.length === 1 ? "tweak" : "tweaks"}`}
      sub="Put them back? Your apps stay as they are."
      onClose={() => !busy && setList([])}
      actions={
        <>
          <button type="button" className="btn btn-secondary" disabled={busy} onClick={leave}>
            Leave them
          </button>
          <button type="button" className="btn btn-primary" disabled={busy || chosen.length === 0} onClick={() => void putBack()}>
            {busy ? (
              <>
                <span className="spinner" /> Putting them back…
              </>
            ) : (
              <>
                <Icon name="check" /> {chosen.length === groups.length ? "Put them back" : `Put ${chosen.length} back`}
              </>
            )}
          </button>
        </>
      }
    >
      {groups.map((g) => (
        <label key={g.title} className="risk">
          <input type="checkbox" disabled={busy} checked={!off.includes(g.title)} onChange={(e) => setOff(e.target.checked ? off.filter((t) => t !== g.title) : [...off, g.title])} />
          <span>
            <strong>{g.title}</strong>
            <small>{g.warning || g.names.join(", ")}</small>
          </span>
        </label>
      ))}
    </Modal>
  );
}
