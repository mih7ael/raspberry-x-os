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

| Task | What it does | Folder in Task Scheduler |
| --- | --- | --- |
| Microsoft Compatibility Appraiser | Collects data about programs and drivers and sends it to Microsoft when telemetry is on. | `\Microsoft\Windows\Application Experience` |
| ProgramDataUpdater | Collects data about installed programs for the customer experience program. | `\Microsoft\Windows\Application Experience` |
| Proxy | Collects disk check data for the customer experience program. | `\Microsoft\Windows\Autochk` |
| Consolidator | Sends usage data of Windows to Microsoft. | `\Microsoft\Windows\Customer Experience Improvement Program` |
| UsbCeip | Collects data about USB devices for Microsoft. | `\Microsoft\Windows\Customer Experience Improvement Program` |
| Microsoft-Windows-DiskDiagnosticDataCollector | Sends data about disks and the PC to Microsoft. | `\Microsoft\Windows\DiskDiagnostic` |
| DmClient | Loads the questions with which Windows asks for feedback. | `\Microsoft\Windows\Feedback\Siuf` |
| DmClientOnScenarioDownload | Loads more feedback questions for certain situations. | `\Microsoft\Windows\Feedback\Siuf` |
| UsageDataReporting | Reports how new Windows features are used. | `\Microsoft\Windows\Flighting\FeatureConfig` |
| AnalyzeSystem | Looks for settings that use a lot of power. | `\Microsoft\Windows\Power Efficiency Diagnostics` |
| QueueReporting | Sends saved error reports to Microsoft. | `\Microsoft\Windows\Windows Error Reporting` |
| MapsUpdateTask | Updates offline maps. | `\Microsoft\Windows\Maps` |
| MapsToastTask | Shows notifications about offline maps. | `\Microsoft\Windows\Maps` |
| SustainabilityTelemetry | Collects data about the energy use of the PC. | `\Microsoft\Windows\Sustainability` |
| PowerGridForecastTask | Loads a forecast of the power grid, so Windows can plan updates for greener hours. | `\Microsoft\Windows\Sustainability` |
| Sqm-Tasks | Collects data about Secure Boot and the security chip for Microsoft. | `\Microsoft\Windows\PI` |
| UsageDataReceiver | Collects how new Windows features are used. | `\Microsoft\Windows\Flighting\FeatureConfig` |
| UsageDataFlushing | Saves the collected data about new Windows features. | `\Microsoft\Windows\Flighting\FeatureConfig` |
| BootstrapUsageDataReporting | Starts the reports about new Windows features. | `\Microsoft\Windows\Flighting\FeatureConfig` |
| ShowFeedbackToast | Asks for feedback about the speed of the PC. | `\Microsoft\Windows\PerformanceTrace` |
| WhesvcToast | Shows notifications of the Windows health service. | `\Microsoft\Windows\PerformanceTrace` |
| RecoverabilityToastTask | Reminds you to add recovery details to a Microsoft account. | `\Microsoft\Windows\AccountHealth` |
| Backup | Saves the list of your apps to the Microsoft account. | `\Microsoft\Windows\AppListBackup` |
| BackupNonMaintenance | Saves the list of your apps outside the maintenance time. | `\Microsoft\Windows\AppListBackup` |
| Backup | Saves Windows settings for a restore from the cloud. | `\Microsoft\Windows\CloudRestore` |
| MareBackup | Collects data about desktop programs for the app backup. | `\Microsoft\Windows\Application Experience` |
| Microsoft Compatibility Appraiser Exp | A second version of the compatibility check that collects data for Microsoft. | `\Microsoft\Windows\Application Experience` |
| StartupAppTask | Checks startup apps and shows a notification when there are many. | `\Microsoft\Windows\Application Experience` |
| PcaPatchDbTask | Updates the list of the Program Compatibility Assistant. | `\Microsoft\Windows\Application Experience` |
| LoginCheck | Checks at the sign-in for apps that were sent to this PC from the Store website. | `\Microsoft\Windows\PushToInstall` |
| SpeechModelDownloadTask | Downloads models for speech recognition. | `\Microsoft\Windows\Speech` |
