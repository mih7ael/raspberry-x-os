# Raspberry X OS

Raspberry X Manager for Windows 11.

- **On a normal Windows 11 PC** it builds the Raspberry X OS ISO from an ISO that you download from Microsoft, and writes it to a USB stick.
- **On Raspberry X OS** it sets up the PC: Windows updates, a profile for your hardware, tweaks, privacy, apps and Windows settings in one place.

## Download

Get `RaspberryX-Manager-Setup-<version>.exe` from the [latest release](https://github.com/mih7ael/raspberry-x-os/releases/latest). The file is not signed, so Windows can show a warning. GitHub lists its SHA-256 number next to the file.

This is an early test version. Use it at your own risk and back up your files before you install an operating system. There is no Windows ISO here, and you need your own Windows license.

## Third-party software

The Manager ships [wimlib](https://wimlib.net/) (GPLv3 / LGPLv3) to build the ISO. Its license texts are in the `Iso` folder of the app, and its source code is on the wimlib website.

Raspberry X is not connected to Microsoft or the Raspberry Pi Foundation.
