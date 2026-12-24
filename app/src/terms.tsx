// The terms. The text exists only once, in terms.txt.
import { useState, type ReactNode } from "react";
import text from "./terms.txt?raw";
import { Modal } from "./ui";

const PARTS = text.replace(/\r/g, "").trim().split("\n\n").slice(1).map((part) => part.split("\n"));

export function Terms({ onClose }: { onClose: () => void }) {
  return (
    <Modal title="Terms of Use" onClose={onClose}>
      {PARTS.map(([title, ...lines]) => (
        <section key={title} className="terms">
          <h3>{title}</h3>
          <p>{lines.join(" ")}</p>
        </section>
      ))}
    </Modal>
  );
}

/** A link inside a sentence that opens the terms. */
export function TermsLink({ className = "text-link", icon }: { className?: string; icon?: ReactNode }) {
  const [open, setOpen] = useState(false);
  return (
    <>
      <button type="button" className={className} onClick={(e) => { e.preventDefault(); setOpen(true); }}>
        {icon}
        Terms of Use
      </button>
      {open && <Terms onClose={() => setOpen(false)} />}
    </>
  );
}
