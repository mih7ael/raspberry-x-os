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
  /** All values that the switch of this row turns off. */
  keys: string[];
  title: string;
  sub: string;
  level: Level;
  detail: (off: boolean) => TweakDetail;
}

const folderOf = (r: RegTweak) => r.Path.split("\\").pop() ?? "";
const titleOf = (r: RegTweak) => r.Note.replace(/ \((WinUtil|Microsoft|Microsoft policy)\)$/, "") || r.Name;

/** Many tweaks write the same value for the whole PC and for the account. That is one row and one switch. */
function registryRows(list: RegTweak[]): TweakItem[] {
  const rows = new Map<string, RegTweak[]>();
  for (const r of list) {
    const id = r.Row || `${titleOf(r)}|${r.Name}|${folderOf(r)}|${r.When}`.toLowerCase();
    rows.set(id, [...(rows.get(id) ?? []), r]);
  }
  return [...rows.values()].map((all) => {
    const [r] = [...all].sort((a, b) => b.Scope.localeCompare(a.Scope));
    // Permissions are all called "Value", so their folder name says more.
    const name = r.Name === "Value" ? folderOf(r) : r.Name;
    return { key: r.Key, keys: all.map((x) => x.Key), title: titleOf(r), sub: `${all.some((x) => x.Scope === "HKLM") ? "All users" : "Your account"} · ${name}`, level: levelOf(r.Level), detail: (o) => registryDetail(r, o, all) };
  });
}

// Package names that do not say which app it is.
const withLevel = (d: TweakDetail, level: Level): TweakDetail => ({ ...d, sections: [{ label: `Is it safe? ${LEVELS[level].label}`, text: LEVELS[level].text }, ...d.sections] });

/** All tweaks of a plan. The ones the user turned off are not in the plan any more, but they must stay in the list. */
export function tweakItems(plan: Plan): Record<TweakKind, TweakItem[]> {
  const sorted = (list: TweakItem[]) => list.sort((a, b) => a.title.localeCompare(b.title));
  const off = plan.Skipped;
  return {
    registry: sorted(registryRows([...plan.Registry, ...off.Registry])),
    services: sorted([...plan.Services, ...off.Services].map((s) => ({ key: s.Key, keys: [s.Key], title: s.Name, sub: s.Reason, level: levelOf(s.Level), detail: (o) => serviceDetail(s, o) }))),
    tasks: sorted([...plan.Tasks, ...off.Tasks].map((t) => ({ key: t.Key, keys: [t.Key], title: t.Name, sub: t.Path, level: "safe" as const, detail: (o) => taskDetail(t, o) }))),
    commands: [...plan.Commands, ...off.Commands].map((c) => ({ key: c.Key, keys: [c.Key], title: c.Note.split(": ")[0].replace(/ \(WinUtil\)$/, "") || c.Program, sub: `${c.Program} ${c.Arguments.join(" ")}`, level: levelOf(c.Level), detail: (o) => commandDetail(c, o) })),
    apps: plan.AppCatalog.map((a) => ({ key: `app|${a}`, keys: [`app|${a}`], title: appName(a), sub: a, level: a === "Microsoft.WindowsStore" ? ("feature" as const) : ("safe" as const), detail: (o) => appDetail(a, o) })),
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
      <Tabs label="Tweaks" value={tab} onChange={(id) => go("tweaks", id)} tabs={pageOf("tweaks").tabs.map((t) => ({ ...t, count: items?.[t.id as TweakKind].filter((i) => !i.keys.some((k) => off.has(k.toLowerCase()))).length }))} />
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
  // A row whose values are only partly off counts as off, so the switch turns all of them on again.
  const has = (keys: Set<string>, item: TweakItem) => item.keys.some((k) => keys.has(k.toLowerCase()));
  const isOff = (item: TweakItem) => has(offKeys, item);
  const flip = (item: TweakItem) =>
    setDisabled((list) => {
      const rest = list.filter((k) => !item.keys.some((x) => x.toLowerCase() === k.toLowerCase()));
      return isOff(item) ? rest : [...rest, ...item.keys];
    });
  const changes = Object.values(items).flat().filter((i) => has(offKeys, i) !== has(savedKeys, i)).length + Number(removeEdge !== config.removeEdge);

  // A tweak that is on runs. An app that is on stays, like in the lists of the ISO and "Install on this PC" (user decision).
  const isOn = (item: TweakItem) => (tab === "apps" ? isOff(item) : !isOff(item));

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
          <div key={i.key} className={`tweak-row ${tab === "apps" || isOn(i) ? "" : "is-off"}`}>
            <div className="tweak-main">
              <div className="tweak-title">
                {i.title} <InfoButton label={i.title} onClick={() => setDetail(withLevel(i.detail(isOff(i)), i.level))} /> <LevelChip level={i.level} />
              </div>
              <div className="tweak-sub" title={i.sub}>
                {i.sub}
              </div>
            </div>
            <Toggle checked={isOn(i)} onChange={() => flip(i)} label={tab === "apps" ? `Keep ${i.title}` : i.title} />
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
