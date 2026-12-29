# Writes raspberry-x.json, the data of every change that Raspberry X makes, for the public docs and the website.
# With -Out <folder>, or when the folder vault exists, it also writes one note for each change, for Obsidian. Everything comes from the tweak files. Run it after a change in payload\RaspberryX\Tweaks.
# The JSON also goes into the public docs, because raspberryx.net reads it from GitHub. The notes stay private.
param([string]$Out = (Join-Path (Split-Path -Parent $PSScriptRoot) 'vault'))
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tweaks = Join-Path $root 'payload\RaspberryX\Tweaks'
$baseFile = Join-Path $tweaks 'Overall\Baseline.psd1'
$base = Import-PowerShellDataFile $baseFile
$parts = @(Get-ChildItem (Join-Path $tweaks 'Overall\WindowsOptions*.psd1') | Sort-Object { $_.BaseName -ne 'WindowsOptions' }, Name | ForEach-Object { Import-PowerShellDataFile $_.FullName })
$plans = (Import-PowerShellDataFile (Join-Path $tweaks 'Overall\RaspberryX-Plans.psd1')).Plans
$version = ([IO.File]::ReadAllText((Join-Path $root 'app\src-tauri\tauri.conf.json')) | ConvertFrom-Json).version
$only = @{ DesktopOrVM = 'Desktops and virtual machines'; Laptop = 'Laptops'; RealGpu = 'Not in virtual machines' }
$levels = @{ safe = 'Safe'; feature = 'Feature off' }
$utf8 = New-Object Text.UTF8Encoding($false)

# Sources such as "(WinUtil, Atlas)" are notes for the maintainer.
function Get-Clean([string]$Text) { (($Text -replace '\s*\([^()]*(WinUtil|Atlas|Revi|Microsoft polic|Microsoft Learn|user decision|WPBT)[^()]*\)', '') -replace '\s+', ' ').Trim() }
function Get-Level($Entry) { if ($Entry.Level) { 'feature' } else { 'safe' } }
function Get-FileName([string]$Title) {
    $name = (($Title -replace '[\\/:*?"<>|#^\[\]]', ' ') -replace '\s+', ' ').Trim(' ', '.')
    if ($name.Length -gt 90) { $name = $name.Substring(0, 90) -replace '\s+\S*$', '' }
    $name.Trim(' ', '.', ',')
}

# The groups of the registry values are the headlines in the file.
$groupNames = @{
    'More telemetry, ads and background work off' = 'More telemetry and ads'
    'Less in the background, fewer suggestions'   = 'Background work and suggestions'
    'Everything that Windows still had on'        = 'Other Windows extras'
    'Hibernation off on desktops and VMs'         = 'Hibernation'
}
$groupOf = @{}
$group = ''
foreach ($line in [IO.File]::ReadAllLines($baseFile)) {
    if ($line -match '^\s*# ---- (.+?) ----\s*$') { $group = ($Matches[1] -replace '\s*[(:.].*$', ''); if ($groupNames[$group]) { $group = $groupNames[$group] } }
    elseif ($line -match "Scope = '(\w+)'; Path = '([^']+)'; Name = '([^']+)'") { $groupOf[($Matches[1..3] -join '|')] = $group }
}

$names = @{}
foreach ($m in [regex]::Matches([IO.File]::ReadAllText((Join-Path $root 'app\src\apps.ts')), '(?m)^\s+"?([\w.]+)"?: "([^"]+)",')) { $names[$m.Groups[1].Value] = $m.Groups[2].Value }
$names['Microsoft.OneDriveSync'] = 'OneDrive'

function New-RegistryItem($Entry, [string]$Group) {
    [ordered]@{ id = 'reg|{0}|{1}|{2}|{3}' -f $Entry.Scope, $Entry.Path, $Entry.Name, $Entry.When; title = Get-Clean $Entry.Note; group = $Group; level = Get-Level $Entry
        scope = $Entry.Scope; path = $Entry.Path; name = $Entry.Name; type = $(if ($Entry.Type) { $Entry.Type } elseif ($Entry.Value -is [string]) { 'String' } else { 'DWord' }); value = $Entry.Value
        only = $(if ($Entry.When) { $only[$Entry.When] }) }
}

$data = [ordered]@{ version = $version; counts = $null }
$data.tweaks = @($base.Registry | ForEach-Object { New-RegistryItem $_ $groupOf[('{0}|{1}|{2}' -f $_.Scope, $_.Path, $_.Name)] })
# Many tweaks write the same value for the whole PC and for the account. The app shows one row for them, so the data
# has one item too: the other values are in "also". The rule is the same as registryRows in tweaks.tsx.
$rows = [ordered]@{}
for ($i = 0; $i -lt $data.tweaks.Count; $i++) {
    $entry = $base.Registry[$i]
    $id = if ($entry.Row) { $entry.Row } else { ('{0}|{1}|{2}|{3}' -f $data.tweaks[$i].title, $entry.Name, ($entry.Path -split '\\')[-1], $entry.When).ToLower() }
    if (-not $rows.Contains($id)) { $rows[$id] = @() }
    $rows[$id] += $data.tweaks[$i]
}
$data.tweaks = @($rows.Values | ForEach-Object {
    $all = @($_ | Where-Object { $_.scope -eq 'HKLM' }) + @($_ | Where-Object { $_.scope -ne 'HKLM' })
    $all[0].also = @($all | Select-Object -Skip 1 | ForEach-Object { [ordered]@{ scope = $_.scope; path = $_.path; name = $_.name; value = $_.value } })
    $all[0]
})
foreach ($same in $data.tweaks | Group-Object { $_.title } | Where-Object { $_.Count -gt 1 }) {
    foreach ($t in $same.Group) { $t.title += $(if ($t.scope -eq 'HKLM') { ' (all users)' } else { ' (your account)' }) }
}
foreach ($same in $data.tweaks | Group-Object { $_.title } | Where-Object { $_.Count -gt 1 }) {
    foreach ($t in $same.Group) { $t.title += ', ' + $t.name }
}
$data.commands = @($base.CommandsToRun | ForEach-Object {
    $note = Get-Clean $_.Note
    [ordered]@{ id = 'cmd|{0}|{1}' -f $_.Program, ($_.Arguments -join ' '); title = ($note -split ': ')[0].TrimEnd('.'); description = $note; level = Get-Level $_; command = ('{0} {1}' -f $_.Program, ($_.Arguments -join ' ')).Trim(); only = $(if ($_.When) { $only[$_.When] }) }
})
$data.services = @($base.ServicesToDisable | ForEach-Object { [ordered]@{ id = 'svc|' + $_.Name; title = $_.Name; description = Get-Clean $_.Reason; level = Get-Level $_ } })
$data.tasks = @($base.TasksToDisable | ForEach-Object { [ordered]@{ id = 'task|{0}{1}' -f $_.Path, $_.Name; title = $_.Name; description = $_.Reason; level = 'safe'; folder = $_.Path.TrimEnd('\') } })
$kept = @('Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp')
$appGroup = ''
$data.apps = @(foreach ($line in Get-Content (Join-Path $tweaks 'Overall\remove-apps.txt') | Select-Object -Skip 8) {
    if ($line -match '^# (.+)$') { $appGroup = $Matches[1] -replace '\s*\(.*$', '' }
    elseif ($line.Trim()) {
        $id = $line.Trim(); $name = $names[$id]
        if (-not $name) { $name = ($id -replace '^.*?\.', '' -creplace '([a-z])([A-Z0-9])', '$1 $2' -replace '3D', '3D ' -replace ' {2,}|\.', ' ').Trim() }
        [ordered]@{ id = 'app|' + $id; title = $name; group = $appGroup; package = $id; removedByDefault = ($kept -notcontains $id) }
    }
})
$groups = @{}; foreach ($g in $parts | ForEach-Object { $_.Groups } | Where-Object { $_ }) { $groups[$g.Key] = $g }
$data.settings = @($parts | ForEach-Object { $_.Options } | Where-Object { $_ } | ForEach-Object {
    $o = $_
    $default = if ($o.Kind -eq 'Toggle') { if ($o.Default) { 'On' } else { 'Off' } } else { [string]@($o.Choices | Where-Object { [string]$_.Value -eq [string]$o.Default })[0].Label }
    [ordered]@{ id = $o.Key; title = Get-Clean $o.Name; group = $groups[$o.Group].Name; short = Get-Clean $o.Short; description = Get-Clean $o.Description; kind = $o.Kind; default = $default
        choices = @($o.Choices | Where-Object { $_ } | ForEach-Object { [ordered]@{ label = $_.Label; description = Get-Clean $_.Description } }); warning = [string]$o.Warning }
})
$short = @{ Low = 'Low-end'; Balanced = 'Balanced'; High = 'High-end' }
$data.profiles = @(foreach ($folder in 'Low-End', 'Mid-End', 'High-End') {
    $p = Import-PowerShellDataFile (Join-Path $tweaks "$folder\Profile.psd1")
    $plan = $plans | Where-Object { $_.Key -eq $p.Key }
    [ordered]@{ id = $p.Key; title = $short[$p.Key]; for = $p.IntendedFor; powerPlan = $p.PowerPlan; extraTweaks = @($p.Registry | Where-Object { $_ } | ForEach-Object { New-RegistryItem $_ $short[$p.Key] })
        powerSettings = @($plan.Settings | ForEach-Object { [ordered]@{ title = $_.Name; pluggedIn = $_.AC; battery = $_.DC; description = $_.Note } }) }
})
$data.counts = [ordered]@{ tweaks = $data.tweaks.Count; commands = $data.commands.Count; services = $data.services.Count; tasks = $data.tasks.Count; apps = $data.apps.Count
    appsRemovedByDefault = @($data.apps | Where-Object { $_.removedByDefault }).Count; settings = $data.settings.Count }

$json = (ConvertTo-Json $data -Depth 8) + "`n"
# In the public repository the folder is docs and not github\docs.
$docs = Join-Path $root 'github\docs'
if (-not (Test-Path -LiteralPath $docs)) { $docs = Join-Path $root 'docs' }
[IO.File]::WriteAllText((Join-Path $docs 'raspberry-x.json'), $json, $utf8)
if (-not $PSBoundParameters.ContainsKey('Out') -and -not (Test-Path -LiteralPath $Out)) { Write-Host 'raspberry-x.json written for the public docs.'; return }

# Only the folders that this script makes are written again, so notes of deleted tweaks do not stay.
$made = 'Windows tweaks', 'Commands', 'Services', 'Background tasks', 'Apps', 'Settings', 'Profiles'
foreach ($folder in $made) {
    $full = Join-Path $Out $folder
    if (Test-Path -LiteralPath $full) { Get-ChildItem -LiteralPath $full -Filter '*.md' -File | Remove-Item -Force }
    New-Item -ItemType Directory -Path $full -Force | Out-Null
}
New-Item -ItemType Directory -Path (Join-Path $Out 'data') -Force | Out-Null
$used = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
function Save-Note([string]$Folder, [string]$Title, $Meta, [string[]]$Body) {
    $name = Get-FileName $Title; $try = 1
    while (-not $used.Add("$Folder/$name")) { $try++; $name = '{0} {1}' -f (Get-FileName $Title), $try }
    $lines = @('---') + @($Meta.GetEnumerator() | Where-Object { $null -ne $_.Value -and '' -ne [string]$_.Value } | ForEach-Object { '{0}: {1}' -f $_.Key, $(if ($_.Value -is [string]) { "'" + $_.Value.Replace("'", "''") + "'" } elseif ($_.Value -is [bool]) { "$($_.Value)".ToLower() } else { $_.Value }) }) + @('---', '', "# $Title", '') + $Body
    [IO.File]::WriteAllText((Join-Path $Out "$Folder\$name.md"), (($lines -join "`n") + "`n"), $utf8)
    "[[$Folder/$name|$($Title -replace '\|', '-')]]"
}
# One list note for each folder, with its groups and links to all notes. "_" keeps it at the top.
function Save-List([string]$Folder, [string]$Text, $Links) {
    $body = @($Text)
    foreach ($g in $Links | Group-Object Group) {
        $body += @('')
        if ($g.Name) { $body += @("## $($g.Name)", '') }
        $body += @($g.Group | ForEach-Object { "- $($_.Link)" + $(if ($_.Text) { ": $($_.Text)" }) })
    }
    $lines = @("# $Folder", '', '[[Home]]', '') + $body
    [IO.File]::WriteAllText((Join-Path $Out "$Folder\_$Folder.md"), (($lines -join "`n") + "`n"), $utf8)
}
function Get-Up([string]$Folder, [string]$Group) { '', ("$(if ($Group) { "[[$Folder/_$Folder#$Group|$Group]] - " })[[$Folder/_$Folder|$Folder]]") }

$links = foreach ($t in $data.tweaks) {
    $value = if ([string]$t.value -eq '') { 'empty' } else { '`{0}`' -f $t.value }
    $body = @('| | |', '| --- | --- |', "| Is it safe? | $($levels[$t.level]) |", "| Place | $((@($t) + @($t.also) | ForEach-Object { '`{0}\{1}`' -f $_.scope, $_.path }) -join '<br>') |", "| Name | ``$($t.name)`` |", "| Value | $value ($($t.type)) |", "| For | $(if ($t.only) { $t.only } else { 'Every PC' }) |")
    [pscustomobject]@{ Group = $t.group; Text = ''; Link = Save-Note 'Windows tweaks' $t.title ([ordered]@{ type = 'tweak'; group = $t.group; level = $t.level; id = $t.id }) ($body + (Get-Up 'Windows tweaks' $t.group)) }
}
Save-List 'Windows tweaks' "Every profile makes these $($data.tweaks.Count) changes in the registry. Each one has its own switch in the app." $links
$links = foreach ($c in $data.commands) { [pscustomobject]@{ Group = ''; Text = ''; Link = Save-Note 'Commands' $c.title ([ordered]@{ type = 'command'; level = $c.level; id = $c.id }) (@($c.description, '', '```', $c.command, '```', '', "For: $(if ($c.only) { $c.only } else { 'Every PC' })") + (Get-Up 'Commands')) } }
Save-List 'Commands' 'These programs of Windows run once when you apply a profile.' $links
$links = foreach ($s in $data.services) { [pscustomobject]@{ Group = ''; Text = $s.description; Link = Save-Note 'Services' $s.title ([ordered]@{ type = 'service'; level = $s.level; id = $s.id }) (@($s.description, '', "Is it safe? $($levels[$s.level])") + (Get-Up 'Services')) } }
Save-List 'Services' 'A profile turns these services of Windows off.' $links
$links = foreach ($t in $data.tasks) { [pscustomobject]@{ Group = ''; Text = $t.description; Link = Save-Note 'Background tasks' $t.title ([ordered]@{ type = 'task'; level = $t.level; id = $t.id }) (@($t.description, '', "Folder in Task Scheduler: ``$($t.folder)``") + (Get-Up 'Background tasks')) } }
Save-List 'Background tasks' 'A profile turns these tasks of Windows off.' $links
$links = foreach ($a in $data.apps) { [pscustomobject]@{ Group = $a.group; Text = $(if (-not $a.removedByDefault) { 'stays by default' }); Link = Save-Note 'Apps' $a.title ([ordered]@{ type = 'app'; group = $a.group; removedByDefault = $a.removedByDefault; id = $a.id }) (@($(if ($a.removedByDefault) { 'Removed, unless you keep it.' } else { 'Stays, unless you remove it.' }), '', "Package: ``$($a.package)``") + (Get-Up 'Apps' $a.group)) } }
Save-List 'Apps' "The app can remove these $($data.apps.Count) apps. $($data.counts.appsRemovedByDefault) are removed by default. Many are not part of Windows 11 any more and are listed in case an update brings them back." $links
$links = foreach ($s in $data.settings) {
    $body = @($s.short, '') + @(if ($s.description -and $s.description -ne $s.short) { $s.description, '' }) + @(, "Default in Raspberry X: **$($s.default)**")
    if ($s.choices.Count) { $body += @('', '## Choices', '') + @($s.choices | ForEach-Object { "- **$($_.label)**" + $(if ($_.description) { ": $($_.description)" }) }) }
    if ($s.warning) { $body += @('', '> [!warning]', "> $($s.warning -replace '\r?\n', "`n> ")") }
    [pscustomobject]@{ Group = $s.group; Text = $s.short; Link = Save-Note 'Settings' $s.title ([ordered]@{ type = 'setting'; group = $s.group; default = $s.default; risky = [bool]$s.warning; id = $s.id }) ($body + (Get-Up 'Settings' $s.group)) }
}
Save-List 'Settings' "The app has $($data.settings.Count) switches and lists for Windows. Some only show up when the PC has them." $links
$links = foreach ($p in $data.profiles) {
    $body = @("For: $($p.for)", '', "Power plan: **$($p.powerPlan)**", '', '| Power setting | Plugged in | Battery | Why |', '| --- | --- | --- | --- |') + @($p.powerSettings | ForEach-Object { "| $($_.title) | $($_.pluggedIn) | $($_.battery) | $($_.description) |" })
    if ($p.extraTweaks.Count) { $body += @('', '## Only in this profile', '') + @($p.extraTweaks | ForEach-Object { "- $($_.title): ``$($_.scope)\$($_.path)\$($_.name)`` = ``$($_.value)``" + $(if ($_.only) { " ($($_.only))" }) }) }
    [pscustomobject]@{ Group = ''; Text = $p.for; Link = Save-Note 'Profiles' $p.title ([ordered]@{ type = 'profile'; powerPlan = $p.powerPlan }) ($body + (Get-Up 'Profiles')) }
}
Save-List 'Profiles' 'All three profiles share the same tweaks. They differ in the power plan and in what fits the hardware.' $links

$n = $data.counts
$homeNote = @('# Raspberry X', '', 'Every change that Raspberry X makes to Windows, one note for each. Written by `tools/Build-Vault.ps1` from the files that the app really uses.', '',
    '| | Number |', '| --- | --- |', "| [[Windows tweaks/_Windows tweaks|Windows tweaks]] | $($n.tweaks) |", "| [[Apps/_Apps|Apps]] | $($n.apps), $($n.appsRemovedByDefault) removed by default |", "| [[Background tasks/_Background tasks|Background tasks]] | $($n.tasks) |",
    "| [[Services/_Services|Services]] | $($n.services) |", "| [[Commands/_Commands|Commands]] | $($n.commands) |", "| [[Settings/_Settings|Settings in the app]] | $($n.settings) |", "| [[Profiles/_Profiles|Profiles]] | $($data.profiles.Count) |", '',
    "Version of the app: $version", '', '## Written by hand', '', '- [[Facts/Products and links]]', '- [[Facts/Measurements]]', '- [[Facts/What we can say]]', '', 'For the website: `data/raspberry-x.json` has the same data in one file.')
# A pipe inside a table needs a backslash in Obsidian.
$homeNote = $homeNote | ForEach-Object { if ($_ -match '^\| \[\[') { $_ -replace '(\[\[[^\]|]+)\|', '$1\|' } else { $_ } }
[IO.File]::WriteAllText((Join-Path $Out 'Home.md'), (($homeNote -join "`n") + "`n"), $utf8)
[IO.File]::WriteAllText((Join-Path $Out 'data\raspberry-x.json'), $json, $utf8)
Write-Host "Vault written: $($used.Count) notes, and raspberry-x.json for the vault and the public docs."
