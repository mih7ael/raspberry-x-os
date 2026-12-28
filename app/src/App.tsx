import { Component, useEffect, useRef, useState, type ReactNode } from "react";
import { finishAppUpdate, openLink, setFocusMode, windowReady } from "./api";
import { Maker } from "./maker";
import { AppsPage } from "./pages/apps";
import { HomePage } from "./pages/home";
import { ProfilesPage } from "./pages/profiles";
import { AboutPage, CustomizePage, NetworkPage, PrivacyPage, SystemPage } from "./pages/settings";
import { TweaksPage } from "./pages/tweaks";
import { UpdatesPage } from "./pages/updates";
import { PAGES, pageOf, searchSettings, type Go, type PageId, type Place } from "./sections";
import { Setup } from "./setup";
import { errorText, StoreProvider, useStore } from "./store";
import { TweakCheck } from "./tweakcheck";
import { BUILD, HAS_NEWS, NewsModal, UpdateButton, updateTitle } from "./update";
import { Icon, Logo, PageHead, Tabs, TitleBar } from "./ui";

function Sidebar({ page, go }: { page: PageId; go: Go }) {
  const { state, run, updates, update, options } = useStore();
  const pages = PAGES.filter((p) => p.id !== "about");
  const off = options?.find((o) => o.Key === "win|windowsUpdates")?.Current === "off";
  const waiting = off ? 0 : (updates?.waiting?.length ?? 0);
  const item = (id: PageId) => {
    const p = pageOf(id);
    return (
      <button key={id} type="button" className={`nav-item ${page === id ? "is-active" : ""}`} aria-current={page === id ? "page" : undefined} onClick={() => go(id)}>
        <Icon name={p.icon} size={18} />
        <span>{p.label}</span>
        {id === "updates" && waiting > 0 && <span className="nav-count">{waiting}</span>}
      </button>
    );
  };
  return (
    <nav className="sidebar" aria-label="Main">
      <div className="brand" data-tauri-drag-region>
        <Logo />
      </div>
      <div className="nav">{pages.map((p) => item(p.id))}</div>
      <div className="sidebar-fill" data-tauri-drag-region />
      {update?.updateAvailable && update.latest && (
        <div className="sidebar-update">
          <span>{updateTitle(update, state.version)}</span>
          <UpdateButton small />
          <button type="button" className="btn btn-secondary btn-sm" onClick={() => void run(() => openLink("releases"))}>
            What is new
          </button>
        </div>
      )}
      <div className="nav nav-end">{item("about")}</div>
    </nav>
  );
}

function Search({ go }: { go: Go }) {
  const { options } = useStore();
  const [query, setQuery] = useState("");
  const [at, setAt] = useState(0);
  const input = useRef<HTMLInputElement>(null);
  const hits = searchSettings(query, options ?? []);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.ctrlKey && e.key.toLowerCase() === "f") {
        e.preventDefault();
        input.current?.select();
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const open = (index: number) => {
    if (!hits[index]) return;
    go(hits[index].page, hits[index].tab);
    setQuery("");
    input.current?.blur();
  };

  return (
    <div className="search titlebar-search">
      <Icon name="search" size={15} />
      <input
        ref={input}
        type="search"
        placeholder="Find a setting"
        aria-label="Find a setting"
        title="Ctrl+F"
        spellCheck={false}
        value={query}
        onChange={(e) => {
          setQuery(e.target.value);
          setAt(0);
        }}
        onBlur={() => setQuery("")}
        onKeyDown={(e) => {
          if (e.key === "Escape") e.currentTarget.blur();
          if (e.key === "Enter") open(at);
          if (e.key === "ArrowDown" || e.key === "ArrowUp") {
            e.preventDefault();
            setAt((i) => Math.max(0, Math.min(hits.length - 1, i + (e.key === "ArrowDown" ? 1 : -1))));
          }
        }}
      />
      {query.trim() && (
        <div className="search-results">
          {hits.length === 0 && <p className="empty">Nothing found</p>}
          {hits.map((hit, i) => (
            // Mouse down keeps the focus in the field, so the list is still there for the click.
            <button key={hit.page + hit.tab + hit.title} type="button" className={i === at ? "is-active" : ""} onMouseDown={(e) => e.preventDefault()} onMouseEnter={() => setAt(i)} onClick={() => open(i)}>
              <span>{hit.title}</span>
              <small title={hit.where}>{hit.where.split(" › ").pop()}</small>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

function Shell() {
  const { state, applying, lookForUpdate } = useStore();
  const [place, setPlace] = useState<Place>({ page: "home", tab: "" });
  const { page, tab } = place;
  // Every page opens on the tab that was used last.
  const last = useRef<Partial<Record<PageId, string>>>({});
  const go: Go = (next, nextTab) => {
    const chosen = nextTab || last.current[next] || pageOf(next).tabs[0]?.id || "";
    last.current[next] = chosen;
    setPlace({ page: next, tab: chosen });
  };
  const { label, tabs } = pageOf(page);
  const content = useRef<HTMLDivElement>(null);

  useEffect(() => {
    void windowReady();
    lookForUpdate().catch(() => undefined);
  }, [lookForUpdate]);
  useEffect(() => {
    // Newer WebView2 versions return a promise here, which must not become the cleanup of the effect.
    content.current?.scrollTo(0, 0);
  }, [page, tab]);

  return (
    <div className="app">
      <Sidebar page={page} go={go} />
      <div className="main">
        <TitleBar>
          <Search go={go} />
        </TitleBar>
        <div className="content" ref={content}>
          <main className="page" key={page}>
            {page === "home" && <HomePage go={go} />}
            {/* Tweaks and Updates have buttons next to the title, so they draw it themselves. */}
            {tabs.length > 0 && page !== "tweaks" && page !== "updates" && (
              <>
                <PageHead title={label} />
                <Tabs label={label} tabs={tabs} value={tab} onChange={(id) => go(page, id)} />
              </>
            )}
            {page === "profiles" && <ProfilesPage />}
            {page === "tweaks" && <TweaksPage key={state.appliedAt} tab={tab} go={go} />}
            {page === "customize" && <CustomizePage tab={tab} />}
            {page === "system" && <SystemPage tab={tab} />}
            {page === "network" && <NetworkPage tab={tab} go={go} />}
            {page === "apps" && <AppsPage tab={tab} />}
            {page === "privacy" && <PrivacyPage tab={tab} />}
            {page === "updates" && <UpdatesPage tab={tab} go={go} />}
            {page === "iso" && <Maker embedded />}
            {page === "about" && <AboutPage />}
          </main>
        </div>
      </div>
      <TweakCheck />
      {applying && (
        <div className="modal-backdrop">
          <div className="modal modal-small applying" role="alertdialog" aria-modal="true" aria-label="Applying tweaks">
            <span className="spinner spinner-lg" />
            <h2 className="confirm-title">Applying tweaks</h2>
            <p className="modal-text">This can take a few minutes. Keep your PC on.</p>
          </div>
        </div>
      )}
    </div>
  );
}

function ToastView() {
  const { toast, notify } = useStore();
  if (!toast) return null;
  return (
    <div className={`toast ${toast.kind}`} role={toast.kind === "err" ? "alert" : "status"}>
      <Icon name={toast.kind === "err" ? "alert" : "check"} size={16} />
      <span>{toast.text}</span>
      {toast.action && (
        <button type="button" className="btn btn-secondary btn-sm" onClick={toast.action.run}>
          {toast.action.label}
        </button>
      )}
      <button type="button" className="icon-btn" aria-label="Dismiss" onClick={() => notify(null)}>
        <Icon name="x" size={14} />
      </button>
    </div>
  );
}

function Root() {
  const { state, setState } = useStore();
  const [news, setNews] = useState(false);
  const [setup, setSetup] = useState(state.rxOs && !state.setupDone);
  const [updateLater, setUpdateLater] = useState(false);
  // Kept from the start on, so the last page of the update stays open after the apply.
  // With Windows updates turned off, an update of only the app has no more steps.
  const updatesOff = state.config.windows["win|windowsUpdates"] === "off";
  const [afterUpdate] = useState(state.rxOs && state.setupDone && (state.newTweaks || (state.appUpdated && !updatesOff)));
  // Every update tells that it is done, also when only the app itself changed.
  useEffect(() => {
    const before = localStorage.getItem("version");
    const same = before === state.version && localStorage.getItem("build") === BUILD;
    localStorage.setItem("version", state.version);
    localStorage.setItem("build", BUILD);
    // The page after an update shows the list itself. The first setup shows nothing.
    if (HAS_NEWS && before && !same && !afterUpdate && !setup) setNews(true);
    if (state.appUpdated && !afterUpdate) void finishAppUpdate().then(() => setState({ appUpdated: false }), () => undefined);
    // Only once, when the app opens.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  return (
    <>
      {!state.rxOs ? <Maker /> : setup ? <Setup onEnter={() => setSetup(false)} /> : afterUpdate && !updateLater ? <Setup afterUpdate onEnter={() => setUpdateLater(true)} /> : <Shell />}
      {news && <NewsModal onClose={() => setNews(false)} />}
      <ToastView />
    </>
  );
}

function Fatal({ message }: { message: string }) {
  useEffect(() => {
    void setFocusMode(false).catch(() => undefined).then(windowReady);
  }, []);
  return (
    <div className="window">
      <TitleBar />
      <div className="setup-state">
        <span className="error-mark">
          <Icon name="alert" size={24} />
        </span>
        <h1>Something went wrong</h1>
        <p className="setup-error wrap">{message}</p>
        <p className="setup-lead">If this happens at every start, check that RaspberryX.exe and Tweaker.ps1 are in the same folder.</p>
        <button type="button" className="btn btn-primary" onClick={() => location.reload()}>
          Try again
        </button>
      </div>
    </div>
  );
}

/** A page that crashes shows an error, not an empty window. */
class ErrorBoundary extends Component<{ children: ReactNode }, { message: string }> {
  state = { message: "" };
  static getDerivedStateFromError(e: unknown) {
    return { message: errorText(e) || "Unknown error" };
  }
  render() {
    return this.state.message ? <Fatal message={this.state.message} /> : this.props.children;
  }
}

export default function App() {
  const [fatal, setFatal] = useState("");
  if (fatal) return <Fatal message={fatal} />;
  return (
    <ErrorBoundary>
      <StoreProvider onFatal={setFatal}>
        <Root />
      </StoreProvider>
    </ErrorBoundary>
  );
}
