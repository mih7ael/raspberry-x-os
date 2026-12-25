# Install Windows

[Documentation](../README.md) › Install Windows

**▶ Video:** [watch this part on YouTube](https://youtu.be/3MSkb7v6pfs?t=197)

## With the USB stick

1. Plug the stick into the PC and restart it.
2. Open the boot menu: press its key again and again right after the restart. It is often <kbd>F12</kbd>, <kbd>F11</kbd>, <kbd>F8</kbd> or <kbd>Esc</kbd>. The right key depends on your PC.
3. Choose the USB stick. Its name often starts with `UEFI`.
4. Find the drive for Windows. Choose an old partition on this drive and click **Delete Partition**. Repeat this for every partition of this drive, but not for other drives or the USB stick.
5. Choose the **Unallocated Space** of this drive and click **Next**.
6. Wait until the desktop appears. The PC restarts several times, this is normal. Leave the stick in, but do not press the boot menu key and do not start from the stick again.

> [!WARNING]
> Everything on the drive you choose is deleted, and you cannot undo it. Check the size and the name first. If you are not sure, turn off the PC and unplug the other drives.

## With only the ISO file

- **Virtual machine:** put the ISO in the DVD drive of a new Windows 11 machine and start it. Press a key when it asks.
- **Your own USB tool:** write the ISO without changes. If the tool offers its own Windows settings, leave them off, because they can replace the ones in the ISO. Then follow the steps for the USB stick.

Do not open `setup.exe` inside the Windows that runs now. Old apps and settings could stay.

## What is skipped

You do not see the questions about a Microsoft account, privacy and ads. Windows makes a local account with the name you chose.

- The account has **no password**. Anyone at your PC can sign in, so add one if you share the PC.
- Your PC signs in by itself only the first time.
- An activation message can appear until Windows is activated. Raspberry X does not activate it.

Next: [First setup](first-setup.md)
