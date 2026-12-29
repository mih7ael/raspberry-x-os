# Windows tweaks

[Documentation](../README.md) › Windows tweaks

Every profile sets these 250 registry values and runs 24 commands. You can turn off each one under **Tweaks** before you apply. A value that exists for all users and for your account has one switch there.

- [Safe](#safe): 150 values. You lose nothing you would notice.
- [Feature off](#feature-off): 100 values. Also safe, but each one turns off something you may use.
- [Commands](#commands)

## Safe

| What it does | Registry value | Set to |
| --- | --- | --- |
| Telemetry: security level only | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`AllowTelemetry` | `0` |
| Limit diagnostic log collection | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`LimitDiagnosticLogCollection` | `1` |
| Limit dump collection | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`LimitDumpCollection` | `1` |
| Do not send device name | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`AllowDeviceNameInTelemetry` | `0` |
| No feedback prompts | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`DoNotShowFeedbackNotifications` | `1` |
| Find my device off (Microsoft Experience policy) | `HKLM\SOFTWARE\Policies\Microsoft\FindMyDevice`<br>`AllowFindMyDevice` | `0` |
| Feedback frequency: never | `HKCU\Software\Microsoft\Siuf\Rules`<br>`NumberOfSIUFInPeriod` | `0` |
| Tailored experiences off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy`<br>`TailoredExperiencesWithDiagnosticDataEnabled` | `0` |
| Ad ID off | `HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo`<br>`Enabled` | `0` |
| Ad ID off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo`<br>`DisabledByGroupPolicy` | `1` |
| Online speech recognition off | `HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy`<br>`HasAccepted` | `0` |
| Online speech recognition and inking/typing personalization off by policy (microphone apps still work) | `HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization`<br>`AllowInputPersonalization` | `0` |
| Typing insights off | `HKCU\Software\Microsoft\Input\TIPC`<br>`Enabled` | `0` |
| Typing privacy | `HKCU\Software\Microsoft\InputPersonalization`<br>`RestrictImplicitTextCollection` | `1` |
| Inking privacy | `HKCU\Software\Microsoft\InputPersonalization`<br>`RestrictImplicitInkCollection` | `1` |
| Do not harvest contacts | `HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore`<br>`HarvestContacts` | `0` |
| Personalization privacy off | `HKCU\Software\Microsoft\Personalization\Settings`<br>`AcceptedPrivacyPolicy` | `0` |
| Keep local clipboard history | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`EnableActivityFeed` | `1` |
| Do not publish activities | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`PublishUserActivities` | `0` |
| Do not upload activities | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`UploadUserActivities` | `0` |
| Recall snapshots off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`DisableAIDataAnalysis` | `1` |
| Reminders to finish the PC setup off | `HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement`<br>`ScoobeSystemSettingEnabled` | `0` |
| Hide Copilot button | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`ShowCopilotButton` | `0` |
| Apps cannot turn off the screenshot border (Force deny) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy`<br>`LetAppsAccessGraphicsCaptureWithoutBorder` | `2` |
| Start recommendations off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`Start_IrisRecommendations` | `0` |
| Start account notifications off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`Start_AccountNotifications` | `0` |
| App launch tracking off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`Start_TrackProgs` | `0` |
| Sync provider ads off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`ShowSyncProviderNotifications` | `0` |
| End Task in the taskbar right-click menu | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings`<br>`TaskbarEndTask` | `1` |
| Stop promoted app installs | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsConsumerFeatures` | `1` |
| Stop tips | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableSoftLanding` | `1` |
| Stop Spotlight suggestions | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsSpotlightFeatures` | `1` |
| Stop consumer account content | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableConsumerAccountStateContent` | `1` |
| Stop cloud optimized content | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableCloudOptimizedContent` | `1` |
| No silent app installs | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SilentInstalledAppsEnabled` | `0` |
| No preinstalled app suggestions | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`PreInstalledAppsEnabled` | `0` |
| No OEM app suggestions | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`OemPreInstalledAppsEnabled` | `0` |
| No tips | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SoftLandingEnabled` | `0` |
| No Settings suggestions | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SystemPaneSuggestionsEnabled` | `0` |
| Suggested content off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-338388Enabled` | `0` |
| Suggested content off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-338389Enabled` | `0` |
| Suggested content off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-338387Enabled` | `0` |
| Suggested content off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-353694Enabled` | `0` |
| Suggested content off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-353696Enabled` | `0` |
| Suggested content off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-310093Enabled` | `0` |
| Lock screen tips off | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`RotatingLockScreenOverlayEnabled` | `0` |
| No search highlights | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`AllowSearchHighlights` | `0` |
| Cortana off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Search`<br>`CortanaConsent` | `0` |
| Cortana off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`AllowCortana` | `0` |
| Search does not use location | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`AllowSearchToUseLocation` | `0` |
| No File Explorer search box suggestions | `HKCU\Software\Policies\Microsoft\Windows\Explorer`<br>`DisableSearchBoxSuggestions` | `1` |
| No offline map downloads | `HKLM\SYSTEM\Maps`<br>`AutoUpdateEnabled` | `0` |
| No automatic sign-in after a restart | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`DisableAutomaticRestartSignOn` | `1` |
| No automatic sign-in after a restart | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon`<br>`AutoAdminLogon` | `0` |
| No update uploads to other PCs | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization`<br>`DODownloadMode` | `0` |
| Block firmware-injected programs at boot | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager`<br>`DisableWpbtExecution` | `1` |
| No device companion app auto-installs | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Device Metadata`<br>`PreventDeviceMetadataFromNetwork` | `1` |
| No background preload | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`StartupBoostEnabled` | `0` |
| No background mode | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`BackgroundModeEnabled` | `0` |
| No recommendations | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`ShowRecommendationsEnabled` | `0` |
| No shopping assistant | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`EdgeShoppingAssistantEnabled` | `0` |
| No personalization reporting | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`PersonalizationReportingEnabled` | `0` |
| No promotional tabs | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`PromotionalTabsEnabled` | `0` |
| No Rewards | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`ShowMicrosoftRewards` | `0` |
| No web widgets | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`WebWidgetAllowed` | `0` |
| Skip first-run screen | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`HideFirstRunExperience` | `1` |
| Send Do Not Track | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`ConfigureDoNotTrack` | `1` |
| No Edge feedback | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`UserFeedbackAllowed` | `0` |
| No suggested error pages | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`AlternateErrorPagesEnabled` | `0` |
| No Edge diagnostics | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`DiagnosticData` | `0` |
| No asset delivery service | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`EdgeAssetDeliveryServiceEnabled` | `0` |
| No wallet donations | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`WalletDonationEnabled` | `0` |
| No default-browser nag | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`DefaultBrowserSettingsCampaignEnabled` | `0` |
| No Insider promotion | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`MicrosoftEdgeInsiderPromotionEnabled` | `0` |
| No Edge desktop shortcut | `HKLM\SOFTWARE\Policies\Microsoft\EdgeUpdate`<br>`CreateDesktopShortcutDefault` | `0` |
| No startup app delay | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize`<br>`StartupDelayInMSec` | `0` |
| Game Mode on | `HKCU\Software\Microsoft\GameBar`<br>`AutoGameModeEnabled` | `1` |
| Game Mode on | `HKCU\Software\Microsoft\GameBar`<br>`AllowAutoGameMode` | `1` |
| No Game Bar startup tips | `HKCU\Software\Microsoft\GameBar`<br>`ShowStartupPanel` | `0` |
| Customer Experience Improvement Program off | `HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows`<br>`CEIPEnable` | `0` |
| Windows does not tell Microsoft which apps you use | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat`<br>`AITEnable` | `0` |
| Windows does not send Microsoft a list of your apps and drivers | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat`<br>`DisableInventory` | `1` |
| Steps Recorder does not record your steps | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat`<br>`DisableUAR` | `1` |
| Text messages are not copied to the cloud | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Messaging`<br>`AllowMessageSync` | `0` |
| No suggestions from other companies | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableThirdPartySuggestions` | `1` |
| No tips and ads made from your diagnostic data | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableTailoredExperiencesWithDiagnosticData` | `1` |
| No Spotlight ads in notifications | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsSpotlightOnActionCenter` | `1` |
| No Spotlight ads in Windows Settings | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsSpotlightOnSettings` | `1` |
| No welcome pages after updates | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsSpotlightWindowsWelcomeExperience` | `1` |
| No online tips in Windows Settings | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer`<br>`AllowOnlineTips` | `0` |
| No speech data downloads in the background | `HKLM\SOFTWARE\Policies\Microsoft\Speech`<br>`AllowSpeechModelUpdate` | `0` |
| No privacy questions at sign-in after updates | `HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE`<br>`DisablePrivacyExperience` | `1` |
| Maintenance does not wake the PC | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance`<br>`WakeUp` | `0` |
| .NET tools send no usage data (Microsoft) | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment`<br>`DOTNET_CLI_TELEMETRY_OPTOUT` | `1` |
| PowerShell 7 sends no usage data | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment`<br>`POWERSHELL_TELEMETRY_OPTOUT` | `1` |
| Less processor time is kept for background work while games and sound need it (Microsoft) | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile`<br>`SystemResponsiveness` | `10` |
| The app you use gets the most processor time | `HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl`<br>`Win32PrioritySeparation` | `38` |
| Smooth text uses ClearType when it is turned on | `HKCU\Control Panel\Desktop`<br>`FontSmoothingType` | `2` |
| Best performance: no animations | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects`<br>`VisualFXSetting` | `2` |
| Transparency off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize`<br>`EnableTransparency` | `0` |
| Taskbar animations off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`TaskbarAnimations` | `0` |
| Visual effects off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`ListviewAlphaSelect` | `0` |
| Visual effects off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`ListviewShadow` | `0` |
| Aero Peek off | `HKCU\Software\Microsoft\Windows\DWM`<br>`EnableAeroPeek` | `0` |
| Window animations off | `HKCU\Control Panel\Desktop\WindowMetrics`<br>`MinAnimate` | `0` |
| Do not show window contents while dragging | `HKCU\Control Panel\Desktop`<br>`DragFullWindows` | `0` |
| Menus open at once | `HKCU\Control Panel\Desktop`<br>`MenuShowDelay` | `0` |
| Held keys repeat after the shortest delay | `HKCU\Control Panel\Keyboard`<br>`KeyboardDelay` | `0` |
| Held keys repeat at the fastest speed | `HKCU\Control Panel\Keyboard`<br>`KeyboardSpeed` | `31` |
| Power throttling off on desktops and VMs *(Desktops only)* | `HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling`<br>`PowerThrottlingOff` | `1` |
| Power throttling at the Windows default on laptops *(Laptops only)* | `HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling`<br>`PowerThrottlingOff` | `0` |
| Services share processes to save memory | `HKLM\SYSTEM\CurrentControlSet\Control`<br>`SvcHostSplitThresholdInKB` | `2147483647` |
| File Explorer is not loaded in advance | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`ShouldPrelaunchFileExplorer` | `0` |
| No telemetry recording while Windows starts | `HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\Diagtrack-Listener`<br>`Start` | `0` |
| No waiting pictures at the first sign-in of a new account | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System`<br>`EnableFirstLogonAnimation` | `0` |
| No website suggestions in Start | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer`<br>`HideRecommendedPersonalizedSites` | `1` |
| Typing data is not sent to Microsoft | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput`<br>`AllowLinguisticDataCollection` | `0` |
| No log of company policies | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`RSoPLogging` | `0` |
| No suggestions as notifications | `HKCU\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested`<br>`Enabled` | `0` |
| No reminders to back up to OneDrive | `HKCU\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.BackupReminder`<br>`Enabled` | `0` |
| No suggested content in Settings | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-338393Enabled` | `0` |
| No suggested content in the timeline | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContent-353698Enabled` | `0` |
| Websites cannot see your language list | `HKCU\Control Panel\International\User Profile`<br>`HttpAcceptLanguageOptOut` | `1` |
| No account messages in Settings | `HKCU\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications`<br>`EnableAccountNotifications` | `0` |
| No Store apps in search results | `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings`<br>`IsStoreSuggestionsEnabled` | `0` |
| No web results in search for every user | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer`<br>`DisableSearchBoxSuggestions` | `1` |
| No changing pictures and tips in search | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`EnableDynamicContentInWSB` | `0` |
| Search does not load its web page: 6 processes less | `HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides`<br>`1694661260` | `0` |
| Search does not load its web page: 6 processes less | `HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides`<br>`3369582732` | `0` |
| No suggested apps when you share something | `HKCU\Software\Microsoft\Windows\CurrentVersion\CDP`<br>`EnablePromotionalAppsForShare` | `0` |
| No downloads of ads and suggested apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`ContentDeliveryAllowed` | `0` |
| No downloads of ads and suggested apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`FeatureManagementEnabled` | `0` |
| No suggested content | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`SubscribedContentEnabled` | `0` |
| Windows does not turn suggestions on again | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`RemediationRequired` | `0` |
| No suggested apps are installed | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`PreInstalledAppsEverEnabled` | `0` |
| No typing statistics | `HKCU\Software\Microsoft\Input\Settings`<br>`InsightsEnabled` | `0` |
| Handwriting is not sent to Microsoft | `HKLM\SOFTWARE\Policies\Microsoft\Windows\TabletPC`<br>`PreventHandwritingDataSharing` | `1` |
| No handwriting error reports | `HKLM\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports`<br>`PreventHandwritingErrorReports` | `1` |
| No recording of how fast Windows reacts | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WDI\{9c5a40da-b965-4fc3-8781-88dd50a6299d}`<br>`ScenarioExecutionEnabled` | `0` |
| No error reports to Microsoft | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting`<br>`Disabled` | `1` |
| Windows does not remove parts of your apps | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Appx`<br>`AllowAutomaticAppArchiving` | `0` |
| The malware removal tool sends no reports | `HKLM\SOFTWARE\Policies\Microsoft\MRT`<br>`DontReportInfectionInformation` | `1` |
| The full right-click menu also for more than 15 files | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer`<br>`MultipleInvokePromptMinimum` | `100` |
| Dev Home and Outlook do not come back by themselves | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate`<br>`workCompleted` | `1` |
| Dev Home and Outlook do not come back by themselves | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate`<br>`workCompleted` | `1` |
| Dev Home and Outlook do not come back by themselves | `HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate`<br>`workCompleted` | `1` |
| Dev Home and Outlook do not come back by themselves | `HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate`<br>`workCompleted` | `1` |
| No recording of how you use Windows while it starts | `HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger`<br>`Start` | `0` |
| No telemetry of the Windows setup | `HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\SetupPlatformTel`<br>`Start` | `0` |
| No suggested apps for the pen | `HKLM\SOFTWARE\Policies\Microsoft\WindowsInkWorkspace`<br>`AllowSuggestedAppsInWindowsInkWorkspace` | `0` |

## Feature off

| What it does | Registry value | Set to |
| --- | --- | --- |
| Recall off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`AllowRecallEnablement` | `0` |
| Click to Do off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`DisableClickToDo` | `1` |
| AI agent in Settings off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`DisableSettingsAgent` | `1` |
| Paint Cocreator (AI) off | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint`<br>`DisableCocreator` | `1` |
| Paint Image Creator (AI) off | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint`<br>`DisableImageCreator` | `1` |
| Paint generative fill (AI) off | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint`<br>`DisableGenerativeFill` | `1` |
| Notepad AI functions off | `HKLM\SOFTWARE\Policies\WindowsNotepad`<br>`DisableAIFeatures` | `1` |
| Copilot off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot`<br>`TurnOffWindowsCopilot` | `1` |
| Copilot off | `HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot`<br>`TurnOffWindowsCopilot` | `1` |
| Tasks access denied for apps (Microsoft Privacy CSP: Force deny) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy`<br>`LetAppsAccessTasks` | `2` |
| Text and image generation denied for apps (Microsoft Privacy CSP: Force deny) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy`<br>`LetAppsAccessSystemAIModels` | `2` |
| Voice activation denied for apps; normal microphone use stays on | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy`<br>`LetAppsActivateWithVoice` | `2` |
| Voice activation denied above lock | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy`<br>`LetAppsActivateWithVoiceAboveLock` | `2` |
| Widgets off | `HKLM\SOFTWARE\Policies\Microsoft\Dsh`<br>`AllowNewsAndInterests` | `0` |
| Local search only | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`DisableWebSearch` | `1` |
| No web results | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`ConnectedSearchUseWeb` | `0` |
| No cloud search | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`AllowCloudSearch` | `0` |
| No Bing in Start | `HKCU\Software\Microsoft\Windows\CurrentVersion\Search`<br>`BingSearchEnabled` | `0` |
| Search history not stored or shown | `HKCU\Software\Policies\Microsoft\Windows\Explorer`<br>`DisableSearchHistory` | `1` |
| Location access denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location`<br>`Value` | `Deny` |
| Location access denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location`<br>`Value` | `Deny` |
| Location sensor off | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}`<br>`SensorPermissionState` | `0` |
| Phone calls denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall`<br>`Value` | `Deny` |
| Phone calls denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall`<br>`Value` | `Deny` |
| Call history denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory`<br>`Value` | `Deny` |
| Call history denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory`<br>`Value` | `Deny` |
| Contacts denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts`<br>`Value` | `Deny` |
| Contacts denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts`<br>`Value` | `Deny` |
| Calendar denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments`<br>`Value` | `Deny` |
| Calendar denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments`<br>`Value` | `Deny` |
| Email access denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email`<br>`Value` | `Deny` |
| Email access denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email`<br>`Value` | `Deny` |
| Messaging denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat`<br>`Value` | `Deny` |
| Messaging denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat`<br>`Value` | `Deny` |
| Apps cannot control radios | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios`<br>`Value` | `Deny` |
| Apps cannot control radios | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios`<br>`Value` | `Deny` |
| Apps cannot read notifications | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener`<br>`Value` | `Deny` |
| Apps cannot read notifications | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener`<br>`Value` | `Deny` |
| App diagnostics denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics`<br>`Value` | `Deny` |
| App diagnostics denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics`<br>`Value` | `Deny` |
| Account info denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation`<br>`Value` | `Deny` |
| Account info denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation`<br>`Value` | `Deny` |
| Local generative AI access denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI`<br>`Value` | `Deny` |
| Local generative AI access denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI`<br>`Value` | `Deny` |
| Text and image generation models denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\systemAIModels`<br>`Value` | `Deny` |
| Text and image generation models denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\systemAIModels`<br>`Value` | `Deny` |
| Tasks access denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userDataTasks`<br>`Value` | `Deny` |
| Tasks access denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userDataTasks`<br>`Value` | `Deny` |
| Camera access denied | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam`<br>`Value` | `Deny` |
| Camera access denied | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam`<br>`Value` | `Deny` |
| Camera denied for desktop apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged`<br>`Value` | `Deny` |
| Camera denied for desktop apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged`<br>`Value` | `Deny` |
| Documents library denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary`<br>`Value` | `Deny` |
| Documents library denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary`<br>`Value` | `Deny` |
| Pictures library denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary`<br>`Value` | `Deny` |
| Pictures library denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary`<br>`Value` | `Deny` |
| Videos library denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary`<br>`Value` | `Deny` |
| Videos library denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary`<br>`Value` | `Deny` |
| Music library denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary`<br>`Value` | `Deny` |
| Music library denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary`<br>`Value` | `Deny` |
| File system access denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess`<br>`Value` | `Deny` |
| File system access denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess`<br>`Value` | `Deny` |
| Other devices access denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync`<br>`Value` | `Deny` |
| Other devices access denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync`<br>`Value` | `Deny` |
| Collections off | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`EdgeCollectionsEnabled` | `0` |
| OneDrive sync off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive`<br>`DisableFileSyncNGSC` | `1` |
| Xbox controller button does not open Game Bar | `HKCU\Software\Microsoft\GameBar`<br>`UseNexusForGameBarEnabled` | `0` |
| Background recording off | `HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR`<br>`AppCaptureEnabled` | `0` |
| Background recording off | `HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR`<br>`HistoricalCaptureEnabled` | `0` |
| Background recording off | `HKCU\System\GameConfigStore`<br>`GameDVR_Enabled` | `0` |
| Background recording off | `HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR`<br>`AllowGameDVR` | `0` |
| No camera on the lock screen | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization`<br>`NoLockScreenCamera` | `1` |
| Smooth text off: letters have hard edges | `HKCU\Control Panel\Desktop`<br>`FontSmoothing` | `0` |
| Icons instead of thumbnails | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`IconsOnly` | `1` |
| Background apps off | `HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications`<br>`GlobalUserDisabled` | `1` |
| Hibernation off *(Desktops only)* | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power`<br>`HibernateEnabled` | `0` |
| Hide Hibernate in the power menu *(Desktops only)* | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings`<br>`ShowHibernateOption` | `0` |
| Resume from your phone off | `HKCU\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration`<br>`IsResumeAllowed` | `0` |
| No Windows Spotlight pictures on the desktop | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableSpotlightCollectionOnDesktop` | `1` |
| Find my device off, as in Settings | `HKLM\SOFTWARE\Microsoft\Settings\FindMyDevice`<br>`LocationSyncEnabled` | `0` |
| Apps do not ask for your location | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location`<br>`ShowGlobalPrompts` | `0` |
| Search history off, as in Settings | `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings`<br>`IsDeviceSearchHistoryEnabled` | `0` |
| No search in a work account | `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings`<br>`IsAADCloudSearchEnabled` | `0` |
| No search in a Microsoft account | `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings`<br>`IsMSACloudSearchEnabled` | `0` |
| Resume off, as in Settings | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`IsEnabled` | `0` |
| New apps are not shown in Start | `HKCU\Software\Microsoft\Windows\CurrentVersion\Start`<br>`ShowRecentList` | `0` |
| File Explorer does not list the files you opened | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer`<br>`ShowRecent` | `0` |
| Windows does not remember the files you opened | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`Start_TrackDocs` | `0` |
| No Windows Spotlight on the lock screen | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`<br>`RotatingLockScreenEnabled` | `0` |
| No widgets on the lock screen | `HKLM\SOFTWARE\Policies\Microsoft\Dsh`<br>`DisableWidgetsOnLockScreen` | `1` |
| No widgets on the lock screen, as in Settings | `HKCU\Software\Microsoft\Windows\CurrentVersion\Lock Screen`<br>`LockScreenWidgetsEnabled` | `0` |
| Windows does not watch old programs | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat`<br>`DisablePCA` | `1` |
| Settings are not saved in a Microsoft account | `HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync`<br>`DisableSettingSync` | `2` |
| Settings are not saved in a Microsoft account | `HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync`<br>`DisableSettingSyncUserOverride` | `1` |
| Copied text is not sent to other devices | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`AllowCrossDeviceClipboard` | `0` |
| No link to your phone and other PCs | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`EnableCdp` | `0` |
| Nobody can be invited to control this PC | `HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance`<br>`fAllowToGetHelp` | `0` |
| No online files in File Explorer | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer`<br>`ShowCloudFilesInQuickAccess` | `0` |
| Downloads folder denied for apps | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder`<br>`Value` | `Deny` |
| Downloads folder denied for apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder`<br>`Value` | `Deny` |

## Commands

These programs of Windows run once when you apply a profile.

| What it does | Command |
| --- | --- |
| Hibernation off: removes hiberfil.sys and turns off Fast Startup. Desktops and VMs only; laptops keep hibernation. *(Desktops only)* | `powercfg.exe /hibernate off` |
| File access times off: Windows does not write down each time a file is opened, so the disk has less work. A few backup apps use these times. | `fsutil.exe behavior set disablelastaccess 1` |
| TRIM on: Windows tells the SSD which data was deleted, so it stays fast. | `fsutil.exe behavior set disabledeletenotify 0` |
| Removes three parts for company networks: Work Folders, SMB Direct and Remote Differential Compression. | `dism.exe /online /norestart /quiet /disable-feature /featurename:WorkFolders-Client /featurename:SmbDirect /featurename:MSRDC-Infrastructure` |
| Reserved storage off: about 7 GB more space. Windows updates then need free space on the drive. | `dism.exe /online /norestart /quiet /set-reservedstoragestate /state:disabled` |
| Passwords of this PC never run out. Windows asks for a new one after 42 days otherwise. | `net.exe accounts /maxpwage:unlimited` |
| The .NET tools of Microsoft send no usage data. | `setx.exe DOTNET_CLI_TELEMETRY_OPTOUT 1 /M` |
| The new PowerShell sends no usage data. | `setx.exe POWERSHELL_TELEMETRY_OPTOUT 1 /M` |
| When Windows checks a drive at the start, it waits 3 seconds and not 8. | `chkntfs.exe /t:3` |
| Windows does not start apps in the background before you open them. This saves memory. | `powershell.exe -NoProfile -NonInteractive -Command Disable-MMAgent -ApplicationPreLaunch` |
| Log of the Store off. It was the busiest log of all: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-Store/Operational /enabled:false` |
| Log of the taskbar and Start off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-Shell-Core/Operational /enabled:false` |
| Log of the default apps off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-Shell-Core/AppDefaults /enabled:false` |
| Log of the app database off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-StateRepository/Operational /enabled:false` |
| Log of the notifications off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-PushNotification-Platform/Operational /enabled:false` |
| Log of the diagnostic data off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-Privacy-Auditing/Operational /enabled:false` |
| Log of the system questions of programs off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-WMI-Activity/Operational /enabled:false` |
| Log of app starts off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-AppModel-Runtime/Admin /enabled:false` |
| Log of the app licenses off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Client-Licensing-Platform/Admin /enabled:false` |
| Log of the storage page off: less writing on the drive. | `wevtutil.exe set-log Microsoft-Windows-StorageSettings/Diagnostic /enabled:false` |
| Do not disturb is not turned on by itself in the first hour after the setup or a big Windows update. The bell would show then, even when it is hidden. You can change it in Windows Settings > System > Notifications. | `reg.exe add HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentpostoobe /v Data /t REG_BINARY /d 434201000A0201002A06E1AFB1D9062A2B0E5E43420100C20A01D21E284D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E005000720069006F0072006900740079004F006E006C007900CA500000000000 /f` |
| Do not disturb is not turned on by itself when a game starts. You can change it in Windows Settings > System > Notifications. | `reg.exe add HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentgame /v Data /t REG_BINARY /d 434201000A0201002A06E1AFB1D9062A2B0E5E43420100C20A01D21E284D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E005000720069006F0072006900740079004F006E006C007900CA500000000000 /f` |
| Do not disturb is not turned on by itself when an app fills the screen. You can change it in Windows Settings > System > Notifications. | `reg.exe add HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentfullscreen /v Data /t REG_BINARY /d 434201000A0201002A06F6AFB1D9062A2B0E5A43420100C20A01D21E264D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E0041006C00610072006D0073004F006E006C007900CA500000000000 /f` |
| Do not disturb is not turned on by itself when a second screen shows the same picture. You can change it in Windows Settings > System > Notifications. | `reg.exe add HKCU\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.donotdisturb.quietmoment$quietmomentlist\windows.data.donotdisturb.quietmoment$quietmomentpresentation /v Data /t REG_BINARY /d 434201000A0201002A06F6AFB1D9062A2B0E5A43420100C20A01D21E264D006900630072006F0073006F00660074002E005100750069006500740048006F00750072007300500072006F00660069006C0065002E0041006C00610072006D0073004F006E006C007900CA500000000000 /f` |
