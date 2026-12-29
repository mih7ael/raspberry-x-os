# Install on this PC

[Documentation](../README.md) › Install on this PC

This way puts the tweaks and the whole app on the Windows 11 you have now. You need no USB stick, and your files and programs stay.

> [!IMPORTANT]
> A [fresh install](before-you-start.md) is better. The tweaks are made and tested for it. On a Windows that was in use, old programs, drivers and settings stay and still use memory and time, and a program can act differently after the tweaks.

## What you need

- Windows 11 Pro on a 64-bit PC (x64), installed on drive C:. Windows 11 Home does not work.
- Administrator rights and internet.
- No other antivirus. Uninstall it first, or turn it off until the setup is finished.
- A backup of your files on another drive or in the cloud.

It does not work on a PC that belongs to a company or school network, or when the folder `C:\RaspberryX` already exists.

## 1. Make your choices

<img src="../images/install-on-this-pc.webp" alt="The page Install on this PC with the things to know and the first choices" width="720">

1. Download `RaspberryX-Manager.exe` from the [latest release](https://github.com/mih7ael/raspberry-x-os/releases/latest) and open it.
2. Click **Install on this PC**.
3. **Before you install:** read what happens. Everything Raspberry X OS changes is applied to your PC. It replaces your wallpaper, taskbar and Start pins, and turns off printing, the camera and location. You can change this later in the app. The name of your account stays. The app creates a restore point first, unless you turn that off.
4. **Settings:** choose if Microsoft Defender, the processor protections, memory integrity, Windows updates and drivers from Windows Update stay on. These are the same questions as for the ISO. [Settings in Create the ISO](create-iso.md#4-settings) explains them.
5. **Apps:** tick an app to keep it. The others are removed. At the start only the Microsoft Store is ticked. You can also choose a browser to install. Edge is removed unless you keep it.
6. Click **Continue**, read the warning and click **Install anyway**.

> [!WARNING]
> OneDrive is removed unless you keep it. Its files stop syncing, and files that are only online are no longer on this PC. You find them on onedrive.com. Other removed apps lose what you saved in them, for example notes in Sticky Notes that you did not sync.

Removed apps do not come back with the restore point.

The app is now in `C:\RaspberryX`, with a shortcut on the desktop and an icon on the taskbar. The taskbar closes and opens once for this, and open folder windows close. No tweak has run yet.

## 2. Finish the setup

The setup has the same steps as after a fresh install: Windows updates, profile, Windows Security and apply. [First setup](first-setup.md) explains each one. There are two differences: you can close the window and go on later, and the PC restarts only after your click. If Windows updates need a restart, the setup opens again by itself after it.

> [!IMPORTANT]
> Turn the four switches of Windows Security on again after the setup. The app reminds you until you do.

## Later

You have the whole app now, with every page. If you apply a profile again under **Profiles**, it overwrites your settings and your look too. The app shows a list of the changes first.

## Go back

Most tweaks and settings have a switch in the app. **Revert changes** under **System** > **This PC** brings back the old Windows settings and leaves your files and apps alone. Removed apps do not come back. The restore point brings back the Windows settings of that day. To get rid of every change, install Windows again.
