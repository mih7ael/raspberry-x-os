// BIOS help. Windows cannot change the BIOS safely, so the app only shows what to look for and restarts into it.
import { useState } from "react";
import { openLink, restartToBios } from "../api";
import { LevelChip, type Level } from "../level";
import { useStore } from "../store";
import { Card, Confirm, Icon, Loading, Row } from "../ui";
import { useSystem } from "./system";

type Tip = { title: string; names: string; text: string; level: Level; now?: string; good?: boolean };

export function BiosTab() {
  const { data } = useSystem("bios");
  const { state, run, notify } = useStore();
  const [asking, setAsking] = useState(false);
  const hw = state.plan?.Hardware;
  const uefi = !hw || !/legacy|bios/i.test(hw.Firmware);
  if (!data) return <Card title="Your BIOS"><Loading text="Reading your board…" /></Card>;

  // Memory without its profile runs at the standard speed of its kind.
  const slow = data.memorySpeed > 0 && (data.memorySpeed < data.memoryRated || data.memorySpeed <= ({ DDR4: 2666, DDR5: 4800 }[data.memoryType] ?? 0));
  const secure = hw ? /^on$/i.test(hw.SecureBoot) : undefined;
  const tips: Tip[] = [
    { title: "Memory speed", names: "XMP, EXPO, DOCP or A-XMP", level: "risky", now: data.memorySpeed ? `${data.memoryType} ${data.memorySpeed} MT/s` : undefined, good: !slow,
      text: slow ? "Your memory may be slower than it can be. Turn on profile 1. If the PC does not start after that, clear the CMOS." : "Your memory does not look slow. Leave it as it is." },
    { title: "Resizable BAR", names: "Re-Size BAR and Above 4G Decoding", level: "safe", text: "More FPS in some games. Needs a newer graphics card: NVIDIA RTX 30, AMD RX 6000, Intel Arc or later." },
    { title: "Secure Boot", names: "Secure Boot, in the boot or security menu", level: "safe", now: secure === undefined ? undefined : secure ? "On" : "Off", good: secure,
      text: uefi ? "Some games with anti-cheat need it, for example Valorant." : "This PC starts in the old BIOS mode. Do not turn it on, or Windows will not start." },
    { title: "Virtualization", names: "SVM Mode (AMD) or Intel VT-x", level: "safe", now: data.virtualization ? "On" : "Off", good: data.virtualization, text: "Needed for virtual PCs, Android emulators and memory integrity." },
    { title: "Fan speed", names: "Smart Fan, Q-Fan or Fan Control", level: "safe", text: "Choose Silent for less noise or Performance for a cooler PC." },
    { title: "Overclocking and voltage", names: "PBO, Curve Optimizer, CPU ratio, Vcore", level: "risky", text: "Can crash the PC. Too much voltage can damage the processor. Leave it on Auto if you are not sure." },
    { title: "BIOS update", names: "Q-Flash, M-Flash, EZ Flash or Instant Flash", level: "risky", text: "Only with the file for exactly your board. If the power goes out during the update, the board can break." },
  ];
  return (
    <>
      <Card title="Your BIOS">
        <Row title={data.board || "Unknown board"} text={`BIOS ${data.version}${data.date ? ` from ${data.date}` : ""}`}>
          <button type="button" className="btn btn-primary" disabled={!uefi} onClick={() => setAsking(true)}>
            Restart into the BIOS
          </button>
        </Row>
        <p className="page-note">The app never changes your BIOS. Every board is different, and a wrong value can stop the PC from starting. You make these changes yourself. Take a photo of the old value first.</p>
      </Card>
      <Card title="New to the BIOS?">
        <Row title="1. Watch a video on YouTube" text={<>Search for your board and the setting, for example “{data.board || "your board"} XMP”. Watch it to the end before you change anything.</>}>
          <button type="button" className="btn btn-secondary" onClick={() => void run(() => openLink("youtube"))}>
            Open YouTube <Icon name="link" size={14} />
          </button>
        </Row>
        <Row title="2. Ask an AI" text="Use your phone: send it a photo of the BIOS screen and ask where the setting is. AI can be wrong, so do not change voltages because it says so." />
      </Card>
      <Card title="What you can change there">
        {tips.map((t) => (
          <Row key={t.title} title={t.title} badge={<LevelChip level={t.level} />} text={<>{t.text}<br />Look for: {t.names}</>}>
            {t.now && <span className={`chip ${t.good ? "chip-ok" : ""}`}>{t.now}</span>}
          </Row>
        ))}
      </Card>
      {asking && (
        <Confirm
          title="Restart into the BIOS?"
          action="Restart now"
          onNo={() => setAsking(false)}
          onYes={() => {
            setAsking(false);
            void run(restartToBios).then((ok) => ok && notify({ kind: "ok", text: "The PC restarts into the BIOS in 5 seconds." }));
          }}
        >
          Save your work first. If your drive is encrypted with BitLocker, have your recovery key ready, because Windows can ask for it after a BIOS change.
        </Confirm>
      )}
    </>
  );
}
