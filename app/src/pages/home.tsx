import games from "../assets/games.webp";
import { profileInfo, profileShort } from "../profiles";
import type { Go, PageId } from "../sections";
import { DefenderBack, ProtectionReminder } from "../security";
import { useStore } from "../store";
import { Icon, type IconName } from "../ui";
import { Hardware } from "./system";

const LINKS: { page: PageId; tab: string; label: string; icon: IconName }[] = [
  { page: "customize", tab: "homescreen", label: "Wallpaper", icon: "image" },
  { page: "customize", tab: "windowsbar", label: "Taskbar & Start", icon: "taskbar" },
  { page: "system", tab: "display", label: "Display & sound", icon: "monitor" },
  { page: "apps", tab: "get", label: "Get apps", icon: "apps" },
];

export function HomePage({ go }: { go: Go }) {
  const { state, options, restart } = useStore();
  const profile = state.appliedProfile && profileInfo(state.plan, state.appliedProfile);
  return (
    <>
      {options && <ProtectionReminder />}
      <DefenderBack />
      <section className="hero">
        <img src={games} alt="" draggable={false} />
        <div className="hero-copy">
          <h1>{profile ? "Your PC is tuned" : "Tune this PC"}</h1>
          <p>
            {profile
              ? `${profileShort(profile.Key)} profile${state.appliedAt ? `, applied ${new Date(state.appliedAt).toLocaleDateString()}` : ""}`
              : "Choose a profile to apply the Raspberry X tweaks."}
          </p>
          <div className="hero-actions">
            <button type="button" className="btn btn-primary btn-lg" onClick={() => go(profile ? "tweaks" : "profiles")}>
              {profile ? "Change tweaks" : "Choose a profile"}
            </button>
            {profile && (
              <button type="button" className="btn btn-secondary btn-lg" onClick={restart}>
                <Icon name="restart" /> Restart PC
              </button>
            )}
          </div>
        </div>
      </section>

      <div className="quick-links">
        {LINKS.map((l) => (
          <button key={l.label} type="button" onClick={() => go(l.page, l.tab)}>
            <Icon name={l.icon} size={20} /> {l.label}
          </button>
        ))}
      </div>

      <Hardware />
    </>
  );
}
