import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import { saveError } from "./api";
import { noBrowser } from "./noBrowser";
import "./styles.css";

noBrowser();
window.addEventListener("error", (e) => saveError("page", e.message));
window.addEventListener("unhandledrejection", (e) => saveError("page", String(e.reason)));

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
