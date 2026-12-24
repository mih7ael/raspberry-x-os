// The window is a web view. This turns off the parts that belong to a web browser:
// the right-click menu (Back, Refresh, Print) and the reload, print, find and zoom keys.
// Text fields keep their menu, so copy and paste still work there.

const TEXT = "input:not([type=checkbox]):not([type=radio]):not([type=range]):not([type=button]), textarea, [contenteditable=true]";

export function isBrowserKey(e: Pick<KeyboardEvent, "key" | "ctrlKey" | "altKey">) {
  const key = e.key.toLowerCase();
  if (["f3", "f5", "f7", "browserrefresh", "browserback", "browserforward"].includes(key)) return true;
  if (e.altKey && !e.ctrlKey) return key === "arrowleft" || key === "arrowright";
  return e.ctrlKey && !e.altKey && ["r", "p", "f", "g", "j", "s", "u", "+", "-", "=", "0"].includes(key);
}

export function noBrowser() {
  window.addEventListener("contextmenu", (e) => {
    if (!(e.target instanceof Element && e.target.closest(TEXT))) e.preventDefault();
  });
  window.addEventListener("keydown", (e) => isBrowserKey(e) && e.preventDefault(), true);
  window.addEventListener("wheel", (e) => e.ctrlKey && e.preventDefault(), { passive: false });
}
