@{
    Name          = 'Raspberry X Windows options: Advanced'
    Description   = 'Startup, data and sharing, updates and advanced settings. Same format as WindowsOptions.psd1, which holds the groups.'

    Options       = @(
        @{
            Key         = 'win|fastShutdown'
            Group       = 'Power'
            Name        = 'Shut down faster'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Wait less for apps that do not answer.'
            Description = 'Windows waits 5 seconds and not 20 for apps that are slow to close. Save your work before you shut down.'
            OnText      = 'Slow apps are closed after 5 seconds.'
            OffText     = 'Windows waits its normal time.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WaitToKillAppTimeout'; Type = 'String'; Value = '5000' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'HungAppTimeout'; Type = 'String'; Value = '3000' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WaitToKillAppTimeout'; Remove = $true }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'HungAppTimeout'; Remove = $true }
            )
        }
        @{
            Key         = 'win|reopenApps'
            Group       = 'Power'
            Name        = 'Reopen apps after sign-in'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Start the apps again that were open before a restart.'
            Description = 'Same switch as in the sign-in options of Windows. Works with apps that support it.'
            OnText      = 'Open apps come back.'
            OffText     = 'You start with a clean desktop.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name = 'RestartApps'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name = 'RestartApps'; Value = 0 }
            )
        }
        @{
            Key         = 'win|signInBlur'
            Group       = 'Power'
            Name        = 'Blur on the sign-in screen'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Off shows the picture sharp.'
            Description = 'Turns the blur behind the password box on or off.'
            OnText      = 'The picture is blurred.'
            OffText     = 'The picture is sharp.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'DisableAcrylicBackgroundOnLogon'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'DisableAcrylicBackgroundOnLogon'; Value = 1 }
            )
        }
        @{
            Key         = 'win|startupDetails'
            Group       = 'Power'
            Name        = 'Details while starting'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Show what Windows does at start and shutdown.'
            Description = 'Shows messages such as "Stopping services". Useful to see why a PC starts slowly.'
            OnText      = 'Windows shows each step.'
            OffText     = 'Windows shows only "Please wait".'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'VerboseStatus'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'VerboseStatus'; Remove = $true }
            )
        }
        @{
            Key         = 'win|sleepNetwork'
            Group       = 'Power'
            Name        = 'Internet during sleep'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Off can save battery on laptops that sleep badly.'
            Description = 'For laptops with Modern Standby. They can stay connected while they sleep, get warm and use battery. Off cuts the connection during sleep, so messages arrive after you wake the PC.'
            OnText      = 'The laptop can stay connected.'
            OffText     = 'The laptop is offline while it sleeps.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9'; Name = 'ACSettingIndex'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9'; Name = 'DCSettingIndex'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9'; Name = 'ACSettingIndex'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9'; Name = 'DCSettingIndex'; Value = 0 }
            )
        }
        @{
            Key         = 'win|appArchiving'
            Group       = 'Storage'
            Name        = 'Archive apps you do not use'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Windows can remove parts of Store apps to save space.'
            Description = 'Windows removes Store apps that you use rarely and downloads them again when you open them. Your data stays.'
            OnText      = 'Rarely used apps can be archived.'
            OffText     = 'Apps stay complete on the PC.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Appx'; Name = 'AllowAutomaticAppArchiving'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Appx'; Name = 'AllowAutomaticAppArchiving'; Value = 0 }
            )
        }
        @{
            Key         = 'win|errorReports'
            Group       = 'Data'
            Name        = 'Send crash reports'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Reports to Microsoft when an app crashes.'
            Description = 'Windows Error Reporting sends data about crashes to Microsoft. Off sends nothing. Then Windows cannot look for a fix.'
            OnText      = 'Crash reports can be sent.'
            OffText     = 'No crash reports are sent.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WerSvc'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WerSvc'; Name = 'Start'; Value = 4; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Value = 1 }
            )
        }
        @{
            Key         = 'win|websiteLanguage'
            Group       = 'Data'
            Name        = 'Websites see your languages'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Off hides your language list.'
            Description = 'Websites can read your language list to show the right language. Same switch as in the privacy settings of Windows.'
            OnText      = 'Websites can read the list.'
            OffText     = 'Websites cannot read the list.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\International\User Profile'; Name = 'HttpAcceptLanguageOptOut'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\International\User Profile'; Name = 'HttpAcceptLanguageOptOut'; Value = 1 }
            )
        }
        @{
            Key         = 'win|settingsSync'
            Group       = 'Data'
            Name        = 'Sync settings with Microsoft'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Themes, passwords and other settings in your account.'
            Description = 'Saves Windows settings in your Microsoft account and copies them to your other PCs. Off keeps them on this PC.'
            OnText      = 'Settings can be synced.'
            OffText     = 'Settings stay on this PC.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSync'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSyncUserOverride'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSync'; Value = 2 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSyncUserOverride'; Value = 1 }
            )
        }
        @{
            Key         = 'win|clipboardSync'
            Group       = 'Data'
            Name        = 'Sync the clipboard'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Copy on one PC and paste on another.'
            Description = 'Off keeps copied text on this PC. The clipboard history with Windows key + V has its own switch.'
            OnText      = 'The clipboard can be synced.'
            OffText     = 'Copied text stays on this PC.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'AllowCrossDeviceClipboard'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'AllowCrossDeviceClipboard'; Value = 0 }
            )
        }
        @{
            Key         = 'win|otherDevices'
            Group       = 'Data'
            Name        = 'Continue on other devices'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Links this PC with your phone and other PCs.'
            Description = 'Needed for nearby sharing and Phone Link. Off stops the connection between your devices.'
            OnText      = 'Your devices can work together.'
            OffText     = 'This PC does not connect to your other devices.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableCdp'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableCdp'; Value = 0 }
            )
        }
        @{
            Key         = 'win|remoteAssistance'
            Group       = 'Data'
            Name        = 'Remote Assistance'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Lets a person you invite control this PC.'
            Description = 'The old Remote Assistance of Windows. Nobody can connect without your invitation. Off is safer when you never use it. Other apps such as AnyDesk still work.'
            OnText      = 'You can invite helpers.'
            OffText     = 'Nobody can be invited.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Remote Assistance'; Name = 'fAllowToGetHelp'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Remote Assistance'; Name = 'fAllowToGetHelp'; Value = 0 }
            )
        }
        @{
            # Off uses the values of Microsoft Learn, "Manage connections from Windows operating system components", part 29.
            Key         = 'win|windowsUpdates'
            Group       = 'Updates'
            Name        = 'Windows updates'
            Kind        = 'Choice'
            Default     = 'auto'
            Windows     = 'auto'
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Automatic, only when you start them, or turned off completely.'
            Description = 'You decide. Off closes the connection to Windows Update until you turn it on again.'
            Choices     = @(
                @{ Value = 'auto'; Label = 'Automatic'; Description = 'Windows looks for updates and installs them. Windows default.'; Warning = ''; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoUpdate'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'UseWUServer'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DoNotConnectToWindowsUpdateInternetLocations'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DisableWindowsUpdateAccess'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'WUServer'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'WUStatusServer'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'UpdateServiceUrlAlternate'; Remove = $true }
                    ) }
                @{ Value = 'manual'; Label = 'Only by me'; Description = 'Windows installs nothing by itself. You search and install in Settings, under Windows Update.'; Warning = 'Windows gets no security updates until you install them yourself. Look for updates about once a month.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoUpdate'; Value = 1 }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'UseWUServer'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DoNotConnectToWindowsUpdateInternetLocations'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DisableWindowsUpdateAccess'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'WUServer'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'WUStatusServer'; Remove = $true }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'UpdateServiceUrlAlternate'; Remove = $true }
                    ) }
                @{ Value = 'off'; Label = 'Off'; Description = 'No updates at all, also not by hand in Settings.'; Warning = 'Your PC gets no security updates and no drivers from Windows, so known security holes stay open. Defender gets no new virus list from Windows Update, and downloads from the Microsoft Store can stop working. You can turn updates on again here at any time.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoUpdate'; Value = 1 }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'UseWUServer'; Value = 1 }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DoNotConnectToWindowsUpdateInternetLocations'; Value = 1 }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DisableWindowsUpdateAccess'; Value = 1 }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'WUServer'; Type = 'String'; Value = ' ' }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'WUStatusServer'; Type = 'String'; Value = ' ' }
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'UpdateServiceUrlAlternate'; Type = 'String'; Value = ' ' }
                    ) }
            )
        }
        @{
            Key         = 'win|driverUpdates'
            Group       = 'Updates'
            Name        = 'Drivers from Windows Update'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Off keeps the drivers that you installed yourself.'
            Description = 'Windows Update can replace your graphics driver with an older one. Off gives you Windows updates without drivers. Then you have to get new drivers yourself.'
            OnText      = 'Windows can update drivers.'
            OffText     = 'Windows updates come without drivers.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Value = 1 }
            )
        }
        @{
            Key         = 'win|updateRestart'
            Group       = 'Updates'
            Name        = 'Restart by itself for updates'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Off waits until you restart the PC.'
            Description = 'Off stops automatic restarts while you are signed in. Updates still install every day at 3:00 or when the PC is on. Restart soon after an update, because it protects the PC only then.'
            OnText      = 'Windows can restart outside your active hours.'
            OffText     = 'Windows waits for you while you are signed in.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoRebootWithLoggedOnUsers'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'AUOptions'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'ScheduledInstallDay'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'ScheduledInstallTime'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoRebootWithLoggedOnUsers'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'AUOptions'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'ScheduledInstallDay'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'ScheduledInstallTime'; Value = 3 }
            )
        }
        @{
            Key         = 'win|updateNotice'
            Group       = 'Updates'
            Name        = 'Tell me when a restart is needed'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show a message when an update has to finish.'
            Description = 'Same switch as in the advanced options of Windows Update.'
            OnText      = 'Windows shows a message.'
            OffText     = 'Windows shows only the icon.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'RestartNotificationsAllowed2'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'RestartNotificationsAllowed2'; Value = 0 }
            )
        }
        @{
            Key         = 'win|earlyUpdates'
            Group       = 'Updates'
            Name        = 'Get new features early'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Receive new functions before other PCs.'
            Description = 'Same switch as in Windows Update. New functions can still have bugs. Security updates always come at the normal time.'
            OnText      = 'New functions come early.'
            OffText     = 'New functions come when they are ready for all.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'IsContinuousInnovationOptedIn'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'IsContinuousInnovationOptedIn'; Value = 0 }
            )
        }
        @{
            Key         = 'win|meteredUpdates'
            Group       = 'Updates'
            Name        = 'Updates over mobile data'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Also download when the connection has a data limit.'
            Description = 'Same switch as in the advanced options of Windows Update.'
            OnText      = 'Updates use mobile data too.'
            OffText     = 'Updates wait for a normal connection.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'AllowAutoWindowsUpdateDownloadOverMeteredNetwork'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'AllowAutoWindowsUpdateDownloadOverMeteredNetwork'; Value = 0 }
            )
        }
        @{
            Key         = 'win|memoryIntegrity'
            Group       = 'Advanced'
            Name        = 'Memory integrity'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Memory integrity stops bad drivers from taking over Windows. Without it the PC is easier to attack, and some games with anti-cheat may not start. Turn it off only when you measured that your games run better.'
            Short       = 'Protects Windows from bad drivers. Costs some FPS on older PCs.'
            Description = 'Part of Core isolation. Windows checks every driver in a protected area. On older processors games can lose some speed. New processors lose very little. Raspberry X never turns it off by itself.'
            OnText      = 'Windows is protected better.'
            OffText     = 'Games can run a little faster. The PC is easier to attack.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name = 'Enabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name = 'Enabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|longPaths'
            Group       = 'Advanced'
            Name        = 'Long file paths'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Allow paths with more than 260 characters.'
            Description = 'Helps with mods, big projects and backups. The app has to support it too.'
            OnText      = 'Apps can use long paths.'
            OffText     = 'Paths end at 260 characters.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'LongPathsEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'LongPathsEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|crashDetails'
            Group       = 'Advanced'
            Name        = 'Details on the crash screen'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Show error numbers when Windows crashes.'
            Description = 'Makes it easier to find the reason for a crash.'
            OnText      = 'The crash screen shows error numbers.'
            OffText     = 'The crash screen is short.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\CrashControl'; Name = 'DisplayParameters'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\CrashControl'; Name = 'DisplayParameters'; Value = 0 }
            )
        }
        @{
            Key         = 'win|settingsHome'
            Group       = 'Advanced'
            Name        = 'Home page in Windows Settings'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The first page with suggestions and account ads.'
            Description = 'Hides only the Home page of the Settings app of Windows. All other pages stay.'
            OnText      = 'Settings opens with Home.'
            OffText     = 'Settings opens with System.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'SettingsPageVisibility'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'SettingsPageVisibility'; Type = 'String'; Value = 'hide:home' }
            )
        }
    )
}
