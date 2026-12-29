// Windows options from the tweaker, shown as rows. Every change is applied at once.
import { useEffect, useState } from "react";
import { getProtection, openWindowsSecurity } from "./api";
import { windowsOptionDetail } from "./details";
import { isRisky, LevelChip } from "./level";
import { useStore } from "./store";
import type { WindowsOption } from "./types";
import { Card, Confirm, InfoModal, Loading, Row, Segmented, Select, Toggle } from "./ui";

/** The value of an option as the app shows it. */
export const textOf = (o: WindowsOption, value: boolean | string | null | undefined) => {
  if (value == null) return "Own value";
  if (typeof value === "boolean") return value ? "On" : "Off";
  return o.Choices.find((c) => c.Value === value)?.Label ?? value;
};

/** Windows lets only the user turn Tamper Protection off. This opens the page and goes on as soon as it is off. */
function TamperStep({ onOff, onNo }: { onOff: () => void; onNo: () => void }) {
  const { run } = useStore();
  const [opened, setOpened] = useState(false);
  useEffect(() => {
    let alive = true;
    let timer = 0;
    const look = async () => {
      const now = await getProtection().catch(() => null);
      if (!alive) return;
      if (now && !now.tamper) return onOff();
      timer = window.setTimeout(() => void look(), 2000);
    };
    void look();
    return () => {
      alive = false;
      window.clearTimeout(timer);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  return (
    <Confirm
      title="Turn off Tamper Protection"
      action={opened ? "Open again" : "Open Windows Security"}
      onNo={onNo}
      onYes={() => {
        setOpened(true);
        void run(openWindowsSecurity);
      }}
    >
      {opened ? "Turn off the switch Tamper Protection there. The app continues when it is off." : "Windows does not let any app turn off Defender while Tamper Protection is on. Only you can turn it off, in Windows Security."}
    </Confirm>
  );
}

export function OptionControl({ option }: { option: WindowsOption }) {
  const { changeOption, reloadOptions, run, notify } = useStore();
  const [asking, setAsking] = useState(false);
  const [tamper, setTamper] = useState(false);
  const [picked, setPicked] = useState<WindowsOption["Choices"][number] | null>(null);
  // The app only takes its own choice back. The switch in Windows Security belongs to the user.
  const defenderOn = async () => {
    await changeOption(option, true);
    const now = await getProtection().catch(() => null);
    if (now?.active && !now.realtime && (await run(openWindowsSecurity))) notify({ kind: "ok", text: "Turn on Real-time protection in Windows Security. The app shows it at once." });
    await reloadOptions().catch(() => undefined);
  };
  if (option.Kind === "Toggle") {
    return (
      <>
        <Toggle checked={option.Current === true} label={option.Name} onChange={(v) => (option.Warning && v === Boolean(option.WarnOn) ? setAsking(true) : option.Key === "win|defender" ? void defenderOn() : void changeOption(option, v))} />
        {asking && (
          <Confirm
            title={`Turn ${option.WarnOn ? "on" : "off"} ${option.Name}?`}
            action={option.WarnOn ? "Turn on" : "Turn off"}
            onNo={() => setAsking(false)}
            onYes={() => {
              setAsking(false);
              if (option.Key === "win|defender") setTamper(true);
              else void changeOption(option, Boolean(option.WarnOn));
            }}
          >
            {option.Warning}
          </Confirm>
        )}
        {tamper && (
          <TamperStep
            onNo={() => setTamper(false)}
            onOff={() => {
              setTamper(false);
              void changeOption(option, false);
            }}
          />
        )}
      </>
    );
  }
  const choices = option.Choices.map((c) => ({ value: c.Value, label: c.Label, hint: c.Description }));
  const Control = choices.length > 3 ? Select : Segmented;
  const pick = (value: string) => {
    if (value === option.Current) return;
    const choice = option.Choices.find((c) => c.Value === value);
    if (choice?.Warning) setPicked(choice);
    else void changeOption(option, value);
  };
  return (
    <>
      <Control value={option.Current == null ? null : String(option.Current)} options={choices} label={option.Name} onChange={pick} />
      {picked && (
        <Confirm
          title={`${option.Name}: ${picked.Label}?`}
          action="Use it"
          onNo={() => setPicked(null)}
          onYes={() => {
            setPicked(null);
            void changeOption(option, picked.Value);
          }}
        >
          {picked.Warning}
        </Confirm>
      )}
    </>
  );
}

export function OptionRow({ option }: { option: WindowsOption }) {
  const { state } = useStore();
  const [open, setOpen] = useState(false);
  const value = option.Current ?? option.Value;
  // The plan lists the registry values of the saved choice only.
  const planned = state.plan?.WindowsOptions.find((o) => o.Key === option.Key)?.Value === value;
  return (
    <>
      <Row title={option.Name} text={option.Short} info={() => setOpen(true)} badge={isRisky(option) && <LevelChip level="risky" label={option.Kind === "Toggle" ? (option.WarnOn ? "Risky to turn on" : "Risky to turn off") : "Has risky choices"} />}>
        <OptionControl option={option} />
      </Row>
      {open && <InfoModal detail={windowsOptionDetail(option, value, planned ? (state.plan?.OptionRegistry ?? []) : [])} onClose={() => setOpen(false)} />}
    </>
  );
}

export function OptionCard({ group, title, skip = [] }: { group: string; title?: string; skip?: string[] }) {
  const { options } = useStore();
  return (
    <Card title={title}>
      {options ? options.filter((o) => o.Group === group && !o.Missing && !skip.includes(o.Key)).map((o) => <OptionRow key={o.Key} option={o} />) : <Loading text="Reading your settings…" />}
    </Card>
  );
}
