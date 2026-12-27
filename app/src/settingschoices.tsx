// The questions about protection and updates. The ISO steps and "Install on this PC" ask the same (user decision).
import { Card, Radio } from "./ui";

type Windows = Record<string, boolean | string>;

/** What the user gives up. The step and the overview show the same words. */
export const RISK = {
  defender: "The PC has no virus protection until you install another antivirus. In the first setup you also turn off Tamper Protection yourself.",
  processor: "Old processors can get a little faster, but harmful programs can read passwords from memory more easily.",
  memory: "Can give some FPS on older PCs. The PC is easier to attack, and games with anti-cheat, such as FACEIT, may not start.",
  updates: "No security fixes and no drivers from Windows, and the Microsoft Store can stop working.",
};
export const MEMORY: Record<string, string> = { true: "On", false: "Off" };

export function SettingsChoices({ windows, onChange }: { windows: Windows; onChange: (windows: Windows) => void }) {
  /** Only what is different from the default is saved. */
  const setOption = (key: string, value?: boolean | string) => {
    const next = { ...windows };
    if (value === undefined) delete next[key];
    else next[key] = value;
    onChange(next);
  };
  const isOff = (key: string) => windows[key] === false;
  return (
    <>
      <Card title="Microsoft Defender">
        <Radio
          name="Microsoft Defender"
          value={isOff("win|defender") ? "off" : "on"}
          onChange={(v) => setOption("win|defender", v === "off" ? false : undefined)}
          options={[
            { value: "on", label: "Keep it on", badge: "Recommended", text: "The antivirus of Windows checks your files and downloads." },
            { value: "off", label: "Turn it off", text: RISK.defender },
          ]}
        />
      </Card>
      <Card title="Processor protections">
        <Radio
          name="Processor protections"
          value={isOff("win|processorProtection") ? "off" : "on"}
          onChange={(v) => setOption("win|processorProtection", v === "off" ? false : undefined)}
          options={[
            { value: "on", label: "Keep them on", badge: "Recommended", text: "Protects against processor flaws such as Spectre and Meltdown. New processors lose almost no speed." },
            { value: "off", label: "Turn them off", text: RISK.processor },
          ]}
        />
      </Card>
      <Card title="Memory integrity">
        <Radio
          name="Memory integrity"
          value={MEMORY[String(windows["win|memoryIntegrity"] ?? "")] ? String(windows["win|memoryIntegrity"]) : ""}
          onChange={(v) => setOption("win|memoryIntegrity", v === "" ? undefined : v === "true")}
          options={[
            { value: "", label: "Windows decides", badge: "Recommended", text: "Windows turns it on when the PC is made for it." },
            { value: "true", label: "On", text: "Stops bad drivers. Some games with anti-cheat, such as FACEIT, can ask for it." },
            { value: "false", label: "Off", text: RISK.memory },
          ]}
        />
      </Card>
      <Card title="Windows updates">
        <Radio
          name="Windows updates"
          value={String(windows["win|windowsUpdates"] ?? "auto")}
          onChange={(v) => setOption("win|windowsUpdates", v === "auto" ? undefined : v)}
          options={[
            { value: "auto", label: "Automatic", badge: "Recommended", text: "Windows looks for updates and installs them." },
            { value: "manual", label: "Only by me", text: "Look for updates in the app about once a month to get the security fixes." },
            { value: "off", label: "Off", text: RISK.updates },
          ]}
        />
        <p className="maker-hint card-end">The first setup always installs the newest updates once. Your choice applies after that.</p>
      </Card>
      <Card title="Drivers">
        <Radio
          name="Drivers"
          value={isOff("win|driverUpdates") ? "off" : "on"}
          onChange={(v) => setOption("win|driverUpdates", v === "off" ? false : undefined)}
          options={[
            { value: "on", label: "From Windows Update", badge: "Recommended", text: "Windows finds the drivers for your PC." },
            { value: "off", label: "I install them myself", text: "Windows Update brings no drivers. You get them from the maker of your PC or parts." },
          ]}
        />
      </Card>
    </>
  );
}
