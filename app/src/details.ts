// Texts of the info popups.
import type { RegTweak, WindowsOption } from "./types";
import type { DetailSection, TweakDetail } from "./ui";

function switchFooter(disabled: boolean): string {
  return disabled
    ? "Off: this tweak is skipped on the next apply. Changes that already ran are not reverted automatically."
    : "On: this tweak is included the next time you press Apply changes.";
}

/** `all`: every value of the row, when it has more than one. */
export function registryDetail(r: RegTweak, disabled: boolean, all: RegTweak[] = [r]): TweakDetail {
  const summary = r.Note || `Sets the registry value ${r.Name}.`;
  const scopeText =
    all.some((x) => x.Scope === "HKLM")
      ? "HKLM (Machine): the value applies to every user on this PC."
      : "HKCU (User): the value applies to your user account.";
  return {
    title: r.Name,
    subtitle: `Registry tweak · ${r.Scope}`,
    summary,
    description:
      "This tweak writes one value in the Windows registry. The registry is the database where Windows keeps settings. The tweaker sets the value below when you press Apply.",
    sections: [
      { label: "What it does", text: summary },
      { label: "Registry location", text: all.map((x) => `${x.Scope}\\${x.Path}`).join("\n"), mono: true },
      { label: "Value to write", text: [...new Set(all.map((x) => `${x.Name} = ${String(x.Value)} (${x.Type})`))].join("\n"), mono: true },
      { label: "Which users", text: scopeText },
      { label: "When it runs", text: r.When ? `${r.When}.` : "On every apply, every time the profile is applied." },
      {
        label: "How to change it",
        text: "Use the switch on this row to turn the tweak off or on. Press Apply changes to save and run the new plan. A tweak that already ran is not undone automatically.",
      },
    ],
    footer: switchFooter(disabled),
  };
}

export function serviceDetail(s: { Key: string; Name: string; StartupType: string; Reason: string }, disabled: boolean): TweakDetail {
  return {
    title: s.Name,
    subtitle: "Windows service",
    summary: s.Reason || `Startup type set to ${s.StartupType}.`,
    description:
      "Windows services run in the background. This profile sets the startup type below so the service does less work, while Windows Security, Windows Update, Xbox, audio, Bluetooth, network and other kept services stay on.",
    sections: [
      { label: "What it does", text: s.Reason || `Sets the service startup type to ${s.StartupType}.` },
      { label: "Service name", text: s.Name, mono: true },
      { label: "Startup type after apply", text: s.StartupType },
      {
        label: "How to change it",
        text: "Use the switch to keep the service on the next apply. If you turn it off, the service keeps its current startup type. Services can also be changed later in Windows Services (services.msc).",
      },
    ],
    footer: switchFooter(disabled),
  };
}

export function taskDetail(t: { Key: string; Path: string; Name: string; Action: string }, disabled: boolean): TweakDetail {
  const summary = `Scheduled task "${t.Name}" is turned off so it cannot run in the background.`;
  return {
    title: t.Name,
    subtitle: "Scheduled task",
    summary,
    description:
      "Windows runs scheduled tasks at logon, at set times or when Windows is idle. The tweaker disables this task so it stops using CPU, disk or network in the background.",
    sections: [
      { label: "What it does", text: "Disables this scheduled task. A disabled task does not run again until someone enables it." },
      { label: "Task name", text: t.Name },
      { label: "Task folder", text: t.Path, mono: true },
      { label: "Action", text: t.Action },
      {
        label: "How to change it",
        text: "Use the switch to skip this task on the next apply. You can also enable it again in Windows Task Scheduler (taskschd.msc).",
      },
    ],
    footer: switchFooter(disabled),
  };
}

export function commandDetail(c: { Key: string; Program: string; Arguments: string[]; Note: string }, disabled: boolean): TweakDetail {
  return {
    title: c.Program,
    subtitle: "Command run by the tweaker",
    summary: c.Note || "Runs this command during apply.",
    description: "The tweaker runs this local command while it applies your profile. No command is downloaded from the internet.",
    sections: [
      { label: "What it does", text: c.Note || "Runs the command shown below." },
      { label: "Command", text: `${c.Program} ${c.Arguments.join(" ")}`.trim(), mono: true },
      {
        label: "How to change it",
        text: "Use the switch to skip this command on the next apply. Changes that already ran are not undone automatically.",
      },
    ],
    footer: switchFooter(disabled),
  };
}

export function appDetail(name: string, disabled: boolean): TweakDetail {
  const summary = "Optional app removed for all users and from the provisioned app list.";
  return {
    title: name,
    subtitle: "Optional app",
    summary,
    description:
      "Windows installs extra Microsoft and third-party apps that most people do not need. The tweaker removes this app for all users and stops Windows from installing it for new accounts. Apps you removed stay removed.",
    sections: [
      { label: "What it does", text: summary },
      { label: "App package", text: name, mono: true },
      {
        label: "How to get it back",
        text: "Install the app again from its website or with winget under Get apps if you need it later. Removing it again needs another apply.",
      },
      {
        label: "How to change it",
        text: "Turn the switch on to keep this app. Settings, Paint, WebView2, App Installer and other kept system parts are never in this list.",
      },
    ],
    footer: disabled ? "On: this app stays." : "Off: this app is removed when you click Apply.",
  };
}

export function edgeDetail(): TweakDetail {
  return {
    title: "Remove Microsoft Edge",
    subtitle: "Setup option",
    summary: "Runs the Edge system-level uninstaller after apply and removes Edge shortcuts, while WebView2 stays installed.",
    description:
      "Microsoft Edge is the built-in browser. This option removes it with the Edge system-level uninstaller after the profile is applied. The WebView2 runtime stays installed, so apps and games that use it keep working. Windows Update can offer Edge again later.",
    sections: [
      { label: "What it does", text: "Uninstalls Microsoft Edge for all users and removes its shortcuts. WebView2 stays." },
      { label: "Kept on purpose", text: "WebView2 runtime, so apps and games that embed web content keep working." },
      {
        label: "How to change it",
        text: "Turn Microsoft Edge on in the list to keep it. If Edge was already removed, install it again from Microsoft or let Windows Update offer it.",
      },
    ],
    footer: "This option is saved in Config\\options.json when you press Apply.",
  };
}

export function windowsOptionDetail(opt: WindowsOption, value: boolean | string, registry: RegTweak[]): TweakDetail {
  const entries = registry.filter((entry) => entry.Key.startsWith(`opt|${opt.Key}|`));
  const regText = entries.map((entry) => `${entry.Scope}\\${entry.Path}\\${entry.Name} = ${String(entry.Value)} (${entry.Type})`).join("\n");
  const valueText =
    opt.Kind === "Toggle" ? (value === true ? "On" : "Off") : (opt.Choices.find((c) => c.Value === String(value))?.Label ?? String(value));
  const sections: DetailSection[] = [
    { label: "What it does", text: opt.Description || opt.Short },
    { label: "Current setting", text: valueText },
  ];
  if (opt.Kind === "Toggle") {
    if (opt.OnText) sections.push({ label: "When on", text: opt.OnText });
    if (opt.OffText) sections.push({ label: "When off", text: opt.OffText });
  } else if (opt.Choices.length > 0) {
    sections.push({
      label: "Choices",
      text: opt.Choices.map((c) => `${c.Label}: ${c.Description}`).join("\n"),
    });
  }
  if (entries.length > 0) sections.push({ label: "Registry values", text: regText, mono: true });
  sections.push({
    label: "When it shows",
    text:
      opt.Restart === "signout"
        ? "The change is saved at once. It shows everywhere after you sign in again."
        : opt.Restart === "explorer"
          ? "The change is saved at once. It shows after Windows Explorer restarts."
          : opt.Restart === "restart"
            ? "The change is saved at once. It works after a restart of the PC."
          : "At once. Open windows may need to be closed and opened again.",
  });
  return {
    title: opt.Name,
    subtitle: opt.Group,
    summary: opt.Short,
    sections,
  };
}
