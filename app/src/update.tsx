// The update of Raspberry X Manager itself.
import { openLink } from "./api";
import news from "./news.json";
import { useStore } from "./store";
import type { UpdateInfo } from "./types";
import { Icon, Modal } from "./ui";

/** The number of this build. It goes up with every file for the release, also when the version stays. */
export const BUILD = String(news.build);
export const buildDate = () => new Date(`${news.date}T12:00:00`).toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric" });

/** The version can be the same, because the file of a release is sometimes replaced. */
export const updateTitle = (update: UpdateInfo | null | undefined, version: string) => (update?.latest && update.latest !== version ? `Version ${update.latest} is out` : "An update is available");

// "?news=16" in the browser preview shows how a long list looks. The real app has only its own list.
const NEWS: string[] = import.meta.env.MODE === "mock" ? Array.from({ length: Number(new URLSearchParams(location.search).get("news")) || news.news.length }, (_, i) => (news.news as string[])[i] ?? `Example ${i + 1}: this is a new feature or a fix, written in one short sentence.`) : news.news;

/** An update with only small changes has an empty list. Then the app shows nothing about it. */
export const HAS_NEWS = NEWS.length > 0;

export function NewsList() {
  return (
    <ul className="news-list">
      {NEWS.map((text) => <li key={text}>{text}</li>)}
    </ul>
  );
}

/** Shown once after an update that has no more steps, and from the About page. */
export function NewsModal({ onClose }: { onClose: () => void }) {
  return (
    <Modal title="What's new" sub={buildDate()} onClose={onClose} actions={<button type="button" className="btn btn-primary" onClick={onClose}>OK</button>}>
      <NewsList />
    </Modal>
  );
}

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
  const { state, update, run } = useStore();
  if (!update?.updateAvailable || !update.latest) return null;
  return (
    <div className="notice" role="status">
      <span>{updateTitle(update, state.version)}. Update first, so your ISO gets the newest version.</span>
      <div className="notice-actions">
        <button type="button" className="btn btn-secondary btn-sm" onClick={() => void run(() => openLink("releases"))}>
          What is new
        </button>
        <UpdateButton small />
      </div>
    </div>
  );
}
