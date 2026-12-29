@{
    # More control over the look, the input, the power and the background work. Nothing changes until the user changes it.
    # WarnOn = $true: the warning is shown when the user turns the option on, not off.
    Options = @(
        # ---- File Explorer, taskbar and Start ----
        @{
            Key         = 'win|infoTips'
            Group       = 'Explorer'
            Name        = 'Pop-up descriptions'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'A small text when the mouse rests on a file or folder.'
            Description = 'Shows the size, the type and the date of a file without opening it.'
            OnText      = 'The text is shown.'
            OffText     = 'No text is shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowInfoTip'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowInfoTip'; Value = 0 }
            )
        }
        @{
            Key         = 'win|folderSizeTip'
            Group       = 'Explorer'
            Name        = 'Folder size in descriptions'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Counts how big a folder is when the mouse rests on it.'
            Description = 'Part of the pop-up descriptions. Off is faster for folders with very many files or on a network drive.'
            OnText      = 'The size of folders is counted.'
            OffText     = 'Folders show no size.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'FolderContentsInfoTip'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'FolderContentsInfoTip'; Value = 0 }
            )
        }
        @{
            Key         = 'win|navNetwork'
            Group       = 'Explorer'
            Name        = 'Network in the side list'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Other PCs and shared folders in your network.'
            Description = 'Shows or hides this entry in the list on the left of File Explorer. Shared folders keep working.'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}'; Name = 'System.IsPinnedToNameSpaceTree'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}'; Name = 'System.IsPinnedToNameSpaceTree'; Value = 0 }
            )
        }
        @{
            Key         = 'win|navLibraries'
            Group       = 'Explorer'
            Name        = 'Libraries in the side list'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Collections of folders, known from Windows 7.'
            Description = 'Shows or hides this entry in the list on the left of File Explorer.'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{031E4825-7B94-4dc3-B131-E946B44C8DD5}'; Name = 'System.IsPinnedToNameSpaceTree'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{031E4825-7B94-4dc3-B131-E946B44C8DD5}'; Name = 'System.IsPinnedToNameSpaceTree'; Remove = $true }
            )
        }
        @{
            Key         = 'win|colorCompressed'
            Group       = 'Explorer'
            Name        = 'Compressed files in color'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Compressed files get blue names and encrypted files green ones.'
            Description = 'Only changes how the names look.'
            OnText      = 'The names have a color.'
            OffText     = 'All names look the same.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowEncryptCompressedColor'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowEncryptCompressedColor'; Value = 0 }
            )
        }
        @{
            Key         = 'win|thumbnailCache'
            Group       = 'Explorer'
            Name        = 'Remember preview pictures'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Windows saves the small preview pictures of your files.'
            Description = 'Off saves a little space, but folders with many pictures open slower every time.'
            OnText      = 'Previews are saved.'
            OffText     = 'Previews are made again every time.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'DisableThumbnailCache'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'DisableThumbnailCache'; Value = 1 }
            )
        }
        @{
            Key         = 'win|sharingWizard'
            Group       = 'Explorer'
            Name        = 'Simple sharing window'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'The easy window when you share a folder.'
            Description = 'Off opens the full window with all rights instead, for users who know them.'
            OnText      = 'The easy window opens.'
            OffText     = 'The full window opens.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'SharingWizardOn'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'SharingWizardOn'; Value = 0 }
            )
        }
        @{
            Key         = 'win|touchKeyboardButton'
            Group       = 'Taskbar'
            Name        = 'Touch keyboard button'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'A button next to the clock that opens a keyboard on the screen.'
            Description = 'Useful for touch screens or when a key of your keyboard is broken.'
            OnText      = 'The button is shown.'
            OffText     = 'The button is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'TipbandDesiredVisibility'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'TipbandDesiredVisibility'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startAllPins'
            Group       = 'Taskbar'
            Name        = 'Show all pinned apps'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Start shows every pinned app at once.'
            Description = 'Off shows only the first rows, with a button for the rest. Needs Windows 11 24H2 or newer.'
            OnText      = 'All pinned apps are shown.'
            OffText     = 'Only the first rows are shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowAllPinsList'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowAllPinsList'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startSleep'
            Group       = 'Taskbar'
            Name        = 'Sleep in the power menu'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The Sleep entry of the power button in Start.'
            Description = 'Off only hides the entry. The PC can still sleep after a while or with its button.'
            OnText      = 'Sleep is in the menu.'
            OffText     = 'Sleep is not in the menu.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings'; Name = 'ShowSleepOption'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings'; Name = 'ShowSleepOption'; Value = 0 }
            )
        }
        # ---- Mouse, keyboard and accessibility ----
        @{
            Key         = 'win|cursorBlink'
            Group       = 'Input'
            Name        = 'Text cursor blinking'
            Kind        = 'Choice'
            Default     = '530'
            Windows     = '530'
            OnlyWhenSet = $true
            Short       = 'How fast the line blinks where you type.'
            Description = 'Windows uses 530 milliseconds.'
            Choices     = @(
                @{ Value = '-1'; Label = 'Off'; Description = 'The cursor does not blink.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CursorBlinkRate'; Type = 'String'; Value = '-1' }
                    ) }
                @{ Value = '1000'; Label = 'Slow'; Description = 'It blinks once in two seconds.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CursorBlinkRate'; Type = 'String'; Value = '1000' }
                    ) }
                @{ Value = '530'; Label = 'Normal'; Description = 'The value of Windows.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CursorBlinkRate'; Type = 'String'; Value = '530' }
                    ) }
                @{ Value = '250'; Label = 'Fast'; Description = 'It blinks twice a second.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'CursorBlinkRate'; Type = 'String'; Value = '250' }
                    ) }
            )
        }
        @{
            Key         = 'win|clickLock'
            Group       = 'Input'
            Name        = 'ClickLock'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Hold the mouse button for a moment to mark or drag without holding it.'
            Description = 'A second click lets go again. Useful when holding the button hurts.'
            OnText      = 'A long press locks the button.'
            OffText     = 'The button works as normal.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'UserPreferencesMask'; Type = 'Binary'; Bit = 32768; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'UserPreferencesMask'; Type = 'Binary'; Bit = 32768; Value = '0' }
            )
        }
        @{
            Key         = 'win|scrollInactive'
            Group       = 'Input'
            Name        = 'Scroll windows in the background'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The wheel scrolls the window under the mouse, also when another one is active.'
            Description = 'Off scrolls only the window you work in.'
            OnText      = 'The window under the mouse scrolls.'
            OffText     = 'Only the active window scrolls.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'MouseWheelRouting'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'MouseWheelRouting'; Value = 0 }
            )
        }
        @{
            Key         = 'win|fastHover'
            Group       = 'Input'
            Name        = 'React faster to the mouse'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Descriptions and previews open almost at once.'
            Description = 'Windows waits 0.4 seconds before it reacts to a resting mouse. This makes it 0.02 seconds.'
            OnText      = 'Windows reacts almost at once.'
            OffText     = 'Windows waits its normal time.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseHoverTime'; Type = 'String'; Value = '20' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseHoverTime'; Type = 'String'; Value = '400' }
            )
        }
        @{
            Key         = 'win|stickyKeysLock'
            Group       = 'Accessibility'
            Name        = 'Lock Sticky Keys'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Pressing Shift, Ctrl or Alt twice keeps the key down.'
            Description = 'Only matters while Sticky Keys is on. A third press lets the key go.'
            OnText      = 'Pressing twice locks the key.'
            OffText     = 'A key is never locked.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Type = 'String'; Bit = 128; Base = '510'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Type = 'String'; Bit = 128; Base = '510'; Value = '0' }
            )
        }
        @{
            Key         = 'win|soundWarnings'
            Group       = 'Accessibility'
            Name        = 'Show sounds on the screen'
            Kind        = 'Choice'
            Default     = 'off'
            Windows     = 'off'
            OnlyWhenSet = $true
            Short       = 'A flash when Windows plays a warning sound.'
            Description = 'For people who do not hear well or play without sound.'
            Choices     = @(
                @{ Value = 'off'; Label = 'Off'; Description = 'Nothing flashes.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '2'; Value = '0' }
                    ) }
                @{ Value = 'title'; Label = 'Title bar'; Description = 'The title bar of the window flashes.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '2'; Value = '1' }
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'WindowsEffect'; Type = 'String'; Value = '1' }
                    ) }
                @{ Value = 'window'; Label = 'Window'; Description = 'The whole window flashes.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '2'; Value = '1' }
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'WindowsEffect'; Type = 'String'; Value = '2' }
                    ) }
                @{ Value = 'screen'; Label = 'Screen'; Description = 'The whole screen flashes.'; Registry = @(
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'Flags'; Type = 'String'; Bit = 1; Base = '2'; Value = '1' }
                        @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\SoundSentry'; Name = 'WindowsEffect'; Type = 'String'; Value = '3' }
                    ) }
            )
        }
        @{
            Key         = 'win|highContrastShortcut'
            Group       = 'Accessibility'
            Name        = 'High contrast shortcut'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Left Alt + left Shift + Print Screen turns high contrast on.'
            Description = 'Changes only the shortcut. You can still turn on contrast themes in Windows Settings.'
            OnText      = 'The shortcut works.'
            OffText     = 'The shortcut does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\HighContrast'; Name = 'Flags'; Type = 'String'; Bit = 4; Base = '126'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\HighContrast'; Name = 'Flags'; Type = 'String'; Bit = 4; Base = '126'; Value = '0' }
            )
        }
        @{
            Key         = 'win|narratorShortcut'
            Group       = 'Accessibility'
            Name        = 'Narrator shortcut'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Windows + Ctrl + Enter starts the voice that reads the screen.'
            Description = 'Changes only the shortcut. Narrator itself stays in Windows.'
            OnText      = 'The shortcut works.'
            OffText     = 'The shortcut does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Narrator\NoRoam'; Name = 'WinEnterLaunchEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Narrator\NoRoam'; Name = 'WinEnterLaunchEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|multilingual'
            Group       = 'Input'
            Name        = 'Suggestions in more languages'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Text suggestions use every language you type in.'
            Description = 'Needs text suggestions and more than one language in Windows.'
            OnText      = 'All your languages are used.'
            OffText     = 'Only the active language is used.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Input\Settings'; Name = 'MultilingualEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Input\Settings'; Name = 'MultilingualEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|touchKeySounds'
            Group       = 'Input'
            Name        = 'Touch keyboard sounds'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'A click for every key of the keyboard on the screen.'
            Description = 'Does not change your real keyboard.'
            OnText      = 'Keys make a sound.'
            OffText     = 'Keys are silent.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableKeyAudioFeedback'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableKeyAudioFeedback'; Value = 0 }
            )
        }
        @{
            Key         = 'win|touchCapitals'
            Group       = 'Input'
            Name        = 'Touch keyboard capital letters'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The keyboard on the screen starts sentences with a capital letter.'
            Description = 'Does not change your real keyboard.'
            OnText      = 'Sentences start with a capital letter.'
            OffText     = 'Letters stay as you type them.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableAutoShiftEngage'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableAutoShiftEngage'; Value = 0 }
            )
        }
        # ---- Sound, power and apps ----
        @{
            Key         = 'win|disabledDevices'
            Group       = 'Sound'
            Name        = 'List devices that are turned off'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Shows turned off devices in the old Sound window.'
            Description = 'Off keeps the list in Control Panel > Sound short.'
            OnText      = 'Turned off devices are listed.'
            OffText     = 'Only usable devices are listed.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio\DeviceCpl'; Name = 'ShowHiddenDevices'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Multimedia\Audio\DeviceCpl'; Name = 'ShowHiddenDevices'; Value = 0 }
            )
        }
        @{
            Key         = 'win|batterySaver'
            Group       = 'Power'
            Name        = 'Turn on battery saver'
            Kind        = 'Choice'
            Default     = 'windows'
            Windows     = 'windows'
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'The battery level that turns battery saver on by itself.'
            Description = 'For laptops. Battery saver makes the screen darker and stops background work.'
            Choices     = @(
                @{ Value = 'windows'; Label = 'Windows default'; Description = 'You choose it in Windows Settings.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\E69653CA-CF7F-4F05-AA73-CB833FA90AD4'; Name = 'DCSettingIndex'; Remove = $true; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = '0'; Label = 'Never'; Description = 'Battery saver never turns on by itself.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\E69653CA-CF7F-4F05-AA73-CB833FA90AD4'; Name = 'DCSettingIndex'; Value = 0; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = '10'; Label = '10%'; Description = 'Battery saver turns on at 10 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\E69653CA-CF7F-4F05-AA73-CB833FA90AD4'; Name = 'DCSettingIndex'; Value = 10; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = '20'; Label = '20%'; Description = 'Battery saver turns on at 20 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\E69653CA-CF7F-4F05-AA73-CB833FA90AD4'; Name = 'DCSettingIndex'; Value = 20; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = '30'; Label = '30%'; Description = 'Battery saver turns on at 30 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\E69653CA-CF7F-4F05-AA73-CB833FA90AD4'; Name = 'DCSettingIndex'; Value = 30; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = '50'; Label = '50%'; Description = 'Battery saver turns on at 50 percent.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\E69653CA-CF7F-4F05-AA73-CB833FA90AD4'; Name = 'DCSettingIndex'; Value = 50; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
            )
        }
        @{
            Key         = 'win|hybridSleep'
            Group       = 'Power'
            Name        = 'Hybrid sleep'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Sleep also saves your open work on the drive.'
            Description = 'When the power goes out during sleep, nothing is lost. For desktops. It needs hibernation, which the profiles turn off on desktops.'
            OnText      = 'Open work is saved on the drive too.'
            OffText     = 'Windows decides.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\94ac6d29-73ce-41a6-809f-6363ba21b47e'; Name = 'ACSettingIndex'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\94ac6d29-73ce-41a6-809f-6363ba21b47e'; Name = 'DCSettingIndex'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\94ac6d29-73ce-41a6-809f-6363ba21b47e'; Name = 'ACSettingIndex'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Power\PowerSettings\94ac6d29-73ce-41a6-809f-6363ba21b47e'; Name = 'DCSettingIndex'; Remove = $true }
            )
        }
        @{
            Key         = 'win|adaptiveBrightness'
            Group       = 'Power'
            Name        = 'Brightness follows the picture'
            Kind        = 'Choice'
            Default     = 'battery'
            Windows     = 'battery'
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'The screen gets darker with dark pictures to save battery.'
            Description = 'For laptops whose screen can do this. Off keeps the brightness you chose.'
            Choices     = @(
                @{ Value = 'off'; Label = 'Off'; Description = 'The brightness never changes by itself.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'CABCOption'; Value = 0; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = 'battery'; Label = 'On battery'; Description = 'Only while the laptop is not plugged in.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'CABCOption'; Value = 2; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
                @{ Value = 'always'; Label = 'Always'; Description = 'Also while the laptop is plugged in.'; Registry = @(
                        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'CABCOption'; Value = 1; Needs = 'SYSTEM\CurrentControlSet\Services\CmBatt\Enum' }
                    ) }
            )
        }
        @{
            Key         = 'win|sleepStudy'
            Group       = 'Performance'
            Name        = 'Sleep reports'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Windows writes down what used power during sleep.'
            Description = 'Off means less writing on the drive. The command powercfg /sleepstudy then has nothing to show.'
            OnText      = 'The reports are written.'
            OffText     = 'No reports are written.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'SleepStudyDisabled'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-SleepStudy/Diagnostic'; Name = 'Enabled'; Value = 1; Needs = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-SleepStudy/Diagnostic'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-Kernel-Processor-Power/Diagnostic'; Name = 'Enabled'; Value = 1; Needs = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-Kernel-Processor-Power/Diagnostic'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-UserModePowerService/Diagnostic'; Name = 'Enabled'; Value = 1; Needs = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-UserModePowerService/Diagnostic'; Optional = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'SleepStudyDisabled'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-SleepStudy/Diagnostic'; Name = 'Enabled'; Value = 0; Needs = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-SleepStudy/Diagnostic'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-Kernel-Processor-Power/Diagnostic'; Name = 'Enabled'; Value = 0; Needs = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-Kernel-Processor-Power/Diagnostic'; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-UserModePowerService/Diagnostic'; Name = 'Enabled'; Value = 0; Needs = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels\Microsoft-Windows-UserModePowerService/Diagnostic'; Optional = $true }
            )
        }
        @{
            Key         = 'win|storeBackground'
            Group       = 'Performance'
            Name        = 'Store apps in the background'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Apps from the Store may work while they are closed.'
            Description = 'Off stops it for every account of this PC. Messages, alarms and mails of Store apps then come only while the app is open.'
            OnText      = 'Apps may work in the background.'
            OffText     = 'No Store app works in the background.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Value = 2 }
            )
        }
        @{
            Key         = 'win|powerThrottling'
            Group       = 'Performance'
            Name        = 'Slow down background apps'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Windows gives apps in the background less power.'
            Description = 'Saves power and heat. The profiles turn it off on desktops, so nothing is slowed down, and keep it on for laptops.'
            OnText      = 'Background apps use less power.'
            OffText     = 'Every app gets full power.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name = 'PowerThrottlingOff'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name = 'PowerThrottlingOff'; Value = 1 }
            )
        }
        @{
            Key         = 'win|activityModerator'
            Group       = 'Performance'
            Name        = 'Pause desktop apps during sleep'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'A laptop can then use more battery and get warm while it sleeps.'
            Short       = 'A driver that stops programs while a laptop sleeps.'
            Description = 'The Desktop Activity Moderator. It only works on PCs with Modern Standby.'
            OnText      = 'Programs are stopped during sleep.'
            OffText     = 'Programs can go on during sleep.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\dam'; Name = 'Start'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\dam'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|insiderService'
            Group       = 'Performance'
            Name        = 'Windows Insider service'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Needed only for test versions of Windows.'
            Description = 'Off stops the service. You cannot join the Windows Insider Program then.'
            OnText      = 'The service can start.'
            OffText     = 'The service never starts.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\wisvc'; Name = 'Start'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\wisvc'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|diagnosticsHub'
            Group       = 'Performance'
            Name        = 'Diagnostics Hub service'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Collects data for programmers who use Visual Studio.'
            Description = 'Most people never need it.'
            OnText      = 'The service can start.'
            OffText     = 'The service never starts.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\diagnosticshub.standardcollector.service'; Name = 'Start'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\diagnosticshub.standardcollector.service'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|endTasks'
            Group       = 'Power'
            Name        = 'Close apps without asking'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Warning     = 'Work that you did not save is lost when you shut down, restart or sign out.'
            WarnOn      = $true
            Short       = 'Shutting down closes every app at once.'
            Description = 'Windows normally shows a list of apps that are still open and waits for you.'
            OnText      = 'Open apps are closed at once.'
            OffText     = 'Windows asks first.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'AutoEndTasks'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'AutoEndTasks'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Key         = 'win|serviceShutdown'
            Group       = 'Power'
            Name        = 'Wait less for services'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'A database or a backup that is still writing can be cut off and damaged.'
            WarnOn      = $true
            Short       = 'Windows gives its services 2 seconds to stop and not 5.'
            Description = 'Can make shutting down a little faster.'
            OnText      = 'Services get 2 seconds.'
            OffText     = 'Services get 5 seconds.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control'; Name = 'WaitToKillServiceTimeout'; Type = 'String'; Value = '2000' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control'; Name = 'WaitToKillServiceTimeout'; Type = 'String'; Value = '5000' }
            )
        }
        @{
            Key         = 'win|hookTimeout'
            Group       = 'Input'
            Name        = 'Wait longer for mouse and keyboard tools'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Gives tools such as AutoHotkey 1 second to answer.'
            Description = 'Windows turns such a tool off when it is too slow. More time helps when shortcuts stop working under load.'
            OnText      = 'Tools have 1 second.'
            OffText     = 'Windows uses its own time.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'LowLevelHooksTimeout'; Value = 1000 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'LowLevelHooksTimeout'; Remove = $true }
            )
        }
    )
}
