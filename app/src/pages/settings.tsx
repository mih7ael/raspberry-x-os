// Customization, System, Network, Privacy and About. Every tab is a list of cards.
import { useEffect, useState } from "react";
import { customWallpaper, openDataFolder, openLink, openLogs, pickWallpaper } from "../api";
import wallpaper from "../assets/wallpaper.webp";
import { OptionCard, OptionRow } from "../options";
import { pageOf, type Go, type PageId } from "../sections";
import { errorText, useStore } from "../store";
import { Terms } from "../terms";
import type { } from "../types";
import { Card, Icon, Loading, PageHead, PictureTiles, Row, Logo, Mark } from "../ui";
import { DefenderBack, ProtectionReminder } from "../security";
import { buildDate, HAS_NEWS, NewsModal, UpdateButton, updateTitle } from "../update";
import { BiosTab } from "./bios";
import { BluetoothTab, ConnectionTab, WifiTab } from "./network";
import { AccentCard, AccountCard, AddressCard, CardPowerCard, CleanCard, CompactCard, FontsCard, HotspotCard, LanguageCards, LicenseCard, LockScreenCard, MixerCard, PointerCard, ProxyCard, RepairCard, ScaleCard, ScanCard, SpatialCard, ToolsCard, TouchpadCard, UndoCard, VpnCard } from "./parts";
import { DisplayCard, DrivesCard, PcCards, PowerCards, SoundCard, TimeZoneCard } from "./system";
import { WindowsLinks } from "./windows";

const groupOf = (page: PageId, tab: string) => pageOf(page).tabs.find((t) => t.id === tab)?.group ?? "";

function WallpaperCard() {
  const { options, changeOption, notify } = useStore();
  const [custom, setCustom] = useState("");
  const option = options?.find((o) => o.Key === "win|background");
  const fit = options?.find((o) => o.Key === "win|backgroundFit");
  const current = option?.Current;

  useEffect(() => void customWallpaper().then(setCustom, () => undefined), []);
  if (!option) return <Card title="Wallpaper"><Loading text="Reading your settings…" /></Card>;

  const pick = async () => {
    try {
      const picked = await pickWallpaper();
      if (!picked.ok) return notify({ kind: "err", text: picked.message || "This picture cannot be used." });
      if (!picked.path) return;
      setCustom(picked.url ?? "");
      await changeOption(option, "custom", { "win|backgroundPath": picked.path });
    } catch (e) {
      notify({ kind: "err", text: errorText(e) });
    }
  };
  const tiles = [
    { id: "raspberry", label: "Raspberry X", image: wallpaper, run: () => void changeOption(option, "raspberry") },
    { id: "custom", label: custom ? "My picture" : "Choose a picture", image: custom, run: () => void pick() },
    { id: "black", label: "Black", image: "", run: () => void changeOption(option, "black") },
  ];
  return (
    <Card title="Wallpaper">
      <PictureTiles label="Wallpaper" tiles={tiles} current={current} />
      {fit && <OptionRow option={fit} />}
    </Card>
  );
}

export function CustomizePage({ tab }: { tab: string }) {
  const group = groupOf("customize", tab);
  return (
    <>
      {tab === "homescreen" && <><WallpaperCard /><LockScreenCard /></>}
      {tab === "look" && <AccentCard />}
      <OptionCard key={tab} group={group} title={tab === "homescreen" ? "Desktop icons" : undefined} skip={["win|background", "win|backgroundFit"]} />
      {tab === "look" && <FontsCard />}
      {tab === "windowsbar" && <WindowsLinks pages={["taskbar"]} />}
    </>
  );
}

export function SystemPage({ tab }: { tab: string }) {
  const laptop = useStore().state.plan?.Hardware.IsLaptop ?? false;
  const group = groupOf("system", tab);
  return (
    <>
      {tab === "display" && <><DisplayCard /><ScaleCard /></>}
      {tab === "sound" && <><SoundCard /><SpatialCard /><MixerCard /></>}
      {tab === "power" && <PowerCards />}
      {tab === "region" && <><TimeZoneCard /><LanguageCards /></>}
      {tab === "accessibility" && <ToolsCard />}
      {tab === "storage" && <><DrivesCard /><CleanCard /><CompactCard /></>}
      {tab === "pc" && <><PcCards /><AccountCard /><UndoCard /></>}
      {tab === "bios" && <BiosTab />}
      {group && <OptionCard key={tab} group={group} title={{ sound: "More", power: "Start and shutdown", region: "Formats", storage: "Automatic", pc: "Advanced" }[tab]} />}
      {tab === "display" && <WindowsLinks pages={["nightlight", "display", "videoplayback"]} />}
      {tab === "notifications" && <WindowsLinks pages={["notifications"]} />}
      {tab === "region" && <WindowsLinks pages={["regionformatting"]} />}
      {tab === "accessibility" && <WindowsLinks pages={["easeofaccess-highcontrast", "easeofaccess-closedcaptioning"]} />}
      {tab === "input" && <><PointerCard />{laptop && <TouchpadCard />}<WindowsLinks pages={["pen"]} /></>}
      {tab === "pc" && <><LicenseCard /><RepairCard /><WindowsLinks pages={["yourinfo", "signinoptions", "otherusers", "printers", "camera"]} /></>}
    </>
  );
}

export function NetworkPage({ tab, go }: { tab: string; go: Go }) {
  if (tab === "wifi") return <><WifiTab go={go} /><OptionCard key={tab} group="Wi-Fi" title="Turn off completely" /></>;
  if (tab === "bluetooth") return <><BluetoothTab /><OptionCard key={tab} group="Bluetooth" title="Turn off completely" /></>;
  return (
    <>
      <ConnectionTab />
      <AddressCard />
      <CardPowerCard />
      <VpnCard />
      <HotspotCard />
      <ProxyCard />
      <OptionCard group="Network" title="More" />
      <WindowsLinks pages={["network-airplanemode"]} />
    </>
  );
}

export function PrivacyPage({ tab }: { tab: string }) {
  return (
    <>
      {tab === "security" && <><ProtectionReminder /><DefenderBack /></>}
      <OptionCard key={tab} group={groupOf("privacy", tab)} />
      {tab === "security" && <><ScanCard /><WindowsLinks pages={["windowsdefender"]} /></>}
    </>
  );
}

export function AboutPage() {
  const { state, run, notify, update, lookForUpdate } = useStore();
  const [checking, setChecking] = useState(false);
  const [terms, setTerms] = useState(false);
  const [news, setNews] = useState(false);
  const latest = update?.updateAvailable ? update.latest : null;

  const check = async () => {
    setChecking(true);
    try {
      const info = await lookForUpdate(true);
      if (!info.updateAvailable) notify(info.ok ? { kind: "ok", text: "Raspberry X Manager is up to date." } : { kind: "err", text: info.message || "GitHub could not be reached." });
    } catch (e) {
      notify({ kind: "err", text: errorText(e) });
    }
    setChecking(false);
  };
  return (
    <>
      <PageHead title="About" />
      <section className="settings-card about">
        <Logo className="about-word" />
        <Row title={latest ? updateTitle(update, state.version) : `Version ${state.version}`} text={latest ? `You have version ${state.version} of ${buildDate()}. The app closes for a moment and opens again. Your choices stay.` : buildDate()}>
          {latest ? (
            <>
              <button type="button" className="btn btn-secondary" onClick={() => void run(() => openLink("releases"))}>
                What is new
              </button>
              <UpdateButton />
            </>
          ) : (
            <>
              {HAS_NEWS && (
                <button type="button" className="btn btn-secondary" onClick={() => setNews(true)}>
                  What is new
                </button>
              )}
              <button type="button" className="btn btn-secondary" disabled={checking} onClick={() => void check()}>
                {checking ? "Checking…" : "Check for updates"}
              </button>
            </>
          )}
        </Row>
        <Row title="Website" text="raspberryx.net">
          <button type="button" className="btn btn-secondary btn-square" aria-label="Open the website" title="Open the website" onClick={() => void run(() => openLink("website"))}>
            <Mark height={16} />
          </button>
        </Row>
        <Row title="Documentation" text="Guides, FAQ and a list of every change">
          <button type="button" className="btn btn-secondary btn-square" aria-label="Open the documentation" title="Open the documentation" onClick={() => void run(() => openLink("docs"))}>
            <Icon name="file" size={18} />
          </button>
        </Row>
        <Row title="Help and bug reports" text="Our Discord server">
          <button type="button" className="btn btn-secondary btn-square" aria-label="Open Discord" title="Open Discord" onClick={() => void run(() => openLink("discord"))}>
            <Icon name="discord" size={18} />
          </button>
        </Row>
        <Row title="GitHub" text="All versions of Raspberry X Manager">
          <button type="button" className="btn btn-secondary btn-square" aria-label="Open GitHub" title="Open GitHub" onClick={() => void run(() => openLink("releases"))}>
            <Icon name="github" size={18} />
          </button>
        </Row>
        <Row title="Terms of Use" text="What Raspberry X Manager changes, your risks, and the limits of our liability">
          <button type="button" className="btn btn-secondary" onClick={() => setTerms(true)}>
            Read
          </button>
        </Row>
        <Row title="Files" text={state.baseDir}>
          <button type="button" className="btn btn-secondary" onClick={() => void run(openLogs)}>
            Logs
          </button>
          <button type="button" className="btn btn-secondary" onClick={() => void run(openDataFolder)}>
            App folder
          </button>
        </Row>
      </section>
      {news && <NewsModal onClose={() => setNews(false)} />}
      {terms && <Terms onClose={() => setTerms(false)} />}
    </>
  );
}
