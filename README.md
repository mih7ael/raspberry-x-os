<h1 align="center">
  <img src="docs/images/banner.webp" alt="Raspberry X OS: Windows 11 for gaming" width="830">
</h1>

<p align="center">
  <a href="https://raspberryx.net"><img alt="Website: visit" src="https://img.shields.io/badge/Website-Visit-E3114B?style=for-the-badge&logo=googlechrome&logoColor=white"></a>
  <a href="https://discord.gg/DSuF6XgXMG"><img alt="Discord: join" src="https://img.shields.io/badge/Discord-Join-E3114B?style=for-the-badge&logo=discord&logoColor=white"></a>
  <a href="https://raspberryx.net/docs/"><img alt="Documentation: read" src="https://img.shields.io/badge/Documentation-Read-E3114B?style=for-the-badge&logo=readthedocs&logoColor=white"></a>
  <a href="https://github.com/mih7ael/raspberry-x-os/releases/latest"><img alt="Download the latest version" src="https://img.shields.io/github/v/release/mih7ael/raspberry-x-os?style=for-the-badge&label=Download&logo=github&logoColor=white&color=E3114B"></a>
</p>

<p align="center">A clean Windows 11 for gaming, with your settings in one place.</p>

<p align="center">
  <img src="docs/images/manager-tour.webp" alt="A tour of Raspberry X Manager: the start page, installing on this PC, home, profiles, every tweak, customization, system, network, apps, privacy, updates, creating an ISO and about" width="830">
</p>

## Two ways to use it

| | Fresh install (recommended) | Install on this PC |
| --- | --- | --- |
| How | The app makes an ISO or a USB stick, and you install Windows from it. | The app puts the tweaks on the Windows you have now. No USB stick. |
| Your files and programs | Deleted from the drive you choose | Stay |
| Result | The cleanest Windows. The tweaks are made and tested for it. | Old programs, drivers and settings stay and still use memory and time. |
| Read more | [Create the ISO](docs/install/create-iso.md) | [Install on this PC](docs/install/install-on-this-pc.md) |

Both ways use the same app with the same profiles, tweaks and settings.

## Install Raspberry X OS

1. Download `RaspberryX-Manager.exe` from the [latest release](https://github.com/mih7ael/raspberry-x-os/releases/latest) and open it. It needs no installation.
2. Choose **Create an ISO**. The app shows you how to get Windows 11 from Microsoft, asks a few questions and writes the USB stick.
3. Back up your files, start the PC from the stick and install Windows. The first setup opens by itself, updates Windows and applies the tweaks.

> [!NOTE]
> The app is not signed, so Windows may show **"Windows protected your PC"**. Click **More info**, then **Run anyway**. Only do this with the file from our releases page.

> [!IMPORTANT]
> The tweaks are made and tested for a **fresh install** of Raspberry X OS. **Install on this PC** also works on a Windows that you already use, but a program or setting can act differently there. Back up your files first. To get rid of every change, Windows has to be installed again.

> [!WARNING]
> Installing from the USB stick deletes everything on the drive you choose.

For the fresh install you need a 64-bit PC and a USB stick with 16 GB or more. Read [Before you start](docs/install/before-you-start.md) first, then follow the [install guide](docs/install/create-iso.md).

## What it changes

| Area | What Raspberry X does | Read more |
| --- | --- | --- |
| Performance | Fewer background services and tasks, and a power plan for your hardware. | [Profiles](docs/app/profiles.md), [services](docs/catalog/services.md) |
| Privacy | Less telemetry, no ad ID, no Recall. App permissions are off, except the microphone. | [Tweaks](docs/catalog/tweaks.md) |
| Clean Windows | Removes Edge, Copilot, OneDrive and other apps. You choose which ones. | [Apps](docs/catalog/apps.md) |
| Control | 220 Windows settings in one app, from the taskbar to Windows Update. | [Settings](docs/catalog/settings.md) |
| Security | Microsoft Defender, the firewall and Windows Update stay on until you change them. | [Security](docs/app/security.md) |

How much faster your games run depends on your PC. Our [benchmark](docs/benchmark.md) shows Fortnite on RX OS and on a normal Windows 11. Some features are off after the setup, such as printing and the camera. You can turn each one on again.

## See every change

Nothing is hidden. The documentation lists every [registry value and command](docs/catalog/tweaks.md), every [service and task](docs/catalog/services.md) and every [app](docs/catalog/apps.md). In the app, each tweak has its own switch and an explanation.

The app runs on your PC and collects no data about you.

## Help and bugs

Read the [documentation](https://raspberryx.net/docs/) and the [FAQ](docs/faq.md) first. The documentation is also here on GitHub, in the folder [`docs`](docs/README.md). For questions, ideas and bugs, join our [Discord](https://discord.gg/DSuF6XgXMG). Bugs are only reported there.

## Open source

The whole app and every tweak are here, under the [GPL-3.0 license](LICENSE). You may use, change and share the code, and your version has to stay open source too. Please give it its own name and logo.

| Folder | What is in it |
| --- | --- |
| [`app`](app) | Raspberry X Manager: Tauri, Rust, React and TypeScript |
| [`payload/RaspberryX/Tweaks`](payload/RaspberryX/Tweaks) | Every tweak and setting as a readable list |
| [`payload/RaspberryX`](payload/RaspberryX) | The engine that applies them, and the ISO and USB tools |
| [`tools`](tools) | Build script and tests |
| [`benchmark`](benchmark) | The CapFrameX recordings of our [benchmark](docs/benchmark.md) |

[Build it yourself](docs/building.md) explains how to make the app from the code.

## Good to know

- There is no finished ISO to download, because Windows belongs to Microsoft. Please do not share yours.
- Raspberry X does not activate Windows.
- Raspberry X is not connected to Microsoft or the Raspberry Pi Foundation. Game names and artwork belong to their owners.
