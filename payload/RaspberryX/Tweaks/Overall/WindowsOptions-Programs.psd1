@{
    # Right-click menu, old programs and more choices known from Atlas and ReviOS.
    # Everything keeps the Windows default until the user changes it.
    Options = @(
        @{
            Key         = 'win|takeOwnership'
            Group       = 'Menu'
            Name        = 'Take ownership'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Opens files and folders that Windows does not let you change.'
            Description = 'Adds an entry that makes the administrators the owner of a file or folder and gives them full access. Do not use it on folders of Windows.'
            OnText      = 'The entry is in the menu.'
            OffText     = 'The entry is not in the menu.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\*\shell\runas'; Name = '(default)'; Type = 'String'; Value = 'Take ownership' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\*\shell\runas'; Name = 'HasLUAShield'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\*\shell\runas'; Name = 'NoWorkingDirectory'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\*\shell\runas\command'; Name = '(default)'; Type = 'String'; Value = 'cmd.exe /c icacls "%1" /setowner *S-1-5-32-544 /c /l /q && icacls "%1" /grant *S-1-5-32-544:F /c /l /q' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\Directory\shell\runas'; Name = '(default)'; Type = 'String'; Value = 'Take ownership' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\Directory\shell\runas'; Name = 'HasLUAShield'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\Directory\shell\runas'; Name = 'NoWorkingDirectory'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\Directory\shell\runas'; Name = 'AppliesTo'; Type = 'String'; Value = 'NOT (System.ItemPathDisplay:="C:\Windows" OR System.ItemPathDisplay:="C:\Program Files" OR System.ItemPathDisplay:="C:\Program Files (x86)" OR System.ItemPathDisplay:="C:\ProgramData" OR System.ItemPathDisplay:="C:\Users")' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\Directory\shell\runas\command'; Name = '(default)'; Type = 'String'; Value = 'cmd.exe /c icacls "%1" /setowner *S-1-5-32-544 /t /c /l /q && icacls "%1" /grant *S-1-5-32-544:F /t /c /l /q' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\*\shell\runas'; Name = 'x'; RemoveKey = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\Directory\shell\runas'; Name = 'x'; RemoveKey = $true }
            )
        }
        @{
            Key         = 'win|menuShare'
            Group       = 'Menu'
            Name        = 'Give access to'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Shares a folder in your network.'
            Description = 'Shows or hides this entry when you right-click a file or folder. It also works for entries under "Show more options".'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{f81e9010-6ea4-11ce-a7ff-00aa003ca9f6}'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{f81e9010-6ea4-11ce-a7ff-00aa003ca9f6}'; Type = 'String'; Value = '' }
            )
        }
        @{
            Key         = 'win|menuVersions'
            Group       = 'Menu'
            Name        = 'Restore previous versions'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Only useful with File History or restore points.'
            Description = 'Shows or hides this entry when you right-click a file or folder. It also works for entries under "Show more options".'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{596AB062-B4D2-4215-9F74-E9109B0A8153}'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{596AB062-B4D2-4215-9F74-E9109B0A8153}'; Type = 'String'; Value = '' }
            )
        }
        @{
            Key         = 'win|menuCast'
            Group       = 'Menu'
            Name        = 'Cast to device'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Plays a file on a TV in your network.'
            Description = 'Shows or hides this entry when you right-click a file or folder. It also works for entries under "Show more options".'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{7AD84985-87B4-4a16-BE58-8B72A5B390F7}'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{7AD84985-87B4-4a16-BE58-8B72A5B390F7}'; Type = 'String'; Value = '' }
            )
        }
        @{
            Key         = 'win|menuCompat'
            Group       = 'Menu'
            Name        = 'Troubleshoot compatibility'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Helps old programs to start.'
            Description = 'Shows or hides this entry when you right-click a file or folder. It also works for entries under "Show more options".'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{1d27f844-3a1f-4410-85ac-14651078412d}'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{1d27f844-3a1f-4410-85ac-14651078412d}'; Type = 'String'; Value = '' }
            )
        }
        @{
            Key         = 'win|menuScan'
            Group       = 'Menu'
            Name        = 'Scan with Microsoft Defender'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Checks one file or folder for viruses.'
            Description = 'Shows or hides this entry when you right-click a file or folder. It also works for entries under "Show more options".'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{09A47860-11B0-4DA5-AFA5-26D86198A780}'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; Name = '{09A47860-11B0-4DA5-AFA5-26D86198A780}'; Type = 'String'; Value = '' }
            )
        }
        @{
            Key         = 'win|shortcutArrows'
            Group       = 'Explorer'
            Name        = 'Arrows on shortcuts'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'The small arrow on icons on the desktop.'
            Description = 'Off makes it harder to see which icon is only a shortcut. Windows Explorer has to restart.'
            OnText      = 'Shortcuts have an arrow.'
            OffText     = 'Shortcuts look like the program itself.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'; Name = '29'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'; Name = '29'; Type = 'String'; Value = '%windir%\System32\shell32.dll,-50' }
            )
        }
        @{
            Key         = 'win|compatEngine'
            Group       = 'Advanced'
            Name        = 'Fixes for old programs'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Old programs, old games and some installers can crash or not start.'
            Short       = 'Windows changes how old programs and games run, so they work.'
            Description = 'Uses the policies "Turn off Application Compatibility Engine" and "Turn off SwitchBack" of Microsoft. Programs start a tiny bit faster without it.'
            OnText      = 'Old programs get the fixes of Microsoft.'
            OffText     = 'No program gets a fix.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableEngine'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'SbEnable'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableEngine'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'SbEnable'; Value = 0 }
            )
        }
        @{
            Key         = 'win|faultHeap'
            Group       = 'Advanced'
            Name        = 'Memory help after crashes'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Programs that crash often get safer but slower memory.'
            Description = 'The Fault Tolerant Heap of Windows watches programs that crash and changes how they use memory. This can make a game slower that crashed a few times.'
            OnText      = 'Programs that crash often are helped.'
            OffText     = 'Every program runs at full speed.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\FTH'; Name = 'Enabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\FTH'; Name = 'Enabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|shortNames'
            Group       = 'Advanced'
            Name        = 'Short file names'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Some very old programs and installers cannot find their files anymore.'
            Short       = 'A second name like PROGRA~1 for very old programs.'
            Description = 'Off makes new files in very full folders a little faster. Names that already exist stay.'
            OnText      = 'Windows decides for every drive.'
            OffText     = 'New files get no short name.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisable8dot3NameCreation'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisable8dot3NameCreation'; Value = 1 }
            )
        }
        @{
            Key         = 'win|crashDumps'
            Group       = 'Advanced'
            Name        = 'Save details of a crash'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'A file that helps to find out why Windows crashed.'
            Description = 'When Windows shows the crash screen, it saves a small file in C:\Windows\Minidump. Without it nobody can find the reason later.'
            OnText      = 'Windows saves a small file.'
            OffText     = 'Windows saves nothing.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\CrashControl'; Name = 'CrashDumpEnabled'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\CrashControl'; Name = 'CrashDumpEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|restorePoints'
            Group       = 'Storage'
            Name        = 'Restore points'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Warning     = 'You cannot go back to an earlier state when a driver or program breaks Windows.'
            Short       = 'Lets you go back to an earlier state of Windows.'
            Description = 'Uses the policy "Turn off System Restore" of Microsoft. Windows then makes no restore points and you cannot use old ones.'
            OnText      = 'Restore points can be made and used.'
            OffText     = 'There are no restore points.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore'; Name = 'DisableSR'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore'; Name = 'DisableSR'; Value = 1 }
            )
        }
        @{
            Key         = 'win|lowSpace'
            Group       = 'Notifications'
            Name        = 'Warn when a drive is full'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'A message when a drive has almost no space.'
            Description = 'Windows looks at the free space of every drive and shows a message.'
            OnText      = 'Windows warns you.'
            OffText     = 'Windows says nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'NoLowDiskSpaceChecks'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'NoLowDiskSpaceChecks'; Value = 1 }
            )
        }
        @{
            Key         = 'win|edgeSwipe'
            Group       = 'Input'
            Name        = 'Swipe from the edge'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Opens notifications and widgets on a touch screen.'
            Description = 'Uses the policy "Allow edge swipe" of Microsoft. Off stops panels from opening by accident in games on a touch screen.'
            OnText      = 'Swiping from the edge opens panels.'
            OffText     = 'Swiping from the edge does nothing.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\EdgeUI'; Name = 'AllowEdgeSwipe'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\EdgeUI'; Name = 'AllowEdgeSwipe'; Value = 0 }
            )
        }
        @{
            Key         = 'win|lockScreen'
            Group       = 'Power'
            Name        = 'Lock screen'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The picture before you sign in.'
            Description = 'Uses the policy "Do not display the lock screen" of Microsoft. Off shows the password field at once. Your password stays.'
            OnText      = 'The picture is shown first.'
            OffText     = 'You go straight to the sign-in.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Personalization'; Name = 'NoLockScreen'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\Personalization'; Name = 'NoLockScreen'; Value = 1 }
            )
        }
        @{
            Key         = 'win|utcClock'
            Group       = 'Region'
            Name        = 'Clock for Linux next to Windows'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Stops the wrong time when you use Linux and Windows.'
            Description = 'Linux keeps the clock of the PC in world time (UTC), Windows in local time. On makes Windows use world time too. The clock on the screen shows your time as before.'
            OnText      = 'The clock of the PC runs in world time.'
            OffText     = 'The clock of the PC runs in local time.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\TimeZoneInformation'; Name = 'RealTimeIsUniversal'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\TimeZoneInformation'; Name = 'RealTimeIsUniversal'; Remove = $true }
            )
        }
        @{
            Key         = 'win|newWindows'
            Group       = 'Updates'
            Name        = 'New Windows versions'
            Kind        = 'Choice'
            Default     = 'now'
            OnlyWhenSet = $true
            Short       = 'The big update that comes once a year.'
            Description = 'Uses the policy "Select when Preview Builds and Feature Updates are received" of Microsoft. Security updates come as always.'
            Choices     = @(
                @{ Value = 'now'; Label = 'At once'; Description = 'Windows installs a new version when it is ready.'; Registry = @(
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DeferFeatureUpdates'; Remove = $true }
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DeferFeatureUpdatesPeriodInDays'; Remove = $true }
                ) }
                @{ Value = 'year'; Label = 'After a year'; Description = 'Bugs of a new version are fixed before you get it.'; Registry = @(
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DeferFeatureUpdates'; Value = 1 }
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DeferFeatureUpdatesPeriodInDays'; Value = 365 }
                ) }
            )
        }
        @{
            Key         = 'win|phishing'
            Group       = 'Protection'
            Name        = 'Password warnings'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Windows does not notice when a fake website or program asks for your Windows password.'
            Short       = 'Warns when you type your Windows password into a bad website.'
            Description = 'Uses the policy "Enhanced Phishing Protection" of Microsoft (WTDS). SmartScreen and Defender keep working without it.'
            OnText      = 'Windows warns you.'
            OffText     = 'One background program less. No warning about your password.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WTDS\Components'; Name = 'ServiceEnabled'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\WTDS\Components'; Name = 'ServiceEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|virtualSecurity'
            Group       = 'Protection'
            Name        = 'Virtualization security'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Harmful programs and bad drivers can get into the core of Windows more easily. Some games with anti-cheat need it.'
            Short       = 'Keeps important parts of Windows apart from everything else.'
            Description = 'Games can get a few percent faster without it. Memory integrity needs it, so both are off then. Some anti-cheat programs ask for it.'
            OnText      = 'Windows uses it when the PC can.'
            OffText     = 'Windows and memory integrity run without it.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name = 'EnableVirtualizationBasedSecurity'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name = 'EnableVirtualizationBasedSecurity'; Value = 0 }
            )
        }
        @{
            Key         = 'win|firewall'
            Group       = 'Protection'
            Name        = 'Windows Firewall'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Every device in your network can then try to connect to this PC. Never do this on a public Wi-Fi.'
            Short       = 'Blocks connections from outside that you did not ask for.'
            Description = 'Uses the policy "Protect all network connections" of Microsoft for every kind of network. The service stays on, because the Store and Windows updates need it. Turning it off makes no game faster on a normal PC.'
            OnText      = 'The firewall protects this PC.'
            OffText     = 'The firewall is off.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'; Name = 'EnableFirewall'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\StandardProfile'; Name = 'EnableFirewall'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'; Name = 'EnableFirewall'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'; Name = 'EnableFirewall'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\StandardProfile'; Name = 'EnableFirewall'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'; Name = 'EnableFirewall'; Value = 0 }
            )
        }
        @{
            Key         = 'win|secureDesktop'
            Group       = 'Protection'
            Name        = 'Dark screen when an app asks for rights'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Warning     = 'A harmful program could click Yes in your name.'
            Short       = 'No other program can click Yes for you.'
            Description = 'Windows shows the question "Do you want to allow this app to make changes" on its own screen. Off shows it as a normal window.'
            OnText      = 'The question has its own screen.'
            OffText     = 'The question is a normal window.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'PromptOnSecureDesktop'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'PromptOnSecureDesktop'; Value = 0 }
            )
        }
        @{
            Key         = 'win|printing'
            Group       = 'Advanced'
            Name        = 'Printing'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Print and add printers.'
            Description = 'The profiles turn the print service off, because most people do not print and it runs all the time. Turn it on when you have a printer or use "Print to PDF".'
            OnText      = 'Printers work.'
            OffText     = 'Printing is off, and Print is not in the right-click menus.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\Spooler'; Name = 'Start'; Value = 2 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\PrintNotify'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\SystemFileAssociations\image\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\SystemFileAssociations\image\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\batfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\batfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\cmdfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\cmdfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\docxfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\docxfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\fonfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\fonfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\htmlfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\htmlfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\inffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\inffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\inifile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\inifile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\JSEFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\JSEFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\JSFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\JSFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\otffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\otffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\pfmfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\pfmfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\regfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\regfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\rtffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\rtffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ttcfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\ttcfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ttffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\ttffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\txtfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\txtfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\VBEFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\VBEFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\VBSFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\VBSFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\WSFFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Remove = $true; Needs = 'SOFTWARE\Classes\WSFFile\shell\print'; Optional = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\Spooler'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\PrintNotify'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\SystemFileAssociations\image\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\SystemFileAssociations\image\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\batfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\batfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\cmdfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\cmdfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\docxfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\docxfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\fonfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\fonfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\htmlfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\htmlfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\inffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\inffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\inifile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\inifile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\JSEFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\JSEFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\JSFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\JSFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\otffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\otffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\pfmfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\pfmfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\regfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\regfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\rtffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\rtffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ttcfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\ttcfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ttffile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\ttffile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\txtfile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\txtfile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\VBEFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\VBEFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\VBSFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\VBSFile\shell\print'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\WSFFile\shell\print'; Name = 'ProgrammaticAccessOnly'; Type = 'String'; Value = ''; Needs = 'SOFTWARE\Classes\WSFFile\shell\print'; Optional = $true }
            )
        }
        @{
            Key         = 'win|developerMode'
            Group       = 'Advanced'
            Name        = 'Developer mode'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Install apps that are not signed for the Store, for testing.'
            Description = 'The same switch as in Settings > For developers. Leave it off when you do not make apps.'
            OnText      = 'Apps from a folder can be installed.'
            OffText     = 'Only signed apps can be installed.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; Name = 'AllowDevelopmentWithoutDevLicense'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; Name = 'AllowDevelopmentWithoutDevLicense'; Value = 0 }
            )
        }
        @{
            Key         = 'win|monoAudio'
            Group       = 'Sound'
            Name        = 'Mono sound'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Plays the same sound on both sides.'
            Description = 'Good when you use only one earphone or hear better on one side.'
            OnText      = 'Left and right play the same.'
            OffText     = 'Normal stereo sound.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio'; Name = 'AccessibilityMonoMixState'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio'; Name = 'AccessibilityMonoMixState'; Value = 0 }
            )
        }
        @{
            Key         = 'win|screenSaver'
            Group       = 'Appearance'
            Name        = 'Screen saver'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Shows a black screen after 10 minutes.'
            Description = 'Uses the "Blank" screen saver of Windows. Turning off the screen under System > Power saves more energy.'
            OnText      = 'The screen goes black after 10 minutes.'
            OffText     = 'There is no screen saver.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'SCRNSAVE.EXE'; Type = 'String'; Value = 'C:\Windows\System32\scrnsave.scr' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'ScreenSaveActive'; Type = 'String'; Value = '1' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'ScreenSaveTimeOut'; Type = 'String'; Value = '600' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'SCRNSAVE.EXE'; Remove = $true }
            )
        }
        @{
            Key         = 'win|nearbySharing'
            Group       = 'Data'
            Name        = 'Nearby sharing'
            Kind        = 'Choice'
            Default     = 'off'
            OnlyWhenSet = $true
            Short       = 'Send files to PCs near you.'
            Description = 'Uses Bluetooth and Wi-Fi. The same choice as in Settings > System > Nearby sharing.'
            Choices     = @(
                @{ Value = 'off'; Label = 'Off'; Description = 'Nobody can send you files.'; Registry = @(
                    @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CDP'; Name = 'NearShareChannelUserAuthzPolicy'; Value = 0 }
                ) }
                @{ Value = 'mine'; Label = 'My devices'; Description = 'Only PCs with your Microsoft account.'; Registry = @(
                    @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CDP'; Name = 'NearShareChannelUserAuthzPolicy'; Value = 1 }
                ) }
                @{ Value = 'all'; Label = 'Everyone nearby'; Description = 'Every PC near you can ask to send a file.'; Registry = @(
                    @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CDP'; Name = 'NearShareChannelUserAuthzPolicy'; Value = 2 }
                ) }
            )
        }
        @{
            Key         = 'win|activeHours'
            Group       = 'Updates'
            Name        = 'Active hours'
            Kind        = 'Choice'
            Default     = 'auto'
            OnlyWhenSet = $true
            Short       = 'Windows does not restart for updates in this time.'
            Description = 'The same choice as in Settings > Windows Update > Advanced options. 18 hours are the longest time that Windows allows.'
            Choices     = @(
                @{ Value = 'auto'; Label = 'Automatic'; Description = 'Windows looks when you use the PC.'; Registry = @(
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'SmartActiveHoursState'; Value = 1 }
                ) }
                @{ Value = 'day'; Label = '6:00 to 0:00'; Description = 'For the day and the evening.'; Registry = @(
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'SmartActiveHoursState'; Value = 2 }
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'ActiveHoursStart'; Value = 6 }
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'ActiveHoursEnd'; Value = 0 }
                ) }
                @{ Value = 'night'; Label = '12:00 to 6:00'; Description = 'For the evening and the night.'; Registry = @(
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'SmartActiveHoursState'; Value = 2 }
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'ActiveHoursStart'; Value = 12 }
                    @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Name = 'ActiveHoursEnd'; Value = 6 }
                ) }
            )
        }
    )
}
