// Shared pieces of the customization pages: the app picker and the clock settings.
// The custom Raspberry X taskbar was removed for now (anti-cheat compatibility). The desktop widgets are off for now too, so no page uses this file yet.
import { useEffect, useState } from "react";
import { getSystem } from "../api";
import { AppIcon, clockText } from "../bar/view";
import type { ClockLook } from "../bar/model";
import type { StartApp } from "../types";
import { Icon, Loading, Modal, Row, Segmented, Select, Toggle } from "../ui";

export function AppPicker({ onPick, onClose }: { onPick: (app: StartApp) => void; onClose: () => void }) {
  const [apps, setApps] = useState<StartApp[] | null>(null);
  const [query, setQuery] = useState("");
  useEffect(() => void getSystem("startMenu").then((d) => setApps(d.apps), () => setApps([])), []);
  const shown = apps?.filter((a) => a.name.toLowerCase().includes(query.trim().toLowerCase()));
  return (
    <Modal title="Add an app" onClose={onClose}>
      <label className="search is-wide">
        <Icon name="search" size={15} />
        <input type="search" autoFocus placeholder="Search apps" aria-label="Search apps" value={query} onChange={(e) => setQuery(e.target.value)} />
      </label>
      {!shown && <Loading text="Reading your apps…" />}
      {shown?.length === 0 && <p className="empty">No apps found</p>}
      <div className="app-grid">
        {shown?.map((a) => (
          <button key={a.id} type="button" onClick={() => onPick(a)}>
            <AppIcon source={a.id} size={28} />
            <span>{a.name}</span>
          </button>
        ))}
      </div>
    </Modal>
  );
}

export function ClockRows({ look, onChange }: { look: ClockLook; onChange: (change: Partial<ClockLook>) => void }) {
  const now = new Date();
  const dates = (["none", "short", "long", "weekday", "iso"] as const).map((d) => ({ value: d, label: d === "none" ? "No date" : clockText(now, { ...look, date: d }).date }));
  return (
    <>
      <Row title="Hours">
        <Segmented label="Hours" value={look.hours} options={[{ value: "24", label: "24-hour" }, { value: "12", label: "12-hour" }]} onChange={(hours) => onChange({ hours })} />
      </Row>
      <Row title="Seconds">
        <Toggle label="Seconds" checked={look.seconds} onChange={(seconds) => onChange({ seconds })} />
      </Row>
      <Row title="Date">
        <Select label="Date" value={look.date} options={dates} onChange={(date) => onChange({ date })} />
      </Row>
      <Row title="Layout">
        <Segmented label="Layout" value={look.layout} options={[{ value: "stack", label: "Time on top" }, { value: "dateFirst", label: "Date on top" }, { value: "line", label: "One line" }]} onChange={(layout) => onChange({ layout })} />
      </Row>
      <Row title="Bold time">
        <Toggle label="Bold time" checked={look.bold} onChange={(bold) => onChange({ bold })} />
      </Row>
    </>
  );
}

/** A color that can also be "the normal one". */
export function ColorChoice({ label, value, normal, none, onChange }: { label: string; value: string; normal: string; none: string; onChange: (value: string) => void }) {
  return (
    <>
      {value && (
        <button type="button" className="btn btn-ghost btn-sm" onClick={() => onChange("")}>
          {none}
        </button>
      )}
      <input type="color" className="color" aria-label={label} title={label} value={value || normal} onChange={(e) => onChange(e.target.value)} />
    </>
  );
}
