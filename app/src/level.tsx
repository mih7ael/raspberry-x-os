// How much a tweak can hurt. The words are the same everywhere in the app.
import { Icon } from "./ui";
import type { WindowsOption } from "./types";

export type Level = "safe" | "feature" | "risky";

export const LEVELS: Record<Level, { label: string; text: string }> = {
  safe: { label: "Safe", text: "Cannot break Windows or your PC." },
  feature: { label: "Feature off", text: "Cannot break Windows, but turns off something you may use. Leave it out if you need it." },
  risky: { label: "Risky", text: "Read the warning first. It can make the PC less safe or unstable." },
};

export const levelOf = (value?: string): Level => (value === "Feature" ? "feature" : "safe");
/** Only settings that ask before they are used are risky. */
export const isRisky = (o: WindowsOption) => Boolean(o.Warning) || o.Choices.some((c) => Boolean(c.Warning));

export function LevelChip({ level, label = LEVELS[level].label }: { level: Level; label?: string }) {
  const { text } = LEVELS[level];
  return (
    <span className={`chip level level-${level}`} title={text}>
      <Icon name={level === "safe" ? "check" : level === "risky" ? "alert" : "info"} size={11} /> {label}
    </span>
  );
}

export function LevelLegend() {
  return (
    <div className="level-legend">
      {(["safe", "feature"] as const).map((l) => (
        <span key={l}>
          <LevelChip level={l} /> {LEVELS[l].text}
        </span>
      ))}
    </div>
  );
}
