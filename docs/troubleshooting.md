# Fix a problem

[Documentation](README.md) › Fix a problem

## Create the ISO

**Windows protected your PC.** The app is not signed yet. Click **More info**, then **Run anyway**.

**The app does not accept my ISO.** It must be an original Windows 11 for x64 from Microsoft, version 25H2 or newer. ISOs that somebody else changed do not work.

**"An Application Control policy has blocked this file."** Smart App Control of Windows blocked a part of an older version of the app. Download the [newest version](https://github.com/mih7ael/raspberry-x-os/releases/latest) again. If it still happens, create the ISO on another PC, or write to us on Discord.

**My USB stick is not in the list.** It needs 16 GB or more and must not have Windows on it. Plug it in directly, not through a hub.

## Install Windows

**The PC starts the old Windows.** Open the boot menu right after the restart and choose the stick. Many PCs use <kbd>F12</kbd>, <kbd>F11</kbd>, <kbd>F8</kbd> or <kbd>Esc</kbd>.

**No drive is shown.** Windows needs the storage driver of your PC. This happens on some laptops with Intel RST or VMD. Get the driver from the maker of the PC, copy it to the stick and click **Load Driver**.

**Windows Setup starts again after a restart.** The PC started from the stick a second time. Remove the stick and restart.

## First setup

**No internet.** Use a network cable, or install the network driver from a USB stick with **Open files**.

**The updates do not finish.** Click **Try again**. If the app asks for a restart, do that first.

**Applying stopped halfway.** Restart the PC. The setup opens again with your choices, and you click **Continue & apply**.

## Install on this PC

**The app says that it cannot be installed on this PC.** The page shows the reason. [Install on this PC](install/install-on-this-pc.md#what-you-need) lists what the PC needs.

**The restore point could not be made.** System Restore can be blocked or the drive can be full. Free some space and try again, or turn the restore point off and make your own backup.

## After the setup

**Wired internet drops for a moment.** Turn off **Network > Connection > Network card power saving**. The internet is gone for a few seconds while Windows restarts the network card. You only see this switch when your network card has this setting.

**A game or program has a problem.** Turn a setting you changed back to its default. The defaults are in [Windows settings in the app](catalog/settings.md). Then restart the PC.

**Voice chat works, but the camera does not.** Turn on the camera under **Privacy > App permissions**.

**A setting changes back by itself.** A Windows update can do that. Open the app, it shows what changed.

## Report a bug

Bugs are only reported on our [Discord](https://discord.gg/DSuF6XgXMG). Please write:

- What you did and what happened
- The version of the app (**About**) and of Windows
- Your profile and your hardware (**Home**)
- A picture of the problem, if you have one

The logs are in `C:\RaspberryX\Logs`. Errors of the app are in `errors.log`. On a normal Windows this file is in `C:\ProgramData\Raspberry X Manager`. The app never sends it anywhere. The logs contain details about your PC, so look at them before you share one, and never post a password or a license key.
