# The app

[Documentation](../README.md) › The app

Raspberry X Manager is the settings app of your PC. Open it from the desktop, the taskbar or the Start menu. Press <kbd>Ctrl</kbd> + <kbd>F</kbd> to search for a setting.

<img src="../images/app-home.webp" alt="The home page with quick links and the hardware of the PC" width="720">

| Page | What you find there |
| --- | --- |
| **Home** | Quick links and your hardware |
| **Profiles** | Low-end, Balanced and High-end |
| **Tweaks** | A switch for every tweak, service, background task and command |
| **Customization** | Taskbar, Start, wallpaper, colors, File Explorer and the right-click menu |
| **System** | Display, sound, power, mouse, keyboard, gaming, performance, notifications, accessibility, time and region, storage, this PC and BIOS help |
| **Network** | Wi-Fi, Bluetooth, DNS, VPN, hotspot and power saving of the network card |
| **Apps** | Install and remove apps, startup apps and Microsoft apps |
| **Privacy** | App permissions, security and data |
| **Updates** | Windows updates and how they are installed |
| **Install Raspberry X OS** | Create an ISO or a USB stick |
| **About** | Version, updates of the app, our website, Discord, the logs and the Terms of Use |

## Settings and tweaks

A **setting** changes at once when you click it. If it needs a restart or a new sign-in, the app says so. The full list is in [Windows settings in the app](../catalog/settings.md).

**Tweaks** are collected first and changed together when you click Apply. The labels show what to expect:

- **Safe**: you lose nothing you would notice.
- **Feature off**: safe, but it turns off something you may use.
- **Risky**: only on some settings, never on a tweak of a profile. The app asks you first.

If you turn off a tweak that already ran, it is left out the next time. Its old value does not come back by itself. **Revert changes** under **System** > **This PC** brings back all old values at once.

If the app closes while it applies a profile, the tweaks still finish in the background. Open the app and apply again: it waits until the first one is done, so two never run at the same time.

## Get apps

**Apps > Get apps** installs these with one click:

- **Browsers:** Google Chrome, Mozilla Firefox
- **Games:** Steam, Epic Games Launcher, GOG Galaxy, EA app, Ubisoft Connect, Battle.net, Roblox, Minecraft Launcher
- **Other:** RX Launcher, Discord, Spotify, OBS Studio, 7-Zip, WinRAR, MSI Afterburner

Click **Cancel** to stop an app that is waiting or downloading. When its setup already runs, it cannot be cancelled anymore, because that could break the app. Uninstall it afterwards instead.

The page also shows the driver app for your graphics card (NVIDIA, AMD or Intel). For AMD it opens their website, because AMD does not let apps download it.

## BIOS

**System > BIOS** explains settings such as XMP, EXPO and Resizable BAR, and can restart into the BIOS. The app never changes a BIOS value.
