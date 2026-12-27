// "Install on this PC" (user decision): the tweaks on the Windows that is there now, without a new installation. This page only
// asks. thispc.rs then puts the app on this PC, and its normal setup (updates, profile, Windows Security, apply) goes on.
import { useEffect, useRef, useState } from "react";
import { checkThisPc, isoDefaults, tuneThisPc } from "./api";
import { AppChoices, ONEDRIVE } from "./appchoices";
import { KEPT_APPS } from "./apps";
import { SettingsChoices } from "./settingschoices";
import { errorText, useStore } from "./store";
import type { IsoDefaults, ThisPcChoices, ThisPcInfo } from "./types";
import { Card, Icon, Loading, Modal, Row, Steps, TitleBar, Toggle } from "./ui";

const NOTES = "Microsoft.MicrosoftStickyNotes";
const STEPS = ["Before you install", "Settings", "Apps"];

export function ThisPc({ onBack }: { onBack: () => void }) {
  const { state } = useStore();
  const [info, setInfo] = useState<ThisPcInfo | null>(null);
  const [own, setOwn] = useState<ThisPcChoices>({ restore: true, launcher: true, browser: "", removeEdge: true, keep: KEPT_APPS, windows: {} });
  const [browsers, setBrowsers] = useState<IsoDefaults["browsers"]>([]);
  const [at, setAt] = useState(0);
  const page = useRef<HTMLElement>(null);
  const [asking, setAsking] = useState(false);
  const [working, setWorking] = useState(false);
  const [problem, setProblem] = useState("");
  const change = (part: Partial<ThisPcChoices>) => setOwn((o) => ({ ...o, ...part }));

  useEffect(() => {
    checkThisPc().then(
      (read) => setInfo(read),
      (e) => setInfo({ ok: false, message: errorText(e) }),
    );
    // Only for the list of browsers. Without it the choice stays empty.
    isoDefaults().then((d) => setBrowsers(d.browsers), () => undefined);
  }, []);

  useEffect(() => {
    page.current?.closest(".content")?.scrollTo(0, 0);
  }, [at]);

  const goes = (id: string) => Boolean(info?.apps?.some((a) => a.id === id && a.here)) && !own.keep.includes(id);
  const reason = info && (info.ok ? info.blocked : info.message || "Windows did not answer. Open the app again.");

  const start = async () => {
    setAsking(false);
    setProblem("");
    setWorking(true);
    try {
      const done = await tuneThisPc(own);
      // The app opens again from its new folder, so this window closes by itself.
      if (done.ok) return;
      setProblem(done.message || "Raspberry X could not be installed on this PC.");
    } catch (e) {
      setProblem(errorText(e));
    }
    setWorking(false);
  };

  return (
    <div className="window maker">
      <TitleBar locked={working} />
      <div className="content">
        <main className="maker-page" ref={page} key={at}>
          <div className="maker-head">
            <h1>Install on this PC</h1>
          </div>
          {!info && <Loading text="Checking this PC…" />}
          {reason && (
            <div className="notice" role="alert">
              <span>{reason}</span>
            </div>
          )}
          {info && !reason && working && (
            <section className="setup-state" aria-live="polite">
              <span className="spinner spinner-lg" />
              <h1>Setting up the app</h1>
              <p className="setup-lead">{own.restore ? "Windows creates a restore point first. " : ""}The app opens again when it is done. Keep your PC on.</p>
            </section>
          )}
          {info && !reason && !working && (
            <>
              {problem && (
                <div className="notice" role="alert">
                  <span>{problem}</span>
                </div>
              )}
              <Steps labels={STEPS} at={at} />
              {at === 0 && (
                <>
                  <Card title="Before you install">
                    <Row title="Same as Raspberry X OS" text="Every tweak and setting of Raspberry X OS is applied to this PC. It replaces your wallpaper, account name, taskbar and Start pins, and turns off printing, the camera and location. You can change this later in the app." />
                    <Row title="Back up your files" text="Your files and programs stay, but some programs may stop working." />
                    <Row title="It can't be removed completely" text="Most tweaks have a switch in the app. To undo everything, reinstall Windows." />
                    {info.antivirus && <Row title={`${info.antivirus} is on this PC`} text="It can block the tweaks. Uninstall it first, or turn it off until the setup is finished." />}
                  </Card>
                  <Card title="Restore point">
                    <Row title="Create a restore point" text="You can take Windows back to today's settings. Removed apps don't come back. Turns on System Restore for drive C.">
                      <Toggle label="Create a restore point" checked={own.restore} onChange={(restore) => change({ restore })} />
                    </Row>
                  </Card>
                </>
              )}
              {at === 1 && (
                <>
                  <p className="maker-hint maker-lead">These settings are applied in the setup. You can change them later in the app.</p>
                  <SettingsChoices windows={own.windows} onChange={(windows) => change({ windows })} />
                </>
              )}
              {at === 2 && <AppChoices apps={info.apps ?? []} browsers={browsers} own={own} change={change} hint="Tick an app to keep it. The others are removed, together with what you saved in them. Your own programs and games stay." />}
            </>
          )}
        </main>
      </div>
      <footer className="maker-foot">
        <span role="status">{working ? "Keep the app open until it is finished" : ""}</span>
        <button type="button" className="btn btn-secondary" disabled={working} onClick={() => (at > 0 && !reason ? setAt(at - 1) : onBack())}>
          Back
        </button>
        <button type="button" className="btn btn-primary" disabled={!info || Boolean(reason) || working || !state.elevated} onClick={() => (at < STEPS.length - 1 ? setAt(at + 1) : setAsking(true))}>
          Continue <Icon name="arrow" size={16} />
        </button>
      </footer>
      {asking && (
        <Modal
          title="Install Raspberry X on this PC?"
          onClose={() => setAsking(false)}
          actions={
            <>
              <button type="button" className="btn btn-secondary" autoFocus onClick={() => setAsking(false)}>
                Cancel
              </button>
              <button type="button" className="btn btn-primary" onClick={() => void start()}>
                Install anyway
              </button>
            </>
          }
        >
          <p>Apps and settings you already have may stop working. Back up your files first.</p>
          {goes(ONEDRIVE) && <p>OneDrive is removed, so its files stop syncing. Files that are only online are no longer on this PC. You find them on onedrive.com.</p>}
          {goes(NOTES) && <p>Sticky Notes is removed. Notes you didn't sync are lost.</p>}
          <p>The app is copied to C:\RaspberryX and the setup opens. Tweaks run only after you click Continue & apply there.</p>
        </Modal>
      )}
    </div>
  );
}
