// The update of Raspberry X Manager itself.
import { openLink } from "./api";
import { useStore } from "./store";
import { Icon } from "./ui";

/** Downloads the new version, installs it and opens the app again. */
export function UpdateButton({ small, large }: { small?: boolean; large?: boolean }) {
  const { state, media, applying, updating, installUpdate } = useStore();
  const wait = media.job !== null || applying;
  return (
    <button type="button" className={`btn btn-primary ${small ? "btn-sm" : large ? "btn-lg" : ""}`} title={wait ? "Wait until the running job is finished" : undefined} disabled={updating || wait || !state.elevated} onClick={() => void installUpdate()}>
      <Icon name="download" size={small ? 14 : 16} /> {updating ? "Updating…" : "Update"}
    </button>
  );
}

/** Shown on the builder page: an old app would make an ISO with the old version in it. */
export function UpdateNotice() {
  const { update, run } = useStore();
  if (!update?.updateAvailable || !update.latest) return null;
  return (
    <div className="notice" role="status">
      <span>Raspberry X Manager {update.latest} is out. Update first, so your ISO gets the newest version.</span>
      <div className="notice-actions">
        <button type="button" className="btn btn-secondary btn-sm" onClick={() => void run(() => openLink("releases"))}>
          What is new
        </button>
        <UpdateButton small />
      </div>
    </div>
  );
}
