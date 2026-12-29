// Apply a profile: every setting, tweak and app choice gets the value of Raspberry X.
import { useMemo } from "react";
import { KEPT_KEYS } from "../apps";
import { profileInfo, profileShort } from "../profiles";
import { useStore } from "../store";
import { TermsLink } from "../terms";
import type { OptionValues, OptionsConfig, ProfileKey, WindowsOption } from "../types";
import { Icon, Modal } from "../ui";
import { textOf } from "../options";
import { Explain } from "./profiles";
import { tweakItems } from "./tweaks";

/** Some drivers do not work with it, so it is only turned on again when it was turned off in the app. */
const ONLY_IF_CHANGED = ["win|memoryIntegrity", "win|virtualSecurity"];

/** The profile sets them: GPU scheduling is on for High-end, and Low-end turns SysMain off on slow drives. Power throttling stays on for laptops. */
const PROFILE_OWNS = ["win|gpuScheduling", "win|preload", "win|powerThrottling"];

/** Formats of the clock and the date come from the country of the user, a profile never changes them. */
const FORMATS = ["win|clockFormat", "win|firstDay", "win|dateFormat"];
const isKept = (o: WindowsOption) => PROFILE_OWNS.includes(o.Key) || FORMATS.includes(o.Key);

/** Every setting that is not on its Raspberry X value now. Defender that was turned off in Windows Security can only be turned on there. */
export const resetsOf = (options: WindowsOption[], config: OptionsConfig) =>
  options.filter((o) => o.Current !== o.Default && !o.Missing && !isKept(o) && !(o.Key === "win|defender" && config.windows[o.Key] !== false) && (!ONLY_IF_CHANGED.includes(o.Key) || o.Key in config.windows));

export function ApplyMainProfile({ profile, onClose }: { profile: ProfileKey; onClose: () => void }) {
  const { state, options, apply } = useStore();
  const { plan, config } = state;
  const resets = useMemo(() => options && resetsOf(options, config), [options, config]);
  const items = useMemo(() => plan && tweakItems(plan), [plan]);
  const title = `Apply the ${profileShort(profile)} profile?`;
  if (!resets || !options || !items) {
    return (
      <Modal title={title} onClose={onClose}>
        <p>Reading your settings…</p>
      </Modal>
    );
  }
  const off = new Set(config.disabled.map((k) => k.toLowerCase()));
  const isOff = (i: { keys: string[] }) => i.keys.some((k) => off.has(k.toLowerCase()));
  const back = Object.entries(items).flatMap(([kind, list]) => (kind === "apps" ? [] : list.filter(isOff)));
  const apps = items.apps.filter((i) => isOff(i) && !KEPT_KEYS.includes(i.key)).map((i) => i.title);
  if (!config.removeEdge) apps.unshift("Microsoft Edge");
  const lost = resets.length + back.length + apps.length > 0;
  const start = () => {
    // Saved choices are replaced too, not only the values that are different now.
    const values: OptionValues = {};
    for (const o of options) if ((o.Key in config.windows && !isKept(o)) || resets.includes(o)) values[o.Key] = o.Default;
    onClose();
    void apply(profile, true, KEPT_KEYS, values);
  };
  return (
    <Modal
      title={title}
      sub={`Turns on the ${profileInfo(plan, profile).PowerPlan} power plan`}
      onClose={onClose}
      actions={
        <>
          <button type="button" className="btn btn-secondary" autoFocus onClick={onClose}>
            Cancel
          </button>
          <button type="button" className="btn btn-primary" disabled={!state.elevated} onClick={start}>
            Accept & apply
          </button>
        </>
      }
    >
      {lost && (
        <div className="overwrite-warning" role="alert">
          <Icon name="alert" size={18} />
          <span>
            <strong>Your own settings are replaced</strong>
            This also replaces what you changed in Windows itself.
          </span>
        </div>
      )}
      <div>
        <Explain title={`Settings that change (${resets.length})`} sub="Includes the look, taskbar, privacy and security">
          {resets.length === 0 && <p>Your settings are already the same.</p>}
          <ul className="change-list">
            {resets.map((o) => (
              <li key={o.Key}>
                <span>{o.Name}</span>
                <span>
                  {textOf(o, o.Current)} <Icon name="arrow" size={11} /> <strong>{textOf(o, o.Default)}</strong>
                </span>
              </li>
            ))}
          </ul>
        </Explain>
        <Explain title={`Tweaks that are used again (${back.length})`} sub="Tweaks that you turned off">
          <p>{back.map((i) => i.title).join(", ") || "You turned no tweaks off."}</p>
        </Explain>
        <Explain title={`Kept apps that are removed (${apps.length})`} sub="Apps that you chose to keep, if they are installed">
          <p>{apps.join(", ") || "You kept no apps. All apps on the list are removed, only the Microsoft Store stays."}</p>
        </Explain>
      </div>
      <p>Your files and other programs stay. The lock screen and accounts without an own picture show Raspberry X, and the accent color is red.</p>
      <span className="terms-line">
        You use Raspberry X Manager at your own risk. By applying you accept the <TermsLink />.
      </span>
    </Modal>
  );
}
