import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import { noBrowser } from "./noBrowser";
import "./styles.css";

noBrowser();

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
