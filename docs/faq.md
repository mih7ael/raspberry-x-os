# FAQ

[Documentation](README.md) › FAQ

### Can I use it on the Windows I have now?

Only to create the ISO. The tweaks work on Raspberry X OS alone, because they are made for a fresh install. The app checks this and does not change a normal Windows. Please do not try to get around it, because Windows can break or some things will not work right. Install Raspberry X OS from the USB stick instead.

### Can I download a finished ISO?

No. Windows belongs to Microsoft, so nobody may share it. The app makes the ISO from the original one in a few steps. Please do not share yours.

### Does it activate Windows?

No, Raspberry X does not activate Windows.

### Does it work with Windows Home?

The ISO always installs Windows 11 Pro.

### Do I get more FPS?

It depends on your PC. There are fewer programs in the background, which helps weak PCs the most. We do not promise a number. The [benchmark](benchmark.md) shows what we measured on our own PC.

### Do games with anti-cheat work?

The profiles leave Secure Boot, TPM, driver signing and the Windows protections alone. We cannot promise anything for a game, because each anti-cheat makes its own rules. Keep the settings under [Security](app/security.md) on.

### Do Xbox games and Minecraft work?

The Xbox services and the Xbox sign-in stay. The Xbox app and the Game Bar are removed, unless you keep them. You can get them from the Microsoft Store.

### Is Defender on?

Yes, once you turn its switches on again after the setup. You only turn them off while the tweaks are applied.

### My camera or printer does not work

Both are off after you apply a profile. Turn the camera on under **Privacy > App permissions**. Search for **Printing** in the app to turn on printing.

### Can I get a removed app back?

Yes, from the Microsoft Store, which stays by default. Edge can be installed from the Microsoft website.

### How do I go back to a normal Windows?

Create a stick with the original Windows 11 from Microsoft and install it. Back up your files first.

### Do I need a new ISO when the app gets an update?

No. The app updates itself, also during the first setup. A new ISO only gives you a newer Windows and changes to the installation itself.

### Is it open source?

Yes, under the GPL-3.0 license. The code of the app and all tweaks are on [GitHub](https://github.com/mih7ael/raspberry-x-os), and [Build it yourself](building.md) shows how to make the app.

### Where do I report a bug?

Only on our [Discord](https://discord.gg/DSuF6XgXMG). [Fix a problem](troubleshooting.md#report-a-bug) shows what to send.
