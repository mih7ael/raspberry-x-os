@{
    Name          = 'Raspberry X Windows options: Extras'
    Description   = 'Gaming, File Explorer, look and input. Same format as WindowsOptions.psd1, which holds the groups.'

    Options       = @(
        @{
            Key         = 'win|variableRefresh'
            Group       = 'Gaming'
            Name        = 'Variable refresh rate'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Less tearing in games without their own support.'
            Description = 'Lets Windows use G-SYNC, FreeSync or Adaptive-Sync in full screen DirectX 11 games that do not support it. Needs a screen and a graphics card with variable refresh rate.'
            OnText      = 'Windows adds it to games without own support.'
            OffText     = 'Only games and the graphics driver decide.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\DirectX\UserGpuPreferences'; Name = 'DirectXUserGlobalSettings'; Type = 'String'; Part = 'VRROptimizeEnable'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\DirectX\UserGpuPreferences'; Name = 'DirectXUserGlobalSettings'; Type = 'String'; Part = 'VRROptimizeEnable'; Value = '0' }
            )
        }
        @{
            Key         = 'win|autoHdr'
            Group       = 'Gaming'
            Name        = 'Auto HDR'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Brighter colors in older games on an HDR screen.'
            Description = 'Adds HDR to DirectX 11 and 12 games that were made without it. Needs an HDR screen with HDR turned on. It can cost a little performance.'
            OnText      = 'Older games use HDR.'
            OffText     = 'Games look as they were made.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\DirectX\UserGpuPreferences'; Name = 'DirectXUserGlobalSettings'; Type = 'String'; Part = 'AutoHDREnable'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\DirectX\UserGpuPreferences'; Name = 'DirectXUserGlobalSettings'; Type = 'String'; Part = 'AutoHDREnable'; Value = '0' }
            )
        }
        @{
            Key         = 'win|fullscreenOptimizations'
            Group       = 'Gaming'
            Name        = 'Full screen optimizations'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Keep this on. Turn it off only when an old game stutters.'
            Description = 'Windows runs full screen games in a fast borderless mode. For most games this is as fast as real full screen and Alt+Tab is quicker. Turn it off to test a single old game that stutters or has input lag.'
            OnText      = 'Windows uses its fast borderless mode.'
            OffText     = 'Old games can use real full screen.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_FSEBehaviorMode'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_HonorUserFSEBehaviorMode'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_DXGIHonorFSEWindowsCompatible'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_FSEBehaviorMode'; Value = 2 }
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_HonorUserFSEBehaviorMode'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_DXGIHonorFSEWindowsCompatible'; Value = 1 }
            )
        }
        @{
            Key         = 'win|screenOverlays'
            Group       = 'Gaming'
            Name        = 'Multiplane overlay'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Keep this on. Turn it off only when the screen flickers.'
            Description = 'Lets the graphics card combine windows, videos and games by itself, which saves power and lowers input lag. On some PCs it makes the screen flicker, stutter or turn black for a moment. Then turn it off.'
            OnText      = 'The graphics card combines the layers.'
            OffText     = 'Windows combines everything itself. Can fix flickering.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\Dwm'; Name = 'OverlayTestMode'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\Dwm'; Name = 'OverlayTestMode'; Value = 5 }
            )
        }
        @{
            Key         = 'win|gameBarMessage'
            Group       = 'Gaming'
            Name        = 'Hide "Get an app to open this" for Game Bar'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'For PCs without the Xbox Game Bar app.'
            Description = 'When Game Bar is removed, some games or controllers make Windows ask for an app to open "ms-gamingoverlay". This stops the message. Turn it off again if you install Game Bar.'
            OnText      = 'The message does not show.'
            OffText     = 'Windows asks when a game wants Game Bar.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebar'; Name = '(default)'; Type = 'String'; Value = 'URL:ms-gamebar' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebar'; Name = 'URL Protocol'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebar'; Name = 'NoOpenWith'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebar\shell\open\command'; Name = '(default)'; Type = 'String'; Value = 'systray.exe' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebarservices'; Name = '(default)'; Type = 'String'; Value = 'URL:ms-gamebarservices' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebarservices'; Name = 'URL Protocol'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebarservices'; Name = 'NoOpenWith'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebarservices\shell\open\command'; Name = '(default)'; Type = 'String'; Value = 'systray.exe' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamingoverlay'; Name = '(default)'; Type = 'String'; Value = 'URL:ms-gamingoverlay' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamingoverlay'; Name = 'URL Protocol'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamingoverlay'; Name = 'NoOpenWith'; Type = 'String'; Value = '' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamingoverlay\shell\open\command'; Name = '(default)'; Type = 'String'; Value = 'systray.exe' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebar\shell'; Name = '(key)'; RemoveKey = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebar'; Name = 'NoOpenWith'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebarservices\shell'; Name = '(key)'; RemoveKey = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamebarservices'; Name = 'NoOpenWith'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamingoverlay\shell'; Name = '(key)'; RemoveKey = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Classes\ms-gamingoverlay'; Name = 'NoOpenWith'; Remove = $true }
            )
        }
        @{
            Key         = 'win|classicMenu'
            Group       = 'Explorer'
            Name        = 'Full right-click menu'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $false
            Restart     = 'explorer'
            Short       = 'Show every entry at once, without "Show more options".'
            Description = 'Uses the classic menu of Windows 10 when you right-click files, folders and the desktop. Very new Windows versions may ignore it.'
            OnText      = 'The full classic menu opens.'
            OffText     = 'The short Windows 11 menu opens.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; Name = '(default)'; Type = 'String'; Value = '' }
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{51668040-5e31-4023-bbe3-149163bd80f1}\InprocServer32'; Name = '(default)'; Type = 'String'; Value = '' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'; Name = '(key)'; RemoveKey = $true }
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{51668040-5e31-4023-bbe3-149163bd80f1}'; Name = '(key)'; RemoveKey = $true }
            )
        }
        @{
            Key         = 'win|navHome'
            Group       = 'Explorer'
            Name        = 'Home in the side list'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Recent files and favorites. Set "Open File Explorer to" to This PC when you hide it.'
            Description = 'Shows or hides this entry in the list on the left of File Explorer. Your files stay where they are.'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}'; Name = 'System.IsPinnedToNameSpaceTree'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}'; Name = 'System.IsPinnedToNameSpaceTree'; Value = 0 }
            )
        }
        @{
            Key         = 'win|navGallery'
            Group       = 'Explorer'
            Name        = 'Gallery in the side list'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'The page with all your photos.'
            Description = 'Shows or hides this entry in the list on the left of File Explorer. Your files stay where they are.'
            OnText      = 'The entry is shown.'
            OffText     = 'The entry is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name = 'System.IsPinnedToNameSpaceTree'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name = 'System.IsPinnedToNameSpaceTree'; Value = 0 }
            )
        }
        @{
            Key         = 'win|folderTypes'
            Group       = 'Explorer'
            Name        = 'Guess the folder type'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Off can open big folders faster.'
            Description = 'Windows looks into every folder to decide if it shows music, pictures or normal files. This can be slow in big folders. Folders that you opened before keep their look.'
            OnText      = 'Windows picks a view for each folder.'
            OffText     = 'New folders open in the normal view.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell'; Name = 'FolderType'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell'; Name = 'FolderType'; Type = 'String'; Value = 'NotSpecified' }
            )
        }
        @{
            Key         = 'win|copyDetails'
            Group       = 'Explorer'
            Name        = 'Details when copying files'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show the speed and the time that is left.'
            Description = 'Opens the copy window with all details. Same as "More details" in that window.'
            OnText      = 'The copy window shows a speed graph.'
            OffText     = 'The copy window is small.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager'; Name = 'EnthusiastMode'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager'; Name = 'EnthusiastMode'; Value = 0 }
            )
        }
        @{
            Key         = 'win|confirmDelete'
            Group       = 'Explorer'
            Name        = 'Ask before deleting'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Windows asks before a file goes to the Recycle Bin.'
            Description = 'Shows a question for every delete. Windows always asks before it deletes something for good.'
            OnText      = 'Windows asks every time.'
            OffText     = 'Files go to the Recycle Bin at once.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'ConfirmFileDelete'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'ConfirmFileDelete'; Remove = $true }
            )
        }
        @{
            Key         = 'win|restoreFolders'
            Group       = 'Explorer'
            Name        = 'Reopen folders after sign-in'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Open the same folder windows again.'
            Description = 'Remembers the folder windows that are open when you sign out or restart.'
            OnText      = 'Folder windows come back.'
            OffText     = 'You start without folder windows.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'PersistBrowsers'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'PersistBrowsers'; Value = 0 }
            )
        }
        @{
            Key         = 'win|emptyDrives'
            Group       = 'Explorer'
            Name        = 'Empty drives'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show card readers and disc drives without a disc.'
            Description = 'Shows or hides drives without media in This PC.'
            OnText      = 'Empty drives are shown.'
            OffText     = 'Empty drives are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideDrivesWithNoMedia'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideDrivesWithNoMedia'; Value = 1 }
            )
        }
        @{
            Key         = 'win|driveLetters'
            Group       = 'Explorer'
            Name        = 'Drive letters first'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show "(C:) Windows" and not "Windows (C:)".'
            Description = 'Moves the drive letter in front of the drive name.'
            OnText      = 'The letter comes first.'
            OffText     = 'The name comes first.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowDriveLettersFirst'; Value = 4 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowDriveLettersFirst'; Value = 0 }
            )
        }
        @{
            Key         = 'win|shortcutText'
            Group       = 'Explorer'
            Name        = '"- Shortcut" in new names'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Windows adds this text to every new shortcut.'
            Description = 'Changes only shortcuts that you make later.'
            OnText      = 'New shortcuts end with "- Shortcut".'
            OffText     = 'New shortcuts have only the name.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\NamingTemplates'; Name = 'ShortcutNameTemplate'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\NamingTemplates'; Name = 'ShortcutNameTemplate'; Type = 'String'; Value = '"%s.lnk"' }
            )
        }
        @{
            Key         = 'win|photoViewer'
            Group       = 'Explorer'
            Name        = 'Classic Photo Viewer'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'The small, fast picture viewer of Windows 7.'
            Description = 'Windows still has the old Photo Viewer, but hides it for most pictures. After you turn this on, right-click a picture, choose "Open with" and pick Windows Photo Viewer once.'
            OnText      = 'You can choose it for jpg, png, bmp and gif.'
            OffText     = 'Windows offers it only for tif pictures.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.jpg'; Type = 'String'; Value = 'PhotoViewer.FileAssoc.Tiff' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.jpeg'; Type = 'String'; Value = 'PhotoViewer.FileAssoc.Tiff' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.png'; Type = 'String'; Value = 'PhotoViewer.FileAssoc.Tiff' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.bmp'; Type = 'String'; Value = 'PhotoViewer.FileAssoc.Tiff' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.gif'; Type = 'String'; Value = 'PhotoViewer.FileAssoc.Tiff' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.jpg'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.jpeg'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.png'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.bmp'; Remove = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name = '.gif'; Remove = $true }
            )
        }
        @{
            Key         = 'win|wallpaperQuality'
            Group       = 'Appearance'
            Name        = 'Wallpaper in full quality'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Do not compress jpg wallpapers.'
            Description = 'Windows lowers the quality of jpg wallpapers a little. This keeps the full quality. Choose the wallpaper again to see it.'
            OnText      = 'jpg wallpapers keep their quality.'
            OffText     = 'Windows compresses jpg wallpapers.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'JPEGImportQuality'; Value = 100 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'JPEGImportQuality'; Remove = $true }
            )
        }
        @{
            Key         = 'win|dynamicLighting'
            Group       = 'Appearance'
            Name        = 'Windows controls RGB lights'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Off leaves the lights to the app of the maker.'
            Description = 'Dynamic Lighting lets Windows set the colors of supported keyboards, mice and cases. It can work against apps such as iCUE or Razer Synapse.'
            OnText      = 'Windows can set the colors.'
            OffText     = 'Only the apps of the makers set the colors.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Lighting'; Name = 'AmbientLightingEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Lighting'; Name = 'AmbientLightingEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|batteryPercent'
            Group       = 'Taskbar'
            Name        = 'Battery percentage'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show the number next to the battery icon.'
            Description = 'For laptops with a new Windows 11 version.'
            OnText      = 'The percentage is shown.'
            OffText     = 'Only the icon is shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IsBatteryPercentageEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IsBatteryPercentageEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|printScreen'
            Group       = 'Input'
            Name        = 'Print Screen opens the Snipping Tool'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Off copies the whole screen at once.'
            Description = 'Off makes the Print Screen key copy the screen to the clipboard, as in older Windows versions. Turn it off when the Snipping Tool is removed.'
            OnText      = 'The Snipping Tool opens.'
            OffText     = 'The screen is copied to the clipboard.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'PrintScreenKeyForSnippingEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'PrintScreenKeyForSnippingEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|layoutShortcut'
            Group       = 'Input'
            Name        = 'Alt+Shift changes the keyboard language'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Off stops switching by accident in games.'
            Description = 'Turns the old shortcuts Alt+Shift and Ctrl+Shift on or off. Windows key + Space still changes the language.'
            OnText      = 'Alt+Shift changes the language.'
            OffText     = 'Alt+Shift does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Keyboard Layout\Toggle'; Name = 'Hotkey'; Type = 'String'; Value = '1' }
                @{ Scope = 'HKCU'; Path = 'Keyboard Layout\Toggle'; Name = 'Language Hotkey'; Type = 'String'; Value = '1' }
                @{ Scope = 'HKCU'; Path = 'Keyboard Layout\Toggle'; Name = 'Layout Hotkey'; Type = 'String'; Value = '2' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Keyboard Layout\Toggle'; Name = 'Hotkey'; Type = 'String'; Value = '3' }
                @{ Scope = 'HKCU'; Path = 'Keyboard Layout\Toggle'; Name = 'Language Hotkey'; Type = 'String'; Value = '3' }
                @{ Scope = 'HKCU'; Path = 'Keyboard Layout\Toggle'; Name = 'Layout Hotkey'; Type = 'String'; Value = '3' }
            )
        }
        @{
            Key         = 'win|usbNotices'
            Group       = 'Notifications'
            Name        = 'USB problems'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Messages about USB devices and weak chargers.'
            Description = 'Turns the messages about USB connection problems and slow chargers on or off.'
            OnText      = 'Windows tells you about USB problems.'
            OffText     = 'Windows stays quiet.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Shell\USB'; Name = 'NotifyOnUsbErrors'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Shell\USB'; Name = 'NotifyOnWeakCharger'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Shell\USB'; Name = 'NotifyOnUsbErrors'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Shell\USB'; Name = 'NotifyOnWeakCharger'; Value = 0 }
            )
        }
        @{
            Key         = 'win|deviceEncryption'
            Group       = 'Advanced'
            Name        = 'Automatic drive encryption'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Warning     = 'Without encryption, somebody who takes the drive out of this PC can read your files. A drive that is already encrypted stays encrypted.'
            Short       = 'Windows may encrypt the drive by itself.'
            Description = 'Windows can turn on BitLocker device encryption by itself when you sign in with a Microsoft account. Without the recovery key you can lose your files after a hardware change. Turning this off does not decrypt a drive.'
            OnText      = 'Windows decides about encryption.'
            OffText     = 'Windows never encrypts the drive by itself.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\BitLocker'; Name = 'PreventDeviceEncryption'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\BitLocker'; Name = 'PreventDeviceEncryption'; Value = 1 }
            )
        }
        @{
            Key         = 'win|compatAssistant'
            Group       = 'Advanced'
            Name        = 'Help for old programs'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Windows looks for problems with old programs.'
            Description = 'The Program Compatibility Assistant watches programs and offers a fix when an old one does not start well. You can still set the compatibility mode of a program yourself.'
            OnText      = 'Windows offers fixes for old programs.'
            OffText     = 'Windows does not watch your programs.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\PcaSvc'; Name = 'Start'; Value = 2 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisablePCA'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\PcaSvc'; Name = 'Start'; Value = 4; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisablePCA'; Value = 1 }
            )
        }
        @{
            Key         = 'win|sudo'
            Group       = 'Advanced'
            Name        = 'Sudo command'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Start a command as administrator from a normal terminal.'
            Description = 'Adds the command sudo, like on Linux and the Mac. Windows still asks you each time, and the command opens in a new window.'
            OnText      = 'You can use sudo in the terminal.'
            OffText     = 'Sudo is off.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Sudo'; Name = 'Enabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Sudo'; Name = 'Enabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|storeAppUpdates'
            Group       = 'Updates'
            Name        = 'Store app updates'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Apps from the Microsoft Store update by themselves.'
            Description = 'Only for apps from the Microsoft Store. Windows updates have their own setting.'
            OnText      = 'Store apps update by themselves.'
            OffText     = 'You update Store apps yourself.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsStore'; Name = 'AutoDownload'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\WindowsStore'; Name = 'AutoDownload'; Value = 2 }
            )
        }
        @{
            Key         = 'win|infectionReports'
            Group       = 'Data'
            Name        = 'Malware removal reports'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'The monthly malware removal tool reports what it finds.'
            Description = 'The tool comes with Windows Update and still cleans the PC when this is off. It only stops telling Microsoft about it.'
            OnText      = 'Results are sent to Microsoft.'
            OffText     = 'Results stay on this PC.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\MRT'; Name = 'DontReportInfectionInformation'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\MRT'; Name = 'DontReportInfectionInformation'; Value = 1 }
            )
        }
        @{
            Key         = 'win|beep'
            Group       = 'Sound'
            Name        = 'Old warning beep'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'The beep that old programs and the console make.'
            Description = 'Turns off the simple beep. Other sounds stay.'
            OnText      = 'Programs can beep.'
            OffText     = 'No beep.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Sound'; Name = 'Beep'; Type = 'String'; Value = 'yes' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Sound'; Name = 'Beep'; Type = 'String'; Value = 'no' }
            )
        }
        @{
            Key         = 'win|touchFeedback'
            Group       = 'Input'
            Name        = 'Touch circles'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Show a circle where you touch the screen.'
            Description = 'Only for touch screens.'
            OnText      = 'You see where you touch.'
            OffText     = 'No circles.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Cursors'; Name = 'ContactVisualization'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Cursors'; Name = 'GestureVisualization'; Value = 31 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Cursors'; Name = 'ContactVisualization'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Cursors'; Name = 'GestureVisualization'; Value = 0 }
            )
        }
        @{
            Key         = 'win|officeFiles'
            Group       = 'Explorer'
            Name        = 'Files from Office.com'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show online files on the Home page of File Explorer.'
            Description = 'These are files from your Microsoft account. The files themselves do not change.'
            OnText      = 'File Explorer shows online files.'
            OffText     = 'File Explorer shows only files on this PC.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowCloudFilesInQuickAccess'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowCloudFilesInQuickAccess'; Value = 0 }
            )
        }
        @{
            Key         = 'win|findMovedFiles'
            Group       = 'Explorer'
            Name        = 'Repair broken shortcuts'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Search the drive when a shortcut does not work.'
            Description = 'Windows searches for the moved file, which can take long. Without it, a broken shortcut tells you at once.'
            OnText      = 'Windows searches for the moved file.'
            OffText     = 'A broken shortcut fails at once.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'NoResolveSearch'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name = 'NoResolveSearch'; Value = 1 }
            )
        }
    )
}
