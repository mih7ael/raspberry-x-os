#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

//! RaspberryX-Taskbar.exe: the desktop widget host. It keeps running while the settings app is closed.
//! The custom taskbar is removed for now (anti-cheat); this program only draws the widgets.

fn main() {
    raspberry_x::taskbar_app();
}
