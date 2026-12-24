# Raspberry X OS tweak layout

`Tweaker.ps1` is the only supported tweak engine. It reads these data files at
runtime, detects hardware, selects the matching profile, builds the plan, and
changes Windows only after the user confirms in the Raspberry X Manager app (or confirms
with Y in a console run). The app previews the same plan with `-DryRun`.

| Folder | When it is used | What belongs there |
| --- | --- | --- |
| `Overall` | Every profile | Safe shared baseline (`Baseline.psd1`), optional-app list, custom power-plan override, the three Raspberry X power plan definitions and `.pow` files |
| `Low-End` | Less than 8 GB RAM, fewer than 4 threads, or slow boot storage | Slow-storage and low-resource behavior; plan `Raspberry X Low` |
| `Mid-End` | The default for most PCs | Balanced behavior; plan `Raspberry X Balanced` |
| `High-End` | 16 GB+, 8+ threads, fast boot storage | High-performance desktop behavior; plan `Raspberry X Ultimate` |

## Files

- `Overall/Baseline.psd1` — shared data. Keys:
  - `Registry`: entries with `Scope` (`HKLM`/`HKCU`), `Path`, `Name`, `Type` (`DWord`/`String`), `Value`, `Note`, optional `When`, and optional `Level = 'Feature'` when it turns off something a user may miss (the app shows **Feature off** instead of **Safe**). Services and commands can have it too.
  - `ServicesToDisable`, `TasksToDisable`: names/paths only from the reviewed baseline.
  - `CommandsToRun`: array of `Program`, `Arguments`, `Note`, optional `When`.
  - `AppIds`: optional Appx package names to remove.
  - `SafetyRules`: the guardrails that every tweak must respect.
- `Overall/RaspberryX-Plans.psd1` — three plan definitions: `Key`, `Name`, `PlanGuid`, `ExportFile`, `Description`, and 18 settings (`Sub`, `Id`, `Name`, `AC`, `DC`, `Note`). Shared `TemplateGuid` is the hidden Ultimate Performance template `e9a42b02-d5df-448d-aa00-03f14749eb61`.
- `Overall/RaspberryX-Low.pow`, `RaspberryX-Balanced.pow`, `RaspberryX-Ultimate.pow` — exported plans imported by the tweaker under their fixed GUIDs. Rebuild all three with `tools/Export-RaspberryXPowerPlans.ps1` (admin) after editing the `.psd1`. Do not edit the binaries.
- `Overall/remove-apps.txt` — exact Appx package names, one per line. Missing packages are skipped. The app shows all names; a disabled app (`app|<Name>`) stays installed.
- `Overall/power-plan.txt` — optional user override. Comment-only by default. A plan name or GUID on an active line is used for every profile; if not found, the tweaker falls back to the profile's Raspberry X plan.
- `Low-End/Profile.psd1`, `Mid-End/Profile.psd1`, `High-End/Profile.psd1` — profile data: `Key`, `DisplayName`, `IntendedFor`, `PowerPlan`, `UseUltimatePerformance`, `UseUltimatePerformanceOnLaptop`, `DisableSysMainWhenSlowStorage`, and profile `Registry` entries.

## Where behavior lives

Shared tweaks for every PC are in `Overall/Baseline.psd1`. Profile folders hold only the hardware differentiators: hardware GPU scheduling (`HwSchMode`: off on Low-End and Mid-End, on for High-End real PCs, skipped in VMs), the Low-End SysMain rule for slow disks, power throttling and hibernation off through `When` conditions in the baseline, and the power-plan fallback flag. This keeps shared tweaks in one place and avoids copies that drift.

## Conditions (`When`)

- `DesktopOrVM`: applies to real desktops and VMs, not laptops. Used for power throttling off and hibernation off.
- `Laptop`: applies to laptops only. Used for power throttling default.
- `RealGpu`: applies when the PC has a real GPU, not a VM. Used for hardware GPU scheduling.

## Disabling tweaks from the app

`Tweaker.ps1` reads `Config\options.json` (or the file passed with `-OptionsFile`):

```json
{
  "removeEdge": true,
  "disabled": ["reg|HKLM|SOFTWARE\\Policies\\Microsoft\\Windows\\DataCollection|AllowTelemetry|", "svc|Spooler", "app|Microsoft.Copilot"]
}
```

Keys: `reg|Scope|Path|Name|When`, `svc|Name`, `task|PathName`, `cmd|Program|Arguments`, `app|PackageName`. Disabled keys are removed before the plan is applied. `removeEdge` set to `false` skips Microsoft Edge removal. The app's Tweaks & settings page writes this file for you.

## Adding or changing a tweak

1. Decide if it is safe for every PC. If yes, add it to `Overall/Baseline.psd1`. If it depends on hardware, add it to the matching profile file with a `When` condition.
2. Use only `DWord` or `String` values and write a short `Note` explaining the tradeoff.
3. Add or update the matching check in `tools/Test-Payload.ps1` (and `tools/Baseline-Manifest.txt` for baseline registry values).
4. Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\Test-Payload.ps1` until it passes with 0 failures.

Do not add internet-downloaded commands, registry-cleaner rules, timer tweaks,
TCP "gaming" tweaks, page-file rules, CPU-security bypasses, or blanket service
removals. Do not disable Xbox services, Windows Security, Windows Update or the
microphone. Trust Microsoft Learn and other primary sources, not forum tips.
