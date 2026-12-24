# Build it yourself

[Documentation](README.md) › Build it yourself

You only need this to change the code. To use Raspberry X, download the [latest release](https://github.com/mih7ael/raspberry-x-os/releases/latest).

## What you need

- Windows 11 (x64)
- [Node.js](https://nodejs.org/) 22 or newer
- [Rust](https://rustup.rs/) with the MSVC tools (Visual Studio Build Tools, **Desktop development with C++**)
- [NSIS 3](https://nsis.sourceforge.io/), copied to `.tools\nsis`, so that `.tools\nsis\makensis.exe` exists

## Build the app

```powershell
cd app
npm ci
cd ..
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Build-App.ps1
```

The finished app is `installer\RaspberryX-Manager.exe`.

## Try it safely

The preview looks and works like the real app, but changes nothing on your PC:

```powershell
payload\RaspberryX\RaspberryX.exe --preview
payload\RaspberryX\RaspberryX.exe --preview-pc
```

`--preview` shows Raspberry X OS, `--preview-pc` shows the ISO maker.

## Change a tweak

Tweaks are plain lists in `payload\RaspberryX\Tweaks`. The [guide](../payload/RaspberryX/Tweaks/README.md) explains the format, and [AGENTS.md](../AGENTS.md) has the rules of the project. Run the tests after a change:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Test-Payload.ps1
```

Then write the lists in the documentation and `docs\raspberry-x.json` again. The website raspberryx.net reads both:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Build-Docs.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Build-Vault.ps1
```

The tests only read and simulate. Test real changes in a virtual machine, never on your own PC.
