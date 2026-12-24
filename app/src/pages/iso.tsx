// Parts of the ISO maker (maker.tsx): the USB stick, the progress and the Stop button.
import { useEffect, useState } from "react";
import { checkMadeIso, pickMadeIso, stopIso, usbSticks, writeUsb } from "../api";
import { errorText, useStore } from "../store";
import type { IsoStep, UsbStick } from "../types";
import { Card, Confirm, Icon, Loader, Radio, Row } from "../ui";

const gb = (bytes: number) => `${Math.round(bytes / 1e9)} GB`;

export function Progress({ step }: { step: IsoStep | null }) {
  const open = !step || step.percent < 0;
  return (
    <div className={`progress ${open ? "is-open" : ""}`} role="progressbar" aria-label="Progress" aria-valuemin={0} aria-valuemax={100} aria-valuenow={open ? undefined : step.percent}>
      <span style={open ? undefined : { width: `${step.percent}%` }} />
    </div>
  );
}

/** Stops the running job. */
export function StopButton({ label = "Stop" }: { label?: string }) {
  const { run } = useStore();
  const [stopping, setStopping] = useState(false);
  return (
    <button type="button" className="btn btn-secondary" disabled={stopping} onClick={() => { setStopping(true); void run(stopIso); }}>
      {stopping ? "Stopping…" : label}
    </button>
  );
}

type Part = [IsoStep["stage"], string, number];
/** The steps of IsoBuilder.ps1 with their part of the time. The bar shows all of them together. */
const BUILD: Part[] = [
  ["read", "Reading the Windows ISO", 3],
  ["copy", "Copying Windows files", 40],
  ["drivers", "Preparing network drivers", 2],
  ["add", "Adding Raspberry X", 8],
  ["write", "Writing the new ISO", 42],
  ["check", "Checking the new ISO", 5],
];

/** The steps of UsbWriter.ps1. */
const FLASH: Part[] = [
  ["erase", "Erasing the USB stick", 3],
  ["write", "Copying Windows to the stick", 87],
  ["check", "Checking the stick", 10],
];

/** A running job: one bar for everything and the list of steps. */
function WorkCard({ step, rows, title, note }: { step: IsoStep | null; rows: Part[]; title: string; note: string }) {
  // A packed Windows is unpacked instead of copied. Windows does not say how far that is.
  const unpack = step?.stage === "unpack";
  const at = step ? rows.findIndex(([id]) => id === (unpack ? "copy" : step.stage)) : -1;
  const all = rows.reduce((sum, [, , part]) => sum + part, 0);
  const done = rows.slice(0, Math.max(at, 0)).reduce((sum, [, , part]) => sum + part, 0) + (step && step.percent > 0 && at >= 0 ? (rows[at][2] * step.percent) / 100 : 0);
  const percent = Math.round((done / all) * 100);
  return (
    <Card title={title} actions={<span className="maker-count">{percent}%</span>}>
      <div className="maker-bar">
        <Progress step={{ stage: step?.stage ?? "read", percent }} />
      </div>
      <div className="maker-work">
        <ol className="maker-build" role="status">
          {rows.map(([id, label], i) => (
            <li key={id} className={i === at ? "is-active" : i < at ? "is-done" : ""}>
              <span className="maker-mark">{i < at ? <Icon name="check" size={13} /> : i === at ? <span className="maker-beat" /> : null}</span>
              {id === "copy" && unpack ? "Unpacking Windows files. This takes the longest" : label}
            </li>
          ))}
        </ol>
        <Loader big />
      </div>
      <p className="maker-hint card-end">{note}</p>
    </Card>
  );
}

export function BuildSteps({ step, drivers }: { step: IsoStep | null; drivers: boolean }) {
  return <WorkCard step={step} rows={BUILD.filter(([id]) => drivers || id !== "drivers")} title={step ? "Creating your ISO…" : "Choose where to save the ISO"} note="Your original ISO and this PC are not changed." />;
}

/** The circle that shows while something is read. */
export function Checking({ title, text }: { title: string; text: string }) {
  return (
    <div className="maker-check" role="status">
      <span className="spinner" />
      <span>
        <strong>{title}</strong>
        <small>{text}</small>
      </span>
    </div>
  );
}

const fileName = (path: string) => path.split("\\").pop() ?? "";
/** Two cheap sticks can have the same ID, so the number of the drive belongs to it. */
const keyOf = (stick: UsbStick) => `${stick.disk}|${stick.id}`;
const nameOf = (stick: UsbStick) => stick.name || `USB drive ${stick.disk}`;
const about = (stick: UsbStick) => `${gb(stick.size)}${stick.letters ? ` · ${stick.letters}` : ""}`;

/** Everything about writing a stick. The maker shows the button in its bottom bar. `open`: the page can be seen. */
export function useFlash(open: boolean, iso: string) {
  const { state, media, runMedia } = useStore();
  const [sticks, setSticks] = useState<UsbStick[] | null>(null);
  const [stickId, setStickId] = useState("");
  const [asking, setAsking] = useState(false);
  const busy = media.job !== null;
  const done = media.result?.job === "usb" && media.result.ok;
  const look = open && !busy && !asking && !done;

  // Finds a stick as soon as it is plugged in. A stick is never swapped while the question is open.
  useEffect(() => {
    if (!look) return;
    let timer = 0;
    let here = true;
    const find = async () => {
      const found = await usbSticks().catch(() => null);
      if (!here) return;
      const list = found?.sticks ?? [];
      setSticks(list);
      setStickId((id) => (list.some((s) => keyOf(s) === id) ? id : list.length === 1 ? keyOf(list[0]) : ""));
      timer = window.setTimeout(() => void find(), 4000);
    };
    void find();
    return () => {
      here = false;
      window.clearTimeout(timer);
    };
  }, [look]);

  const stick = sticks?.find((s) => keyOf(s) === stickId);
  return { iso, sticks, stick, stickId, setStickId, asking, setAsking, done, ready: Boolean(iso && stick) && !busy && state.elevated, write: () => stick && void runMedia("usb", () => writeUsb(iso, stick)) };
}
type Flash = ReturnType<typeof useFlash>;

/** The ISO with the logo. It looks the same after Create and before a stick is written. */
export function ReadyIso({ iso, label, disabled, onFolder }: { iso: string; label: string; disabled?: boolean; onFolder: () => void }) {
  return (
    <Card>
      <div className="maker-done">
        <Loader done />
        <Row title="Your ISO is ready" text={iso}>
          <button type="button" className="btn btn-secondary btn-square" aria-label={label} title={label} disabled={disabled} onClick={onFolder}>
            <Icon name="folder" />
          </button>
        </Row>
      </div>
    </Card>
  );
}

/** The ISO that was made before. A wrong one is found here and not only after the click on Flash USB. */
export function MadeIso({ iso, onPick }: { iso: string; onPick: (path: string) => void }) {
  const [checking, setChecking] = useState("");
  const [problem, setProblem] = useState("");
  const [open, setOpen] = useState(false);
  const pick = async () => {
    setOpen(true);
    try {
      const { path } = await pickMadeIso();
      if (path) {
        setProblem("");
        setChecking(fileName(path));
        onPick("");
        const info = await checkMadeIso(path);
        if (info.ok) onPick(path);
        else setProblem(info.message || "The ISO could not be read.");
      }
    } catch (e) {
      setProblem(errorText(e));
    }
    setChecking("");
    setOpen(false);
  };
  if (iso && !checking) return <ReadyIso iso={iso} label="Choose another ISO" disabled={open} onFolder={() => void pick()} />;
  return (
    <Card title="Raspberry X OS ISO">
      {checking ? (
        <Checking title="Checking the ISO…" text={checking} />
      ) : (
        <>
          <div className="maker-get">
            <button type="button" className="btn btn-primary" disabled={open} onClick={() => void pick()}>
              <Icon name="folder" size={16} /> Choose an ISO file
            </button>
          </div>
          {!problem && <p className="maker-hint card-end">Choose the ISO you made with this app.</p>}
        </>
      )}
      {problem && <p className="setup-error wrap card-end">{problem}</p>}
    </Card>
  );
}

/** The USB stick: choose it, watch the work, see the end. */
export function FlashCard({ flash }: { flash: Flash }) {
  const { media } = useStore();
  const { sticks, stick, stickId, setStickId, asking, setAsking, done, write } = flash;
  const { job, step, result } = media;
  if (job === "usb") return <WorkCard step={step} rows={FLASH} title="Writing your USB stick…" note="Leave the stick in until this is finished." />;
  if (done) {
    return (
      <Card>
        <div className="maker-done">
          <Loader done />
          <Row title="Your USB stick is ready" text={`Leave it in to install on this PC. ${result?.ejected ? "For another PC, you can take it out now." : "For another PC, eject it in Explorer first."}`} />
        </div>
      </Card>
    );
  }
  return (
    <>
      <Card title="USB stick">
        {sticks === null ? (
          <Checking title="Checking for USB sticks…" text="This takes a few seconds." />
        ) : sticks.length === 0 ? (
          <Row title="No USB stick found" text="Plug in a stick with 16 GB or more. It shows up here by itself." />
        ) : sticks.length > 1 ? (
          <>
            <p className="maker-hint">Choose your stick. Everything on it is deleted.</p>
            <Radio name="USB stick" value={stickId} onChange={setStickId} options={sticks.map((s) => ({ value: keyOf(s), label: nameOf(s), text: about(s) }))} />
          </>
        ) : (
          <Row title={nameOf(sticks[0])} text={`${about(sticks[0])} · Everything on it is deleted`}>
            <span className="maker-badge">
              <Icon name="check" size={13} /> Ready
            </span>
          </Row>
        )}
        {result?.job === "usb" && !result.ok && <p className="setup-error wrap card-end">{result.text}</p>}
      </Card>
      {asking && stick && (
        <Confirm
          title="Erase this USB stick?"
          action="Erase and flash"
          onNo={() => setAsking(false)}
          onYes={() => {
            setAsking(false);
            write();
          }}
        >
          {nameOf(stick)}, {gb(stick.size)}{stick.letters ? `, ${stick.letters}` : ""}. All files on it are deleted. You cannot undo this.
        </Confirm>
      )}
    </>
  );
}
