// First start of Raspberry X OS: welcome, updates, choices, apply. Covers the whole screen until it is finished.
import { useEffect, useRef, useState } from "react";
import games from "./assets/games.webp";
import { applyProfile, finishAppUpdate, installApp, restartPc, saveSetupStep, setFocusMode, windowReady } from "./api";
import { GetReady } from "./getready";
import { PROFILE_ORDER, profileBullets, profileShort } from "./profiles";
import { ProtectionReminder, SecurityStep } from "./security";
import { errorText, useStore } from "./store";
import { TermsLink } from "./terms";
import type { ProfileKey } from "./types";
import { HAS_NEWS, NewsList } from "./update";
import { Icon, Loading, OsLogo, ProfileIcon, Steps, TitleBar } from "./ui";

type Step = "update" | "welcome" | "ready" | "profile" | "security" | "applying" | "done" | "error";
const STEPS = ["Get ready", "Profile", "Windows Security", "Apply"];

/** `afterUpdate`: a new version of the app. Windows updates come first, then its new tweaks. The profile and all choices stay. */
export function Setup({ onEnter, afterUpdate = false }: { onEnter: () => void; afterUpdate?: boolean }) {
  const { state, setState, refresh, reloadOptions, run, notify } = useStore();
  // After a restart the setup goes on where it was. An apply that was cut off waits for a click, so it can never restart in a loop.
  const [saved] = useState(afterUpdate ? null : state.setupStep);
  const cutOff = saved?.step === "applying";
  const [step, setStep] = useState<Step>(state.setupResume > 0 ? "ready" : afterUpdate ? "update" : cutOff || (saved?.step === "security" && !state.elevated) ? "profile" : (saved?.step ?? (state.ownPc ? "ready" : "welcome")));
  const [chosen, setChosen] = useState<ProfileKey | null>(saved?.profile ?? null);
  // The last two steps are only open after the terms were accepted.
  const [accepted, setAccepted] = useState(cutOff || saved?.step === "security");
  const [error, setError] = useState("");
  const [restarting, setRestarting] = useState(false);
  /** Name of the app from the ISO steps (browser, RX Launcher) that is installed now, and the ones that did not work. */
  const [installing, setInstalling] = useState("");
  const [failed, setFailed] = useState<string[]>([]);
  const [slow, setSlow] = useState(false);
  const skipInstall = useRef<() => void>(() => undefined);

  // Only the setup itself covers the screen. The desktop comes back after Apply.
  useEffect(() => {
    // A PC that was in use before is not covered: the user can close the setup and go on later.
    if (afterUpdate || state.ownPc) return void windowReady();
    void setFocusMode(true).catch(() => undefined).then(windowReady);
    return () => void setFocusMode(false).catch(() => undefined);
  }, [afterUpdate, state.ownPc]);

  const updatesOff = state.config.windows["win|windowsUpdates"] === "off";
  const newTweaks = state.newTweaks;
  /** The app has no new tweaks, or they come later. */
  const enter = (text?: string) => {
    if (!newTweaks) {
      setState({ appUpdated: false });
      void finishAppUpdate().catch(() => undefined);
    }
    if (text) notify({ kind: "ok", text });
    onEnter();
  };
  const afterWindowsUpdates = () => {
    if (!afterUpdate) return setStep("profile");
    if (newTweaks) return setStep("security");
    enter(`Raspberry X Manager is updated to version ${state.version}.`);
  };

  const recommended = state.plan?.RecommendedProfile ?? null;
  const profile = afterUpdate ? state.appliedProfile : (chosen ?? recommended);
  const plan = state.plan;

  useEffect(() => {
    if (!afterUpdate && step !== "done" && step !== "error") void saveSetupStep(step, step === "ready" || step === "welcome" ? chosen : profile).catch(() => undefined);
  }, [afterUpdate, step, chosen, profile]);

  const apply = async () => {
    if (!profile || !plan) return;
    setStep("applying");
    try {
      // After an update, changes that were made in Windows are kept too.
      const { removeEdge, disabled, windows } = afterUpdate ? await reloadOptions().catch(() => state.config) : state.config;
      const result = await applyProfile(profile, removeEdge, disabled, windows, afterUpdate);
      if (!result.ok || !result.result) throw new Error(result.message || "The tweaker did not finish. The log folder has more details.");
      setState({ setupDone: true, newTweaks: false, appUpdated: false, appliedProfile: profile, appliedAt: result.result.Timestamp });
      for (const app of afterUpdate ? [] : (state.setupApps ?? [])) {
        // Without these apps the PC still works, so a problem here does not stop the setup.
        setInstalling(app.name);
        setSlow(false);
        // "Continue without it" ends only the waiting. Windows goes on with the install.
        const skipped = new Promise<null>((done) => (skipInstall.current = () => done(null)));
        const timer = setTimeout(() => setSlow(true), 90_000);
        const installed = await Promise.race([installApp(app.id).then((r) => r.ok, () => false), skipped]);
        clearTimeout(timer);
        if (installed === false) setFailed((list) => [...list, app.name]);
      }
      setInstalling("");
      await setFocusMode(false).catch(() => undefined);
      setStep("done");
      void refresh().catch(() => undefined);
      void reloadOptions().catch(() => undefined);
    } catch (e) {
      setError(errorText(e));
      setStep("error");
    }
  };

  if (step === "welcome") {
    return (
      <div className="window welcome">
        <div className="welcome-art" aria-hidden="true">
          <img src={games} alt="" draggable={false} />
        </div>
        <TitleBar setup={!state.ownPc} />
        <main className="welcome-body">
          <h1>
            <span className="welcome-to">Welcome to</span>
            <OsLogo className="welcome-word" />
          </h1>
          <p className="welcome-lead">
            Set up Windows for gaming.
            <br />
            You can change every setting later in the app.
          </p>
          <div className="welcome-actions">
            <button type="button" className="btn btn-primary btn-xl" autoFocus onClick={() => setStep("ready")}>
              Set up this PC <Icon name="arrow" size={18} />
            </button>
          </div>
        </main>
      </div>
    );
  }

  const at = step === "ready" ? 0 : step === "profile" ? 1 : step === "security" ? 2 : 3;
  const hw = state.plan?.Hardware;
  return (
    <div className="window">
      <TitleBar setup={!afterUpdate && !state.ownPc && step !== "done"} locked={step === "applying"}>
        <OsLogo className="setup-word" />
      </TitleBar>
      <div className="setup-body">
        {!afterUpdate && step !== "done" && step !== "error" && (
          <Steps labels={STEPS} at={at} />
        )}

        {step === "update" && (
          <section className="setup-state is-wide">
            <span className="done-mark">
              <Icon name="check" size={26} />
            </span>
            <h1>Raspberry X Manager is updated</h1>
            {HAS_NEWS && (
              <div className="news-card">
                <h2>What&apos;s new</h2>
                <div className="news-scroll" tabIndex={0} role="region" aria-label="What's new">
                  <NewsList />
                </div>
              </div>
            )}
            <p className="setup-lead">
              Version {state.version} is installed. {updatesOff ? "One step is left" : "Windows updates come next, and the PC may restart for them"}
              {newTweaks ? `${updatesOff ? ":" : ". Then"} the new tweaks are applied. Your ${profile && profileShort(profile)} profile, your choices, apps, power plan and wallpaper stay.` : "."}
              {newTweaks && (
                <>
                  <br />
                  Windows settings that this app has no switch for can go back to the Raspberry X values.
                </>
              )}
            </p>
            {!state.elevated && <p className="setup-error">Administrator rights are missing. Close Raspberry X Manager, open it again and accept the Windows prompt.</p>}
            <div className="center-actions">
              <button type="button" className="btn btn-primary btn-lg" disabled={(newTweaks && !plan) || !state.elevated} onClick={() => setStep(updatesOff ? "security" : "ready")}>
                Finish the update <Icon name="arrow" />
              </button>
              <button type="button" className="btn btn-secondary btn-lg" onClick={() => enter()}>
                Later
              </button>
            </div>
          </section>
        )}

        {step === "ready" && <GetReady afterUpdate={afterUpdate} onLater={onEnter} onDone={afterWindowsUpdates} />}

        {step === "profile" && (
          <section className="setup-step">
            <h1>Choose a profile</h1>
            {hw ? (
              <p className="setup-lead">
                {hw.CPUName} · {hw.RAMGB} GB RAM · {hw.GPUName} · {hw.DiskClass}
              </p>
            ) : (
              <Loading text="Checking your hardware…" />
            )}
            <div className="profile-grid" role="radiogroup" aria-label="Profiles">
              {PROFILE_ORDER.map((key) => (
                <button key={key} type="button" role="radio" aria-checked={key === profile} className={`profile-card is-choice ${key === profile ? "is-selected" : ""}`} onClick={() => setChosen(key)}>
                  <ProfileIcon profile={key} />
                  <span className="profile-card-top">
                    <strong>{profileShort(key)}</strong>
                    {key === recommended && <span className="chip chip-accent">Best for this PC</span>}
                  </span>
                  <ul className="profile-points">
                    {profileBullets(key).map((line) => (
                      <li key={line}>{line}</li>
                    ))}
                  </ul>
                </button>
              ))}
            </div>
            {plan && (
              <p className="setup-note">
                Applying changes Windows settings, clears the Start pins, sets the Raspberry X wallpaper{state.config.windows["win|printing"] === true ? "" : ", turns printing off"} and removes {state.ownPc ? "the apps you did not keep" : `${plan.AppList.length} optional apps`}{state.config.removeEdge ? " and Microsoft Edge" : ""}, if they are still there. Settings and Paint stay. {state.setupApps?.length ? `${state.setupApps.map((a) => a.name).join(" and ")} ${state.setupApps.length > 1 ? "are" : "is"} installed for you.` : "You can install a browser under Apps."}
              </p>
            )}
            {cutOff && <p className="setup-note">The PC restarted before the tweaks were finished. Your choices are still here, click Continue & apply.</p>}
            {!state.elevated && <p className="setup-error">Administrator rights are missing. {state.ownPc ? "Close the app, open it again" : "Restart the PC"} and accept the Windows prompt.</p>}
            <div className="accept">
              <input id="accept" type="checkbox" checked={accepted} onChange={(e) => setAccepted(e.target.checked)} />
              <span>
                <label htmlFor="accept">I have read and accept the</label> <TermsLink />, including the disclaimer of warranty and limitation of liability. I use Raspberry X Manager at my own risk.
              </span>
            </div>
            <div className="setup-actions">
              <button type="button" className="btn btn-ghost btn-lg" onClick={() => setStep("welcome")}>
                Back
              </button>
              <button type="button" className="btn btn-primary btn-lg" title={accepted ? undefined : "Accept the terms first"} disabled={!plan || !profile || !state.elevated || !accepted} onClick={() => setStep("security")}>
                Continue & apply <Icon name="arrow" />
              </button>
            </div>
          </section>
        )}

        {/* After a restart the hardware check can still run. The step applies by itself, so it needs the plan. */}
        {step === "security" && (!plan || !profile) && (
          <section className="setup-state" aria-live="polite">
            <span className="spinner spinner-lg" />
            <h1>Checking your hardware</h1>
          </section>
        )}
        {step === "security" && plan && profile && <SecurityStep onOff={() => void apply()} onBack={() => setStep(afterUpdate ? "update" : "profile")} />}

        {step === "applying" && (
          <section className="setup-state" aria-live="polite">
            <span className="spinner spinner-lg" />
            <h1>{installing ? `Installing ${installing}` : afterUpdate ? "Finishing the update" : "Setting up your PC"}</h1>
            <p className="setup-lead">This can take a few minutes. Keep your PC on.</p>
            {installing && slow && (
              <div className="center-actions">
                <button type="button" className="btn btn-secondary btn-lg" onClick={() => skipInstall.current()}>
                  Continue without it
                </button>
              </div>
            )}
          </section>
        )}

        {step === "done" && (
          <section className="setup-state">
            <span className="done-mark">
              <Icon name="check" size={26} />
            </span>
            <h1>{afterUpdate ? "The update is finished" : "Your PC is ready"}</h1>
            <p className="setup-lead">{afterUpdate ? "Restart your PC to finish the update." : "Restart your PC to apply all tweaks."}</p>
            {failed.length > 0 && <p className="setup-error wrap">Could not be installed: {failed.join(", ")}. You can try again later under Apps &gt; Get apps.</p>}
            <ProtectionReminder />
            <div className="center-actions">
              <button
                type="button"
                className="btn btn-primary btn-lg"
                disabled={restarting}
                onClick={() => {
                  setRestarting(true);
                  void run(() => restartPc(true)).then((started) => setRestarting(started));
                }}
              >
                <Icon name="restart" /> {restarting ? "Restarting in 10 seconds…" : "Restart now"}
              </button>
              <button type="button" className="btn btn-secondary btn-lg" onClick={onEnter}>
                Open Raspberry X Manager
              </button>
            </div>
          </section>
        )}

        {step === "error" && (
          <section className="setup-state">
            <span className="error-mark">
              <Icon name="alert" size={24} />
            </span>
            <h1>{afterUpdate ? "The update did not finish" : "Setup did not finish"}</h1>
            <p className="setup-error wrap">{error}</p>
            <ProtectionReminder />
            <div className="center-actions">
              <button type="button" className="btn btn-primary btn-lg" onClick={() => setStep(afterUpdate ? "update" : "profile")}>
                {afterUpdate ? "Try again" : "Back to setup"}
              </button>
              <button type="button" className="btn btn-secondary btn-lg" onClick={onEnter}>
                Open Raspberry X Manager
              </button>
            </div>
          </section>
        )}
      </div>
    </div>
  );
}
