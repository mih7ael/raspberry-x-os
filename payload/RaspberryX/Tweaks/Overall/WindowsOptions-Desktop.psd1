@{
    Name          = 'Raspberry X Windows options: Desktop'
    Description   = 'Desktop, taskbar, File Explorer, windows and input. Same format as WindowsOptions.psd1, which holds the groups. Windows PowerShell cannot read very large data files, so the options are split.'

    Options       = @(
        # ---- More desktop icons (written only after the user changed them) ----
        @{
            Key         = 'win|iconUserFiles'
            Group       = 'Home'
            Name        = 'Your files on the desktop'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show this icon on the desktop.'
            Description = 'Shows or hides this system icon. Desktop icons must be on to see it.'
            OnText      = 'The icon is shown.'
            OffText     = 'The icon is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{59031A47-3F72-44A7-89C5-5595FE6B30EE}'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{59031A47-3F72-44A7-89C5-5595FE6B30EE}'; Value = 1 }
            )
        }
        @{
            Key         = 'win|iconNetwork'
            Group       = 'Home'
            Name        = 'Network on the desktop'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show this icon on the desktop.'
            Description = 'Shows or hides this system icon. Desktop icons must be on to see it.'
            OnText      = 'The icon is shown.'
            OffText     = 'The icon is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}'; Value = 1 }
            )
        }
        @{
            Key         = 'win|iconControlPanel'
            Group       = 'Home'
            Name        = 'Control Panel on the desktop'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show this icon on the desktop.'
            Description = 'Shows or hides this system icon. Desktop icons must be on to see it.'
            OnText      = 'The icon is shown.'
            OffText     = 'The icon is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}'; Value = 1 }
            )
        }

        # ---- More taskbar and Start options (written only after the user changed them) ----
        @{
            Key         = 'win|taskbarBadges'
            Group       = 'Taskbar'
            Name        = 'Badges on apps'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Show the number of unread messages on taskbar buttons.'
            Description = 'Sets TaskbarBadges in the Explorer settings of your account.'
            OnText      = 'Badges are shown.'
            OffText     = 'Badges are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarBadges'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarBadges'; Value = 0 }
            )
        }
        @{
            Key         = 'win|taskbarFlashing'
            Group       = 'Taskbar'
            Name        = 'Flashing apps'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Apps flash in the taskbar when they need you.'
            Description = 'Sets TaskbarFlashing in the Explorer settings of your account.'
            OnText      = 'Apps can flash.'
            OffText     = 'Apps do not flash.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarFlashing'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarFlashing'; Value = 0 }
            )
        }
        @{
            Key         = 'win|taskbarShowDesktop'
            Group       = 'Taskbar'
            Name        = 'Show desktop corner'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Click the far corner of the taskbar to show the desktop.'
            Description = 'Sets TaskbarSd in the Explorer settings of your account.'
            OnText      = 'The corner shows the desktop.'
            OffText     = 'The corner does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarSd'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarSd'; Value = 0 }
            )
        }
        @{
            Key         = 'win|taskbarPosition'
            Group       = 'Taskbar'
            Name        = 'Taskbar position'
            Kind        = 'Choice'
            Default     = 'bottom'
            Windows     = 'bottom'
            OnlyWhenSet = $true
            Short       = 'The side of the screen where the taskbar is.'
            Description = 'Sets TaskbarLocation in the Explorer settings of your account, as Settings does. Only newer versions of Windows 11 can move the taskbar. Older versions keep it at the bottom.'
            Choices     = @(
                @{ Value = 'bottom'; Label = 'Bottom'; Description = 'The taskbar is at the bottom.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarLocation'; Value = 3 }) }
                @{ Value = 'top'; Label = 'Top'; Description = 'The taskbar is at the top.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarLocation'; Value = 1 }) }
                @{ Value = 'left'; Label = 'Left'; Description = 'The taskbar is on the left side.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarLocation'; Value = 0 }) }
                @{ Value = 'right'; Label = 'Right'; Description = 'The taskbar is on the right side.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarLocation'; Value = 2 }) }
            )
        }
        @{
            Key         = 'win|taskbarSmallButtons'
            Group       = 'Taskbar'
            Name        = 'Small taskbar buttons'
            Kind        = 'Choice'
            Default     = 'full'
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Use smaller buttons in the taskbar.'
            Description = 'Sets IconSizePreference in the Explorer settings of your account.'
            Choices     = @(
                @{ Value = 'always'; Label = 'Always'; Description = 'Taskbar buttons are always small.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IconSizePreference'; Value = 0 }) }
                @{ Value = 'full'; Label = 'When full'; Description = 'Buttons get smaller when the taskbar is full.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IconSizePreference'; Value = 2 }) }
                @{ Value = 'never'; Label = 'Never'; Description = 'Buttons keep their normal size.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'IconSizePreference'; Value = 1 }) }
            )
        }
        @{
            Key         = 'win|trayClock'
            Group       = 'Taskbar'
            Name        = 'Time and date in the taskbar'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show the clock in the corner.'
            Description = 'Sets ShowSystrayDateTimeValueName in the Explorer settings of your account.'
            OnText      = 'The clock is shown.'
            OffText     = 'The clock is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSystrayDateTimeValueName'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSystrayDateTimeValueName'; Value = 0 }
            )
        }
        @{
            Key         = 'win|trayBell'
            Group       = 'Taskbar'
            Name        = 'Notification bell'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            Restart     = 'explorer'
            Short       = 'Show the bell next to the clock.'
            Description = 'Sets ShowNotificationIcon in the Explorer settings of your account. Without a value this Windows hides the bell.'
            OnText      = 'The bell is shown.'
            OffText     = 'The bell is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowNotificationIcon'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowNotificationIcon'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startRecentApps'
            Group       = 'Taskbar'
            Name        = 'New apps in Start'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show apps you installed a short time ago.'
            Description = 'Sets ShowRecentList for the Start menu.'
            OnText      = 'New apps are shown.'
            OffText     = 'New apps are not shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowRecentList'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowRecentList'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startMostUsed'
            Group       = 'Taskbar'
            Name        = 'Most used apps in Start'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show the apps you open most often.'
            Description = 'Sets ShowFrequentList for the Start menu.'
            OnText      = 'Most used apps are shown.'
            OffText     = 'Most used apps are not shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowFrequentList'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Start'; Name = 'ShowFrequentList'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startAccountNotices'
            Group       = 'Taskbar'
            Name        = 'Account messages in Start'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Microsoft account reminders on your picture. The profiles turn this off.'
            Description = 'Sets Start_AccountNotifications in the Explorer settings of your account.'
            OnText      = 'Account messages are shown.'
            OffText     = 'Account messages are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_AccountNotifications'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_AccountNotifications'; Value = 0 }
            )
        }

        # ---- More File Explorer options (written only after the user changed them) ----
        @{
            Key         = 'win|superHidden'
            Group       = 'Explorer'
            Name        = 'Protected system files'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show files that Windows hides to protect them. Do not delete them.'
            Description = 'Sets ShowSuperHidden in the Explorer settings of your account.'
            OnText      = 'Protected files are shown.'
            OffText     = 'Protected files are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSuperHidden'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSuperHidden'; Value = 0 }
            )
        }
        @{
            Key         = 'win|navAllFolders'
            Group       = 'Explorer'
            Name        = 'All folders in the side list'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show every folder in the navigation pane.'
            Description = 'Sets NavPaneShowAllFolders in the Explorer settings of your account.'
            OnText      = 'All folders are listed.'
            OffText     = 'Only the main places are listed.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'NavPaneShowAllFolders'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'NavPaneShowAllFolders'; Value = 0 }
            )
        }
        @{
            Key         = 'win|navExpand'
            Group       = 'Explorer'
            Name        = 'Side list follows the open folder'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Open the tree on the left up to the current folder.'
            Description = 'Sets NavPaneExpandToCurrentFolder in the Explorer settings of your account.'
            OnText      = 'The list follows.'
            OffText     = 'The list stays as it is.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'NavPaneExpandToCurrentFolder'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'NavPaneExpandToCurrentFolder'; Value = 0 }
            )
        }
        @{
            Key         = 'win|statusBar'
            Group       = 'Explorer'
            Name        = 'Status bar'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Item count and size at the bottom of the window.'
            Description = 'Sets ShowStatusBar in the Explorer settings of your account.'
            OnText      = 'The status bar is shown.'
            OffText     = 'The status bar is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowStatusBar'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowStatusBar'; Value = 0 }
            )
        }
        @{
            Key         = 'win|explorerAds'
            Group       = 'Explorer'
            Name        = 'Tips and offers in File Explorer'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Messages from OneDrive and Microsoft. The profiles turn this off.'
            Description = 'Sets ShowSyncProviderNotifications in the Explorer settings of your account.'
            OnText      = 'Offers are shown.'
            OffText     = 'Offers are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSyncProviderNotifications'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSyncProviderNotifications'; Value = 0 }
            )
        }
        @{
            Key         = 'win|separateProcess'
            Group       = 'Explorer'
            Name        = 'Own process for folder windows'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'A folder that crashes does not take the taskbar with it. Uses more memory.'
            Description = 'Sets SeparateProcess in the Explorer settings of your account.'
            OnText      = 'Folder windows run in their own process.'
            OffText     = 'Folder windows share one process.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'SeparateProcess'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'SeparateProcess'; Value = 0 }
            )
        }

        # ---- Windows and multitasking (written only after the user changed them) ----
        @{
            Key         = 'win|snap'
            Group       = 'Multitasking'
            Name        = 'Snap windows'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Drag a window to an edge to resize it.'
            Description = 'Sets WindowArrangementActive for your account.'
            OnText      = 'Windows snap to the edges.'
            OffText     = 'Windows do not snap.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WindowArrangementActive'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WindowArrangementActive'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Key         = 'win|snapFlyout'
            Group       = 'Multitasking'
            Name        = 'Layouts on the maximize button'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Show window layouts when you point at the maximize button.'
            Description = 'Sets EnableSnapAssistFlyout in the Explorer settings of your account.'
            OnText      = 'Layouts are shown.'
            OffText     = 'Layouts are not shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'EnableSnapAssistFlyout'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'EnableSnapAssistFlyout'; Value = 0 }
            )
        }
        @{
            Key         = 'win|snapBar'
            Group       = 'Multitasking'
            Name        = 'Layouts at the top of the screen'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Show window layouts when you drag a window to the top.'
            Description = 'Sets EnableSnapBar in the Explorer settings of your account.'
            OnText      = 'Layouts are shown.'
            OffText     = 'Layouts are not shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'EnableSnapBar'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'EnableSnapBar'; Value = 0 }
            )
        }
        @{
            Key         = 'win|snapSuggest'
            Group       = 'Multitasking'
            Name        = 'Suggest a window for the free side'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'After you snap a window, Windows shows what fits next to it.'
            Description = 'Sets SnapAssist in the Explorer settings of your account.'
            OnText      = 'Windows are suggested.'
            OffText     = 'Nothing is suggested.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'SnapAssist'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'SnapAssist'; Value = 0 }
            )
        }
        @{
            Key         = 'win|snapGroups'
            Group       = 'Multitasking'
            Name        = 'Snap groups'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'explorer'
            Short       = 'Show snapped windows as a group in the taskbar and Alt+Tab.'
            Description = 'Sets EnableTaskGroups in the Explorer settings of your account.'
            OnText      = 'Groups are shown.'
            OffText     = 'Groups are not shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'EnableTaskGroups'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'EnableTaskGroups'; Value = 0 }
            )
        }
        @{
            Key         = 'win|altTabTabs'
            Group       = 'Multitasking'
            Name        = 'Browser tabs in Alt+Tab'
            Kind        = 'Choice'
            Default     = 'none'
            Restart     = 'explorer'
            Short       = 'Show Edge tabs next to your windows.'
            Description = 'Sets MultiTaskingAltTabFilter in the Explorer settings of your account.'
            Choices     = @(
                @{ Value = 'none'; Label = 'None'; Description = 'Only windows.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'MultiTaskingAltTabFilter'; Value = 3 }) }
                @{ Value = 'three'; Label = '3 tabs'; Description = 'The 3 latest tabs.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'MultiTaskingAltTabFilter'; Value = 2 }) }
                @{ Value = 'five'; Label = '5 tabs'; Description = 'The 5 latest tabs.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'MultiTaskingAltTabFilter'; Value = 1 }) }
                @{ Value = 'all'; Label = '20 tabs'; Description = 'The 20 latest tabs.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'MultiTaskingAltTabFilter'; Value = 0 }) }
            )
        }
        @{
            Key         = 'win|shake'
            Group       = 'Multitasking'
            Name        = 'Shake to minimize'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Shake a title bar to minimize every other window.'
            Description = 'Sets DisallowShaking in the Explorer settings of your account.'
            OnText      = 'Shaking minimizes the other windows.'
            OffText     = 'Shaking does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'DisallowShaking'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'DisallowShaking'; Value = 1 }
            )
        }
        @{
            Key         = 'win|desktopTaskbar'
            Group       = 'Multitasking'
            Name        = 'Taskbar apps with virtual desktops'
            Kind        = 'Choice'
            Default     = 'current'
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Which open windows the taskbar shows.'
            Description = 'Sets VirtualDesktopTaskbarFilter in the Explorer settings of your account.'
            Choices     = @(
                @{ Value = 'current'; Label = 'This desktop'; Description = 'Only windows of the desktop you are using.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'VirtualDesktopTaskbarFilter'; Value = 1 }) }
                @{ Value = 'all'; Label = 'All desktops'; Description = 'Windows of every desktop.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'VirtualDesktopTaskbarFilter'; Value = 0 }) }
            )
        }
        @{
            Key         = 'win|dragContents'
            Group       = 'Multitasking'
            Name        = 'Show windows while dragging'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Off shows only a frame. Can help on slow PCs.'
            Description = 'Sets DragFullWindows for your account.'
            OnText      = 'The whole window moves.'
            OffText     = 'Only a frame moves.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'DragFullWindows'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'DragFullWindows'; Type = 'String'; Value = '0' }
            )
        }

        # ---- More mouse and keyboard options (written only after the user changed them) ----
        @{
            Key         = 'win|keyboardSpeed'
            Group       = 'Input'
            Name        = 'Key repeat speed'
            Kind        = 'Choice'
            Default     = 'fast'
            OnlyWhenSet = $true
            Short       = 'How fast a held key repeats.'
            Description = 'Sets KeyboardSpeed for your account.'
            Choices     = @(
                @{ Value = 'slow'; Label = 'Slow'; Description = 'Speed 8 of 31.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardSpeed'; Type = 'String'; Value = '8' }) }
                @{ Value = 'medium'; Label = 'Medium'; Description = 'Speed 20 of 31.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardSpeed'; Type = 'String'; Value = '20' }) }
                @{ Value = 'fast'; Label = 'Fast'; Description = 'Speed 31 of 31, the Windows default.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardSpeed'; Type = 'String'; Value = '31' }) }
            )
        }
        @{
            Key         = 'win|numLock'
            Group       = 'Input'
            Name        = 'Num Lock at sign-in'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Turn Num Lock on when you sign in.'
            Description = 'Sets InitialKeyboardIndicators for your account.'
            OnText      = 'Num Lock starts on.'
            OffText     = 'Num Lock starts off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'InitialKeyboardIndicators'; Type = 'String'; Value = '2' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'InitialKeyboardIndicators'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Key         = 'win|doubleClick'
            Group       = 'Input'
            Name        = 'Double-click speed'
            Kind        = 'Choice'
            Default     = 'normal'
            OnlyWhenSet = $true
            Short       = 'How much time you have for the second click.'
            Description = 'Sets DoubleClickSpeed for your account.'
            Choices     = @(
                @{ Value = 'slow'; Label = 'Slow'; Description = '800 milliseconds.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'DoubleClickSpeed'; Type = 'String'; Value = '800' }) }
                @{ Value = 'normal'; Label = 'Normal'; Description = '500 milliseconds, the Windows default.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'DoubleClickSpeed'; Type = 'String'; Value = '500' }) }
                @{ Value = 'fast'; Label = 'Fast'; Description = '300 milliseconds.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'DoubleClickSpeed'; Type = 'String'; Value = '300' }) }
            )
        }
        @{
            Key         = 'win|mouseTrails'
            Group       = 'Input'
            Name        = 'Pointer trails'
            Kind        = 'Choice'
            Default     = 'off'
            OnlyWhenSet = $true
            Short       = 'A trail behind the pointer.'
            Description = 'Sets MouseTrails for your account.'
            Choices     = @(
                @{ Value = 'off'; Label = 'Off'; Description = 'No trail.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseTrails'; Type = 'String'; Value = '0' }) }
                @{ Value = 'short'; Label = 'Short'; Description = 'A short trail.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseTrails'; Type = 'String'; Value = '3' }) }
                @{ Value = 'long'; Label = 'Long'; Description = 'A long trail.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseTrails'; Type = 'String'; Value = '7' }) }
            )
        }
        @{
            Key         = 'win|snapDefault'
            Group       = 'Input'
            Name        = 'Move pointer to the default button'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'The pointer jumps to the main button of a new dialog.'
            Description = 'Sets SnapToDefaultButton for your account.'
            OnText      = 'The pointer jumps to the button.'
            OffText     = 'The pointer stays where it is.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'SnapToDefaultButton'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'SnapToDefaultButton'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Key         = 'win|autocorrect'
            Group       = 'Input'
            Name        = 'Correct misspelled words'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Fix typing mistakes in apps that support it.'
            Description = 'Sets EnableAutocorrection for your account.'
            OnText      = 'Words are corrected.'
            OffText     = 'Words stay as typed.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableAutocorrection'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableAutocorrection'; Value = 0 }
            )
        }
        @{
            Key         = 'win|spellcheck'
            Group       = 'Input'
            Name        = 'Highlight misspelled words'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Underline typing mistakes in apps that support it.'
            Description = 'Sets EnableSpellchecking for your account.'
            OnText      = 'Mistakes are underlined.'
            OffText     = 'Mistakes are not marked.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableSpellchecking'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\TabletTip\1.7'; Name = 'EnableSpellchecking'; Value = 0 }
            )
        }
        @{
            Key         = 'win|textSuggestions'
            Group       = 'Input'
            Name        = 'Text suggestions while typing'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Suggest words when you use a normal keyboard.'
            Description = 'Sets EnableHwkbTextPrediction for your account.'
            OnText      = 'Words are suggested.'
            OffText     = 'No suggestions.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Input\Settings'; Name = 'EnableHwkbTextPrediction'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Input\Settings'; Name = 'EnableHwkbTextPrediction'; Value = 0 }
            )
        }
    )
}
