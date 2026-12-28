@{
    SchemaVersion = 1
    Name          = 'Raspberry X Windows options'
    Description   = 'Windows settings that the Raspberry X app can change without opening the Windows Settings app. A change in the app is applied at once and saved in Config\options.json. Options with OnlyWhenSet are written only after the user changed them; the others are also written with every profile apply.'

    Groups        = @(
        @{ Key = 'Home';          Name = 'Home screen';        Description = 'Wallpaper and desktop icons.' }
        @{ Key = 'Appearance';    Name = 'Appearance';         Description = 'Theme, colors, transparency and animations.' }
        @{ Key = 'Taskbar';       Name = 'Taskbar & Start';    Description = 'Taskbar buttons, clock, search and the Start menu.' }
        @{ Key = 'Explorer';      Name = 'File Explorer';      Description = 'How files and folders are shown.' }
        @{ Key = 'Input';         Name = 'Mouse & keyboard';   Description = 'Pointer, scrolling and typing.' }
        @{ Key = 'Gaming';        Name = 'Gaming';             Description = 'Game Mode and Xbox Game Bar recording.' }
        @{ Key = 'Notifications'; Name = 'Notifications';      Description = 'Banners, sounds and the lock screen.' }
        @{ Key = 'Region';        Name = 'Time & region';      Description = 'Clock format and the first day of the week.' }
        @{ Key = 'Multitasking';  Name = 'Windows & multitasking'; Description = 'Snapping, Alt+Tab and virtual desktops.' }
        @{ Key = 'Accessibility'; Name = 'Accessibility';      Description = 'Text size, scrollbars and keyboard help.' }
        @{ Key = 'Permissions';   Name = 'App permissions';    Description = 'What apps can read and use.' }
        @{ Key = 'Power';         Name = 'Startup';            Description = 'How Windows shuts down and starts.' }
        @{ Key = 'Sound';         Name = 'Sound behavior';     Description = 'Startup sound and call volume.' }
        @{ Key = 'Storage';       Name = 'Storage';            Description = 'Automatic cleanup.' }
        @{ Key = 'Data';          Name = 'Data & sharing';     Description = 'What this PC sends and shares.' }
        @{ Key = 'Protection';    Name = 'Protection';         Description = 'Defender and other protection of Windows.' }
        @{ Key = 'Updates';       Name = 'Update settings';    Description = 'Drivers, restarts and new features.' }
        @{ Key = 'Performance';   Name = 'Performance';        Description = 'What runs in the background and what apps may use.' }
        @{ Key = 'Menu';          Name = 'Right-click menu';   Description = 'Entries for files and folders.' }
        @{ Key = 'Wifi';          Name = 'Wi-Fi';              Description = 'Turn Wi-Fi off completely.' }
        @{ Key = 'Bluetooth';     Name = 'Bluetooth';          Description = 'Turn Bluetooth off completely.' }
        @{ Key = 'Network';       Name = 'Network';            Description = 'Other devices, shared folders and addresses.' }
        @{ Key = 'Advanced';      Name = 'Advanced';           Description = 'For users who know what they change.' }
    )

    Options       = @(
        # ---- Home screen ----
        @{
            Key         = 'win|background'
            Group       = 'Home'
            Name        = 'Wallpaper'
            Kind        = 'Choice'
            Default     = 'raspberry'
            Short       = 'The picture behind your desktop.'
            Description = 'Raspberry X wallpaper copies the Raspberry X picture to C:\Users\Public\Pictures\RaspberryX and uses it on the desktop. Plain black removes the picture and uses a solid black background. My picture uses an image file from this PC. Keep current leaves the wallpaper as it is.'
            Choices     = @(
                @{ Value = 'raspberry'; Label = 'Raspberry X wallpaper'; Description = 'Copies the Raspberry X wallpaper to C:\Users\Public\Pictures\RaspberryX and sets it to Fill on the desktop.' }
                @{ Value = 'black';     Label = 'Plain black';           Description = 'Removes the wallpaper picture and sets a solid black desktop background.' }
                @{ Value = 'custom';    Label = 'My picture';            Description = 'Uses an image file from this PC. The path is saved as win|backgroundPath.' }
                @{ Value = 'keep';      Label = 'Keep current';          Description = 'Does not change the wallpaper when you apply.' }
            )
        }
        @{
            Key         = 'win|showDesktopIcons'
            Group       = 'Home'
            Name        = 'Desktop icons'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            Short       = 'Show files, folders and shortcuts on the desktop.'
            Description = 'Windows stores this as HideIcons under the current user Explorer settings. Turning it off only hides the icons. The files stay in the Desktop folder.'
            OnText      = 'Desktop icons are shown.'
            OffText     = 'Desktop icons stay hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideIcons'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideIcons'; Value = 1 }
            )
        }

        # ---- Appearance ----
        @{
            Key         = 'win|darkMode'
            Group       = 'Appearance'
            Name        = 'Dark mode'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $false
            Short       = 'Use the dark theme in Windows and apps. Off uses light mode.'
            Description = 'Sets the Windows app theme and the Windows system theme. Dark mode uses the dark taskbar, Start menu, Settings and app windows that follow the Windows theme. Turn it off for light mode. Some apps keep their own theme and do not follow this setting.'
            OnText      = 'Windows and apps use the dark theme.'
            OffText     = 'Windows and apps use the light theme.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'AppsUseLightTheme'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'SystemUsesLightTheme'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'AppsUseLightTheme'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'SystemUsesLightTheme'; Value = 1 }
            )
        }
        @{
            Key         = 'win|transparency'
            Group       = 'Appearance'
            Name        = 'Transparency effects'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Adds acrylic blur to Start, the taskbar and windows. Off saves GPU work.'
            Description = 'Turns the Windows acrylic and transparency effects on or off. The safe baseline turns them off because blur costs GPU time on every redraw, which matters most on low-end PCs and integrated graphics. Turn it on if you like the frosted glass look; turn it off for the best frame rate in windowed games.'
            OnText      = 'Transparency effects are on.'
            OffText     = 'Transparency effects are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Value = 0 }
            )
        }
        @{
            Key         = 'win|animations'
            Group       = 'Appearance'
            Name        = 'Window animations'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Animate windows when they open, close and minimize. Off feels faster.'
            Description = 'Controls the visual effects setting and window minimize/maximize animations. The safe baseline selects Best performance and turns animations off, so windows and menus open without delay. Turn this on for the smoother Best appearance look. Games are not affected while they are fullscreen.'
            OnText      = 'Window animations and visual effects are on.'
            OffText     = 'Window animations are off (Best performance).'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name = 'VisualFXSetting'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name = 'VisualFXSetting'; Value = 2 }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Key         = 'win|fontSmoothing'
            Group       = 'Appearance'
            Name        = 'Smooth text'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Soft edges on letters. Off shows hard edges.'
            Description = 'Controls Smooth edges of screen fonts in the performance options of Windows. Off is part of the full performance look: Windows draws letters without soft edges, so small text looks sharper but jagged. Turn it on when text is hard to read. Programs show the change after they are opened again.'
            OnText      = 'Letters have soft edges (ClearType).'
            OffText     = 'Letters have hard edges.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'FontSmoothing'; Type = 'String'; Value = '2' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'FontSmoothing'; Type = 'String'; Value = '0' }
            )
        }

        # ---- Gaming ----
        @{
            Key         = 'win|windowedGames'
            Group       = 'Gaming'
            Name        = 'Optimizations for windowed games'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $false
            Short       = 'Less input lag in windowed and borderless games.'
            Description = 'Lets Windows show older DirectX 10 and 11 games in windowed and borderless mode with the newer flip model. Also needed for Auto HDR. Same switch as in the graphics settings of Windows. Restart the game after a change.'
            OnText      = 'Windowed games can have less input lag.'
            OffText     = 'Windowed games are shown the old way.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\DirectX\UserGpuPreferences'; Name = 'DirectXUserGlobalSettings'; Type = 'String'; Part = 'SwapEffectUpgradeEnable'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\DirectX\UserGpuPreferences'; Name = 'DirectXUserGlobalSettings'; Type = 'String'; Part = 'SwapEffectUpgradeEnable'; Value = '0' }
            )
        }
        @{
            Key         = 'win|gameMode'
            Group       = 'Gaming'
            Name        = 'Game Mode'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            Short       = 'Stops Windows background work while you play. Keep it on for best game performance.'
            Description = 'Enables Windows Game Mode. While a game is running, Windows pauses several background jobs such as driver updates, telemetry and some notifications so the game keeps more CPU and GPU time. It does not disable Windows Security, Windows Update downloads you started, or Xbox services. The safe baseline keeps it on; turn it off only if a game or capture tool has a problem with it.'
            OnText      = 'Game Mode is on.'
            OffText     = 'Game Mode is off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Value = 0 }
            )
        }
        @{
            Key         = 'win|gameBar'
            Group       = 'Gaming'
            Name        = 'Xbox Game Bar recording'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Background recording and Game Bar capture. Off saves CPU and disk work while playing.'
            Description = 'Controls Windows Game DVR background recording and Game Bar capture. Off (the safe baseline) stops the background recording buffer, which uses CPU, GPU and disk while you play. Turn it on if you want to record clips with Xbox Game Bar. Xbox sign-in and Xbox services stay on either way, so Minecraft and other Xbox games keep working.'
            OnText      = 'Game DVR background recording and Game Bar capture are allowed.'
            OffText     = 'Game DVR background recording and Game Bar capture are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'HistoricalCaptureEnabled'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_Enabled'; Value = 1 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'HistoricalCaptureEnabled'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'System\GameConfigStore'; Name = 'GameDVR_Enabled'; Value = 0 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Value = 0 }
            )
        }

        # ---- Taskbar & Start ----
        @{
            Key         = 'win|taskbarWidgets'
            Group       = 'Taskbar'
            Name        = 'Widgets on taskbar'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Show the Widgets button on the taskbar. Off keeps the taskbar clean and stops widgets loading.'
            Description = 'Turns Widgets on or off with the Allow Widgets policy of Windows. Off keeps the taskbar clean and stops the widgets panel from loading news and feeds in the background, which saves memory and network use. The profiles of Raspberry X also remove the Widgets app. To use Widgets again, turn this on and install Windows Web Experience Pack from the Microsoft Store.'
            Restart     = 'explorer'
            OnText      = 'Widgets are allowed. The button shows when the Widgets app is installed.'
            OffText     = 'The Widgets button is hidden.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Value = 0 }
            )
        }
        @{
            Key         = 'win|taskbarSearch'
            Group       = 'Taskbar'
            Name        = 'Search on taskbar'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            Short       = 'Show the small search icon on the taskbar.'
            Description = 'Sets the Windows 11 taskbar search mode. On shows only the search icon, not the wide box. Off hides it. This does not change the search itself.'
            OnText      = 'The search icon is shown.'
            OffText     = 'The search icon is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'SearchboxTaskbarMode'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'SearchboxTaskbarMode'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startRecommendations'
            Group       = 'Taskbar'
            Name        = 'Start menu recommendations'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Show recent apps and tips in Start. Off stops Start loading recommendations.'
            Description = 'Controls the Start menu recommendations area. Off (the safe baseline) removes the recent tips, promoted apps and recommendations that load in the background. Turn it on if you like seeing recent files and apps suggested in Start. The pins and the app list in Start are not affected.'
            OnText      = 'Start menu recommendations are shown.'
            OffText     = 'Start menu recommendations are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_IrisRecommendations'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_IrisRecommendations'; Value = 0 }
            )
        }
        @{
            Key         = 'win|taskbarAlignment'
            Group       = 'Taskbar'
            Name        = 'Center taskbar icons'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            Short       = 'Keep the taskbar icons in the center. Off aligns them to the left like older Windows.'
            Description = 'Sets the Windows 11 taskbar alignment. On keeps the centered taskbar icons (the Windows 11 default). Off moves the Start button and app icons to the left edge. This only changes the taskbar layout; the taskbar pins and the Start menu stay the same. Sign out and sign in again, or restart Explorer, if the taskbar does not move at once.'
            OnText      = 'Taskbar icons are centered.'
            OffText     = 'Taskbar icons are aligned to the left.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAl'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAl'; Value = 0 }
            )
        }

        # ---- File Explorer ----
        @{
            Key         = 'win|fileExtensions'
            Group       = 'Explorer'
            Name        = 'Show file extensions'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $false
            Short       = 'Show .exe, .txt and other file endings in File Explorer.'
            Description = 'Shows file name extensions in File Explorer. On is safer and clearer because you can see the real ending of every file (for example setup.exe instead of setup). Off hides extensions the Windows default way. This only changes what Explorer shows; it does not rename files.'
            OnText      = 'File name extensions are shown.'
            OffText     = 'File name extensions are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Value = 1 }
            )
        }
        @{
            Key         = 'win|hiddenFiles'
            Group       = 'Explorer'
            Name        = 'Show hidden files'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            Short       = 'Show hidden files and protected system files in File Explorer.'
            Description = 'Controls hidden files in File Explorer. Off hides hidden files and protected operating system files (the safer Windows default). On shows hidden files and protected system files too. Turn it on only when you need to find a hidden folder, then turn it off again so you do not change system files by mistake.'
            OnText      = 'Hidden files and protected system files are shown.'
            OffText     = 'Hidden files and protected system files are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Hidden'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSuperHidden'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Hidden'; Value = 2 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSuperHidden'; Value = 0 }
            )
        }
        @{
            Key         = 'win|autoplay'
            Group       = 'Explorer'
            Name        = 'AutoPlay'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Open AutoPlay prompts when you connect a drive or memory card. Off keeps it quiet.'
            Description = 'Controls the AutoPlay prompt that Windows shows when you connect a USB drive, phone, memory card or optical disc. Off turns AutoPlay prompts off, which is cleaner and avoids surprise pop-ups from unknown devices. On lets Windows ask what to do each time, for example open File Explorer or a photo app. This does not disable USB drives or change how devices install.'
            OnText      = 'AutoPlay prompts are shown for drives and devices.'
            OffText     = 'AutoPlay prompts are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; Name = 'DisableAutoplay'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; Name = 'DisableAutoplay'; Value = 1 }
            )
        }

        # ---- System & privacy ----
        @{
            Key         = 'win|clipboardHistory'
            Group       = 'Data'
            Name        = 'Clipboard history'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            Short       = 'Keep a local history of copied text and images (Windows key + V).'
            Description = 'Turns on local clipboard history so you can paste earlier copied text and images with Windows key + V. The history stays on this PC; cloud sync is not turned on here. Off (the safe baseline) keeps only the last copied item. Turn it on if you copy and paste often.'
            OnText      = 'Clipboard history is on for this PC.'
            OffText     = 'Clipboard history is off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Clipboard'; Name = 'EnableClipboardHistory'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Clipboard'; Name = 'EnableClipboardHistory'; Value = 0 }
            )
        }
        @{
            Key         = 'win|showSeconds'
            Group       = 'Taskbar'
            Name        = 'Clock seconds'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            Short       = 'Show seconds on the taskbar clock.'
            Description = 'Shows seconds in the clock on the taskbar. Off keeps the usual hours and minutes display and saves a small amount of redraw work. On is useful for timing tasks and tests. This only changes the clock display; it does not change the time zone or time sync.'
            OnText      = 'The taskbar clock shows seconds.'
            OffText     = 'The taskbar clock shows hours and minutes.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSecondsInSystemClock'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSecondsInSystemClock'; Value = 0 }
            )
        }
        @{
            Key         = 'win|notifications'
            Group       = 'Notifications'
            Name        = 'Notification banners'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Show app notification banners and sounds. Off keeps notifications quiet.'
            Description = 'Controls the global Windows notification banners and notification sounds for apps. Off turns banner pop-ups and their sounds off so apps cannot interrupt games, videos or full-screen work. The apps and their own settings stay installed, and the Action Center / notification center can still be opened. Turn it on if you want app banners again. This does not change Windows Security warnings or Windows Update.'
            OnText      = 'App notification banners and sounds are shown.'
            OffText     = 'App notification banners and sounds are off.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\PushNotifications'; Name = 'ToastEnabled'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_TOASTS_ENABLED'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\PushNotifications'; Name = 'ToastEnabled'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_TOASTS_ENABLED'; Value = 0 }
            )
        }
        @{
            Key         = 'win|mouseAcceleration'
            Group       = 'Input'
            Name        = 'Enhance pointer precision'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Turn on Windows mouse acceleration. Off gives the same aim at every speed in games.'
            Description = 'Controls the Windows mouse acceleration setting, called Enhance pointer precision in Mouse settings. Off keeps the pointer movement linear, which most players prefer for consistent aim in games. On turns the acceleration curves on for desktop use. This does not change the mouse pointer speed slider, the mouse buttons, the scroll wheel or any game setting. Sign out and sign in again if the change does not apply at once.'
            OnText      = 'Mouse acceleration (Enhance pointer precision) is on.'
            OffText     = 'Mouse acceleration is off; pointer movement is linear.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSpeed'; Type = 'String'; Value = '1' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseThreshold1'; Type = 'String'; Value = '6' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseThreshold2'; Type = 'String'; Value = '10' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSpeed'; Type = 'String'; Value = '0' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseThreshold1'; Type = 'String'; Value = '0' }
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseThreshold2'; Type = 'String'; Value = '0' }
            )
        }

        # ---- Home screen (written only after the user changed them) ----
        @{
            Key         = 'win|backgroundFit'
            Group       = 'Home'
            Name        = 'Wallpaper fit'
            Kind        = 'Choice'
            Default     = 'fill'
            OnlyWhenSet = $true
            Short       = 'How the picture fills the screen.'
            Description = 'Sets WallpaperStyle for the current user. Fill covers the whole screen and is the best choice for most pictures.'
            Choices     = @(
                @{ Value = 'fill'; Label = 'Fill'; Description = 'Covers the screen and cuts off what does not fit.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WallpaperStyle'; Type = 'String'; Value = '10' }; @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'TileWallpaper'; Type = 'String'; Value = '0' }) }
                @{ Value = 'fit'; Label = 'Fit'; Description = 'Shows the whole picture with borders.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WallpaperStyle'; Type = 'String'; Value = '6' }; @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'TileWallpaper'; Type = 'String'; Value = '0' }) }
                @{ Value = 'stretch'; Label = 'Stretch'; Description = 'Stretches the picture to the screen shape.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WallpaperStyle'; Type = 'String'; Value = '2' }; @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'TileWallpaper'; Type = 'String'; Value = '0' }) }
                @{ Value = 'center'; Label = 'Center'; Description = 'Shows the picture at its own size.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WallpaperStyle'; Type = 'String'; Value = '0' }; @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'TileWallpaper'; Type = 'String'; Value = '0' }) }
                @{ Value = 'span'; Label = 'Span'; Description = 'One picture across all monitors.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WallpaperStyle'; Type = 'String'; Value = '22' }; @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'TileWallpaper'; Type = 'String'; Value = '0' }) }
            )
        }
        @{
            Key         = 'win|iconRecycleBin'
            Group       = 'Home'
            Name        = 'Recycle Bin on the desktop'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Show this icon on the desktop.'
            Description = 'Shows or hides this system icon. Desktop icons must be on to see it.'
            OnText      = 'The icon is shown.'
            OffText     = 'The icon is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{645FF040-5081-101B-9F08-00AA002F954E}'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{645FF040-5081-101B-9F08-00AA002F954E}'; Value = 1 }
            )
        }
        @{
            Key         = 'win|iconThisPC'
            Group       = 'Home'
            Name        = 'This PC on the desktop'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show this icon on the desktop.'
            Description = 'Shows or hides this system icon. Desktop icons must be on to see it.'
            OnText      = 'The icon is shown.'
            OffText     = 'The icon is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{20D04FE0-3AEA-1069-A2D8-08002B30309D}'; Value = 0 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Name = '{20D04FE0-3AEA-1069-A2D8-08002B30309D}'; Value = 1 }
            )
        }

        # ---- Appearance (written only after the user changed them) ----
        @{
            Key         = 'win|accentFromWallpaper'
            Group       = 'Appearance'
            Name        = 'Accent color from wallpaper'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'signout'
            Short       = 'Windows picks an accent color that matches your wallpaper.'
            Description = 'Sets AutoColorization. With the Raspberry X wallpaper Windows usually picks a red accent. Windows updates the color when the wallpaper changes or after you sign in again.'
            OnText      = 'Windows picks the accent color from the wallpaper.'
            OffText     = 'The accent color you chose stays.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'AutoColorization'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'AutoColorization'; Value = 0 }
            )
        }
        @{
            Key         = 'win|accentTaskbar'
            Group       = 'Appearance'
            Name        = 'Accent color on Start and taskbar'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Color Start and the taskbar with your accent color.'
            Description = 'Works only in dark mode. This is the same switch as in Windows personalization settings.'
            OnText      = 'Start and the taskbar use the accent color.'
            OffText     = 'Start and the taskbar use the normal theme color.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'ColorPrevalence'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'ColorPrevalence'; Value = 0 }
            )
        }
        @{
            Key         = 'win|accentTitleBars'
            Group       = 'Appearance'
            Name        = 'Accent color on title bars'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Color window title bars and borders with your accent color.'
            Description = 'Applies to windows that use the standard Windows title bar.'
            OnText      = 'Title bars use the accent color.'
            OffText     = 'Title bars use the normal theme color.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\DWM'; Name = 'ColorPrevalence'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\DWM'; Name = 'ColorPrevalence'; Value = 0 }
            )
        }

        # ---- Taskbar & Start (written only after the user changed them) ----
        @{
            Key         = 'win|taskView'
            Group       = 'Taskbar'
            Name        = 'Task view button'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Show the Task view button on the taskbar.'
            Description = 'Task view shows open windows and virtual desktops. Windows key + Tab keeps working when the button is hidden.'
            OnText      = 'The Task view button is shown.'
            OffText     = 'The Task view button is hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowTaskViewButton'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowTaskViewButton'; Value = 0 }
            )
        }
        @{
            Key         = 'win|taskbarCombine'
            Group       = 'Taskbar'
            Name        = 'Combine taskbar buttons'
            Kind        = 'Choice'
            Default     = 'always'
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Group windows of one app, or show each window with its name.'
            Description = 'Sets TaskbarGlomLevel for the main taskbar.'
            Choices     = @(
                @{ Value = 'always'; Label = 'Always'; Description = 'One button for each app.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarGlomLevel'; Value = 0 }) }
                @{ Value = 'full'; Label = 'When full'; Description = 'Shows labels until the taskbar is full.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarGlomLevel'; Value = 1 }) }
                @{ Value = 'never'; Label = 'Never'; Description = 'Every window keeps its own button with a label.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarGlomLevel'; Value = 2 }) }
            )
        }
        @{
            Key         = 'win|taskbarAllMonitors'
            Group       = 'Taskbar'
            Name        = 'Taskbar on all monitors'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Show the taskbar on every monitor, not only the main one.'
            Description = 'Sets MMTaskbarEnabled for the current user.'
            OnText      = 'Every monitor has a taskbar.'
            OffText     = 'Only the main monitor has a taskbar.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'MMTaskbarEnabled'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'MMTaskbarEnabled'; Value = 0 }
            )
        }
        @{
            Key         = 'win|endTask'
            Group       = 'Taskbar'
            Name        = 'End task on right-click'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Close a frozen app by right-clicking its taskbar button.'
            Description = 'Adds End task to the taskbar menu. The Raspberry X baseline also turns this on.'
            OnText      = 'End task is shown in the taskbar menu.'
            OffText     = 'End task is not shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name = 'TaskbarEndTask'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name = 'TaskbarEndTask'; Value = 0 }
            )
        }
        @{
            Key         = 'win|startLayout'
            Group       = 'Taskbar'
            Name        = 'Start menu layout'
            Kind        = 'Choice'
            Default     = 'default'
            OnlyWhenSet = $true
            Short       = 'Give more room to pinned apps or to recommendations.'
            Description = 'Sets Start_Layout for the current user.'
            Choices     = @(
                @{ Value = 'default'; Label = 'Default'; Description = 'Equal room for both.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_Layout'; Value = 0 }) }
                @{ Value = 'pins'; Label = 'More pins'; Description = 'More room for pinned apps.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_Layout'; Value = 1 }) }
                @{ Value = 'recommendations'; Label = 'More recommendations'; Description = 'More room for recent files and apps.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_Layout'; Value = 2 }) }
            )
        }
        @{
            Key         = 'win|trackPrograms'
            Group       = 'Taskbar'
            Name        = 'Remember opened apps'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let Start remember which apps you open most.'
            Description = 'Sets Start_TrackProgs. The Raspberry X baseline turns app tracking off for privacy.'
            OnText      = 'Start can show your most used apps.'
            OffText     = 'Start does not track opened apps.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Value = 0 }
            )
        }

        # ---- File Explorer (written only after the user changed them) ----
        @{
            Key         = 'win|explorerOpenTo'
            Group       = 'Explorer'
            Name        = 'Open File Explorer to'
            Kind        = 'Choice'
            Default     = 'thispc'
            Short       = 'The first page of a new File Explorer window.'
            Description = 'Sets LaunchTo for the current user.'
            Choices     = @(
                @{ Value = 'home'; Label = 'Home'; Description = 'Opens the Home page.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LaunchTo'; Value = 2 }) }
                @{ Value = 'thispc'; Label = 'This PC'; Description = 'Opens drives and devices.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LaunchTo'; Value = 1 }) }
                @{ Value = 'downloads'; Label = 'Downloads'; Description = 'Opens the Downloads folder.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LaunchTo'; Value = 3 }) }
            )
        }
        @{
            Key         = 'win|compactView'
            Group       = 'Explorer'
            Name        = 'Compact view'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Less space between files and folders.'
            Description = 'Sets UseCompactMode. More files fit on the screen.'
            OnText      = 'Rows are close together.'
            OffText     = 'Rows have the normal touch-friendly spacing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'UseCompactMode'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'UseCompactMode'; Value = 0 }
            )
        }
        @{
            Key         = 'win|itemCheckBoxes'
            Group       = 'Explorer'
            Name        = 'Item check boxes'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Select files with check boxes.'
            Description = 'Sets AutoCheckSelect for the current user.'
            OnText      = 'Files show a check box when selected.'
            OffText     = 'Files are selected without check boxes.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'AutoCheckSelect'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'AutoCheckSelect'; Value = 0 }
            )
        }
        @{
            Key         = 'win|recentFiles'
            Group       = 'Explorer'
            Name        = 'Recent files in Home'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Show files you opened recently in File Explorer Home.'
            Description = 'Sets ShowRecent for the current user. Your files are not deleted when this is off.'
            OnText      = 'Recent files are shown.'
            OffText     = 'Recent files are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowRecent'; Value = 1 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackDocs'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowRecent'; Value = 0 }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackDocs'; Value = 0 }
            )
        }
        @{
            Key         = 'win|frequentFolders'
            Group       = 'Explorer'
            Name        = 'Frequent folders in Home'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Show folders you use often in File Explorer Home.'
            Description = 'Sets ShowFrequent for the current user.'
            OnText      = 'Frequent folders are shown.'
            OffText     = 'Frequent folders are hidden.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowFrequent'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowFrequent'; Value = 0 }
            )
        }
        @{
            Key         = 'win|fullPath'
            Group       = 'Explorer'
            Name        = 'Full path in the title bar'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Show the whole folder path in the File Explorer title bar.'
            Description = 'Sets FullPath under CabinetState for the current user.'
            OnText      = 'The full path is shown.'
            OffText     = 'Only the folder name is shown.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\CabinetState'; Name = 'FullPath'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Explorer\CabinetState'; Name = 'FullPath'; Value = 0 }
            )
        }

        # ---- Mouse & keyboard (written only after the user changed them) ----
        @{
            Key         = 'win|mouseSpeed'
            Group       = 'Input'
            Name        = 'Pointer speed'
            Kind        = 'Choice'
            Default     = '10'
            OnlyWhenSet = $true
            Short       = 'How fast the pointer moves. Normal is the 1:1 setting most games expect.'
            Description = 'Sets MouseSensitivity from 1 to 20 for the current user. Normal is 10, the sixth step in Windows.'
            Choices     = @(
                @{ Value = '4'; Label = 'Slowest'; Description = 'Pointer speed 4 of 20.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSensitivity'; Type = 'String'; Value = '4' }) }
                @{ Value = '7'; Label = 'Slow'; Description = 'Pointer speed 7 of 20.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSensitivity'; Type = 'String'; Value = '7' }) }
                @{ Value = '10'; Label = 'Normal'; Description = 'Pointer speed 10 of 20.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSensitivity'; Type = 'String'; Value = '10' }) }
                @{ Value = '13'; Label = 'Fast'; Description = 'Pointer speed 13 of 20.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSensitivity'; Type = 'String'; Value = '13' }) }
                @{ Value = '16'; Label = 'Fastest'; Description = 'Pointer speed 16 of 20.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'MouseSensitivity'; Type = 'String'; Value = '16' }) }
            )
        }
        @{
            Key         = 'win|swapButtons'
            Group       = 'Input'
            Name        = 'Swap mouse buttons'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $false
            OnlyWhenSet = $true
            Short       = 'Use the right button as the main button, for left-handed use.'
            Description = 'Sets SwapMouseButtons for the current user.'
            OnText      = 'The right button is the main button.'
            OffText     = 'The left button is the main button.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'SwapMouseButtons'; Type = 'String'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Mouse'; Name = 'SwapMouseButtons'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Key         = 'win|scrollLines'
            Group       = 'Input'
            Name        = 'Scroll speed'
            Kind        = 'Choice'
            Default     = '3'
            OnlyWhenSet = $true
            Short       = 'Lines moved with each step of the mouse wheel.'
            Description = 'Sets WheelScrollLines for the current user.'
            Choices     = @(
                @{ Value = '1'; Label = '1 line'; Description = '1 line for each wheel step.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WheelScrollLines'; Type = 'String'; Value = '1' }) }
                @{ Value = '3'; Label = '3 lines'; Description = '3 lines for each wheel step.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WheelScrollLines'; Type = 'String'; Value = '3' }) }
                @{ Value = '5'; Label = '5 lines'; Description = '5 lines for each wheel step.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WheelScrollLines'; Type = 'String'; Value = '5' }) }
                @{ Value = '8'; Label = '8 lines'; Description = '8 lines for each wheel step.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Desktop'; Name = 'WheelScrollLines'; Type = 'String'; Value = '8' }) }
            )
        }
        @{
            Key         = 'win|keyboardDelay'
            Group       = 'Input'
            Name        = 'Key repeat delay'
            Kind        = 'Choice'
            Default     = '0'
            OnlyWhenSet = $true
            Short       = 'How long you hold a key before it repeats.'
            Description = 'Sets KeyboardDelay from 0 to 3 for the current user.'
            Choices     = @(
                @{ Value = '0'; Label = 'Short'; Description = 'About 250 ms, set by Raspberry X.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardDelay'; Type = 'String'; Value = '0' }) }
                @{ Value = '1'; Label = 'Normal'; Description = 'About 500 ms, the Windows default.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardDelay'; Type = 'String'; Value = '1' }) }
                @{ Value = '2'; Label = 'Long'; Description = 'About 750 ms.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardDelay'; Type = 'String'; Value = '2' }) }
                @{ Value = '3'; Label = 'Longest'; Description = 'About 1 second.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\Keyboard'; Name = 'KeyboardDelay'; Type = 'String'; Value = '3' }) }
            )
        }
        @{
            Key         = 'win|stickyKeysShortcut'
            Group       = 'Input'
            Name        = 'Sticky Keys shortcut'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Pressing Shift five times opens Sticky Keys. Turn it off if it interrupts games.'
            Description = 'Changes only the keyboard shortcut. Sticky Keys itself stays available in Windows accessibility settings.'
            OnText      = 'Shift five times opens Sticky Keys.'
            OffText     = 'Shift five times does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Type = 'String'; Value = '510' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Type = 'String'; Value = '506' }
            )
        }
        @{
            Key         = 'win|filterKeysShortcut'
            Group       = 'Input'
            Name        = 'Filter Keys shortcut'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Holding the right Shift key for 8 seconds opens Filter Keys. Turn it off if it interrupts games.'
            Description = 'Changes only the keyboard shortcut. Filter Keys itself can still be turned on under Accessibility.'
            OnText      = 'Holding right Shift opens Filter Keys.'
            OffText     = 'Holding right Shift does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\Keyboard Response'; Name = 'Flags'; Type = 'String'; Bit = 4; Base = '126'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\Keyboard Response'; Name = 'Flags'; Type = 'String'; Bit = 4; Base = '126'; Value = '0' }
            )
        }
        @{
            Key         = 'win|toggleKeysShortcut'
            Group       = 'Input'
            Name        = 'Toggle Keys shortcut'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Restart     = 'signout'
            Short       = 'Holding Num Lock for 5 seconds opens Toggle Keys. Turn it off if it interrupts games.'
            Description = 'Changes only the keyboard shortcut. Toggle Keys itself can still be turned on under Accessibility.'
            OnText      = 'Holding Num Lock opens Toggle Keys.'
            OffText     = 'Holding Num Lock does nothing.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\ToggleKeys'; Name = 'Flags'; Type = 'String'; Bit = 4; Base = '62'; Value = '1' }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Control Panel\Accessibility\ToggleKeys'; Name = 'Flags'; Type = 'String'; Bit = 4; Base = '62'; Value = '0' }
            )
        }

        # ---- Notifications (written only after the user changed them) ----
        @{
            Key         = 'win|notificationSound'
            Group       = 'Notifications'
            Name        = 'Notification sounds'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Play a sound with new notifications.'
            Description = 'Sets NOC_GLOBAL_SETTING_ALLOW_NOTIFICATION_SOUND for the current user.'
            OnText      = 'Notifications play a sound.'
            OffText     = 'Notifications are silent.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_ALLOW_NOTIFICATION_SOUND'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_ALLOW_NOTIFICATION_SOUND'; Value = 0 }
            )
        }
        @{
            Key         = 'win|notificationLockScreen'
            Group       = 'Notifications'
            Name        = 'Notifications on the lock screen'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            Short       = 'Show notifications while the PC is locked.'
            Description = 'Sets NOC_GLOBAL_SETTING_ALLOW_TOASTS_ABOVE_LOCK for the current user.'
            OnText      = 'Notifications show on the lock screen.'
            OffText     = 'The lock screen shows no notifications.'
            On          = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_ALLOW_TOASTS_ABOVE_LOCK'; Value = 1 }
            )
            Off         = @(
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_ALLOW_TOASTS_ABOVE_LOCK'; Value = 0 }
            )
        }

        # ---- Privacy (written only after the user changed them) ----
        @{
            Key         = 'win|camera'
            Group       = 'Permissions'
            Name        = 'Camera access'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let apps use the camera.'
            Description = 'Allows or denies the camera for Store apps and desktop apps. The Raspberry X profiles turn the camera off. Turn this on for video calls.'
            OnText      = 'Apps can use the camera.'
            OffText     = 'No app can use the camera.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|microphone'
            Group       = 'Permissions'
            Name        = 'Microphone access'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let apps use the microphone, for example Discord.'
            Description = 'Allows or denies the microphone for Store apps and desktop apps. The Raspberry X profiles never turn the microphone off.'
            OnText      = 'Apps can use the microphone.'
            OffText     = 'No app can use the microphone. Voice chat stops working.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }
        @{
            Key         = 'win|location'
            Group       = 'Permissions'
            Name        = 'Location access'
            Kind        = 'Toggle'
            Default     = $false
            Windows     = $true
            OnlyWhenSet = $true
            Short       = 'Let apps use the location of this PC.'
            Description = 'Allows or denies location access. The Raspberry X profiles turn it off.'
            OnText      = 'Apps can use your location.'
            OffText     = 'No app can use your location.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\lfsvc'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Type = 'String'; Value = 'Allow' }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\lfsvc'; Name = 'Start'; Value = 4; Optional = $true }
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
                @{ Scope = 'HKCU'; Path = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Type = 'String'; Value = 'Deny' }
            )
        }

        # ---- Time & region (written only after the user changed them) ----
        @{
            Key         = 'win|clockFormat'
            Group       = 'Region'
            Name        = 'Clock format'
            Kind        = 'Choice'
            Default     = '24h'
            OnlyWhenSet = $true
            Restart     = 'explorer'
            Short       = 'Use a 24-hour or 12-hour clock.'
            Description = 'Sets the short and long time format for the current user.'
            Choices     = @(
                @{ Value = '24h'; Label = '24-hour'; Description = 'For example 18:30.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sShortTime'; Type = 'String'; Value = 'HH:mm' }; @{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sTimeFormat'; Type = 'String'; Value = 'HH:mm:ss' }; @{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'iTime'; Type = 'String'; Value = '1' }) }
                @{ Value = '12h'; Label = '12-hour'; Description = 'For example 6:30 PM.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sShortTime'; Type = 'String'; Value = 'h:mm tt' }; @{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'sTimeFormat'; Type = 'String'; Value = 'h:mm:ss tt' }; @{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'iTime'; Type = 'String'; Value = '0' }) }
            )
        }
        @{
            Key         = 'win|firstDay'
            Group       = 'Region'
            Name        = 'First day of the week'
            Kind        = 'Choice'
            Default     = 'monday'
            OnlyWhenSet = $true
            Short       = 'The first column in calendars.'
            Description = 'Sets iFirstDayOfWeek for the current user.'
            Choices     = @(
                @{ Value = 'monday'; Label = 'Monday'; Description = 'Weeks start on Monday.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'iFirstDayOfWeek'; Type = 'String'; Value = '0' }) }
                @{ Value = 'sunday'; Label = 'Sunday'; Description = 'Weeks start on Sunday.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'iFirstDayOfWeek'; Type = 'String'; Value = '6' }) }
                @{ Value = 'saturday'; Label = 'Saturday'; Description = 'Weeks start on Saturday.'; Registry = @(@{ Scope = 'HKCU'; Path = 'Control Panel\International'; Name = 'iFirstDayOfWeek'; Type = 'String'; Value = '5' }) }
            )
        }
    )
}
