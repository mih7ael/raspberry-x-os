import { useMemo, useState } from "react";
import { appName } from "../apps";
import { appDetail, commandDetail, edgeDetail, registryDetail, serviceDetail, taskDetail } from "../details";
import { LevelChip, LevelLegend, LEVELS, levelOf, type Level } from "../level";
import { profileShort } from "../profiles";
import { useStore } from "../store";
import { pageOf, type Go } from "../sections";
import type { Plan, RegTweak } from "../types";
import { Icon, InfoButton, InfoModal, Loading, PageHead, Tabs, Toggle, type TweakDetail } from "../ui";

export type TweakKind = "registry" | "services" | "tasks" | "commands" | "apps";

export interface TweakItem {
  key: string;
  title: string;
  sub: string;
  level: Level;
  detail: (off: boolean) => TweakDetail;
}

/** Permissions are all called "Value", so their folder name says more. */
const whereOf = (r: RegTweak) => `${r.Scope === "HKLM" ? "All users" : "Your account"} · ${r.Name === "Value" ? r.Path.split("\\").pop() : r.Name}`;

// Package names that do not say which app it is.
const withLevel = (d: TweakDetail, level: Level): TweakDetail => ({ ...d, sections: [{ label: `Is it safe? ${LEVELS[level].label}`, text: LEVELS[level].text }, ...d.sections] });

/** All tweaks of a plan. The ones the user turned off are not in the plan any more, but they must stay in the list. */
export function tweakItems(plan: Plan): Record<TweakKind, TweakItem[]> {
  const sorted = (list: TweakItem[]) => list.sort((a, b) => a.title.localeCompare(b.title));
  const off = plan.Skipped;
  return {
    registry: sorted([...plan.Registry, ...off.Registry].map((r) => ({ key: r.Key, title: r.Note.replace(/ \((WinUtil|Microsoft|Microsoft policy)\)$/, "") || r.Name, sub: whereOf(r), level: levelOf(r.Level), detail: (o) => registryDetail(r, o) }))),
    services: sorted([...plan.Services, ...off.Services].map((s) => ({ key: s.Key, title: s.Name, sub: s.Reason, level: levelOf(s.Level), detail: (o) => serviceDetail(s, o) }))),
    tasks: sorted([...plan.Tasks, ...off.Tasks].map((t) => ({ key: t.Key, title: t.Name, sub: t.Path, level: "safe" as const, detail: (o) => taskDetail(t, o) }))),
    commands: [...plan.Commands, ...off.Commands].map((c) => ({ key: c.Key, title: c.Note.split(": ")[0].replace(/ \(WinUtil\)$/, "") || c.Program, sub: `${c.Program} ${c.Arguments.join(" ")}`, level: levelOf(c.Level), detail: (o) => commandDetail(c, o) })),
    apps: plan.AppCatalog.map((a) => ({ key: `app|${a}`, title: appName(a), sub: a, level: a === "Microsoft.WindowsStore" ? ("feature" as const) : ("safe" as const), detail: (o) => appDetail(a, o) })),
  };
}

export function TweaksPage({ tab, go }: { tab: string; go: Go }) {
  const { state } = useStore();
  const { plan, config } = state;
  const [query, setQuery] = useState("");
  const items = useMemo(() => plan && tweakItems(plan), [plan]);
  const off = new Set(config.disabled.map((k) => k.toLowerCase()));
  const profile = state.appliedProfile ?? plan?.SelectedProfile;
  return (
    <>
      <PageHead title="Tweaks" sub={profile && `${profileShort(profile)} profile`}>
        <label className="search">
          <Icon name="search" size={15} />
          <input type="search" placeholder="Search tweaks" aria-label="Search tweaks" value={query} spellCheck={false} onChange={(e) => setQuery(e.target.value)} />
        </label>
      </PageHead>
      <Tabs label="Tweaks" value={tab} onChange={(id) => go("tweaks", id)} tabs={pageOf("tweaks").tabs.map((t) => ({ ...t, count: items?.[t.id as TweakKind].filter((i) => !off.has(i.key.toLowerCase())).length }))} />
      <TweakList kind={tab as TweakKind} query={query} note="Tweaks you turn off are skipped when you apply here. Changes already made to Windows stay. Applying a profile turns all tweaks on again." />
    </>
  );
}

/** One list of tweaks with switches, and a bar to apply the changes. */
export function TweakList({ kind: tab, query, note }: { kind: TweakKind; query: string; note: string }) {
  const { state, apply } = useStore();
  const { plan, config } = state;
  const [disabled, setDisabled] = useState(config.disabled);
  const [removeEdge, setRemoveEdge] = useState(config.removeEdge);
  const [detail, setDetail] = useState<TweakDetail | null>(null);
  const items = useMemo(() => plan && tweakItems(plan), [plan]);
  if (!plan || !items) return <Loading text="Reading the tweaks for this PC…" />;

  const offKeys = new Set(disabled.map((k) => k.toLowerCase()));
  const savedKeys = new Set(config.disabled.map((k) => k.toLowerCase()));
  const isOff = (key: string) => offKeys.has(key.toLowerCase());
  const flip = (key: string) => setDisabled((list) => (isOff(key) ? list.filter((k) => k.toLowerCase() !== key.toLowerCase()) : [...list, key]));
  const changes = [...offKeys].filter((k) => !savedKeys.has(k)).length + [...savedKeys].filter((k) => !offKeys.has(k)).length + Number(removeEdge !== config.removeEdge);

  // A tweak that is on runs. An app that is on stays, like in the lists of the ISO and "Install on this PC" (user decision).
  const isOn = (key: string) => (tab === "apps" ? isOff(key) : !isOff(key));

  const q = query.trim().toLowerCase();
  const shown = items[tab].filter((i) => !q || `${i.title} ${i.sub}`.toLowerCase().includes(q));
  const profile = state.appliedProfile ?? plan.SelectedProfile;

  return (
    <>
      <p className="page-note">{note}</p>
      <LevelLegend />

      <div className="settings-card tweak-list" role="tabpanel">
        {tab === "apps" && (!q || "microsoft edge".includes(q)) && (
          <div className="tweak-row">
            <div className="tweak-main">
              <div className="tweak-title">
                Microsoft Edge <InfoButton label="Microsoft Edge" onClick={() => setDetail(edgeDetail())} /> <LevelChip level="feature" />
              </div>
              <div className="tweak-sub">Apps that use WebView2 keep working</div>
            </div>
            <Toggle checked={!removeEdge} onChange={(stays) => setRemoveEdge(!stays)} label="Keep Microsoft Edge" />
          </div>
        )}
        {shown.map((i) => (
          <div key={i.key} className={`tweak-row ${tab === "apps" || isOn(i.key) ? "" : "is-off"}`}>
            <div className="tweak-main">
              <div className="tweak-title">
                {i.title} <InfoButton label={i.title} onClick={() => setDetail(withLevel(i.detail(isOff(i.key)), i.level))} /> <LevelChip level={i.level} />
              </div>
              <div className="tweak-sub" title={i.sub}>
                {i.sub}
              </div>
            </div>
            <Toggle checked={isOn(i.key)} onChange={() => flip(i.key)} label={tab === "apps" ? `Keep ${i.title}` : i.title} />
          </div>
        ))}
        {shown.length === 0 && <p className="empty">No tweaks found</p>}
      </div>

      {changes > 0 && (
        <div className="save-bar">
          <span>{changes === 1 ? "1 change" : `${changes} changes`}</span>
          <button
            type="button"
            className="btn btn-ghost"
            onClick={() => {
              setDisabled(config.disabled);
              setRemoveEdge(config.removeEdge);
            }}
          >
            Discard
          </button>
          <button type="button" className="btn btn-primary" disabled={!state.elevated} onClick={() => void apply(profile, removeEdge, disabled)}>
            {state.appliedProfile ? "Apply" : `Apply ${profileShort(profile)} profile`}
          </button>
        </div>
      )}
      {detail && <InfoModal detail={detail} onClose={() => setDetail(null)} />}
    </>
  );
}
