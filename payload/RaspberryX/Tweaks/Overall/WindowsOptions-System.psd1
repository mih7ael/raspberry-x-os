@{
    Name          = 'Raspberry X Windows options: System'
    Description   = 'Accessibility, app permissions and system. Same format as WindowsOptions.psd1, which holds the groups. Windows PowerShell cannot read very large data files, so the options are split.'

    Options       = @(
        # ---- Accessibility (written only after the user changed them) ----
        @{
            Key         = 'win|textSize'
            Group       = 'Accessibility'
            Name        = 'Text size'
            Kind        = 'Choice'
            Default     = '100'
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Bigger text in Windows and apps, without changing the resolution.'
            Description = 'Sets TextScaleFactor for your account.'
            Choices     = @(
                @{ Value = '100'; Label = '100%'; Description = 'Text at 100 percent.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Accessibility'; Name = 'TextScaleFactor'; Value = 100 }) }
                @{ Value = '110'; Label = '110%'; Description = 'Text at 110 percent.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Accessibility'; Name = 'TextScaleFactor'; Value = 110 }) }
                @{ Value = '125'; Label = '125%'; Description = 'Text at 125 percent.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Accessibility'; Name = 'TextScaleFactor'; Value = 125 }) }
                @{ Value = '150'; Label = '150%'; Description = 'Text at 150 percent.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Accessibility'; Name = 'TextScaleFactor'; Value = 150 }) }
                @{ Value = '175'; Label = '175%'; Description = 'Text at 175 percent.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Accessibility'; Name = 'TextScaleFactor'; Value = 175 }) }
                @{ Value = '200'; Label = '200%'; Description = 'Text at 200 percent.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Accessibility'; Name = 'TextScaleFactor'; Value = 200 }) }
            )
        }
        @{
            Key         = 'win|scrollbars'
            Group       = 'Accessibility'
            Name        = 'Always show scrollbars'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Keep scrollbars visible in Windows apps.'
            Description = 'Sets DynamicScrollbars for your account.'
            OnText      = 'Scrollbars stay visible.'
            OffText     = 'Scrollbars hide by themselves.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility'; Name = 'DynamicScrollbars'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility'; Name = 'DynamicScrollbars'; Value = 1 }
            )
        }
        @{
            Key         = 'win|textCursor'
            Group       = 'Accessibility'
            Name        = 'Text cursor width'
            Kind        = 'Choice'
            Default     = '1'
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Make the blinking text cursor easier to see.'
            Description = 'Sets CaretWidth for your account.'
            Choices     = @(
                @{ Value = '1'; Label = 'Normal'; Description = '1 pixel wide, the Windows default.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CaretWidth'; Value = 1 }) }
                @{ Value = '3'; Label = 'Wide'; Description = '3 pixels wide.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CaretWidth'; Value = 3 }) }
                @{ Value = '6'; Label = 'Extra wide'; Description = '6 pixels wide.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CaretWidth'; Value = 6 }) }
            )
        }
        @{
            Key         = 'win|colorFilter'
            Group       = 'Accessibility'
            Name        = 'Color filter'
            Kind        = 'Choice'
            Default     = 'off'
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Change the colors of the whole screen, for example for color blindness.'
            Description = 'Sets Active and FilterType of ColorFiltering for your account.'
            Choices     = @(
                @{ Value = 'off'; Label = 'Off'; Description = 'Normal colors.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 0 }) }
                @{ Value = 'gray'; Label = 'Grayscale'; Description = 'Everything in gray.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 1 }; @{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'FilterType'; Value = 0 }) }
                @{ Value = 'invert'; Label = 'Inverted'; Description = 'Dark and light are swapped.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 1 }; @{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'FilterType'; Value = 1 }) }
                @{ Value = 'grayInvert'; Label = 'Grayscale inverted'; Description = 'Gray, and dark and light are swapped.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 1 }; @{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'FilterType'; Value = 2 }) }
                @{ Value = 'green'; Label = 'Red-green (green weak)'; Description = 'For deuteranopia.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 1 }; @{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'FilterType'; Value = 3 }) }
                @{ Value = 'red'; Label = 'Red-green (red weak)'; Description = 'For protanopia.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 1 }; @{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'FilterType'; Value = 4 }) }
                @{ Value = 'blue'; Label = 'Blue-yellow'; Description = 'For tritanopia.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'Active'; Value = 1 }; @{ Scope = 'HKCU'; Path = 'Software\Microsoft\ColorFiltering'; Name = 'FilterType'; Value = 5 }) }
            )
        }
        @{
            Key         = 'win|toggleKeys'
            Group       = 'Accessibility'
            Name        = 'Toggle Keys'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Play a sound when you press Caps Lock, Num Lock or Scroll Lock.'
            Description = 'Sets the Toggle Keys flags for your account.'
            OnText      = 'The lock keys play a sound.'
            OffText     = 'The lock keys are silent.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\ToggleKeys'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '62'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\ToggleKeys'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '62'; Value = '0' }
            )
        }
        @{
            Key         = 'win|filterKeys'
            Group       = 'Accessibility'
            Name        = 'Filter Keys'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Ignore short or repeated key presses.'
            Description = 'Sets the Filter Keys flags for your account.'
            OnText      = 'Short key presses are ignored.'
            OffText     = 'Every key press counts.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\Keyboard Response'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '126'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\Keyboard Response'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '126'; Value = '0' }
            )
        }
        @{
            Key         = 'win|mouseKeys'
            Group       = 'Accessibility'
            Name        = 'Mouse Keys'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Move the pointer with the number pad.'
            Description = 'Sets the Mouse Keys flags for your account.'
            OnText      = 'The number pad moves the pointer.'
            OffText     = 'The number pad types numbers.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\MouseKeys'; Name = 'Flags'; Type = 'String'; Value = '63' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\MouseKeys'; Name = 'Flags'; Type = 'String'; Value = '62' }
            )
        }
        @{
            Key         = 'win|accessKeys'
            Group       = 'Accessibility'
            Name        = 'Underline access keys'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Show the Alt shortcuts in menus.'
            Description = 'Sets Keyboard Preference for your account.'
            OnText      = 'Access keys are underlined.'
            OffText     = 'Access keys show only after pressing Alt.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\Keyboard Preference'; Name = 'On'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\Keyboard Preference'; Name = 'On'; Type = 'String'; Value = '0' }
            )
        }

        # ---- App permissions (written only after the user changed them) ----
        @{
            Key         = 'win|findMyDevice'
            Group       = 'Permissions'
            Name        = 'Find my device'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Show a lost PC on a map. Needs a Microsoft account and location access.'
            Description = 'Raspberry X turns this off with the AllowFindMyDevice policy. On allows it again. You then see the PC at account.microsoft.com/devices.'
            OnText      = 'A lost PC can be found.'
            OffText     = 'Windows does not save where this PC is.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\FindMyDevice'; Name = 'AllowFindMyDevice'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Settings\FindMyDevice'; Name = 'LocationSyncEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\FindMyDevice'; Name = 'AllowFindMyDevice'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Settings\FindMyDevice'; Name = 'LocationSyncEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|permNotifications'
            Group       = 'Permissions'
            Name        = 'Notifications'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let apps read your notifications.'
            Description = 'The Raspberry X profiles turn this off. Turn it on if an app needs to read your notifications. While it is on, other apps can ask Windows for your notifications too.'
            OnText      = 'Apps can read your notifications.'
            OffText     = 'Apps cannot read your notifications.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permAccount'
            Group       = 'Permissions'
            Name        = 'Account info'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps see your name and picture.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can see your name and picture.'
            OffText     = 'Store apps cannot see your name and picture.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permContacts'
            Group       = 'Permissions'
            Name        = 'Contacts'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps read your contacts.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can read your contacts.'
            OffText     = 'Store apps cannot read your contacts.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\contacts'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permCalendar'
            Group       = 'Permissions'
            Name        = 'Calendar'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps read your calendar.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can read your calendar.'
            OffText     = 'Store apps cannot read your calendar.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permCalls'
            Group       = 'Permissions'
            Name        = 'Phone calls'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps make phone calls.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can make phone calls.'
            OffText     = 'Store apps cannot make phone calls.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permCallHistory'
            Group       = 'Permissions'
            Name        = 'Call history'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps read your call history.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can read your call history.'
            OffText     = 'Store apps cannot read your call history.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCallHistory'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permEmail'
            Group       = 'Permissions'
            Name        = 'Email'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps read and send email.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can read and send email.'
            OffText     = 'Store apps cannot read and send email.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\email'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permMessages'
            Group       = 'Permissions'
            Name        = 'Messages'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps read and send messages.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can read and send messages.'
            OffText     = 'Store apps cannot read and send messages.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permRadios'
            Group       = 'Permissions'
            Name        = 'Radios'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps turn Bluetooth and Wi-Fi on or off.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can turn Bluetooth and Wi-Fi on or off.'
            OffText     = 'Store apps cannot turn Bluetooth and Wi-Fi on or off.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permDevices'
            Group       = 'Permissions'
            Name        = 'Other devices'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps talk to devices that are not paired.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can talk to devices that are not paired.'
            OffText     = 'Store apps cannot talk to devices that are not paired.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\bluetoothSync'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permDocuments'
            Group       = 'Permissions'
            Name        = 'Documents'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps open your Documents folder.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can open your Documents folder.'
            OffText     = 'Store apps cannot open your Documents folder.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permDownloads'
            Group       = 'Permissions'
            Name        = 'Downloads folder'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps open your Downloads folder.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can open your Downloads folder.'
            OffText     = 'Store apps cannot open your Downloads folder.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\downloadsFolder'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permPictures'
            Group       = 'Permissions'
            Name        = 'Pictures'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps open your Pictures folder.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can open your Pictures folder.'
            OffText     = 'Store apps cannot open your Pictures folder.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\picturesLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permVideos'
            Group       = 'Permissions'
            Name        = 'Videos'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps open your Videos folder.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can open your Videos folder.'
            OffText     = 'Store apps cannot open your Videos folder.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\videosLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permMusic'
            Group       = 'Permissions'
            Name        = 'Music'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps open your Music folder.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can open your Music folder.'
            OffText     = 'Store apps cannot open your Music folder.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\musicLibrary'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permFiles'
            Group       = 'Permissions'
            Name        = 'All files'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps open all your files.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can open all your files.'
            OffText     = 'Store apps cannot open all your files.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\broadFileSystemAccess'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|permDiagnostics'
            Group       = 'Permissions'
            Name        = 'App diagnostics'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Store apps see which other apps are running.'
            Description = 'The Raspberry X profiles turn this off. Normal desktop programs do not ask for this permission, so they are not affected.'
            OnText      = 'Store apps can see which other apps are running.'
            OffText     = 'Store apps cannot see which other apps are running.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }

        # ---- Gaming, power, sound, storage and time (written only after the user changed them) ----
        @{
            Key         = 'win|gpuScheduling'
            Group       = 'Gaming'
            Name        = 'Hardware GPU scheduling'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'The graphics card manages its own memory. Needed for frame generation.'
            Description = 'Sets HwSchMode for this PC. The High-end profile turns it on, the other profiles turn it off. Needs a graphics card and driver that support it.'
            OnText      = 'The graphics card schedules its work.'
            OffText     = 'Windows schedules the graphics work.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Value = 1 }
            )
        }
        @{
            Key         = 'win|fastStartup'
            Group       = 'Power'
            Name        = 'Fast startup'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Start faster after a shutdown. Needs hibernation, which the profiles turn off on desktop PCs.'
            Description = 'Sets HiberbootEnabled for this PC. Fast startup saves part of Windows to the drive when you shut down.'
            OnText      = 'Fast startup is on when hibernation is available.'
            OffText     = 'Every start is a full start.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'HiberbootEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'HiberbootEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startupSound'
            Group       = 'Sound'
            Name        = 'Windows startup sound'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'restart'
            Short       = 'Play a sound when Windows starts.'
            Description = 'Sets DisableStartupSound for this PC.'
            OnText      = 'Windows plays a sound.'
            OffText     = 'Windows starts silently.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation'; Name = 'DisableStartupSound'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation'; Name = 'DisableStartupSound'; Value = 1 }
            )
        }
        @{
            Key         = 'win|callVolume'
            Group       = 'Sound'
            Name        = 'Other sounds during calls'
            Kind        = 'Choice'
            Default     = 'eighty'
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'What happens to games and music while you are in a call.'
            Description = 'Sets UserDuckingPreference for your account.'
            Choices     = @(
                @{ Value = 'nothing'; Label = 'Keep volume'; Description = 'Nothing gets quieter. Best for gaming with voice chat.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio'; Name = 'UserDuckingPreference'; Value = 3 }) }
                @{ Value = 'fifty'; Label = '50% quieter'; Description = 'Other sounds are 50 percent quieter.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio'; Name = 'UserDuckingPreference'; Value = 2 }) }
                @{ Value = 'eighty'; Label = '80% quieter'; Description = 'Other sounds are 80 percent quieter, the Windows default.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio'; Name = 'UserDuckingPreference'; Value = 1 }) }
                @{ Value = 'mute'; Label = 'Mute'; Description = 'Other sounds are muted.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio'; Name = 'UserDuckingPreference'; Value = 0 }) }
            )
        }
        @{
            Key         = 'win|storageSense'
            Group       = 'Storage'
            Name        = 'Storage Sense'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Delete temporary files automatically when the drive gets full.'
            Description = 'Sets the Storage Sense switch for your account.'
            OnText      = 'Windows cleans up by itself.'
            OffText     = 'Windows does not clean up by itself.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Name = '01'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Name = '01'; Value = 0 }
            )
        }
        @{
            Key         = 'win|autoTime'
            Group       = 'Region'
            Name        = 'Set the time automatically'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Get the exact time from the internet.'
            Description = 'Sets the Windows Time service to use its time server or not.'
            OnText      = 'The time is set from the internet.'
            OffText     = 'The time is not corrected.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\W32Time\Parameters'; Name = 'Type'; Type = 'String'; Value = 'NTP' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\W32Time\Parameters'; Name = 'Type'; Type = 'String'; Value = 'NoSync' }
            )
        }
        @{
            Key         = 'win|dateFormat'
            Group       = 'Region'
            Name        = 'Date format'
            Kind        = 'Choice'
            Default     = 'dmyDots'
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'How dates are written.'
            Description = 'Sets the short date format for your account.'
            Choices     = @(
                @{ Value = 'dmyDots'; Label = '31.12.2026'; Description = 'For example 31.12.2026.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sShortDate'; Type = 'String'; Value = 'dd.MM.yyyy' }) }
                @{ Value = 'dmySlash'; Label = '31/12/2026'; Description = 'For example 31/12/2026.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sShortDate'; Type = 'String'; Value = 'dd/MM/yyyy' }) }
                @{ Value = 'mdySlash'; Label = '12/31/2026'; Description = 'For example 12/31/2026.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sShortDate'; Type = 'String'; Value = 'M/d/yyyy' }) }
                @{ Value = 'iso'; Label = '2026-12-31'; Description = 'For example 2026-12-31.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sShortDate'; Type = 'String'; Value = 'yyyy-MM-dd' }) }
            )
        }
    )
}
