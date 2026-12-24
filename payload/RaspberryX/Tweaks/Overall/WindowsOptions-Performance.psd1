@{
    # What runs in the background, and what apps may use.
    # The options without OnlyWhenSet are written by every apply (user decision).
    Options = @(
        @{
            Key         = 'win|preload'
            Group       = 'Performance'
            Name        = 'Load apps in advance'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Windows keeps apps you use often ready in memory (SysMain).'
            Description = 'SysMain fills free memory with your apps, so they open faster, and it compresses memory when it runs low. Games get the memory back at once. Off uses the drive less, but apps open slower the first time.'
            OnText      = 'Apps you use often open faster.'
            OffText     = 'Windows does not prepare apps.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\SysMain'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\SysMain'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|searchIndex'
            Group       = 'Performance'
            Name        = 'Search index'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'restart'
            Short       = 'Finds files fast. Runs in the background.'
            Description = 'The Windows Search service keeps a list of your files. It starts about two minutes after Windows. Without it there is one background program less, but searching files takes much longer and Start finds only apps and settings. Raspberry X turns it off.'
            OnText      = 'Files are found at once.'
            OffText     = 'Searching files takes longer.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WSearch'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WSearch'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|timerResolution'
            Group       = 'Performance'
            Name        = 'Precise timer for all programs'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'For tools that ask Windows for a more exact timer.'
            Description = 'Since Windows 11 the exact timer of one program does not change the other programs. On brings back the old behavior. It only helps when you use a timer tool, and the processor saves less power.'
            OnText      = 'One program can make the timer exact for all.'
            OffText     = 'Every program has its own timer, the Windows default.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name = 'GlobalTimerResolutionRequests'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name = 'GlobalTimerResolutionRequests'; Remove = $true }
            )
        }
        @{
            Key         = 'win|diagnostics'
            Group       = 'Performance'
            Name        = 'Problem finder services'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'restart'
            Short       = 'Services that look for problems in Windows.'
            Description = 'Turns off the diagnostic services DPS, WdiServiceHost and WdiSystemHost. The troubleshooters of Windows then find nothing, and the data usage in Settings stays empty.'
            OnText      = 'Troubleshooters work.'
            OffText     = 'Less runs in the background. Troubleshooters do not work.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\DPS'; Name = 'Start'; Value = 2 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WdiServiceHost'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WdiSystemHost'; Name = 'Start'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\DPS'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WdiServiceHost'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WdiSystemHost'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|dataUsage'
            Group       = 'Performance'
            Name        = 'Count data usage'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'restart'
            Short       = 'Counts how much internet every app uses.'
            Description = 'The Data Usage service (DusmSvc) also handles data limits and metered connections. Off is fine on a normal connection without a limit.'
            OnText      = 'Windows shows the data usage of every app.'
            OffText     = 'One service less. Data limits do not work.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\DusmSvc'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\DusmSvc'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|nvidiaContainer'
            Group       = 'Performance'
            Name        = 'NVIDIA container'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Background service of the NVIDIA driver.'
            Description = 'The NVIDIA Control Panel, the NVIDIA app and automatic profiles for games need it. The driver itself works without it. Set up the Control Panel first, then you can turn it off.'
            OnText      = 'The NVIDIA Control Panel opens.'
            OffText     = 'Fewer NVIDIA programs run. The Control Panel does not open.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\NVDisplay.ContainerLocalSystem'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\NVDisplay.ContainerLocalSystem'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|nvidiaReports'
            Group       = 'Data'
            Name        = 'NVIDIA reports'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'What the NVIDIA driver sends to NVIDIA.'
            Description = 'Turns off the usage data of the NVIDIA driver and its Control Panel. Only on PCs with an NVIDIA driver.'
            OnText      = 'The driver can send usage data.'
            OffText     = 'The driver sends no usage data.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\NvControlPanel2\Client'; Name = 'OptInOrOutPreference'; Value = 1; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\Global\FTS'; Name = 'EnableRID44231'; Value = 1; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\Global\FTS'; Name = 'EnableRID64640'; Value = 1; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\Global\FTS'; Name = 'EnableRID66610'; Value = 1; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\nvlddmkm\Global\Startup'; Name = 'SendTelemetryData'; Value = 1; Needs = 'SOFTWARE\NVIDIA Corporation' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\NvControlPanel2\Client'; Name = 'OptInOrOutPreference'; Value = 0; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\Global\FTS'; Name = 'EnableRID44231'; Value = 0; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\Global\FTS'; Name = 'EnableRID64640'; Value = 0; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\NVIDIA Corporation\Global\FTS'; Name = 'EnableRID66610'; Value = 0; Needs = 'SOFTWARE\NVIDIA Corporation' }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\nvlddmkm\Global\Startup'; Name = 'SendTelemetryData'; Value = 0; Needs = 'SOFTWARE\NVIDIA Corporation' }
            )
        }
        @{
            Key         = 'win|securityIcon'
            Group       = 'Taskbar'
            Name        = 'Windows Security icon'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'The shield next to the clock.'
            Description = 'Only hides the icon and its small background program. Defender and the firewall protect the PC as before, and warnings still show up.'
            OnText      = 'The shield is shown.'
            OffText     = 'The shield is hidden. The protection stays on.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray'; Name = 'HideSystray'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray'; Name = 'HideSystray'; Value = 1 }
            )
        }
    )
}
