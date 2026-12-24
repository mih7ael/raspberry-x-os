// Pages of the Windows Settings app, with the reason why Raspberry X does not replace them.
import { openSettingsPage } from "../api";
import { useStore } from "../store";
import { Card, Icon, Row } from "../ui";

const PAGES: [string, string, string][] = [
  ["windowsdefender", "Windows Security", "Windows protects virus and firewall settings against changes by other apps."],
  ["nightlight", "Night light", "Windows has no official way for other apps to change this."],
  ["defaultapps", "Default apps", "Windows blocks other apps from choosing your browser and players."],
  ["taskbar", "Widgets button", "Windows protects this switch. The Widgets app has to be installed."],
  ["pen", "Pen and Windows Ink", "Depends on your pen."],
  ["display", "Brightness and arranging screens", "Only laptop screens have brightness in Windows."],
  ["printers", "Printers and scanners", "Windows looks for printers and their drivers. Turn on Printing first."],
  ["camera", "Camera", "Depends on your camera."],
  ["notifications", "Notifications per app", "Windows keeps this list for itself."],
  ["yourinfo", "Your account", "Only Windows may change accounts."],
  ["signinoptions", "PIN, password and fingerprint", "Only Windows may see how you sign in."],
  ["otherusers", "Other users", "Only Windows may add accounts."],
  ["remotedesktop", "Remote Desktop", "Windows also has to open the firewall for it."],
  ["regionformatting", "Country", "Windows changes the Store and other apps with it."],
  ["network-airplanemode", "Airplane mode", "Windows has no official way for other apps to change this."],
  ["easeofaccess-highcontrast", "Contrast themes", "Windows has to load every color again."],
  ["easeofaccess-closedcaptioning", "Captions", "Windows shows a preview while you choose."],
  ["videoplayback", "Video playback", "Depends on your graphics card and screen."],
];

function PageRow({ page }: { page: [string, string, string] }) {
  const { run } = useStore();
  const [id, name, why] = page;
  return (
    <Row title={name} text={why}>
      <button type="button" className="btn btn-secondary btn-sm" onClick={() => void run(() => openSettingsPage(id))}>
        Open <Icon name="link" size={14} />
      </button>
    </Row>
  );
}

export function WindowsLinks({ pages }: { pages: string[] }) {
  return <Card title="Only in Windows">{pages.map((id) => <PageRow key={id} page={PAGES.find((p) => p[0] === id)!} />)}</Card>;
}
