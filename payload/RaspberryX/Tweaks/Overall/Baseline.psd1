@{
    SchemaVersion = 1
    Name          = 'Overall baseline'
    Description   = 'Low-risk privacy and performance settings used by every Raspberry X OS profile. Values come from Microsoft Learn documentation and the safe parts of Chris Titus Tech WinUtil.'

    SafetyRules   = @(
        'Keep Windows Update, Defender, Firewall, SmartScreen, UAC, driver signing and core network services enabled.',
        'Do not apply CPU, memory, timer, network-stack, page-file or registry placebo tweaks.',
        'Skip unavailable services, tasks and settings instead of treating them as failures.',
        'Put only PC-independent behavior here. Hardware-dependent changes belong in Low-End, Mid-End or High-End/Profile.psd1.',
        'Registry entries may set When = DesktopOrVM, Laptop or RealGpu. With no When they apply to every PC.',
        'Level = Feature marks a tweak that turns off something a user may miss. No tweak here may be risky: risky settings are Windows options with a Warning.',
        'Only add commands that ship inside Windows or this project. Never download or run internet scripts.'
    )

    # Services that are safe to disable on every PC. Kept on purpose: Windows Update,
    # Defender, Firewall, Search, audio, Bluetooth, networking, Store and drivers.
    # Printing is off on request: Print Spooler and printer notifications are disabled.
    ServicesToDisable = @(
        @{ Name = 'DiagTrack';         Reason = 'Telemetry' }
        @{ Name = 'dmwappushservice';  Reason = 'Telemetry push' }
        @{ Name = 'MapsBroker';        Reason = 'Offline maps downloader' }
        @{ Name = 'lfsvc';             Level = 'Feature'; Reason = 'Location tracking service (WinUtil: Location Tracking - Disable)' }
        @{ Name = 'RetailDemo';        Reason = 'Retail demo mode' }
        @{ Name = 'Fax';               Level = 'Feature'; Reason = 'Legacy fax support' }
        @{ Name = 'Spooler';           Level = 'Feature'; Reason = 'Printing disabled on request (Print Spooler)' }
        @{ Name = 'PrintNotify';       Level = 'Feature'; Reason = 'Printer notifications disabled with printing' }
        @{ Name = 'WMPNetworkSvc';     Level = 'Feature'; Reason = 'Media network sharing' }
        @{ Name = 'RemoteRegistry';    Reason = 'Remote registry access' }
        @{ Name = 'RemoteAccess';      Reason = 'Legacy remote routing' }
        @{ Name = 'WerSvc';            Reason = 'Windows error reporting' }
        @{ Name = 'AJRouter';          Reason = 'AllJoyn routing' }
        @{ Name = 'InventorySvc';      Reason = 'Runs all the time and collects a list of your apps and drivers. The policy for this is off too' }
        @{ Name = 'TrkWks';            Reason = 'Follows shortcuts to files that were moved (Microsoft: OK to disable)' }
        @{ Name = 'PushToInstall';     Level = 'Feature'; Reason = 'Lets the Store website install apps on this PC (Microsoft: OK to disable)' }
        @{ Name = 'WalletService';     Reason = 'Old Windows wallet (Microsoft: OK to disable)' }
        @{ Name = 'CscService';        Level = 'Feature'; Reason = 'Offline files of company networks (WinUtil)' }
        @{ Name = 'workfolderssvc';    Level = 'Feature'; Reason = 'Work Folders of company networks (Microsoft: OK to disable)' }
        @{ Name = 'WSAIFabricSvc';     Level = 'Feature'; Reason = 'Runs AI models on this PC. The Windows AI features are off here' }
        @{ Name = 'PcaSvc';            Level = 'Feature'; Reason = 'Watches every program you start for problems with old programs (Atlas, ReviOS)' }
        @{ Name = 'whesvc';            Reason = 'Records how fast Windows reacts for reports about slow PCs' }
        @{ Name = 'NcdAutoSetup';      Level = 'Feature'; Reason = 'Installs network devices such as TVs and printers by itself (Microsoft: OK to disable)' }
    )

    # Telemetry, compatibility and feedback tasks. Missing tasks are skipped.
    TasksToDisable = @(
        @{ Path = '\Microsoft\Windows\Application Experience\';                  Name = 'Microsoft Compatibility Appraiser'; Reason = 'Collects data about programs and drivers and sends it to Microsoft when telemetry is on.' }
        @{ Path = '\Microsoft\Windows\Application Experience\';                  Name = 'ProgramDataUpdater'; Reason = 'Collects data about installed programs for the customer experience program.' }
        @{ Path = '\Microsoft\Windows\Autochk\';                                 Name = 'Proxy'; Reason = 'Collects disk check data for the customer experience program.' }
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'Consolidator'; Reason = 'Sends usage data of Windows to Microsoft.' }
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'UsbCeip'; Reason = 'Collects data about USB devices for Microsoft.' }
        @{ Path = '\Microsoft\Windows\DiskDiagnostic\';                          Name = 'Microsoft-Windows-DiskDiagnosticDataCollector'; Reason = 'Sends data about disks and the PC to Microsoft.' }
        @{ Path = '\Microsoft\Windows\Feedback\Siuf\';                          Name = 'DmClient'; Reason = 'Loads the questions with which Windows asks for feedback.' }
        @{ Path = '\Microsoft\Windows\Feedback\Siuf\';                          Name = 'DmClientOnScenarioDownload'; Reason = 'Loads more feedback questions for certain situations.' }
        @{ Path = '\Microsoft\Windows\Flighting\FeatureConfig\'; Name = 'UsageDataReporting'; Reason = 'Reports how new Windows features are used.' }
        @{ Path = '\Microsoft\Windows\Power Efficiency Diagnostics\'; Name = 'AnalyzeSystem'; Reason = 'Looks for settings that use a lot of power.' }
        @{ Path = '\Microsoft\Windows\Windows Error Reporting\'; Name = 'QueueReporting'; Reason = 'Sends saved error reports to Microsoft.' }
        @{ Path = '\Microsoft\Windows\Maps\'; Name = 'MapsUpdateTask'; Reason = 'Updates offline maps.' }
        @{ Path = '\Microsoft\Windows\Maps\'; Name = 'MapsToastTask'; Reason = 'Shows notifications about offline maps.' }
        @{ Path = '\Microsoft\Windows\Sustainability\'; Name = 'SustainabilityTelemetry'; Reason = 'Collects data about the energy use of the PC.' }
        @{ Path = '\Microsoft\Windows\Sustainability\'; Name = 'PowerGridForecastTask'; Reason = 'Loads a forecast of the power grid, so Windows can plan updates for greener hours.' }
        @{ Path = '\Microsoft\Windows\PI\'; Name = 'Sqm-Tasks'; Reason = 'Collects data about Secure Boot and the security chip for Microsoft.' }
        @{ Path = '\Microsoft\Windows\Flighting\FeatureConfig\'; Name = 'UsageDataReceiver'; Reason = 'Collects how new Windows features are used.' }
        @{ Path = '\Microsoft\Windows\Flighting\FeatureConfig\'; Name = 'UsageDataFlushing'; Reason = 'Saves the collected data about new Windows features.' }
        @{ Path = '\Microsoft\Windows\Flighting\FeatureConfig\'; Name = 'BootstrapUsageDataReporting'; Reason = 'Starts the reports about new Windows features.' }
        @{ Path = '\Microsoft\Windows\PerformanceTrace\'; Name = 'ShowFeedbackToast'; Reason = 'Asks for feedback about the speed of the PC.' }
        @{ Path = '\Microsoft\Windows\PerformanceTrace\'; Name = 'WhesvcToast'; Reason = 'Shows notifications of the Windows health service.' }
        @{ Path = '\Microsoft\Windows\AccountHealth\'; Name = 'RecoverabilityToastTask'; Reason = 'Reminds you to add recovery details to a Microsoft account.' }
        @{ Path = '\Microsoft\Windows\AppListBackup\'; Name = 'Backup'; Reason = 'Saves the list of your apps to the Microsoft account.' }
        @{ Path = '\Microsoft\Windows\AppListBackup\'; Name = 'BackupNonMaintenance'; Reason = 'Saves the list of your apps outside the maintenance time.' }
        @{ Path = '\Microsoft\Windows\CloudRestore\'; Name = 'Backup'; Reason = 'Saves Windows settings for a restore from the cloud.' }
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'MareBackup'; Reason = 'Collects data about desktop programs for the app backup.' }
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'Microsoft Compatibility Appraiser Exp'; Reason = 'A second version of the compatibility check that collects data for Microsoft.' }
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'StartupAppTask'; Reason = 'Checks startup apps and shows a notification when there are many.' }
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'PcaPatchDbTask'; Reason = 'Updates the list of the Program Compatibility Assistant.' }
        @{ Path = '\Microsoft\Windows\PushToInstall\'; Name = 'LoginCheck'; Reason = 'Checks at the sign-in for apps that were sent to this PC from the Store website.' }
        @{ Path = '\Microsoft\Windows\Speech\'; Name = 'SpeechModelDownloadTask'; Reason = 'Downloads models for speech recognition.' }
    )

    # Commands that ship with Windows and are safe to run after the registry plan.
    # The logs were chosen by counting what Windows writes most. Security, Defender, update and crash logs stay on.
    CommandsToRun = @(
        @{ Program = 'powercfg.exe'; Undo = @('/hibernate', 'on'); Arguments = @('/hibernate', 'off'); When = 'DesktopOrVM'; Level = 'Feature'; Note = 'Hibernation off (WinUtil): removes hiberfil.sys and turns off Fast Startup. Desktops and VMs only; laptops keep hibernation.' }
        @{ Program = 'fsutil.exe'; Undo = @('behavior', 'set', 'disablelastaccess', '2'); Arguments = @('behavior', 'set', 'disablelastaccess', '1'); Note = 'File access times off: Windows does not write down each time a file is opened, so the disk has less work. A few backup apps use these times.' }
        @{ Program = 'fsutil.exe'; Undo = @('behavior', 'set', 'disabledeletenotify', '0'); Arguments = @('behavior', 'set', 'disabledeletenotify', '0'); Note = 'TRIM on: Windows tells the SSD which data was deleted, so it stays fast.' }
        @{ Program = 'dism.exe'; Undo = @('/online', '/norestart', '/quiet', '/enable-feature', '/featurename:WorkFolders-Client', '/featurename:SmbDirect', '/featurename:MSRDC-Infrastructure'); Arguments = @('/online', '/norestart', '/quiet', '/disable-feature', '/featurename:WorkFolders-Client', '/featurename:SmbDirect', '/featurename:MSRDC-Infrastructure'); Later = $true; Level = 'Feature'; Note = 'Removes three parts for company networks: Work Folders, SMB Direct and Remote Differential Compression.' }
        @{ Program = 'dism.exe'; Undo = @('/online', '/norestart', '/quiet', '/set-reservedstoragestate', '/state:enabled'); Arguments = @('/online', '/norestart', '/quiet', '/set-reservedstoragestate', '/state:disabled'); Later = $true; Level = 'Feature'; Note = 'Reserved storage off: about 7 GB more space. Windows updates then need free space on the drive.' }
        @{ Program = 'net.exe'; Undo = @('accounts', '/maxpwage:42'); Arguments = @('accounts', '/maxpwage:unlimited'); Note = 'Passwords of this PC never run out. Windows asks for a new one after 42 days otherwise.' }
        @{ Program = 'setx.exe'; Arguments = @('DOTNET_CLI_TELEMETRY_OPTOUT', '1', '/M'); Note = 'The .NET tools of Microsoft send no usage data.' }
        @{ Program = 'setx.exe'; Arguments = @('POWERSHELL_TELEMETRY_OPTOUT', '1', '/M'); Note = 'The new PowerShell sends no usage data.' }
        @{ Program = 'chkntfs.exe'; Undo = @('/t:8'); Arguments = @('/t:3'); Note = 'When Windows checks a drive at the start, it waits 3 seconds and not 8.' }
        @{ Program = 'powershell.exe'; Undo = @('-NoProfile', '-NonInteractive', '-Command', 'Enable-MMAgent -ApplicationPreLaunch'); Arguments = @('-NoProfile', '-NonInteractive', '-Command', 'Disable-MMAgent -ApplicationPreLaunch'); Note = 'Windows does not start apps in the background before you open them. This saves memory.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-Store/Operational', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-Store/Operational', '/enabled:false'); Note = 'Log of the Store off. It was the busiest log of all: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-Shell-Core/Operational', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-Shell-Core/Operational', '/enabled:false'); Note = 'Log of the taskbar and Start off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-Shell-Core/AppDefaults', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-Shell-Core/AppDefaults', '/enabled:false'); Note = 'Log of the default apps off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-StateRepository/Operational', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-StateRepository/Operational', '/enabled:false'); Note = 'Log of the app database off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-PushNotification-Platform/Operational', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-PushNotification-Platform/Operational', '/enabled:false'); Note = 'Log of the notifications off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-Privacy-Auditing/Operational', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-Privacy-Auditing/Operational', '/enabled:false'); Note = 'Log of the diagnostic data off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-WMI-Activity/Operational', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-WMI-Activity/Operational', '/enabled:false'); Note = 'Log of the system questions of programs off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-AppModel-Runtime/Admin', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-AppModel-Runtime/Admin', '/enabled:false'); Note = 'Log of app starts off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Client-Licensing-Platform/Admin', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Client-Licensing-Platform/Admin', '/enabled:false'); Note = 'Log of the app licenses off: less writing on the drive.' }
        @{ Program = 'wevtutil.exe'; Undo = @('set-log', 'Microsoft-Windows-StorageSettings/Diagnostic', '/enabled:true'); Arguments = @('set-log', 'Microsoft-Windows-StorageSettings/Diagnostic', '/enabled:false'); Note = 'Log of the storage page off: less writing on the drive.' }
        @{ Program = 'reg.exe'; Arguments = @('add', 'HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentpostoobe', '/v', 'Data', '/t', 'REG_BINARY', '/d', '434201000A0201002A06E1AFB1D9062A2B0E5E43420100C20A01D21E284D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E005000720069006F0072006900740079004F006E006C007900CA500000000000', '/f'); Note = 'Do not disturb is not turned on by itself in the first hour after the setup or a big Windows update. The bell would show then, even when it is hidden. You can change it in Windows Settings > System > Notifications.' }
        @{ Program = 'reg.exe'; Arguments = @('add', 'HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentgame', '/v', 'Data', '/t', 'REG_BINARY', '/d', '434201000A0201002A06E1AFB1D9062A2B0E5E43420100C20A01D21E284D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E005000720069006F0072006900740079004F006E006C007900CA500000000000', '/f'); Note = 'Do not disturb is not turned on by itself when a game starts. You can change it in Windows Settings > System > Notifications.' }
        @{ Program = 'reg.exe'; Arguments = @('add', 'HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentfullscreen', '/v', 'Data', '/t', 'REG_BINARY', '/d', '434201000A0201002A06F6AFB1D9062A2B0E5A43420100C20A01D21E264D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E0041006C00610072006D0073004F006E006C007900CA500000000000', '/f'); Note = 'Do not disturb is not turned on by itself when an app fills the screen. You can change it in Windows Settings > System > Notifications.' }
        @{ Program = 'reg.exe'; Arguments = @('add', 'HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentpresentation', '/v', 'Data', '/t', 'REG_BINARY', '/d', '434201000A0201002A06F6AFB1D9062A2B0E5A43420100C20A01D21E264D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E0041006C00610072006D0073004F006E006C007900CA500000000000', '/f'); Note = 'Do not disturb is not turned on by itself when a second screen shows the same picture. You can change it in Windows Settings > System > Notifications.' }
    )

    Registry = @(
        # ---- Telemetry, feedback and diagnostics ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Value = 0; Note = 'Telemetry: security level only (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDiagnosticLogCollection'; Value = 1; Note = 'Limit diagnostic log collection' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDumpCollection'; Value = 1; Note = 'Limit dump collection' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowDeviceNameInTelemetry'; Value = 0; Note = 'Do not send device name' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Value = 1; Note = 'No feedback prompts' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\FindMyDevice'; Name = 'AllowFindMyDevice'; Value = 0; Note = 'Find my device off (Microsoft Experience policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Siuf\Rules'; Name = 'NumberOfSIUFInPeriod'; Value = 0; Note = 'Feedback frequency: never (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Privacy'; Name = 'TailoredExperiencesWithDiagnosticDataEnabled'; Value = 0; Note = 'Tailored experiences off (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Row = 'adId'; Value = 0; Note = 'Ad ID off (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Name = 'DisabledByGroupPolicy'; Row = 'adId'; Value = 1; Note = 'Ad ID off' }

        # ---- Speech, typing and inking personalization ----
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy'; Name = 'HasAccepted'; Value = 0; Note = 'Online speech recognition off (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\InputPersonalization'; Name = 'AllowInputPersonalization'; Value = 0; Note = 'Online speech recognition and inking/typing personalization off by policy (microphone apps still work)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Input\TIPC'; Name = 'Enabled'; Value = 0; Note = 'Typing insights off (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitTextCollection'; Value = 1; Note = 'Typing privacy (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitInkCollection'; Value = 1; Note = 'Inking privacy (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\InputPersonalization\TrainedDataStore'; Name = 'HarvestContacts'; Value = 0; Note = 'Do not harvest contacts (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Personalization\Settings'; Name = 'AcceptedPrivacyPolicy'; Value = 0; Note = 'Personalization privacy off (WinUtil)' }

        # ---- Activity history. Keep the local clipboard history working, stop publishing and uploads (WinUtil). ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Value = 1; Note = 'Keep local clipboard history (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Value = 0; Note = 'Do not publish activities (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Value = 0; Note = 'Do not upload activities (WinUtil)' }

        # ---- Recall, Click to Do and Copilot ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'AllowRecallEnablement'; Value = 0; Level = 'Feature'; Note = 'Recall off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Value = 1; Note = 'Recall snapshots off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableClickToDo'; Value = 1; Level = 'Feature'; Note = 'Click to Do off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableSettingsAgent'; Value = 1; Level = 'Feature'; Note = 'AI agent in Settings off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Name = 'DisableCocreator'; Value = 1; Level = 'Feature'; Note = 'Paint Cocreator (AI) off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Name = 'DisableImageCreator'; Value = 1; Level = 'Feature'; Note = 'Paint Image Creator (AI) off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Name = 'DisableGenerativeFill'; Value = 1; Level = 'Feature'; Note = 'Paint generative fill (AI) off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\WindowsNotepad'; Name = 'DisableAIFeatures'; Value = 1; Level = 'Feature'; Note = 'Notepad AI functions off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'; Name = 'ScoobeSystemSettingEnabled'; Value = 0; Note = 'Reminders to finish the PC setup off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Value = 1; Level = 'Feature'; Note = 'Copilot off' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Value = 1; Level = 'Feature'; Note = 'Copilot off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowCopilotButton'; Value = 0; Note = 'Hide Copilot button' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsAccessTasks'; Value = 2; Level = 'Feature'; Note = 'Tasks access denied for apps (Microsoft Privacy CSP: Force deny)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsAccessSystemAIModels'; Value = 2; Level = 'Feature'; Note = 'Text and image generation denied for apps (Microsoft Privacy CSP: Force deny)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsActivateWithVoice'; Value = 2; Level = 'Feature'; Note = 'Voice activation denied for apps; normal microphone use stays on' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsActivateWithVoiceAboveLock'; Value = 2; Level = 'Feature'; Note = 'Voice activation denied above lock' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsAccessGraphicsCaptureWithoutBorder'; Value = 2; Note = 'Apps cannot turn off the screenshot border (Force deny)' }

        # ---- Start menu, taskbar and promotions ----
        # The Widgets taskbar value (TaskbarDa) is system-managed on new Windows 11 builds.
        # Widgets is turned off with the supported Allow Widgets policy and package removal instead.
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_IrisRecommendations'; Value = 0; Note = 'Start recommendations off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_AccountNotifications'; Value = 0; Note = 'Start account notifications off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Value = 0; Note = 'App launch tracking off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSyncProviderNotifications'; Value = 0; Note = 'Sync provider ads off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name = 'TaskbarEndTask'; Value = 1; Note = 'End Task in the taskbar right-click menu (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Value = 1; Note = 'Stop promoted app installs (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableSoftLanding'; Value = 1; Note = 'Stop tips' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsSpotlightFeatures'; Value = 1; Note = 'Stop Spotlight suggestions' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableConsumerAccountStateContent'; Value = 1; Note = 'Stop consumer account content' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableCloudOptimizedContent'; Value = 1; Note = 'Stop cloud optimized content' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Value = 0; Note = 'No silent app installs' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'PreInstalledAppsEnabled'; Value = 0; Note = 'No preinstalled app suggestions' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'OemPreInstalledAppsEnabled'; Value = 0; Note = 'No OEM app suggestions' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Value = 0; Note = 'No tips' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Value = 0; Note = 'No Settings suggestions' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Value = 0; Note = 'Suggested content off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Value = 0; Note = 'Suggested content off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338387Enabled'; Value = 0; Note = 'Suggested content off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353694Enabled'; Value = 0; Note = 'Suggested content off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353696Enabled'; Value = 0; Note = 'Suggested content off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-310093Enabled'; Value = 0; Note = 'Suggested content off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'RotatingLockScreenOverlayEnabled'; Value = 0; Note = 'Lock screen tips off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Value = 0; Level = 'Feature'; Note = 'Widgets off' }

        # ---- Search: local results only ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'DisableWebSearch'; Value = 1; Level = 'Feature'; Note = 'Local search only' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowSearchHighlights'; Value = 0; Note = 'No search highlights' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'ConnectedSearchUseWeb'; Value = 0; Level = 'Feature'; Note = 'No web results' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowCloudSearch'; Value = 0; Level = 'Feature'; Note = 'No cloud search' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'BingSearchEnabled'; Value = 0; Level = 'Feature'; Note = 'No Bing in Start' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'CortanaConsent'; Row = 'cortana'; Value = 0; Note = 'Cortana off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowCortana'; Row = 'cortana'; Value = 0; Note = 'Cortana off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowSearchToUseLocation'; Value = 0; Note = 'Search does not use location' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchHistory'; Value = 1; Level = 'Feature'; Note = 'Search history not stored or shown' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Value = 1; Note = 'No File Explorer search box suggestions' }

        # ---- App permissions (Settings > Privacy & security) ----
        # Deny all app-permission groups except microphone. Microphone stays allowed for
        # voice apps such as Discord. To use the camera or a file library again, turn it
        # back on in Settings > Privacy & security.
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Location access denied (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Location access denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}'; Name = 'SensorPermissionState'; Value = 0; Level = 'Feature'; Note = 'Location sensor off (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\Maps'; Name = 'AutoUpdateEnabled'; Value = 0; Note = 'No offline map downloads (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Phone calls denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Phone calls denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Call history denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Call history denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Contacts denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Contacts denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Calendar denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Calendar denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Email access denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Email access denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Messaging denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Messaging denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Apps cannot control radios' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Apps cannot control radios' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Apps cannot read notifications' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Apps cannot read notifications' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'App diagnostics denied (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'App diagnostics denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Account info denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Account info denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Local generative AI access denied' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Local generative AI access denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\systemAIModels'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Text and image generation models denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\systemAIModels'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Text and image generation models denied for apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userDataTasks'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Tasks access denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userDataTasks'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Tasks access denied for apps' }

        # App permissions denied on request, except microphone. Camera and file libraries are
        # off for apps; turn one back on in Settings > Privacy & security if an app needs it.
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Camera access denied (WinUtil)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Camera access denied' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Camera denied for desktop apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Camera denied for desktop apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Documents library denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Documents library denied for apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Pictures library denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Pictures library denied for apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Videos library denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Videos library denied for apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Music library denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Music library denied for apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'File system access denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'File system access denied for apps' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Other devices access denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Other devices access denied for apps' }

        # ---- Sign-in, security and update sharing ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'DisableAutomaticRestartSignOn'; Value = 1; Note = 'No automatic sign-in after a restart' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name = 'AutoAdminLogon'; Value = '0'; Type = 'String'; Note = 'No automatic sign-in after a restart' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Value = 0; Note = 'No update uploads to other PCs (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager'; Name = 'DisableWpbtExecution'; Value = 1; Note = 'Block firmware-injected programs at boot (WinUtil: WPBT)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Device Metadata'; Name = 'PreventDeviceMetadataFromNetwork'; Value = 1; Note = 'No device companion app auto-installs (WinUtil)' }

        # ---- Edge: stays installed and updated. Stop background mode, shopping, ads and tracking. ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Value = 0; Note = 'No background preload' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Value = 0; Note = 'No background mode' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'ShowRecommendationsEnabled'; Value = 0; Note = 'No recommendations (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'EdgeShoppingAssistantEnabled'; Value = 0; Note = 'No shopping assistant (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'PersonalizationReportingEnabled'; Value = 0; Note = 'No personalization reporting (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'PromotionalTabsEnabled'; Value = 0; Note = 'No promotional tabs' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'ShowMicrosoftRewards'; Value = 0; Note = 'No Rewards (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'WebWidgetAllowed'; Value = 0; Note = 'No web widgets (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'HideFirstRunExperience'; Value = 1; Note = 'Skip first-run screen (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'ConfigureDoNotTrack'; Value = 1; Note = 'Send Do Not Track (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'UserFeedbackAllowed'; Value = 0; Note = 'No Edge feedback (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'AlternateErrorPagesEnabled'; Value = 0; Note = 'No suggested error pages (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'EdgeCollectionsEnabled'; Value = 0; Level = 'Feature'; Note = 'Collections off (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'DiagnosticData'; Value = 0; Note = 'No Edge diagnostics (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'EdgeAssetDeliveryServiceEnabled'; Value = 0; Note = 'No asset delivery service (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'WalletDonationEnabled'; Value = 0; Note = 'No wallet donations (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'DefaultBrowserSettingsCampaignEnabled'; Value = 0; Note = 'No default-browser nag (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'MicrosoftEdgeInsiderPromotionEnabled'; Value = 0; Note = 'No Insider promotion (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\EdgeUpdate'; Name = 'CreateDesktopShortcutDefault'; Value = 0; Note = 'No Edge desktop shortcut (WinUtil)' }

        # ---- OneDrive and startup ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name = 'DisableFileSyncNGSC'; Value = 1; Level = 'Feature'; Note = 'OneDrive sync off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'StartupDelayInMSec'; Value = 0; Note = 'No startup app delay' }

        # ---- Gaming: Game Mode on; Game Bar overlay, tips, controller shortcut and background recording off; overlay apps are removed in remove-apps.txt ----
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Value = 1; Note = 'Game Mode on' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Value = 1; Note = 'Game Mode on' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'ShowStartupPanel'; Value = 0; Note = 'No Game Bar startup tips' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'UseNexusForGameBarEnabled'; Value = 0; Level = 'Feature'; Note = 'Xbox controller button does not open Game Bar' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Value = 0; Level = 'Feature'; Note = 'Background recording off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'HistoricalCaptureEnabled'; Value = 0; Level = 'Feature'; Note = 'Background recording off' }
        @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_Enabled'; Value = 0; Level = 'Feature'; Note = 'Background recording off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Value = 0; Level = 'Feature'; Note = 'Background recording off' }

        # ---- More telemetry, ads and background work off (Microsoft policies, also used by Atlas and Revi) ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\SQMClient\Windows'; Name = 'CEIPEnable'; Value = 0; Note = 'Customer Experience Improvement Program off (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'AITEnable'; Value = 0; Note = 'Windows does not tell Microsoft which apps you use (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableInventory'; Value = 1; Note = 'Windows does not send Microsoft a list of your apps and drivers (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableUAR'; Value = 1; Note = 'Steps Recorder does not record your steps (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Messaging'; Name = 'AllowMessageSync'; Value = 0; Note = 'Text messages are not copied to the cloud (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableThirdPartySuggestions'; Value = 1; Note = 'No suggestions from other companies (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableTailoredExperiencesWithDiagnosticData'; Value = 1; Note = 'No tips and ads made from your diagnostic data (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsSpotlightOnActionCenter'; Value = 1; Note = 'No Spotlight ads in notifications (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsSpotlightOnSettings'; Value = 1; Note = 'No Spotlight ads in Windows Settings (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsSpotlightWindowsWelcomeExperience'; Value = 1; Note = 'No welcome pages after updates (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'AllowOnlineTips'; Value = 0; Note = 'No online tips in Windows Settings (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Speech'; Name = 'AllowSpeechModelUpdate'; Value = 0; Note = 'No speech data downloads in the background (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\OOBE'; Name = 'DisablePrivacyExperience'; Value = 1; Note = 'No privacy questions at sign-in after updates (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance'; Name = 'WakeUp'; Value = 0; Note = 'Maintenance does not wake the PC (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Personalization'; Name = 'NoLockScreenCamera'; Value = 1; Level = 'Feature'; Note = 'No camera on the lock screen (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'; Name = 'DOTNET_CLI_TELEMETRY_OPTOUT'; Value = '1'; Type = 'String'; Note = '.NET tools send no usage data (Microsoft)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'; Name = 'POWERSHELL_TELEMETRY_OPTOUT'; Value = '1'; Type = 'String'; Note = 'PowerShell 7 sends no usage data (WinUtil)' }

        # ---- Latency (documented by Microsoft) ----
        # Windows keeps this share of the processor for background work while games and sound use the multimedia scheduler. Values below 10 count as 20.
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Value = 10; Note = 'Less processor time is kept for background work while games and sound need it (Microsoft)' }
        # 38 is what Windows itself uses on a PC for home. Tools for "more speed" and server settings change it.
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\PriorityControl'; Name = 'Win32PrioritySeparation'; Value = 38; Note = 'The app you use gets the most processor time' }
        # Tradeoff: some backup programs look at the last access time.

        # ---- Visuals: smooth text off (user decision), no animations, best performance for every profile ----
        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'FontSmoothing'; Value = '0'; Type = 'String'; Level = 'Feature'; Note = 'Smooth text off: letters have hard edges' }
        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'FontSmoothingType'; Value = 2; Note = 'Smooth text uses ClearType when it is turned on' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name = 'VisualFXSetting'; Value = 2; Note = 'Best performance: no animations' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Value = 0; Note = 'Transparency off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Value = 0; Note = 'Taskbar animations off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ListviewAlphaSelect'; Value = 0; Note = 'Visual effects off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ListviewShadow'; Value = 0; Note = 'Visual effects off' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IconsOnly'; Value = 1; Level = 'Feature'; Note = 'Icons instead of thumbnails' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\DWM'; Name = 'EnableAeroPeek'; Value = 0; Note = 'Aero Peek off' }
        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Value = '0'; Type = 'String'; Note = 'Window animations off' }
        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'DragFullWindows'; Value = '0'; Type = 'String'; Note = 'Do not show window contents while dragging' }
        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'MenuShowDelay'; Value = '0'; Type = 'String'; Note = 'Menus open at once' }

        # ---- Keyboard: shortest delay and fastest repeat, like Keyboard Properties ----
        @{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardDelay'; Value = '0'; Type = 'String'; Note = 'Held keys repeat after the shortest delay' }
        @{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardSpeed'; Value = '31'; Type = 'String'; Note = 'Held keys repeat at the fastest speed' }

        # ---- Background apps and power ----
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name = 'GlobalUserDisabled'; Value = 1; Level = 'Feature'; Note = 'Background apps off (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name = 'PowerThrottlingOff'; Value = 1; When = 'DesktopOrVM'; Note = 'Power throttling off on desktops and VMs' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name = 'PowerThrottlingOff'; Value = 0; When = 'Laptop'; Note = 'Power throttling at the Windows default on laptops' }

        # ---- Hibernation off on desktops and VMs (WinUtil). Laptops keep hibernation. ----
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'HibernateEnabled'; Value = 0; When = 'DesktopOrVM'; Level = 'Feature'; Note = 'Hibernation off (WinUtil)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings'; Name = 'ShowHibernateOption'; Value = 0; When = 'DesktopOrVM'; Level = 'Feature'; Note = 'Hide Hibernate in the power menu (WinUtil)' }

        # ---- Less in the background, fewer suggestions (checked against Atlas, ReviOS, WinUtil and Microsoft Learn) ----
        # Microsoft splits services on PCs with more than 3.5 GB of memory. Tradeoff: if one service crashes, the others in its process restart too.
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control'; Name = 'SvcHostSplitThresholdInKB'; Value = 2147483647; Note = 'Services share processes to save memory (WinUtil)' }
        # About 35 MB less memory. Tradeoff: the first window opens a little slower.
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShouldPrelaunchFileExplorer'; Value = 0; Note = 'File Explorer is not loaded in advance' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\WMI\Autologger\Diagtrack-Listener'; Name = 'Start'; Value = 0; Note = 'No telemetry recording while Windows starts (Atlas, ReviOS)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'EnableFirstLogonAnimation'; Value = 0; Note = 'No waiting pictures at the first sign-in of a new account (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration'; Name = 'IsResumeAllowed'; Value = 0; Level = 'Feature'; Note = 'Resume from your phone off' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Explorer'; Name = 'HideRecommendedPersonalizedSites'; Value = 1; Note = 'No website suggestions in Start (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableSpotlightCollectionOnDesktop'; Value = 1; Level = 'Feature'; Note = 'No Windows Spotlight pictures on the desktop (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput'; Name = 'AllowLinguisticDataCollection'; Value = 0; Note = 'Typing data is not sent to Microsoft (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'RSoPLogging'; Value = 0; Note = 'No log of company policies (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested'; Name = 'Enabled'; Value = 0; Note = 'No suggestions as notifications' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.BackupReminder'; Name = 'Enabled'; Value = 0; Note = 'No reminders to back up to OneDrive' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338393Enabled'; Value = 0; Note = 'No suggested content in Settings' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353698Enabled'; Value = 0; Note = 'No suggested content in the timeline' }
        # ---- Everything that Windows still had on (values that Settings writes itself, Atlas, ReviOS) ----
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Settings\FindMyDevice'; Name = 'LocationSyncEnabled'; Value = 0; Level = 'Feature'; Note = 'Find my device off, as in Settings' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'ShowGlobalPrompts'; Value = 0; Level = 'Feature'; Note = 'Apps do not ask for your location' }
        @{ Scope = 'HKCU'; Path = 'Control Panel\International\User Profile'; Name = 'HttpAcceptLanguageOptOut'; Value = 1; Note = 'Websites cannot see your language list' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications'; Name = 'EnableAccountNotifications'; Value = 0; Note = 'No account messages in Settings (Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name = 'IsDeviceSearchHistoryEnabled'; Value = 0; Level = 'Feature'; Note = 'Search history off, as in Settings (Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name = 'IsAADCloudSearchEnabled'; Value = 0; Level = 'Feature'; Note = 'No search in a work account (Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name = 'IsMSACloudSearchEnabled'; Value = 0; Level = 'Feature'; Note = 'No search in a Microsoft account (Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name = 'IsStoreSuggestionsEnabled'; Value = 0; Note = 'No Store apps in search results (ReviOS)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Value = 1; Note = 'No web results in search for every user (Atlas)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'EnableDynamicContentInWSB'; Value = 0; Note = 'No changing pictures and tips in search (Atlas)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides'; Name = '1694661260'; Value = 0; Note = 'Search does not load its web page: 6 processes less (ReviOS)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides'; Name = '3369582732'; Value = 0; Note = 'Search does not load its web page: 6 processes less (ReviOS)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CDP'; Name = 'EnablePromotionalAppsForShare'; Value = 0; Note = 'No suggested apps when you share something' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IsEnabled'; Value = 0; Level = 'Feature'; Note = 'Resume off, as in Settings' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowRecentList'; Value = 0; Level = 'Feature'; Note = 'New apps are not shown in Start' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowRecent'; Value = 0; Level = 'Feature'; Note = 'File Explorer does not list the files you opened (Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackDocs'; Value = 0; Level = 'Feature'; Note = 'Windows does not remember the files you opened (Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'ContentDeliveryAllowed'; Value = 0; Note = 'No downloads of ads and suggested apps (Atlas, ReviOS)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'FeatureManagementEnabled'; Value = 0; Note = 'No downloads of ads and suggested apps (Atlas, ReviOS)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContentEnabled'; Value = 0; Note = 'No suggested content (Atlas, ReviOS)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'RemediationRequired'; Value = 0; Note = 'Windows does not turn suggestions on again (Atlas, ReviOS)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'PreInstalledAppsEverEnabled'; Value = 0; Note = 'No suggested apps are installed (Atlas, ReviOS)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'RotatingLockScreenEnabled'; Value = 0; Level = 'Feature'; Note = 'No Windows Spotlight on the lock screen (Atlas, ReviOS)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Dsh'; Name = 'DisableWidgetsOnLockScreen'; Value = 1; Level = 'Feature'; Note = 'No widgets on the lock screen (Microsoft policy)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Lock Screen'; Name = 'LockScreenWidgetsEnabled'; Value = 0; Level = 'Feature'; Note = 'No widgets on the lock screen, as in Settings' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisablePCA'; Value = 1; Level = 'Feature'; Note = 'Windows does not watch old programs (Microsoft policy, Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Input\Settings'; Name = 'InsightsEnabled'; Value = 0; Note = 'No typing statistics (Atlas, ReviOS)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\TabletPC'; Name = 'PreventHandwritingDataSharing'; Value = 1; Note = 'Handwriting is not sent to Microsoft (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports'; Name = 'PreventHandwritingErrorReports'; Value = 1; Note = 'No handwriting error reports (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WDI\{9c5a40da-b965-4fc3-8781-88dd50a6299d}'; Name = 'ScenarioExecutionEnabled'; Value = 0; Note = 'No recording of how fast Windows reacts (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Value = 1; Note = 'No error reports to Microsoft (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSync'; Value = 2; Level = 'Feature'; Note = 'Settings are not saved in a Microsoft account (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSyncUserOverride'; Value = 1; Level = 'Feature'; Note = 'Settings are not saved in a Microsoft account (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'AllowCrossDeviceClipboard'; Value = 0; Level = 'Feature'; Note = 'Copied text is not sent to other devices (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableCdp'; Value = 0; Level = 'Feature'; Note = 'No link to your phone and other PCs (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Remote Assistance'; Name = 'fAllowToGetHelp'; Value = 0; Level = 'Feature'; Note = 'Nobody can be invited to control this PC (WinUtil, Atlas)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Appx'; Name = 'AllowAutomaticAppArchiving'; Value = 0; Note = 'Windows does not remove parts of your apps (Microsoft policy)' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\MRT'; Name = 'DontReportInfectionInformation'; Value = 1; Note = 'The malware removal tool sends no reports (Microsoft policy, Atlas)' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowCloudFilesInQuickAccess'; Value = 0; Level = 'Feature'; Note = 'No online files in File Explorer' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Downloads folder denied for apps' }
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder'; Name = 'Value'; Value = 'Deny'; Type = 'String'; Level = 'Feature'; Note = 'Downloads folder denied for apps' }

        # ---- Added on 29 December (user decision) ----
        @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'MultipleInvokePromptMinimum'; Value = 100; Note = 'The full right-click menu also for more than 15 files' }
        # Row: these values are one tweak in the app. Windows Update installs both apps again without them.
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate'; Name = 'workCompleted'; Value = 1; Row = 'reinstall'; Note = 'Dev Home and Outlook do not come back by themselves' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate'; Name = 'workCompleted'; Value = 1; Row = 'reinstall'; Note = 'Dev Home and Outlook do not come back by themselves' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate'; Name = 'workCompleted'; Value = 1; Row = 'reinstall'; Note = 'Dev Home and Outlook do not come back by themselves' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate'; Name = 'workCompleted'; Value = 1; Row = 'reinstall'; Note = 'Dev Home and Outlook do not come back by themselves' }
        # Needs: only when this Windows has the recorder.
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger'; Name = 'Start'; Value = 0; Needs = 'SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger'; Note = 'No recording of how you use Windows while it starts' }
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\WMI\Autologger\SetupPlatformTel'; Name = 'Start'; Value = 0; Needs = 'SYSTEM\CurrentControlSet\Control\WMI\Autologger\SetupPlatformTel'; Note = 'No telemetry of the Windows setup' }
        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsInkWorkspace'; Name = 'AllowSuggestedAppsInWindowsInkWorkspace'; Value = 0; Note = 'No suggested apps for the pen' }
    )
}
