// Makes the Raspberry X OS ISO and the USB stick. A normal Windows gets this and "Install on this PC" (thispc.tsx) as the whole
// app (user decision), without a sidebar and About. On Raspberry X OS the page "Install Raspberry X OS" shows the same (`embedded`). The steps are Windows, Setup, Your PC, Settings, Apps, Create.
import { useEffect, useRef, useState, type ReactNode } from "react";
import { getCurrentWindow } from "@tauri-apps/api/window";
import { findIso, inTauri, isoDefaults, makeIso, onIsoCheck, openLink, pickFiles, pickIso, showIso, windowReady } from "./api";
import { AppChoices, STORE, countApps } from "./appchoices";
import { KEPT_APPS, appName } from "./apps";
import { IsoGuide } from "./isoguide";
import { BuildSteps, Checking, FlashCard, MadeIso, ReadyIso, StopButton, useFlash } from "./pages/iso";
import { MEMORY, RISK, SettingsChoices } from "./settingschoices";
import { errorText, useStore } from "./store";
import { TermsLink } from "./terms";
import { ThisPc } from "./thispc";
import type { IsoChoices, IsoDefaults, IsoInfo } from "./types";
import { Card, Icon, Logo, Mark, OsLogo, Radio, Row, Select, Steps, TitleBar, Toggle, type IconName } from "./ui";
import { UpdateNotice, updateTitle } from "./update";

type View = "locked" | "welcome" | "here" | "windows" | "setup" | "pc" | "settings" | "apps" | "create" | "flash" | "stick";
const ALL_STEPS: [View, string][] = [["windows", "Windows"], ["setup", "Setup"], ["pc", "Your PC"], ["settings", "Settings"], ["apps", "Apps"], ["create", "Create"], ["flash", "Flash USB"]];

const NOT_ALLOWED = ["administrator", "guest", "defaultaccount", "wdagutilityaccount", "system", "local service", "network service", "none", "public", "default", "all users", "default user"];

/** The rules of Windows. IsoBuilder.ps1 checks the same again. */
function nameProblems(user: string, pc: string) {
  const u = user.trim();
  const p = pc.trim();
  return {
    user: !u ? "Enter a name." : u.length > 20 ? "Use 20 characters or less." : /["/\\[\]:;|=<>+*?@,%&^!]/.test(u) || u.endsWith(".") ? "Windows does not allow one of these characters." : NOT_ALLOWED.includes(u.toLowerCase()) ? "Windows uses this name itself." : u.toLowerCase() === p.toLowerCase() ? "The user and the PC need different names." : "",
    pc: !p ? "Enter a name." : !/^[a-z0-9-]+$/i.test(p) ? "Use only letters, numbers and hyphens, no spaces." : p.length > 15 ? "Use 15 characters or less." : /^-|-$/.test(p) ? "It cannot start or end with a hyphen." : /^\d+$/.test(p) ? "Use at least one letter." : "",
  };
}

const HAPPENS: [IconName, string, string][] = [
  ["start", "Windows", "Download Windows 11 from Microsoft."],
  ["settings", "Setup", "Choose your name, settings and apps."],
  ["box", "Create", "The app creates the ISO and the USB stick."],
  ["usb", "Start the stick", "Restart and choose the stick in the boot menu."],
  ["install", "Install", "Follow Windows Setup. The app opens after it."],
];

/** Steps next to each other: an icon in a circle, a name and what to do. */
const Flow = ({ rows }: { rows: [icon: IconName, title: string, text: string][] }) => (
  <ol className="maker-flow">
    {rows.map(([icon, title, text]) => (
      <li key={title}>
        <span className="maker-dot">
          <Icon name={icon} size={22} />
        </span>
        <strong>{title}</strong>
        <span>{text}</span>
      </li>
    ))}
  </ol>
);

/** Like useState, but the value is still there when the user comes back from another page. */
/** The keyboard of this PC in the list. "0409:00000407" is a German keyboard on an English Windows: only the layout behind the colon counts. */
const keyboardOf = ({ keyboard, keyboards }: IsoDefaults) => {
  const layout = keyboard.split(":")[1];
  return (keyboards.find((k) => k.id === keyboard) ?? keyboards.find((k) => layout && k.id.endsWith(":" + layout)))?.id ?? "";
};

const kept: Record<string, unknown> = {};
function useKept<T>(name: string, initial: T) {
  const [value, setValue] = useState<T>(() => (name in kept ? (kept[name] as T) : initial));
  useEffect(() => {
    kept[name] = value;
  }, [name, value]);
  return [value, setValue] as const;
}

export function Maker({ embedded }: { embedded?: boolean }) {
  const { state, run, media, setMedia, runMedia, lookForUpdate, update } = useStore();
  const [view, setView] = useKept<View>("view", state.copiedOs ? "locked" : "welcome");
  const [way, setWay] = useKept<"usb" | "iso">("way", "usb");
  const [drivers, setDrivers] = useKept("drivers", true);
  const [source, setSource] = useKept<IsoInfo | null>("source", null);
  const [reading, setReading] = useState(false);
  const [checking, setChecking] = useState("");
  const [problem, setProblem] = useState("");
  const [guide, setGuide] = useState(false);
  const [defaults, setDefaults] = useKept<IsoDefaults | null>("defaults", null);
  const [own, setOwn] = useKept<IsoChoices>("own", { userName: "RASPBERRY X", pcName: "RASPBERRY-X", timeZone: "", keyboard: "", keep: KEPT_APPS, removeEdge: true, browser: "", launcher: true, files: "", windows: {} });
  const [filesMb, setFilesMb] = useKept("filesMb", 0);
  const [filesProblem, setFilesProblem] = useState("");
  const change = (part: Partial<IsoChoices>) => setOwn((o) => ({ ...o, ...part }));
  const isOff = (key: string) => own.windows[key] === false;
  const problems = nameProblems(own.userName, own.pcName);
  // The ISO that was made with the choices of now. A change needs a new one.
  const choices = JSON.stringify([source?.path, drivers, own]);
  const [started, setStarted] = useKept("started", "");
  const [built, setBuilt] = useKept("built", "");
  const made = built === choices;
  const page = useRef<HTMLElement>(null);
  const { job, step, result } = media;
  const busy = job !== null;
  // "Flash a USB stick from an existing ISO" can take another one than the ISO that was just made.
  const [oldIso, setOldIso] = useKept("oldIso", "");
  const withStick = view === "stick" || view === "flash";
  const flash = useFlash(withStick, view === "stick" ? oldIso : media.iso);

  useEffect(() => {
    if (embedded) return;
    void windowReady();
    lookForUpdate().catch(() => undefined);
  }, [embedded, lookForUpdate]);
  useEffect(() => {
    page.current?.closest(".content")?.scrollTo(0, 0);
  }, [view, job, made]);
  useEffect(() => {
    if (result?.job !== "iso") return;
    setBuilt(result.ok ? started : "");
    // With a stick, the finished ISO is shown only in the step Flash USB (user decision).
    if (result.ok && way === "usb") setView((v) => (v === "create" ? "flash" : v));
  }, [result, started, way, setBuilt, setView]);

  useEffect(() => onIsoCheck((name) => { setChecking(name); setGuide(false); }), []);

  const pick = async () => {
    setReading(true);
    setProblem("");
    try {
      const info = await pickIso();
      if (!info.ok) setProblem(info.message || "The ISO could not be read.");
      if (!info.ok || info.path) setSource(info.ok ? info : null);
    } catch (e) {
      setProblem(errorText(e));
    }
    setChecking("");
    setReading(false);
  };

  // Takes a finished download by itself. A file is tried only once, so a wrong one does not come back.
  const [tried, setTried] = useKept<string[]>("tried", []);
  const waiting = view === "windows" && !source && !reading;
  useEffect(() => {
    if (!waiting) return;
    let timer = 0;
    let open = true;
    const look = async () => {
      const info = await findIso(tried).catch(() => null);
      if (!open) return;
      if (!info?.id) {
        timer = window.setTimeout(() => void look(), 3000);
        return;
      }
      setChecking("");
      setGuide(false);
      setProblem(info.ok ? "" : `The app found an ISO in your Downloads folder, but it does not fit. ${info.message ?? ""}`);
      if (info.ok) setSource(info);
      setTried([...tried, info.id]);
    };
    void look();
    return () => {
      open = false;
      window.clearTimeout(timer);
      setChecking("");
    };
  }, [waiting, tried, setSource, setTried]);

  // The time zone and the keyboard of this PC are chosen from the start.
  useEffect(() => {
    if (view === "welcome" || view === "here" || view === "locked" || view === "stick" || defaults) return;
    isoDefaults()
      .then((d) => {
        setDefaults(d);
        setOwn((o) => ({ ...o, timeZone: d.zones.some((z) => z.id === d.timeZone) ? d.timeZone : "UTC", keyboard: keyboardOf(d) }));
      })
      .catch((e) => setProblem(errorText(e)));
  }, [view, defaults, setDefaults, setOwn]);

  const addFiles = async () => {
    setFilesProblem("");
    try {
      const picked = await pickFiles();
      if (!picked.ok) setFilesProblem(picked.message || "The folder could not be read.");
      else if (picked.path) {
        change({ files: picked.path });
        setFilesMb(picked.sizeMb ?? 0);
      }
    } catch (e) {
      setFilesProblem(errorText(e));
    }
  };

  const keeps = (id: string) => own.keep.includes(id);
  const gone = (source?.apps ?? []).filter((a) => !a.here);
  const counted = countApps(source?.apps ?? [], own);
  const browserName = defaults?.browsers.find((b) => b.id === own.browser)?.name;

  // Without a stick, the ISO is the last step.
  const STEPS = way === "usb" ? ALL_STEPS : ALL_STEPS.slice(0, -1);
  const at = STEPS.findIndex(([id]) => id === view);
  // The step Create has nothing to show when the ISO is ready for the stick.
  const skip = made && way === "usb";
  const back = () => setView(view === "flash" ? "apps" : at > 0 ? STEPS[at - 1][0] : "welcome");
  const need = source ? Math.ceil(source.sizeGb * 2 + 2 + (own.files ? (filesMb * 3) / 1024 : 0)) : 0;

  // The steps have their Back button at the bottom, next to Continue.
  const head = (title: string) => (
    <div className="maker-head">
      {at < 0 && view !== "stick" && (
        <button type="button" className="btn btn-secondary btn-square" aria-label="Back" title="Back" disabled={busy} onClick={back}>
          <Icon name="chevron" size={18} className="maker-back" />
        </button>
      )}
      <h1>{title}</h1>
    </div>
  );

  let body: ReactNode;
  if (view === "locked") {
    // The tweak app of the ISO was copied to another Windows. The ISO maker itself never shows this.
    body = (
      <div className="maker-locked" role="alert">
        <Logo />
        <span className="maker-tile">
          <Icon name="lock" size={30} />
        </span>
        <h1>Raspberry X is not set up on this PC</h1>
        <p>This is a copied app folder, so the tweaks stay locked. Open RaspberryX-Manager.exe from our releases page to install Raspberry X on this PC. An ISO can be made here.</p>
        <button type="button" className="btn btn-primary btn-lg" onClick={() => setView("welcome")}>
          <Icon name="box" size={18} /> Create an ISO
        </button>
      </div>
    );
  } else if (view === "welcome") {
    body = (
      <>
        {!embedded && (
          <header className="maker-welcome">
            <div>
              <Logo />
              <p>Tweaks for gaming, and all Windows settings in one app.</p>
              <div className="maker-versions">
                <span className="maker-version">Version {state.version}</span>
                {state.windowsName && (
                  <span className="maker-version" title="The Windows on this PC">
                    {state.windowsName}
                  </span>
                )}
              </div>
            </div>
            <button type="button" className="btn btn-secondary btn-lg" title="Keeps your Windows, files and programs" disabled={!state.elevated} onClick={() => setView("here")}>
              <Icon name="monitor" size={18} /> Install on this PC
            </button>
          </header>
        )}
        <UpdateNotice />
        {!state.elevated && (
          <div className="notice" role="alert">
            <span>Raspberry X Manager needs administrator rights. Close it, open it again and choose Yes.</span>
          </div>
        )}
        <Card>
          <div className="maker-os">
            <OsLogo />
            <Row
              title="Reinstall Windows with Raspberry X OS"
              badge={!embedded && <span className="chip chip-ok">Recommended</span>}
              text="Raspberry X works best on a fresh Windows. You need a USB stick, and the drive you choose is erased."
            >
              <button type="button" className="btn btn-primary btn-lg" disabled={!state.elevated} onClick={() => setView("windows")}>
                <Icon name="box" size={18} /> Create an ISO
              </button>
            </Row>
          </div>
        </Card>
        <Card
          title="How a reinstall works"
          actions={
            <button type="button" className="btn btn-secondary btn-sm" title="raspberryx.net/docs" onClick={() => void run(() => openLink("docs"))}>
              <Icon name="file" size={15} /> Read the docs
            </button>
          }
        >
          <Flow rows={HAPPENS} />
          <p className="maker-warn">
            <Icon name="info" size={18} />
            <span>
              <strong>Back up your files first.</strong> Windows Setup deletes everything on the drive you choose.
            </span>
          </p>
        </Card>
        <div className="maker-links">
          <button type="button" className="maker-link" disabled={!state.elevated} onClick={() => { setMedia({ result: null }); setOldIso(oldIso || media.iso); setView("stick"); }}>
            <Icon name="usb" size={16} />
            Flash a USB stick from an existing ISO
          </button>
          {/* In the full app these are on the About page. */}
          {!embedded && <TermsLink className="maker-link" icon={<Icon name="file" size={16} />} />}
          {!embedded && <span className="maker-icons">
            <button type="button" className="icon-btn" aria-label="Website" title="raspberryx.net" onClick={() => void run(() => openLink("website"))}>
              <Mark height={18} />
            </button>
            <button type="button" className="icon-btn" aria-label="GitHub" title="GitHub" onClick={() => void run(() => openLink("releases"))}>
              <Icon name="github" size={20} />
            </button>
            <button type="button" className="icon-btn" aria-label="Discord and help" title="Discord and help" onClick={() => void run(() => openLink("discord"))}>
              <Icon name="discord" size={21} />
            </button>
          </span>}
        </div>
      </>
    );
  } else if (view === "stick") {
    body = (
      <>
        {head("Flash USB")}
        {job !== "usb" && !flash.done && <MadeIso iso={flash.iso} onPick={setOldIso} />}
        <FlashCard flash={flash} />
        {flash.done && <Install way="usb" />}
      </>
    );
  } else {
    body = (
      <>
        {head("Create a Raspberry X OS ISO")}
        <Steps labels={STEPS.map(([, label]) => label)} at={(view === "create" && way === "iso" && made && job !== "iso") || (view === "flash" && flash.done) ? STEPS.length : at} />
        {view === "windows" && (
          <>
            <Card title="Windows ISO">
              {checking ? (
                <Checking title="Checking the ISO…" text={checking} />
              ) : source ? (
                <Row title={source.name} text={`Build ${source.build} · ${source.language} · ${source.sizeGb} GB`}>
                  <span className="maker-badge">
                    <Icon name="check" size={13} /> Ready
                  </span>
                  <button type="button" className="btn btn-secondary btn-square" aria-label="Choose another ISO" title="Choose another ISO" disabled={reading} onClick={() => void pick()}>
                    <Icon name="folder" />
                  </button>
                </Row>
              ) : (
                <div className="maker-get">
                  <button type="button" className="btn btn-primary" onClick={() => setGuide(true)}>
                    <Icon name="download" size={16} /> Get it from Microsoft
                  </button>
                  <button type="button" className="btn btn-secondary" disabled={reading} aria-busy={reading} onClick={() => void pick()}>
                    {reading ? <span className="spinner" /> : <Icon name="folder" size={16} />} Choose an ISO file
                  </button>
                </div>
              )}
              {!source && !checking && <p className="maker-hint card-end">A Windows 11 ISO in your Downloads folder is found by itself. If not, choose the file yourself.</p>}
              {problem && <p className="setup-error wrap card-end">{problem}</p>}
            </Card>
            <Card title="Raspberry X version">
              <Row title={`Raspberry X ${state.version}`} text={update?.updateAvailable && update.latest ? `${updateTitle(update, state.version)}. Go back to update first.` : update?.checked && update.ok ? "This is the newest version. It is added to your ISO." : "This version is added to your ISO."} />
            </Card>
          </>
        )}
        {view === "setup" && (
          <>
            <Card title="What do you want to create?">
              <Radio
                name="What do you want to create?"
                value={way}
                onChange={setWay}
                options={[
                  { value: "usb", label: "USB stick", badge: "Recommended", text: "Works on every PC. The stick needs 16 GB or more." },
                  { value: "iso", label: "Only the ISO file", text: "For a virtual machine or your own USB tool." },
                ]}
              />
            </Card>
            <Card>
              <Row title="Network drivers of this PC" text="Adds the Wi-Fi and Ethernet drivers. Turn this off if the ISO is for another PC or a virtual machine.">
                <Toggle label="Network drivers of this PC" checked={drivers} onChange={setDrivers} />
              </Row>
            </Card>
            <Card title="Before you install">
              <Row title="Your files" text="Copy photos, documents and game saves to another drive or the cloud." />
              <Row title="BitLocker" text="If a drive is encrypted, save its recovery key. You find it in your Microsoft account." />
              <Row title="Windows 11 Pro" text="Raspberry X OS is always Pro. You need your own Pro license: a Home license does not activate it." />
              <Row title="Do not share the ISO" text="Windows belongs to Microsoft. Everyone can create their own ISO." />
            </Card>
          </>
        )}
        {view === "pc" && (
          <>
            <Card title="Names">
              <Row title="Your name" text={problems.user ? <span className="setup-error">{problems.user}</span> : "The name of your Windows account. It has no password, you can add one later."}>
                <input className="text-field" aria-label="Your name" aria-invalid={Boolean(problems.user)} value={own.userName} maxLength={20} spellCheck={false} onChange={(e) => change({ userName: e.target.value })} />
              </Row>
              <Row title="PC name" text={problems.pc ? <span className="setup-error">{problems.pc}</span> : "Other devices in your network see this name."}>
                <input className="text-field" aria-label="PC name" aria-invalid={Boolean(problems.pc)} value={own.pcName} maxLength={15} spellCheck={false} onChange={(e) => change({ pcName: e.target.value })} />
              </Row>
            </Card>
            <Card title="Time and keyboard">
              <Row title="Time zone" text="Taken from this PC.">
                <Select label="Time zone" className="maker-select" value={own.timeZone} options={(defaults?.zones ?? []).map((z) => ({ value: z.id, label: z.name }))} onChange={(timeZone) => change({ timeZone })} />
              </Row>
              <Row title="Keyboard" text="Taken from this PC. You can add more later.">
                <Select label="Keyboard" className="maker-select" value={own.keyboard} options={[{ value: "", label: "Same as the Windows language" }, ...(defaults?.keyboards ?? []).map((k) => ({ value: k.id, label: k.name }))]} onChange={(keyboard) => change({ keyboard })} />
              </Row>
            </Card>
            <Card title="Your own files">
              <Row title={own.files ? (own.files.split("\\").pop() ?? "") : "Add a folder"} text={own.files ? `${filesMb < 1024 ? `${filesMb} MB` : `${(filesMb / 1024).toFixed(1)} GB`} · ${own.files}` : "For example installers, settings or pictures. It is on the desktop after the install. Up to 4 GB."}>
                {own.files && (
                  <button type="button" className="btn btn-ghost" onClick={() => change({ files: "" })}>
                    Remove
                  </button>
                )}
                <button type="button" className="btn btn-secondary" onClick={() => void addFiles()}>
                  <Icon name="folder" size={16} /> {own.files ? "Change" : "Choose a folder"}
                </button>
              </Row>
              {own.files && <p className="maker-hint card-end">Everyone who gets this ISO can open these files. Leave out passwords and private files if you share it.</p>}
              {filesProblem && <p className="setup-error wrap card-end">{filesProblem}</p>}
            </Card>
          </>
        )}
        {view === "settings" && (
          <>
            <p className="maker-hint maker-lead">These settings are applied in the first setup. You can change them later in the app.</p>
            <SettingsChoices windows={own.windows} onChange={(windows) => setOwn((o) => ({ ...o, windows }))} />
          </>
        )}
        {view === "apps" && (
          <>
            <AppChoices apps={source?.apps ?? []} browsers={defaults?.browsers ?? []} own={own} change={change} hint="Tick an app to keep it. The others are removed while Windows installs." />
            {gone.length > 0 && (
              <Card title={`Already gone (${gone.length})`}>
                <p className="maker-hint">These apps are not in this Windows. If Windows brings one back later, Raspberry X removes it when you apply a profile.</p>
                <p className="maker-gone">{gone.map((a) => appName(a.id)).sort().map((n) => <span key={n}>{n}</span>)}</p>
              </Card>
            )}
          </>
        )}
        {view === "create" && job === "iso" && <BuildSteps step={step} drivers={drivers} />}
        {view === "create" && job !== "iso" && made && (
          <>
            <ReadyIso iso={media.iso} label="Open folder" onFolder={() => void run(showIso)} />
            {way === "iso" && <Install way="iso" />}
          </>
        )}
        {view === "flash" && (
          <>
            {job !== "usb" && !flash.done && <ReadyIso iso={media.iso} label="Open folder" onFolder={() => void run(showIso)} />}
            <FlashCard flash={flash} />
            {flash.done && <Install way="usb" />}
          </>
        )}
        {view === "create" && job !== "iso" && !made && (
          <>
            {result?.job === "iso" && !result.ok && (
              <div className="notice" role="alert">
                <span>{result.text}</span>
              </div>
            )}
            <p className="maker-hint maker-lead">Check your choices. This PC and your original ISO stay unchanged. You need {need} GB of free space.</p>
            <Summary
              title="Windows"
              onChange={() => setView("windows")}
              rows={[
                ["Windows ISO", source ? `${source.name}, build ${source.build}` : "", source?.path],
                ["Language", source?.language ?? ""],
                ["Raspberry X", `Version ${state.version}`],
              ]}
            />
            <Summary
              title="Setup"
              onChange={() => setView("setup")}
              rows={[
                ["Make", way === "usb" ? "USB stick" : "Only the ISO file"],
                ["Network drivers", drivers ? "Wi-Fi and Ethernet drivers of this PC" : "None"],
                ["Windows Setup", "Skips the pages for the Microsoft account, privacy and ads"],
              ]}
            />
            <Summary
              title="Your PC"
              onChange={() => setView("pc")}
              rows={[
                ["Your name", own.userName.trim()],
                ["PC name", own.pcName.trim()],
                ["Time zone", defaults?.zones.find((z) => z.id === own.timeZone)?.name ?? "UTC"],
                ["Keyboard", defaults?.keyboards.find((k) => k.id === own.keyboard)?.name ?? "Same as the Windows language"],
                ["Your own files", own.files ? `${own.files.split("\\").pop()} on the desktop` : "None"],
              ]}
            />
            <Summary
              title="Settings"
              onChange={() => setView("settings")}
              rows={[
                ["Microsoft Defender", isOff("win|defender") ? "Off" : "On", "", isOff("win|defender") ? RISK.defender : ""],
                ["Processor protections", isOff("win|processorProtection") ? "Off" : "On", "", isOff("win|processorProtection") ? RISK.processor : ""],
                ["Memory integrity", MEMORY[String(own.windows["win|memoryIntegrity"] ?? "")] ?? "Windows decides", "", isOff("win|memoryIntegrity") ? RISK.memory : ""],
                ["Windows updates", own.windows["win|windowsUpdates"] === "off" ? "Off" : own.windows["win|windowsUpdates"] === "manual" ? "Only by me" : "Automatic", "", own.windows["win|windowsUpdates"] === "off" ? RISK.updates : ""],
                ["Drivers", isOff("win|driverUpdates") ? "I install them myself" : "From Windows Update"],
              ]}
            />
            <Summary
              title="Apps"
              onChange={() => setView("apps")}
              rows={[
                ["Apps to keep", `${counted.stay} of ${counted.total}`],
                ["Microsoft Edge", own.removeEdge ? "Removed" : "Stays"],
                ["Microsoft Store", keeps(STORE) ? "Stays" : "Removed"],
                ["Browser", browserName ? `${browserName} is installed` : "None"],
                ["RX Launcher", own.launcher ? "Is installed" : "Not installed"],
              ]}
            />
          </>
        )}
      </>
    );
  }

  const hint = view === "windows" && !source && !reading ? "Get a Windows ISO to continue" : view === "pc" && (problems.user || problems.pc) ? "Change the name to continue" : busy ? "Keep the app open until it is finished" : withStick && !flash.done && !flash.iso ? "Choose the ISO to continue" : withStick && !flash.done && !flash.stick ? (flash.sticks?.length ? "Choose a USB stick to continue" : "Plug in a USB stick to continue") : "";
  const foot = (at >= 0 || view === "stick") && (
    <footer className="maker-foot">
      <span role="status">{hint}</span>
      <button type="button" className="btn btn-secondary" disabled={busy} onClick={back}>
        Back
      </button>
      {(view === "create" && job === "iso") || job === "usb" ? (
        <StopButton label="Cancel" />
      ) : view === "create" && !made ? (
        <button
          type="button"
          className="btn btn-primary"
          disabled={!source || busy || !state.elevated}
          onClick={() => {
            setStarted(choices);
            void runMedia("iso", () => makeIso(source?.path ?? "", drivers, { ...own, userName: own.userName.trim(), pcName: own.pcName.trim() }));
          }}
        >
          <Icon name="box" size={16} /> Create ISO
        </button>
      ) : withStick || (view === "create" && way === "iso") ? (
        <>
          {/* The stick can also be made later, so Finish is always there after a new ISO. */}
          {(view !== "stick" || flash.done) && (
            <button type="button" className={`btn ${withStick && !flash.done ? "btn-secondary" : "btn-primary"}`} disabled={busy} onClick={() => (inTauri ? void getCurrentWindow().close() : setView("welcome"))}>
              Finish
            </button>
          )}
          {withStick && !flash.done && (
            <button type="button" className="btn btn-primary" disabled={!flash.ready} onClick={() => flash.setAsking(true)}>
              <Icon name="usb" size={16} /> Flash USB
            </button>
          )}
        </>
      ) : (
        <button type="button" className="btn btn-primary" disabled={!source || reading || (view === "pc" && Boolean(problems.user || problems.pc))} onClick={() => setView(view === "apps" && skip ? "flash" : STEPS[at + 1][0])}>
          Continue <Icon name="arrow" size={16} />
        </button>
      )}
    </footer>
  );
  const tutorial = guide && <IsoGuide onClose={() => setGuide(false)} />;
  if (embedded) {
    return (
      <>
        <section className="maker-inside" ref={page} key={view}>
          {body}
          {foot}
        </section>
        {tutorial}
      </>
    );
  }
  if (view === "here") return <ThisPc onBack={() => setView("welcome")} />;
  return (
    <div className="window maker">
      <TitleBar />
      <div className="content">
        <main className={`maker-page${view === "welcome" ? " is-start" : ""}`} ref={page} key={view}>
          {body}
        </main>
      </div>
      {foot}
      {tutorial}
    </div>
  );
}

/** One part of the overview before the ISO is made: name, choice, small text and a warning. */
function Summary({ title, rows, onChange }: { title: string; rows: [name: string, value: string, small?: string, risk?: string][]; onChange: () => void }) {
  return (
    <Card
      title={title}
      actions={
        <button type="button" className="btn btn-secondary btn-sm" aria-label={`Change ${title}`} onClick={onChange}>
          Change
        </button>
      }
    >
      <dl className="maker-sum">
        {rows.map(([name, value, small, risk]) => (
          <div key={name}>
            <dt>{name}</dt>
            <dd>
              {value}
              {small && <small>{small}</small>}
              {risk && (
                <small className="maker-risk">
                  <Icon name="alert" size={14} /> {risk}
                </small>
              )}
            </dd>
          </div>
        ))}
      </dl>
    </Card>
  );
}

/** What to do with the finished stick or ISO. */
function Install({ way }: { way: "usb" | "iso" }) {
  return (
    <Card title="Install it">
      <Flow
        rows={
          way === "usb"
            ? [
                ["restart", "Restart", "Leave the stick in and restart the PC. For another PC, plug it in there first."],
                ["keyboard", "Boot menu", "Press F12, F11, F8 or Esc again and again right after it turns on. Choose the stick."],
                ["install", "Windows Setup", "Choose the drive for Windows. Everything on it is deleted."],
              ]
            : [
                ["box", "Use the ISO", "Put it in the DVD drive of a virtual machine, or write it to a stick with your own USB tool."],
                ["keyboard", "Start from it", "Press a key when it asks. If your USB tool offers its own Windows settings, leave them off."],
                ["install", "Windows Setup", "Choose the drive for Windows. Everything on it is deleted."],
              ]
        }
      />
    </Card>
  );
}
