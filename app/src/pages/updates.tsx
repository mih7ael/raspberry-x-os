import { useEffect, useState } from "react";
import { changePart, installWindowsUpdates, windowsUpdateHistory } from "../api";
import { OptionCard } from "../options";
import { PauseCard, RemoveUpdateCard } from "./parts";
import { pageOf, type Go } from "../sections";
import { useStore } from "../store";
import type { WinUpdateHistory } from "../types";
import { Card, Icon, Loading, PageHead, Row, Tabs, updateState } from "../ui";

const day = (seconds: number) => new Date(seconds * 1000).toLocaleDateString();

/** Shows what Windows Update says. The button searches and installs without the Settings app. */
export function UpdatesPage({ tab, go }: { tab: string; go: Go }) {
  const { updates: now, readUpdates, run, restart, options, changeOption } = useStore();
  const [history, setHistory] = useState<WinUpdateHistory | null>(null);

  const option = options?.find((o) => o.Key === "win|windowsUpdates");
  const off = option?.Current === "off";
  const waiting = now?.waiting ?? [];
  // Windows itself says "working" for minutes although nothing happens, so that alone does not count here. The app's own
  // work goes on a little after the search, only to be sure that nothing new appears.
  const searchDone = !!now?.searched && Date.now() / 1000 - now.searched < 60;
  const moving = waiting.some((u) => u.state === "downloading" || u.state === "installing");
  // Here the user clicks, so the button comes as soon as only the restart is left. The setup restarts by itself and waits longer.
  const reboot = !!now?.reboot || (!!now?.ok && !now.searching && waiting.length > 0 && waiting.every((u) => u.state === "restart"));
  const busy = !!(now?.searching || moving || (now?.running && (waiting.length > 0 || !searchDone)));

  useEffect(() => {
    const read = () => {
      void readUpdates();
      windowsUpdateHistory().then(setHistory, () => setHistory({ ok: false }));
    };
    read();
    const timer = window.setInterval(read, 5000);
    return () => window.clearInterval(timer);
  }, [readUpdates]);

  const list = (rows: [string, string][]) =>
    rows.map(([title, note]) => (
      <div key={title} className="setting-row is-compact">
        <div className="setting-text">
          <div className="setting-title is-plain">{title}</div>
        </div>
        <span className="setting-desc">{note}</span>
      </div>
    ));

  return (
    <>
      <PageHead title="Updates">
        {!off && (
          reboot ? (
            <button type="button" className="btn btn-primary" onClick={restart}>
              <Icon name="restart" /> Restart now
            </button>
          ) : now?.paused ? (
            <button type="button" className="btn btn-primary" onClick={() => void run(() => changePart("updates", "resume", {})).then((ok) => ok && run(installWindowsUpdates)).then(readUpdates)}>
              <Icon name="updates" /> Resume updates
            </button>
          ) : (
            <button type="button" className="btn btn-primary" disabled={!now || busy} onClick={() => void run(installWindowsUpdates).then(readUpdates)}>
              <Icon name="updates" /> {busy ? "Updating…" : waiting.length > 0 ? "Install updates" : "Check for updates"}
            </button>
          )
        )}
      </PageHead>

      <Tabs label="Updates" value={tab} onChange={(id) => go("updates", id)} tabs={pageOf("updates").tabs.map((t) => ({ ...t, count: t.id === "available" && !off && waiting.length > 0 ? waiting.length : undefined }))} />

      {tab === "available" && off && option && (
        <Card title="Windows Update">
          <Row title="Windows updates are off" text="You turned them off. This PC gets no security updates. After turning them on, restart the PC.">
            <button type="button" className="btn btn-primary" onClick={() => void changeOption(option, "auto")}>
              Turn on
            </button>
          </Row>
        </Card>
      )}
      {tab === "available" && !off && (
        <Card title="Windows Update">
          {!now && <Loading text="Checking Windows…" />}
          {now && !now.ok && <p className="setup-error wrap">{now.message || "Windows Update did not answer."}</p>}
          {now?.ok && (
            <>
              {now.paused && !reboot ? (
                <p className="all-good">
                  <Icon name="updates" size={18} /> Updates are paused until {day(now.paused)}
                </p>
              ) : now.searching ? (
                <Loading text="Windows is looking for updates…" />
              ) : reboot ? (
                <p className="all-good">
                  <Icon name="restart" size={18} /> Restart the PC to finish the updates
                </p>
              ) : now.upToDate && now.searched ? (
                <p className="all-good">
                  <Icon name="check" size={18} /> Windows is up to date. Last checked {day(now.searched)}
                </p>
              ) : busy && waiting.length === 0 ? (
                <Loading text="Windows is working on updates…" />
              ) : waiting.length === 0 ? (
                <p className="all-good">
                  <Icon name="updates" size={18} /> {now.searched ? `No updates waiting. Last checked ${day(now.searched)}` : "Windows has not looked for updates yet"}
                </p>
              ) : null}
              {now.problem && <p className="setup-error wrap">{now.problem}</p>}
              {list(waiting.map((u) => [u.title, updateState(u)]))}
              {list((now.failed ?? []).map((t) => [t, "Failed in Windows"]))}
              {list((now.optional ?? []).map((t) => [t, "Optional"]))}
            </>
          )}
        </Card>
      )}

      {tab === "history" && (
        <>
          <RemoveUpdateCard onChanged={() => void readUpdates()} />
          <Card title="Installed updates">
            {!history && <Loading text="Reading the history…" />}
            {history && !history.history?.length && <p className="empty">{history.ok ? "Nothing installed yet" : history.message || "The history could not be read."}</p>}
            {history?.history?.map((h, i) => (
              <div key={h.title + i} className="setting-row is-compact">
                <div className="setting-text">
                  <div className="setting-title is-plain">{h.title}</div>
                </div>
                <span className="setting-desc">{h.removed ? `Removed ${day(h.date)}` : day(h.date)}</span>
              </div>
            ))}
          </Card>
        </>
      )}

      {tab === "settings" && <>{!off && <PauseCard />}<OptionCard group="Update settings" /></>}
    </>
  );
}
