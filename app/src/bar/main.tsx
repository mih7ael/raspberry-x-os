// Pages of RaspberryX-Taskbar.exe. They do not load the settings app.
// The custom taskbar is removed for now: the real program only shows the desktop widgets page.
// The bar and menu pages stay for the browser mock and a later fix.
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { getCurrentWindow } from "@tauri-apps/api/window";
import { inTauri } from "../api";
import "../styles.css";
import { DeskApp } from "./desk";
import { MenuApp } from "./menu";
import { BarApp } from "./window";

const label = inTauri ? getCurrentWindow().label : new URLSearchParams(location.search).get("window");
document.documentElement.classList.add("is-bar");

const page = inTauri
  ? label === "desk" && <DeskApp />
  : label === "menu" ? <MenuApp /> : label === "desk" ? <DeskApp /> : <BarApp />;

createRoot(document.getElementById("root")!).render(<StrictMode>{page}</StrictMode>);
