@{
    # Protection, network and accounts. Nothing changes until the user changes it.
    # WarnOn = $true: the warning is shown when the user turns the option on, not off.
    Options = @(
        # ---- Protection ----
        @{
            Key         = 'win|networkProtection'
            Group       = 'Protection'
            Name        = 'Block dangerous websites everywhere'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Microsoft Defender stops every program from opening known dangerous addresses.'
            Description = 'SmartScreen does this only in Edge. This does it for all programs.'
            OnText      = 'Dangerous addresses are blocked.'
            OffText     = 'Only the browser protects you.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Network Protection'; Name = 'EnableNetworkProtection'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Network Protection'; Name = 'EnableNetworkProtection'; Remove = $true }
            )
        }
        @{
            Key         = 'win|folderProtection'
            Group       = 'Protection'
            Name        = 'Protect my folders from ransomware'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Warning     = 'Many games and programs can no longer save in your Documents folder until you allow them in Windows Security.'
            WarnOn      = $true
            Short       = 'Only known programs may change your documents and pictures.'
            Description = 'Called Controlled folder access in Windows Security. You can allow a program there.'
            OnText      = 'Unknown programs cannot change your folders.'
            OffText     = 'Every program can change your folders.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access'; Name = 'EnableControlledFolderAccess'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access'; Name = 'EnableControlledFolderAccess'; Remove = $true }
            )
        }
        @{
            Key         = 'win|defenderLoad'
            Group       = 'Protection'
            Name        = 'Processor use of virus checks'
            Kind        = 'Choice'
            Default     = 'windows'
            Windows     = 'windows'
            OnlyWhenSet = $true
            Short       = 'How much of the processor a planned virus check may use.'
            Description = 'Applies to the checks that Microsoft Defender starts by itself. Lower is quieter but takes longer.'
            Choices     = @(
                @{ Value = 'windows'; Label = 'Windows default'; Description = 'Up to 50 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Scan'; Name = 'AvgCPULoadFactor'; Remove = $true }
                    ) }
                @{ Value = '10'; Label = '10%'; Description = 'Up to 10 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Scan'; Name = 'AvgCPULoadFactor'; Value = 10 }
                    ) }
                @{ Value = '20'; Label = '20%'; Description = 'Up to 20 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Scan'; Name = 'AvgCPULoadFactor'; Value = 20 }
                    ) }
                @{ Value = '30'; Label = '30%'; Description = 'Up to 30 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Scan'; Name = 'AvgCPULoadFactor'; Value = 30 }
                    ) }
            )
        }
        @{
            Key         = 'win|defenderPriority'
            Group       = 'Protection'
            Name        = 'Virus checks give way to other apps'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Planned virus checks run with low priority.'
            Description = 'Games and programs come first while Microsoft Defender checks the PC.'
            OnText      = 'Virus checks give way.'
            OffText     = 'Virus checks run as normal.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Scan'; Name = 'LowCpuPriority'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Scan'; Name = 'LowCpuPriority'; Remove = $true }
            )
        }
        @{
            Key         = 'win|firewallNotices'
            Group       = 'Protection'
            Name        = 'Firewall messages'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Windows asks when a new program wants to accept connections.'
            Description = 'Off blocks such programs without asking.'
            OnText      = 'Windows asks you.'
            OffText     = 'New programs are blocked without a message.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'; Name = 'DisableNotifications'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\StandardProfile'; Name = 'DisableNotifications'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'; Name = 'DisableNotifications'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'; Name = 'DisableNotifications'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\StandardProfile'; Name = 'DisableNotifications'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'; Name = 'DisableNotifications'; Value = 1 }
            )
        }
        @{
            Key         = 'win|blockIncoming'
            Group       = 'Protection'
            Name        = 'Block all incoming connections'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Shared folders, Remote Desktop, casting and games that you host stop working.'
            WarnOn      = $true
            Short       = 'The firewall also blocks the programs you allowed.'
            Description = 'Good for a public Wi-Fi. Browsing, downloads and most games work as before.'
            OnText      = 'Nothing can connect to this PC.'
            OffText     = 'Programs you allowed can be reached.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'; Name = 'DoNotAllowExceptions'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\StandardProfile'; Name = 'DoNotAllowExceptions'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'; Name = 'DoNotAllowExceptions'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'; Name = 'DoNotAllowExceptions'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\StandardProfile'; Name = 'DoNotAllowExceptions'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'; Name = 'DoNotAllowExceptions'; Remove = $true }
            )
        }
        @{
            Key         = 'win|healthReports'
            Group       = 'Protection'
            Name        = 'Health page in Windows Security'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The page "Device performance and health".'
            Description = 'Off hides the page with its report about drive space, battery and apps. The protection stays on.'
            OnText      = 'The page is shown.'
            OffText     = 'The page is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Device performance and health'; Name = 'UILockdown'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Device performance and health'; Name = 'UILockdown'; Value = 1 }
            )
        }
        # ---- Network and sharing ----
        @{
            Key         = 'win|remoteDesktop'
            Group       = 'Data'
            Name        = 'Remote Desktop'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Warning     = 'Anyone in your network who knows your password can use this PC. Never open it to the internet.'
            WarnOn      = $true
            Short       = 'Use this PC from another PC.'
            Description = 'Opens the connection in the firewall too. Your account needs a password. Not available in Windows Home.'
            OnText      = 'Other PCs can connect with your password.'
            OffText     = 'Nobody can connect.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Terminal Server'; Name = 'fDenyTSConnections'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Terminal Server'; Name = 'fDenyTSConnections'; Value = 1 }
            )
        }
        @{
            Key         = 'win|networkQuestion'
            Group       = 'Network'
            Name        = 'Ask about new networks'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The question if other devices may find this PC.'
            Description = 'Off never asks. New networks are then public, which is the safer choice.'
            OnText      = 'Windows asks for every new network.'
            OffText     = 'Windows does not ask.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Network\NewNetworkWindowOff'; Name = '(key)'; RemoveKey = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Network\NewNetworkWindowOff'; Name = '(default)'; Type = 'String'; Value = '' }
            )
        }
        @{
            Key         = 'win|publicFolder'
            Group       = 'Network'
            Name        = 'Share the Public folder'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Warning     = 'Every device in your network can read, change and delete the files in this folder.'
            WarnOn      = $true
            Short       = 'Everyone in your network can open and change C:\Users\Public.'
            Description = 'Also needs "Share folders of this PC".'
            OnText      = 'The folder is shared.'
            OffText     = 'The folder is not shared.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Raspberry X OS'; Name = 'PublicFolder'; Value = 1; Optional = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Raspberry X OS'; Name = 'PublicFolder'; Value = 0; Optional = $true }
            )
        }
        @{
            Key         = 'win|sharePassword'
            Group       = 'Network'
            Name        = 'Password for shared folders'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Every device in your network can then open your shared folders without a password.'
            Short       = 'Other devices need a name and a password of this PC.'
            Description = 'Off turns on the guest account of Windows for shared folders.'
            OnText      = 'A password is needed.'
            OffText     = 'No password is needed.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'everyoneincludesanonymous'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'; Name = 'restrictnullsessaccess'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'everyoneincludesanonymous'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'; Name = 'restrictnullsessaccess'; Value = 0 }
            )
        }
        @{
            Key         = 'win|shareThrottling'
            Group       = 'Network'
            Name        = 'Slow down shared folders'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Windows limits file copies over slow connections.'
            Description = 'Off can make copies to other PCs a little faster and uses more of your network.'
            OnText      = 'Windows limits the speed.'
            OffText     = 'No limit.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name = 'DisableBandwidthThrottling'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name = 'DisableBandwidthThrottling'; Value = 1 }
            )
        }
        @{
            Key         = 'win|driveAccess'
            Group       = 'Network'
            Name        = 'Network drives in admin apps'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'A bad program with administrator rights can then reach the files on your network drives.'
            WarnOn      = $true
            Short       = 'Apps with administrator rights see your network drives too.'
            Description = 'Windows hides them there, so installers and tools do not find the drive letter.'
            OnText      = 'Admin apps see your network drives.'
            OffText     = 'Admin apps do not see them.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'EnableLinkedConnections'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'EnableLinkedConnections'; Remove = $true }
            )
        }
        @{
            Key         = 'win|timeServer'
            Group       = 'Region'
            Name        = 'Time server'
            Kind        = 'Choice'
            Default     = 'windows'
            Windows     = 'windows'
            OnlyWhenSet = $true
            Short       = 'Where Windows gets the exact time from.'
            Description = 'Needs "Set the time automatically".'
            Choices     = @(
                @{ Value = 'windows'; Label = 'Microsoft'; Description = 'The server of Windows.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\W32Time\Parameters'; Name = 'NtpServer'; Type = 'String'; Value = 'time.windows.com,0x9' }
                    ) }
                @{ Value = 'pool'; Label = 'NTP Pool'; Description = 'Many free servers around the world.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\W32Time\Parameters'; Name = 'NtpServer'; Type = 'String'; Value = 'pool.ntp.org,0x9' }
                    ) }
                @{ Value = 'cloudflare'; Label = 'Cloudflare'; Description = 'A very fast server.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\W32Time\Parameters'; Name = 'NtpServer'; Type = 'String'; Value = 'time.cloudflare.com,0x9' }
                    ) }
                @{ Value = 'google'; Label = 'Google'; Description = 'The server of Google.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\W32Time\Parameters'; Name = 'NtpServer'; Type = 'String'; Value = 'time.google.com,0x9' }
                    ) }
            )
        }
        # ---- Old programs and accounts ----
        @{
            Key         = 'win|oldPlayerOnline'
            Group       = 'Data'
            Name        = 'Old Media Player goes online'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The old player looks for covers and song names on the internet.'
            Description = 'Changes only Media Player (old). The new Media Player has its own settings.'
            OnText      = 'The old player looks things up.'
            OffText     = 'The old player stays offline.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\WindowsMediaPlayer'; Name = 'PreventCDDVDMetadataRetrieval'; Remove = $true }
                @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\WindowsMediaPlayer'; Name = 'PreventMusicFileMetadataRetrieval'; Remove = $true }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\MediaPlayer\Preferences'; Name = 'UsageTracking'; Remove = $true; Optional = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\WindowsMediaPlayer'; Name = 'PreventCDDVDMetadataRetrieval'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Policies\Microsoft\WindowsMediaPlayer'; Name = 'PreventMusicFileMetadataRetrieval'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\MediaPlayer\Preferences'; Name = 'UsageTracking'; Value = 0; Optional = $true }
            )
        }
        @{
            Key         = 'win|microsoftAccounts'
            Group       = 'Data'
            Name        = 'Microsoft accounts'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Warning     = 'The Store, the Xbox app and games that need a Microsoft account may not let you sign in.'
            Short       = 'You can add a Microsoft account to Windows.'
            Description = 'Off keeps this PC with local accounts. An account that is already in use goes on working.'
            OnText      = 'Microsoft accounts can be added.'
            OffText     = 'Microsoft accounts cannot be added.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'NoConnectedUser'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'NoConnectedUser'; Value = 1 }
            )
        }
        @{
            Key         = 'win|safeModeInstaller'
            Group       = 'Advanced'
            Name        = 'Uninstall programs in Safe Mode'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'The Windows Installer also works in Safe Mode.'
            Description = 'Helps when a program or a driver stops Windows from starting normally.'
            OnText      = 'Programs can be uninstalled in Safe Mode.'
            OffText     = 'The installer does not start in Safe Mode.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\SafeBoot\Minimal\MSIServer'; Name = '(default)'; Type = 'String'; Value = 'Service' }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\SafeBoot\Network\MSIServer'; Name = '(default)'; Type = 'String'; Value = 'Service' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\SafeBoot\Minimal\MSIServer'; Name = '(key)'; RemoveKey = $true }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\SafeBoot\Network\MSIServer'; Name = '(key)'; RemoveKey = $true }
            )
        }
    )
}
