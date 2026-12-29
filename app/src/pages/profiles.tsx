import { useEffect, useMemo, useState, type ReactNode } from "react";
import { previewPlan } from "../api";
import { PROFILE_DETAILS, PROFILE_ORDER, profileBullets, profileInfo, profileShort } from "../profiles";
import { useStore } from "../store";
import type { Plan, ProfileKey } from "../types";
import { Icon, InfoButton, Loading, Modal, PageHead, ProfileIcon } from "../ui";
import { ApplyMainProfile } from "./applyprofile";
import { tweakItems, type TweakItem, type TweakKind } from "./tweaks";

const LISTS: { kind: TweakKind; title: string; text: string }[] = [
  { kind: "registry", title: "Windows settings", text: "Privacy, ads, background work and game settings" },
  { kind: "services", title: "Services", text: "Background programs of Windows that most people do not need" },
  { kind: "tasks", title: "Background tasks", text: "Jobs that collect data or run while you play" },
  { kind: "commands", title: "Commands", text: "Run once while applying" },
  { kind: "apps", title: "Removed apps", text: "Can be installed again from the app website or with winget under Get apps" },
];

/** A row that opens to explain one tweak. */
export function Explain({ title, sub, children }: { title: string; sub?: string; children: ReactNode }) {
  const [open, setOpen] = useState(false);
  return (
    <div className="explain">
      <button type="button" aria-expanded={open} onClick={() => setOpen(!open)}>
        <span>
          <strong>{title}</strong>
          {sub && <small>{sub}</small>}
        </span>
        <Icon name="chevron" size={15} className={`nav-chevron ${open ? "is-open" : ""}`} />
      </button>
      {open && <div className="explain-body">{children}</div>}
    </div>
  );
}

function TweakText({ item }: { item: TweakItem }) {
  const detail = item.detail(false);
  return (
    <>
      <p>{detail.description ?? detail.summary}</p>
      {detail.sections.filter((s) => s.mono).map((s) => (
        <code key={s.label} className="modal-code">
          {s.text}
        </code>
      ))}
    </>
  );
}

function ProfileDetails({ profile, onClose }: { profile: ProfileKey; onClose: () => void }) {
  const { state, notify } = useStore();
  const { removeEdge, disabled, windows } = state.config;
  const [plan, setPlan] = useState<Plan | null>(state.plan?.SelectedProfile === profile ? state.plan : null);
  useEffect(() => {
    if (!plan) previewPlan(profile, removeEdge, disabled, windows).then(setPlan, () => notify({ kind: "err", text: "The tweaks could not be read." }));
    // The plan is read once for every open popup.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const items = useMemo(() => plan && tweakItems(plan), [plan]);
  const off = new Set(disabled.map((k) => k.toLowerCase()));
  const { who, only } = PROFILE_DETAILS[profile];
  return (
    <Modal title={`${profileShort(profile)} profile`} sub={who} onClose={onClose}>
      <h3>Only in this profile</h3>
      <div>
        {only.map((o) => (
          <Explain key={o.title} title={o.title}>
            <p>{o.text}</p>
          </Explain>
        ))}
      </div>
      <h3>In every profile</h3>
      {!items && <Loading text="Reading the tweaks…" />}
      {items && (
        <div>
          {LISTS.map(({ kind, title, text }) => {
            const list = items[kind].filter((i) => !i.keys.some((k) => off.has(k.toLowerCase())) && !i.key.includes("|HwSchMode|") && i.key !== "svc|SysMain");
            return (
              <Explain key={kind} title={`${title} (${list.length + (kind === "apps" && removeEdge ? 1 : 0)})`} sub={text}>
                {kind === "apps" && removeEdge && (
                  <Explain title="Microsoft Edge">
                    <p>Removed with Microsoft's own uninstaller. WebView2 stays, so apps that need it keep working.</p>
                  </Explain>
                )}
                {list.map((i) => (
                  <Explain key={i.key} title={i.title} sub={i.sub}>
                    <TweakText item={i} />
                  </Explain>
                ))}
              </Explain>
            );
          })}
        </div>
      )}
    </Modal>
  );
}

export function ProfilesPage() {
  const { state, options } = useStore();
  const [ask, setAsk] = useState<ProfileKey | null>(null);
  const [info, setInfo] = useState<ProfileKey | null>(null);
  return (
    <>
      <PageHead title="Profiles" />
      <div className="profile-grid">
        {PROFILE_ORDER.map((key) => {
          const applied = state.appliedProfile === key;
          return (
            <section key={key} className={`profile-card ${applied ? "is-selected" : ""}`}>
              <ProfileIcon profile={key} />
              <div className="profile-card-top">
                <strong>
                  {profileShort(key)} <InfoButton label={`the ${profileShort(key)} profile`} onClick={() => setInfo(key)} />
                </strong>
                {applied ? <span className="chip chip-ok">Applied</span> : state.plan?.RecommendedProfile === key && <span className="chip chip-accent">Best for this PC</span>}
              </div>
              <ul className="profile-points">
                {profileBullets(key).map((line) => (
                  <li key={line}>{line}</li>
                ))}
              </ul>
              <p className="profile-power">{profileInfo(state.plan, key).PowerPlan} power plan</p>
              <button type="button" className={`btn ${applied ? "btn-secondary" : "btn-primary"}`} disabled={!state.elevated || !options} onClick={() => setAsk(key)}>
                {applied ? "Apply again" : "Apply"}
              </button>
            </section>
          );
        })}
      </div>
      {!state.elevated && <p className="setup-error">Administrator rights are missing. Open Raspberry X Manager again and accept the Windows prompt.</p>}
      {info && <ProfileDetails profile={info} onClose={() => setInfo(null)} />}
      {ask && <ApplyMainProfile profile={ask} onClose={() => setAsk(null)} />}
    </>
  );
}
