#Requires -Version 5.1
<#
.SYNOPSIS
    First sign-in of Raspberry X OS: shortcuts and the taskbar pin of Raspberry X Manager.

.DESCRIPTION
    Runs once from FirstLogonSetup.cmd, behind the open app.
    - Creates the Raspberry X Manager shortcuts in the Start menu and on the desktop.
    - Clean taskbar (user decision): Start, a small search icon, File Explorer and the app. No Task view and no
      Store pin. Explorer reads the pins only when it starts, so it is restarted once.
    - Lets the app open with administrator rights without a Windows prompt (a task made by the app).
    - Removes the second keyboard that Windows adds next to the one chosen for the ISO (user decision).
    It removes no app and changes no other setting. Tweaks and app removal come only with Apply in the app.
#>
[CmdletBinding()]
param(
    [string]$AppPath = 'C:\RaspberryX\RaspberryX.exe',
    [string]$LogPath = 'C:\RaspberryX\firstlogon.log',
    [switch]$NoExplorerRestart
)

$ErrorActionPreference = 'SilentlyContinue'

function Write-CleanupLog {
    param([string]$Message)
    try {
        Add-Content -LiteralPath $LogPath -Value ('[cleanup] ' + $Message) -Encoding UTF8
    }
    catch { }
}

Write-CleanupLog 'start'

# 1. Raspberry X shortcuts in the Start menu and on the desktop, and one taskbar pin.
$pinPolicy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'
$pinReady = $false
if (Test-Path -LiteralPath $AppPath -PathType Leaf) {
    $shortcutPaths = @()
    if ($env:ProgramData) { $shortcutPaths += (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Raspberry X Manager.lnk') }
    if ($env:PUBLIC) { $shortcutPaths += (Join-Path $env:PUBLIC 'Desktop\Raspberry X Manager.lnk') }
    foreach ($shortcutPath in $shortcutPaths) {
        try {
            $shell = New-Object -ComObject WScript.Shell
            $shortcut = $shell.CreateShortcut($shortcutPath)
            $shortcut.TargetPath = $AppPath
            $shortcut.Arguments = '--first-run'
            $shortcut.WorkingDirectory = Split-Path -Parent $AppPath
            $shortcut.IconLocation = ($AppPath + ',0')
            $shortcut.Description = 'Raspberry X Manager'
            $shortcut.Save()
            Write-CleanupLog ('shortcut=' + $shortcutPath)
        }
        catch {
            Write-CleanupLog ('shortcut_failed=' + $shortcutPath + ' ' + $_.Exception.Message)
        }
    }

    # Windows reads the pins from this file when Explorer starts. New accounts get the same pin.
    $layoutXml = @'
<?xml version="1.0" encoding="utf-8"?>
<LayoutModificationTemplate xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification" xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout" xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout" xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout" Version="1">
  <CustomTaskbarLayoutCollection PinListPlacement="Replace">
    <defaultlayout:TaskbarLayout>
      <taskbar:TaskbarPinList>
        <taskbar:DesktopApp DesktopApplicationID="Microsoft.Windows.Explorer" />
        <taskbar:DesktopApp DesktopApplicationLinkPath="%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\Raspberry X Manager.lnk" />
      </taskbar:TaskbarPinList>
    </defaultlayout:TaskbarLayout>
  </CustomTaskbarLayoutCollection>
</LayoutModificationTemplate>
'@
    try {
        $layoutFile = Join-Path (Split-Path -Parent $AppPath) 'TaskbarLayout.xml'
        [System.IO.File]::WriteAllText($layoutFile, $layoutXml, (New-Object System.Text.UTF8Encoding($false)))
        $layoutFolders = @('C:\Users\Default\AppData\Local\Microsoft\Windows\Shell')
        if ($env:LOCALAPPDATA) { $layoutFolders += (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Shell') }
        foreach ($folder in $layoutFolders) {
            if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
            Copy-Item -LiteralPath $layoutFile -Destination (Join-Path $folder 'LayoutModification.xml') -Force -ErrorAction Stop
        }
        if (-not (Test-Path -LiteralPath $pinPolicy)) { New-Item -Path $pinPolicy -Force | Out-Null }
        New-ItemProperty -Path $pinPolicy -Name StartLayoutFile -Value $layoutFile -PropertyType ExpandString -Force -ErrorAction Stop | Out-Null
        New-ItemProperty -Path $pinPolicy -Name LockedStartLayout -Value 1 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        $pinReady = $true
        Write-CleanupLog 'taskbar_layout_written=1'
    }
    catch {
        Write-CleanupLog ('taskbar_layout_failed=' + $_.Exception.Message)
    }

    # The app makes its own task, so the shortcuts open it with administrator rights and no prompt.
    try {
        $register = Start-Process -FilePath $AppPath -ArgumentList '--register-launch-task' -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
        Write-CleanupLog ('launch_task_exit=' + $register.ExitCode)
    }
    catch {
        Write-CleanupLog ('launch_task_failed=' + $_.Exception.Message)
    }
}
else {
    Write-CleanupLog 'shortcuts_skipped app_exists=False'
}

# 2. Only the search icon and no Task view. The same values as the switches in the app.
foreach ($item in @(@('Search', 'SearchboxTaskbarMode', 1), @('Explorer\Advanced', 'ShowTaskViewButton', 0))) {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\' + $item[0]
    if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }
    New-ItemProperty -Path $key -Name $item[1] -Value $item[2] -PropertyType DWord -Force | Out-Null
}

# 3. Only the keyboard that was chosen for the ISO. Windows adds the one of its language, and Alt+Shift then switches
#    between them by accident, for example in a game. More keyboards can be added in the app.
try {
    $answer = @("$env:SystemRoot\Panther\unattend.xml", "$env:SystemRoot\System32\Sysprep\unattend.xml") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($answer -and [System.IO.File]::ReadAllText($answer) -match '<InputLocale>([0-9a-fA-F]{4}:0[0-9a-fA-F]{7})</InputLocale>') {
        $keyboard = $Matches[1]
        $languages = Get-WinUserLanguageList -ErrorAction Stop
        $language = $languages | Where-Object { $_.InputMethodTips -contains $keyboard } | Select-Object -First 1
        if ($language -and $language.InputMethodTips.Count -gt 1) {
            $language.InputMethodTips.Clear()
            $language.InputMethodTips.Add($keyboard)
            Set-WinUserLanguageList -LanguageList $languages -Force -ErrorAction Stop -WarningAction SilentlyContinue
            # The sign-in screen and new accounts get the same keyboard.
            Copy-UserInternationalSettingsToSystem -WelcomeScreen $true -NewUser $true -ErrorAction Stop
            Write-CleanupLog ('only_keyboard=' + $keyboard)
        }
    }
}
catch {
    Write-CleanupLog ('keyboard_failed=' + $_.Exception.Message)
}

# 4. Restart Explorer, so the taskbar shows it at once.
if (-not $NoExplorerRestart) {
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 800
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath 'explorer.exe' -ErrorAction SilentlyContinue
    }
    Write-CleanupLog 'explorer_restarted=1'
}

# 5. Unlock the taskbar after Explorer has read the pin, so the user can pin and unpin apps.
if ($pinReady) {
    if (-not $NoExplorerRestart -and $env:APPDATA) {
        $pinFile = Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Raspberry X Manager.lnk'
        for ($wait = 0; $wait -lt 40 -and -not (Test-Path -LiteralPath $pinFile); $wait++) { Start-Sleep -Milliseconds 500 }
        Write-CleanupLog ('taskbar_pin_found=' + [int](Test-Path -LiteralPath $pinFile))
    }
    New-ItemProperty -Path $pinPolicy -Name LockedStartLayout -Value 0 -PropertyType DWord -Force | Out-Null
}

Write-CleanupLog 'done'
exit 0
