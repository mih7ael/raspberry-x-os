@{
    Name          = 'Raspberry X Windows options: Security'
    Description   = 'Protection of Windows. The user can turn it off, Raspberry X never does it by itself. Every option needs a Warning and OnlyWhenSet.'

    Options       = @(
        @{
            Key         = 'win|defender'
            Group       = 'Protection'
            Name        = 'Microsoft Defender'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Defender stops viruses. Without it nothing checks your downloads and files, unless you install another antivirus. Some games and online services need it.'
            Short       = 'Checks files and programs for viruses while you use the PC.'
            Description = 'Turns off the real-time protection of Microsoft Defender. It stays off after a restart, as long as Tamper Protection is off. Windows allows this only after you turn off Tamper Protection yourself in Windows Security; the app opens the page for you. Turn it on here to get the Windows default back.'
            OnText      = 'Windows checks files and programs for viruses.'
            OffText     = 'Files open and install a little faster. The PC has no virus protection.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableRealtimeMonitoring'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableBehaviorMonitoring'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableIOAVProtection'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableScanOnRealtimeEnable'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableRealtimeMonitoring'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableBehaviorMonitoring'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableIOAVProtection'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableScanOnRealtimeEnable'; Value = 1 }
            )
        }
        @{
            Key         = 'win|defenderSamples'
            Group       = 'Protection'
            Name        = 'Send suspicious files to Microsoft'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Warning     = 'Defender finds brand-new viruses a little later without this.'
            Short       = 'Defender sends unknown files to check them.'
            Description = 'Off keeps your files on this PC. Defender itself stays on.'
            OnText      = 'Defender can send unknown files to Microsoft.'
            OffText     = 'No files are sent.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Spynet'; Name = 'SubmitSamplesConsent'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows Defender\Spynet'; Name = 'SubmitSamplesConsent'; Value = 2 }
            )
        }
        @{
            Key         = 'win|smartScreen'
            Group       = 'Protection'
            Name        = 'SmartScreen'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Warning     = 'SmartScreen warns you before you open an unknown or dangerous download. Without it a bad file opens at once.'
            Short       = 'Warns before unknown downloads open.'
            Description = 'Off removes the message "Windows protected your PC" for programs from the internet.'
            OnText      = 'Windows warns about unknown programs.'
            OffText     = 'Downloaded programs open without a warning.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableSmartScreen'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableSmartScreen'; Value = 0 }
            )
        }
        @{
            Key         = 'win|adminPrompt'
            Group       = 'Protection'
            Name        = 'Ask before apps change the PC'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Warning     = 'Without the question, any program you open can take full control of the PC and you do not notice it.'
            Short       = 'The question "Do you want to allow this app to make changes?"'
            Description = 'Off allows every request of an administrator account without asking. User Account Control itself stays on, because Windows apps need it.'
            OnText      = 'Windows asks first.'
            OffText     = 'Windows never asks.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'ConsentPromptBehaviorAdmin'; Value = 5 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'ConsentPromptBehaviorAdmin'; Value = 0 }
            )
        }
        @{
            # Values of Microsoft, KB4073119. The mask is 3 for on and off.
            Key         = 'win|processorProtection'
            Group       = 'Protection'
            Name        = 'Processor protections'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Without them, harmful programs and websites can use processor flaws such as Spectre and Meltdown to read passwords from memory. New processors get almost no speed back.'
            Short       = 'Protects against processor flaws such as Spectre and Meltdown.'
            Description = 'Windows works around known flaws in processors. On old processors this costs some speed, on new ones almost nothing. Off is only for PCs where you measured a difference.'
            OnText      = 'Windows closes the known processor flaws.'
            OffText     = 'Old processors can get a little faster. The PC is easier to attack.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverride'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverrideMask'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverride'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverrideMask'; Value = 3 }
            )
        }
    )
}
