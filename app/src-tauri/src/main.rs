#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

//! RaspberryX.exe: setup, tweaks and Windows settings.

fn main() {
    raspberry_x::settings_app();
}
