// How to get the Windows 11 ISO, with a picture for every step. The pictures are drawn here: Microsoft's page
// looks different in every language, and screenshots of it do not belong in an open source app.
import type { ReactNode } from "react";
import { openLink } from "./api";
import { useStore } from "./store";
import { Icon, Modal } from "./ui";

/** A small web page. */
function Page({ children }: { children: ReactNode }) {
  return (
    <div className="pic" aria-hidden="true">
      <div className="pic-bar">
        <i /><i /><i />
        <span>microsoft.com/software-download/windows11</span>
      </div>
      <div className="pic-body">{children}</div>
    </div>
  );
}

const Field = ({ text }: { text: string }) => <span className="pic-field">{text}<b>⌄</b></span>;
/** The button of the step. The ring shows where to click. */
const Press = ({ text }: { text: string }) => <span className="pic-press">{text}</span>;

const STEPS: { title: string; text: string; picture: ReactNode }[] = [
  {
    title: "Choose the ISO",
    text: "Scroll down to “Disk Image (ISO) for x64 devices”. Choose Windows 11 in the list and click Confirm.",
    picture: <Page><strong>Download Windows 11 Disk Image (ISO) for x64 devices</strong><Field text="Windows 11 (multi-edition ISO for x64)" /><Press text="Confirm" /></Page>,
  },
  {
    title: "Choose your language",
    text: "Windows is installed in this language. Click Confirm again.",
    picture: <Page><strong>Select the product language</strong><Field text="English (United States)" /><Press text="Confirm" /></Page>,
  },
  {
    title: "Download it",
    text: "Click 64-bit Download and wait until your browser is finished. The file is big, so this can take a while.",
    picture: <Page><strong>Download</strong><span className="pic-line" /><Press text="64-bit Download" /></Page>,
  },
  {
    title: "Come back here",
    text: "The app finds the ISO in your Downloads folder by itself. If it does not, click “Choose an ISO file” and pick it.",
    picture: (
      <div className="pic is-files" aria-hidden="true">
        <div className="pic-bar"><span>Downloads</span></div>
        <div className="pic-body">
          <span className="pic-file is-picked">Win11_English_x64.iso</span>
          <span className="pic-file">Other files</span>
          <Press text="Open" />
        </div>
      </div>
    ),
  },
];

export function IsoGuide({ onClose }: { onClose: () => void }) {
  const { run } = useStore();
  return (
    <Modal title="Get Windows 11 from Microsoft" onClose={onClose} actions={
        <button type="button" className="btn btn-primary" onClick={() => void run(() => openLink("windows"))}>
          Open the Microsoft page <Icon name="link" size={14} />
        </button>
      }>
      <ol className="guide">
        {STEPS.map((step, i) => (
          <li key={step.title}>
            {step.picture}
            <h3><span className="guide-number">{i + 1}</span>{step.title}</h3>
            <p>{step.text}</p>
          </li>
        ))}
      </ol>
    </Modal>
  );
}
