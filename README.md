<p align="center">
  <img src="docs/banner.webp" alt="Raspberry X OS: your PC, tuned for gaming. A lighter Windows 11 with all settings in one place." width="830">
</p>

<p align="center">
  <b>Your PC, tuned for gaming.</b><br>
  Raspberry X Manager turns the original Windows 11 from Microsoft into Raspberry X OS, and sets it up for your hardware.
</p>

<p align="center">
  <a href="https://github.com/mih7ael/raspberry-x-os/releases/latest"><b>⬇ Download Raspberry X Manager</b></a>
  &nbsp;·&nbsp;
  <a href="https://discord.gg/DSuF6XgXMG"><b>💬 Join the Discord</b></a>
</p>

> [!WARNING]
> The tweaks and settings of Raspberry X Manager are strictly intended for **Raspberry X OS**, installed with the ISO that the app builds. They are not meant for any other Windows and may cause problems there. On a normal PC, use the app only to create the ISO and the USB stick. Do not copy the app out of the ISO or try to skip the installation.

## How it works

Raspberry X Manager is one app with two jobs:

- **On a normal Windows 11 PC** it builds the Raspberry X OS ISO from a Windows ISO that you download from Microsoft, and writes it to a USB stick. It changes nothing else on that PC.
- **On Raspberry X OS** it sets up the PC and stays as the one place for tweaks, apps and Windows settings.

## Features

- **Profiles for your hardware.** Low-end, Balanced and High-end, each with its own Raspberry X power plan. The app checks your PC and suggests one.
- **Every tweak has a switch.** 197 registry settings, 20 services and 13 background tasks, each with a short explanation. Turn off what you do not want before you apply.
- **Less preinstalled software.** Choose which of the 64 apps on the list go. Microsoft Edge is removed by default and has its own switch.
- **Windows settings in one app.** Taskbar, Start menu, dark mode, display, sound, power, mouse, Wi-Fi, Bluetooth, startup apps and more.
- **Privacy.** App permissions, ad ID, telemetry and activity history. The microphone stays on for apps such as Discord.
- **Get apps.** Install browsers, game launchers and the driver app for your graphics card with one click.
- **Your own profiles.** Save your setup, export it as a file and share it with friends.
- **Checks after Windows updates.** If an update changed some tweaks, the app shows them and puts them back when you want.
- **You decide.** Microsoft Defender and Windows Update stay on until you change them.
- **Open source.** Raspberry X OS is open source, so everyone can see what each tweak does. The full project is released here soon.

## Setup

> **Back up your files first.** Installing an operating system clears the drive or partition that you choose.

You need a PC with Windows 11, a Windows 11 Pro license, and a USB stick with 16 GB or more. Everything on the stick is deleted.

### 1. Build the ISO

1. Download `RaspberryX-Manager-Setup-<version>.exe` from the [latest release](https://github.com/mih7ael/raspberry-x-os/releases/latest) and run it.
2. Download the Windows 11 ISO (x64) from [Microsoft](https://www.microsoft.com/software-download/windows11). In the app, **Tutorial** explains it with pictures.
3. Choose that ISO in the app. If you reinstall the same PC, also add its network drivers, so Wi-Fi works right away.
4. Build the ISO.

> **"Windows protected your PC"?** The setup file is not code-signed yet, so Windows SmartScreen warns about it. Click **More info → Run anyway**. GitHub shows the SHA-256 number of the file on the release page.

### 2. Install it

**With a USB stick (recommended):** write the ISO to the stick in the app, restart the PC and start from the stick. The key for the boot menu is often <kbd>F12</kbd>, <kbd>F11</kbd>, <kbd>F8</kbd> or <kbd>Esc</kbd>. Then follow Windows Setup.

**Without a stick, on the same PC:** right-click the ISO, choose **Mount** and open `setup.exe`. Choose **Change what to keep**, then **Nothing**. The ISO needs the same language as your Windows. This way is not fully tested yet.

### 3. First start

Raspberry X Manager opens by itself and guides you:

1. **Get ready.** Connect to the internet. The app checks whether Windows is up to date. If not, it opens Windows Update, and the setup goes on when the updates are in, also after a restart.
2. **Profile.** Take the suggested one or choose another.
3. **Windows Security.** Turn off four switches while the tweaks are applied. If you keep Defender, the app reminds you to turn them back on.
4. **Apply and restart.** Your PC is ready.

## Requirements

- 64-bit PC (x64). The ISO also installs on PCs without TPM 2.0 or Secure Boot, but Microsoft does not support that.
- Your own Windows 11 Pro license. Raspberry X does not activate Windows.
- Internet during the setup.

## Good to know

- Raspberry X is still new. Expect bugs, and use it at your own risk.
- Printing and the camera are off after applying a profile. Both can be turned on again.
- There is no finished ISO to download here, because Windows belongs to Microsoft. Please do not share yours.
- To go back to normal Windows, install the original ISO from Microsoft.
- The app looks for new versions of itself on GitHub. Windows updates come only from Windows itself.

## Bugs and feedback

Found a bug or have an idea? Post it on the [Discord](https://discord.gg/DSuF6XgXMG) or open an [issue](https://github.com/mih7ael/raspberry-x-os/issues).

## Open source

Raspberry X OS is open source, like the [RX Launcher](https://github.com/mih7ael/raspberry-x-launcher). The full project, with the app and all tweaks, is released in this repository soon.

## Third-party software

The Manager ships [wimlib](https://wimlib.net/) (GPLv3 / LGPLv3) to build the ISO. Its license texts are in the `Iso` folder of the app, and its source code is on the wimlib website.

Raspberry X is not connected to Microsoft or the Raspberry Pi Foundation. Game names and artwork in the banner belong to their owners.
