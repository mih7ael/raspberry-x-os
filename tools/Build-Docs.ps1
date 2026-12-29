# Writes the lists in github\docs\catalog from the tweak files, so the documentation always matches them.
# Changes nothing else. Run it after a change in payload\RaspberryX\Tweaks.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tweaks = Join-Path $root 'payload\RaspberryX\Tweaks'
# In the public repository the folder is docs and not github\docs.
$out = Join-Path $root 'github\docs\catalog'
if (-not (Test-Path -LiteralPath $out)) { $out = Join-Path $root 'docs\catalog' }
$base = Import-PowerShellDataFile (Join-Path $tweaks 'Overall\Baseline.psd1')
$parts = @(Get-ChildItem (Join-Path $tweaks 'Overall\WindowsOptions*.psd1') | Sort-Object { $_.BaseName -ne 'WindowsOptions' }, Name | ForEach-Object { Import-PowerShellDataFile $_.FullName })
$options = @($parts | ForEach-Object { $_.Options } | Where-Object { $_ })
$groups = @($parts | ForEach-Object { $_.Groups } | Where-Object { $_ })
$only = @{ DesktopOrVM = 'Desktops only'; Laptop = 'Laptops only'; RealGpu = 'Not in virtual machines' }

function Format-Cell([string]$Text) { ($Text -replace '\s*\((WinUtil|Atlas|ReviOS|Microsoft policy|[:,] ?|Location Tracking - Disable|WPBT)+\)', '' -replace '\|', '\|' -replace '<', '&lt;' -replace '\s+', ' ').Trim() }
function Save-Page([string]$Name, [string[]]$Lines) {
    [IO.File]::WriteAllText((Join-Path $out $Name), (($Lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))
}
function Get-TweakRows($Entries) {
    '| What it does | Registry value | Set to |'
    '| --- | --- | --- |'
    foreach ($e in $Entries) {
        $what = Format-Cell $e.Note
        if ($e.When) { $what += " *($($only[$e.When]))*" }
        $value = if ([string]$e.Value -eq '') { 'empty' } else { '`{0}`' -f $e.Value }
        '| {0} | `{1}\{2}`<br>`{3}` | {4} |' -f $what, $e.Scope, $e.Path, $e.Name, $value
    }
}

$safe = @($base.Registry | Where-Object { -not $_.Level })
$feature = @($base.Registry | Where-Object { $_.Level })
$page = @('# Windows tweaks', '', '[Documentation](../README.md) › Windows tweaks', '',
    "Every profile sets these $($base.Registry.Count) registry values and runs $($base.CommandsToRun.Count) commands. You can turn off each one under **Tweaks** before you apply. A value that exists for all users and for your account has one switch there.", '',
    "- [Safe](#safe): $($safe.Count) values. You lose nothing you would notice.",
    "- [Feature off](#feature-off): $($feature.Count) values. Also safe, but each one turns off something you may use.",
    '- [Commands](#commands)', '', '## Safe', '')
$page += Get-TweakRows $safe
$page += @('', '## Feature off', '')
$page += Get-TweakRows $feature
$page += @('', '## Commands', '', 'These programs of Windows run once when you apply a profile.', '', '| What it does | Command |', '| --- | --- |')
foreach ($c in $base.CommandsToRun) {
    $what = Format-Cell $c.Note
    if ($c.When) { $what += " *($($only[$c.When]))*" }
    $page += '| {0} | `{1} {2}` |' -f $what, $c.Program, ($c.Arguments -join ' ')
}
Save-Page 'tweaks.md' $page

$page = @('# Services and background tasks', '', '[Documentation](../README.md) › Services and background tasks', '',
    'A profile turns these off. Each one has its own switch under **Tweaks > Services** and **Tweaks > Background tasks**.', '',
    '> [!NOTE]', '> Printing is off after you apply a profile. Turn on **Printing** in the app to use a printer.', '',
    "## Services ($($base.ServicesToDisable.Count))", '', '| Service | Why it is off |', '| --- | --- |')
foreach ($s in $base.ServicesToDisable) { $page += '| `{0}` | {1} |' -f $s.Name, (Format-Cell $s.Reason) }
$page += @('', 'On Low-end PCs with a hard disk or another slow drive, `SysMain` is off too.', '', "## Background tasks ($($base.TasksToDisable.Count))", '', '| Task | What it does | Folder in Task Scheduler |', '| --- | --- | --- |')
foreach ($t in $base.TasksToDisable) { $page += '| {0} | {1} | `{2}` |' -f $t.Name, (Format-Cell $t.Reason), $t.Path.TrimEnd('\') }
Save-Page 'services.md' $page

$page = @('# Windows settings in the app', '', '[Documentation](../README.md) › Windows settings in the app', '',
    "Raspberry X Manager has $($options.Count) switches and lists for Windows. **Default** is the value of Raspberry X. **Apply** on the Profiles page goes back to it.", '',
    'A ⚠️ means the setting can make the PC less safe or turn off something important. The app asks before you change it.', '',
    'Some settings only show up when your PC or your version of Windows has them.', '')
foreach ($g in $groups) { $page += '- [{0}](#{1})' -f $g.Name, (($g.Name.ToLower() -replace '[^a-z0-9 -]', '') -replace ' ', '-') }
foreach ($g in $groups) {
    $page += @('', "## $($g.Name)", '', $g.Description, '', '| Setting | What it does | Default |', '| --- | --- | --- |')
    foreach ($o in @($options | Where-Object { $_.Group -eq $g.Key })) {
        $default = if ($o.Kind -eq 'Toggle') { if ($o.Default) { 'On' } else { 'Off' } } else { @($o.Choices | Where-Object { [string]$_.Value -eq [string]$o.Default })[0].Label }
        $risk = if ($o.Warning) { ' ⚠️' } else { '' }
        $page += '| **{0}**{1} | {2} | {3} |' -f (Format-Cell $o.Name), $risk, (Format-Cell $o.Short), (Format-Cell $default)
    }
}
Save-Page 'settings.md' $page

# The names are the ones the app shows.
$names = @{}
foreach ($m in [regex]::Matches([IO.File]::ReadAllText((Join-Path $root 'app\src\apps.ts')), '(?m)^\s+"?([\w.]+)"?: "([^"]+)",')) { $names[$m.Groups[1].Value] = $m.Groups[2].Value }
$names['Microsoft.OneDriveSync'] = 'OneDrive'
$page = @('# Apps that can be removed', '', '[Documentation](../README.md) › Apps that can be removed', '',
    'You choose the apps to keep while you create the ISO or install on this PC, and later under **Apps > Microsoft apps**. Many of them are not part of Windows 11 any more. They are on the list in case an update brings them back.', '',
    '**Settings**, **Paint**, **Windows Security**, **App Installer** (winget), the **Xbox sign-in** and **WebView2** always stay. **Microsoft Edge** has its own switch and is removed by default. The **Microsoft Store** stays by default.')
foreach ($line in Get-Content (Join-Path $tweaks 'Overall\remove-apps.txt') | Select-Object -Skip 8) {
    if ($line -match '^# (.+)$') {
        $title = ($Matches[1] -replace '\s*\(.*$', '')
        $page += @('', "## $title", '', '| App | Package |', '| --- | --- |')
    } elseif ($line.Trim()) {
        $id = $line.Trim()
        $name = $names[$id]
        if (-not $name) { $name = ($id -replace '^.*?\.', '' -creplace '([a-z])([A-Z0-9])', '$1 $2' -replace '3D', '3D ' -replace ' {2,}|\.', ' ').Trim() }
        $page += '| {0} | `{1}` |' -f $name, $id
    }
}
Save-Page 'apps.md' $page
Write-Host "Documentation lists written: $($base.Registry.Count) tweaks, $($options.Count) settings, $($base.ServicesToDisable.Count) services, $($base.TasksToDisable.Count) tasks."
