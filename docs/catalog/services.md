# Services and background tasks

[Documentation](../README.md) › Services and background tasks

A profile turns these off. Each one has its own switch under **Tweaks > Services** and **Tweaks > Background tasks**.

> [!NOTE]
> Printing is off after you apply a profile. Turn on **Printing** in the app to use a printer.

## Services (23)

| Service | Why it is off |
| --- | --- |
| `DiagTrack` | Telemetry |
| `dmwappushservice` | Telemetry push |
| `MapsBroker` | Offline maps downloader |
| `lfsvc` | Location tracking service |
| `RetailDemo` | Retail demo mode |
| `Fax` | Legacy fax support |
| `Spooler` | Printing disabled on request (Print Spooler) |
| `PrintNotify` | Printer notifications disabled with printing |
| `WMPNetworkSvc` | Media network sharing |
| `RemoteRegistry` | Remote registry access |
| `RemoteAccess` | Legacy remote routing |
| `WerSvc` | Windows error reporting |
| `AJRouter` | AllJoyn routing |
| `InventorySvc` | Runs all the time and collects a list of your apps and drivers. The policy for this is off too |
| `TrkWks` | Follows shortcuts to files that were moved (Microsoft: OK to disable) |
| `PushToInstall` | Lets the Store website install apps on this PC (Microsoft: OK to disable) |
| `WalletService` | Old Windows wallet (Microsoft: OK to disable) |
| `CscService` | Offline files of company networks |
| `workfolderssvc` | Work Folders of company networks (Microsoft: OK to disable) |
| `WSAIFabricSvc` | Runs AI models on this PC. The Windows AI features are off here |
| `PcaSvc` | Watches every program you start for problems with old programs |
| `whesvc` | Records how fast Windows reacts for reports about slow PCs |
| `NcdAutoSetup` | Installs network devices such as TVs and printers by itself (Microsoft: OK to disable) |

On Low-end PCs with a hard disk or another slow drive, `SysMain` is off too.

## Background tasks (31)

| Task | Folder in Task Scheduler |
| --- | --- |
| Microsoft Compatibility Appraiser | `\Microsoft\Windows\Application Experience` |
| ProgramDataUpdater | `\Microsoft\Windows\Application Experience` |
| Proxy | `\Microsoft\Windows\Autochk` |
| Consolidator | `\Microsoft\Windows\Customer Experience Improvement Program` |
| UsbCeip | `\Microsoft\Windows\Customer Experience Improvement Program` |
| Microsoft-Windows-DiskDiagnosticDataCollector | `\Microsoft\Windows\DiskDiagnostic` |
| DmClient | `\Microsoft\Windows\Feedback\Siuf` |
| DmClientOnScenarioDownload | `\Microsoft\Windows\Feedback\Siuf` |
| UsageDataReporting | `\Microsoft\Windows\Flighting\FeatureConfig` |
| AnalyzeSystem | `\Microsoft\Windows\Power Efficiency Diagnostics` |
| QueueReporting | `\Microsoft\Windows\Windows Error Reporting` |
| MapsUpdateTask | `\Microsoft\Windows\Maps` |
| MapsToastTask | `\Microsoft\Windows\Maps` |
| SustainabilityTelemetry | `\Microsoft\Windows\Sustainability` |
| PowerGridForecastTask | `\Microsoft\Windows\Sustainability` |
| Sqm-Tasks | `\Microsoft\Windows\PI` |
| UsageDataReceiver | `\Microsoft\Windows\Flighting\FeatureConfig` |
| UsageDataFlushing | `\Microsoft\Windows\Flighting\FeatureConfig` |
| BootstrapUsageDataReporting | `\Microsoft\Windows\Flighting\FeatureConfig` |
| ShowFeedbackToast | `\Microsoft\Windows\PerformanceTrace` |
| WhesvcToast | `\Microsoft\Windows\PerformanceTrace` |
| RecoverabilityToastTask | `\Microsoft\Windows\AccountHealth` |
| Backup | `\Microsoft\Windows\AppListBackup` |
| BackupNonMaintenance | `\Microsoft\Windows\AppListBackup` |
| Backup | `\Microsoft\Windows\CloudRestore` |
| MareBackup | `\Microsoft\Windows\Application Experience` |
| Microsoft Compatibility Appraiser Exp | `\Microsoft\Windows\Application Experience` |
| StartupAppTask | `\Microsoft\Windows\Application Experience` |
| PcaPatchDbTask | `\Microsoft\Windows\Application Experience` |
| LoginCheck | `\Microsoft\Windows\PushToInstall` |
| SpeechModelDownloadTask | `\Microsoft\Windows\Speech` |
