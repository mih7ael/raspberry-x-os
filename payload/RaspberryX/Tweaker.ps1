#Requires -Version 5.1
<#
.SYNOPSIS
    Raspberry X OS first-launch hardware profiler and tweaker.

.DESCRIPTION
    Shows the PC components and a recommended profile (Low, Balanced or High).
    The user must confirm before any change is made.
    Run with -DryRun to print and save the plan without changing Windows.

.PARAMETER DryRun
    Build the plan and write it to the log folder. Does not change settings.

.PARAMETER NonInteractive
    Do not write console output or wait for keys. Allowed with -DryRun or -UnattendedApply.

.PARAMETER NoReboot
    Do not ask to restart after applying the tweaks.

.PARAMETER Profile
    Auto, Low, Balanced or High. Auto uses the recommended profile in -DryRun.
    In a real run the user still confirms the choice unless -UnattendedApply is used.

.PARAMETER SimulateHardwareJson
    Only valid with -DryRun. Read a hardware description from a JSON file.

.PARAMETER LogRoot
    Folder for logs and JSON output. Defaults to C:\RaspberryX\Logs in a real run.

.PARAMETER UnattendedApply
    Real apply without console prompts. Needs -Profile Low, Balanced or High. Used by
    the Raspberry X app after the user confirms the profile in the app.

.PARAMETER AfterUpdate
    With -UnattendedApply: applies the tweaks of a new app version to a PC that is already set up.
    Removes no apps and keeps the power plan, the wallpaper and the Start pins of the user.

.PARAMETER OptionsFile
    JSON options from the app: { "removeEdge": true, "disabled": ["reg|...", "svc|...", ...],
    "windows": { "win|darkMode": true, "win|background": "raspberry" } }.
    Defaults to Config\options.json next to this script. Missing file means defaults
    (Microsoft Edge removal on, no tweak disabled, Windows option defaults).

.PARAMETER OptionsReport
    Fast mode for the app: read the Windows options and their current registry values,
    write options-report.json to LogRoot and exit. Read only. With -DryRun the registry
    is not read and Current is the planned value.

.PARAMETER OptionsServer
    Stays open for the app and does -ApplyOptions and -OptionsReport for every line it gets.

.PARAMETER ApplyOptions
    Fast mode for the app: apply only the Windows options named in the "apply" list of the
    options file, write options-result.json to LogRoot and exit. Nothing else is changed.

.PARAMETER CheckTweaks
    For the app, with -Profile Low, Balanced or High: compares the tweaks of the profile and the saved
    options with this PC and writes tweak-check.json to LogRoot. Read only.

.PARAMETER RepairTweaks
    For the app, with -Profile: sets only the tweaks named in the "apply" list of the options file again,
    checks them and writes tweak-repair.json. It removes no app and changes nothing else.

.PARAMETER Revert
    For the app: writes back the values from before Raspberry X that are in Config\before.json, and writes
    revert-result.json. Removed apps do not come back.

.PARAMETER RemoveApps
    For Windows Setup, before the first account exists: takes the chosen apps and Microsoft Edge out of the
    new Windows, so they are never installed. Writes apps-result.json. Apply looks for them again later.

.PARAMETER ConfigRoot
    Folder for Config\options.json. Defaults to Config next to this script.
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$NonInteractive,
    [switch]$NoReboot,
    [switch]$UnattendedApply,
    [switch]$AfterUpdate,
    [switch]$OptionsReport,
    [switch]$ApplyOptions,
    [switch]$OptionsServer,
    [switch]$CheckTweaks,
    [switch]$RepairTweaks,
    [switch]$RemoveApps,
    [switch]$Revert,
    [ValidateSet('', 'Low', 'Balanced', 'High')]
    [string]$InstallPowerPlan = '',
    [ValidateSet('Auto', 'Low', 'Balanced', 'High')]
    [string]$Profile = 'Auto',
    [string]$SimulateHardwareJson = '',
    [string]$LogRoot = '',
    [string]$OptionsFile = '',
    [string]$ConfigRoot = ''
)

$ErrorActionPreference = 'Stop'
$script:IsDryRun = [bool]$DryRun
$script:IsNonInteractive = [bool]$NonInteractive -or [bool]$UnattendedApply -or [bool]$OptionsReport -or [bool]$ApplyOptions -or [bool]$OptionsServer -or [bool]$InstallPowerPlan -or [bool]$CheckTweaks -or [bool]$RepairTweaks -or [bool]$RemoveApps -or [bool]$Revert
$script:ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$script:FatalFailures = 0

if ($script:IsNonInteractive -and -not ($script:IsDryRun -or $UnattendedApply -or $OptionsReport -or $ApplyOptions -or $OptionsServer -or $InstallPowerPlan -or $CheckTweaks -or $RepairTweaks -or $RemoveApps -or $Revert)) {
    throw '-NonInteractive is allowed only with -DryRun or -UnattendedApply.'
}
if (@($OptionsReport, $ApplyOptions, $OptionsServer, $UnattendedApply, $InstallPowerPlan, $CheckTweaks, $RepairTweaks, $RemoveApps, $Revert | Where-Object { $_ }).Count -gt 1) {
    throw 'Use only one of -OptionsReport, -ApplyOptions, -OptionsServer, -InstallPowerPlan, -CheckTweaks, -RepairTweaks, -RemoveApps, -Revert and -UnattendedApply.'
}
if (($CheckTweaks -or $RepairTweaks) -and $Profile -eq 'Auto') {
    throw '-CheckTweaks and -RepairTweaks need -Profile Low, Balanced or High.'
}
if ($SimulateHardwareJson -and -not $script:IsDryRun) {
    throw '-SimulateHardwareJson is allowed only with -DryRun.'
}
if ($UnattendedApply -and $Profile -eq 'Auto') {
    throw '-UnattendedApply needs -Profile Low, Balanced or High.'
}
if ($AfterUpdate -and -not $UnattendedApply) {
    throw '-AfterUpdate needs -UnattendedApply.'
}
if ($UnattendedApply -and $script:IsDryRun) {
    throw '-UnattendedApply cannot be combined with -DryRun.'
}

if (-not $LogRoot) {
    if ($script:IsDryRun) {
        $LogRoot = Join-Path $script:ScriptRoot 'dryrun-output'
    }
    else {
        $LogRoot = 'C:\RaspberryX\Logs'
    }
}
$script:LogRoot = [System.IO.Path]::GetFullPath($LogRoot)
New-Item -ItemType Directory -Force -Path $script:LogRoot | Out-Null
$script:LogFile = Join-Path $script:LogRoot ('tweaker-{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:TweakRoot = Join-Path $script:ScriptRoot 'Tweaks'
$script:OverallTweakFile = Join-Path $script:TweakRoot 'Overall\Baseline.psd1'
$script:AppListFile = Join-Path $script:TweakRoot 'Overall\remove-apps.txt'
$script:PowerPlanFile = Join-Path $script:TweakRoot 'Overall\power-plan.txt'
$script:PowerPlanDefinitionFile = Join-Path $script:TweakRoot 'Overall\RaspberryX-Plans.psd1'
$script:WindowsOptionsFile = Join-Path $script:TweakRoot 'Overall\WindowsOptions.psd1'
if (-not $ConfigRoot) { $ConfigRoot = Join-Path $script:ScriptRoot 'Config' }
$script:ConfigRoot = [System.IO.Path]::GetFullPath($ConfigRoot)
if (-not $OptionsFile) { $OptionsFile = Join-Path $script:ConfigRoot 'options.json' }
$script:OptionsFile = [System.IO.Path]::GetFullPath($OptionsFile)
$script:Options = [pscustomobject]@{ RemoveEdge = $true; Disabled = @(); Windows = @{}; Apply = @() }
# These apps stay when no choice was saved (user decision). lib.rs and apps.ts have the same list.
$script:KeptApps = @('Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp')
$script:LogBuffer = New-Object System.Collections.Generic.List[string]
$script:TweakDataCache = @{}
$script:Skipped = [pscustomobject]@{
    Registry = New-Object System.Collections.ArrayList
    Services = New-Object System.Collections.ArrayList
    Tasks    = New-Object System.Collections.ArrayList
    Commands = New-Object System.Collections.ArrayList
}
$script:DisabledKeys = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
$script:DisabledApplied = New-Object System.Collections.Generic.List[string]
$script:AppCatalog = @()
$script:EdgeRemovalPlanned = $false
$script:WindowsOptionsDefinition = $null
$script:EdgeRemoved = $false
$script:WallpaperApplied = ''
$script:ConfiguredPowerPlan = ''
$script:PowerPlanApplied = ''
$script:OptRegOk = 0
$script:OptRegFail = 0
$script:WindowsOptionPlan = @()
$script:OptionRegPlan = New-Object System.Collections.ArrayList
$script:WallpaperMode = 'raspberry'
$script:OpenKeys = @{}
$script:RegPlan = New-Object System.Collections.ArrayList
$script:ServicePlan = New-Object System.Collections.ArrayList
$script:TaskPlan = New-Object System.Collections.ArrayList
$script:CommandPlan = New-Object System.Collections.ArrayList
$script:TweakerWindowFocused = $false

function Read-OptionsFile {
    # -OptionsServer reads a new file for every request, so nothing of the last one may stay.
    $script:Options = [pscustomobject]@{ RemoveEdge = $true; Disabled = @(); Windows = @{}; Apply = @() }
    $script:DisabledKeys.Clear()
    try {
        $loadedOptions = Get-Content -LiteralPath $script:OptionsFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($loadedOptions.PSObject.Properties.Name -contains 'removeEdge') {
            $script:Options.RemoveEdge = [bool]$loadedOptions.removeEdge
        }
        if ($loadedOptions.PSObject.Properties.Name -contains 'disabled' -and $null -ne $loadedOptions.disabled) {
            foreach ($key in @($loadedOptions.disabled)) {
                $text = [string]$key
                if ($text) { [void]$script:DisabledKeys.Add($text) }
            }
        }
        if ($loadedOptions.PSObject.Properties.Name -contains 'apply' -and $null -ne $loadedOptions.apply) {
            $script:Options.Apply = @($loadedOptions.apply | ForEach-Object { [string]$_ } | Where-Object { $_ })
        }
        if ($loadedOptions.PSObject.Properties.Name -contains 'windows' -and $null -ne $loadedOptions.windows) {
            foreach ($prop in $loadedOptions.windows.PSObject.Properties) {
                $script:Options.Windows[[string]$prop.Name] = $prop.Value
            }
        }
    }
    catch {
        throw "Could not read options file ${script:OptionsFile}: $($_.Exception.Message)"
    }
}

if (Test-Path -LiteralPath $script:OptionsFile -PathType Leaf) {
    Read-OptionsFile
}
elseif ($OptionsFile -and -not (Test-Path -LiteralPath $script:OptionsFile -PathType Leaf) -and $PSBoundParameters.ContainsKey('OptionsFile')) {
    # An explicit options file that is missing is an error; the default path is optional.
    throw "Options file not found: $($script:OptionsFile)"
}
else {
    foreach ($name in $script:KeptApps) { [void]$script:DisabledKeys.Add('app|' + $name) }
}

function Write-Log {
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [ValidateSet('INFO', 'WARN', 'ERROR', 'OK', 'STEP')][string]$Level = 'INFO'
    )
    $line = '[{0}] [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    if ($script:IsDryRun) {
        # Dry runs write hundreds of lines. They are written once, by Save-LogBuffer.
        $script:LogBuffer.Add($line)
    }
    else {
        try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 }
        catch { }
    }
    if (-not $script:IsNonInteractive) {
        $color = 'Gray'
        switch ($Level) {
            'ERROR' { $color = 'Red' }
            'WARN' { $color = 'Yellow' }
            'OK' { $color = 'Green' }
            'STEP' { $color = 'Cyan' }
        }
        Write-Host $Message -ForegroundColor $color
    }
}

function Save-LogBuffer {
    if ($script:LogBuffer.Count -eq 0) { return }
    try { Add-Content -LiteralPath $script:LogFile -Value $script:LogBuffer.ToArray() -Encoding UTF8 }
    catch { }
    $script:LogBuffer.Clear()
}

function Write-Ui {
    param([string]$Text = '', [string]$Color = 'Gray')
    Write-Host $Text -ForegroundColor $Color
}

function Import-TweakDataFile {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Label)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "${Label} is missing: $Path"
    }
    if ($script:TweakDataCache.ContainsKey($Path)) { return $script:TweakDataCache[$Path] }
    try {
        $script:TweakDataCache[$Path] = Import-PowerShellDataFile -LiteralPath $Path -ErrorAction Stop
        return $script:TweakDataCache[$Path]
    }
    catch { throw "Could not read ${Label}: $($_.Exception.Message)" }
}

function Get-OverallTweakDefinition {
    return Import-TweakDataFile -Path $script:OverallTweakFile -Label 'overall tweak definition'
}

function Get-WindowsOptionsDefinition {
    if ($script:WindowsOptionsDefinition) { return $script:WindowsOptionsDefinition }
    $main = Import-TweakDataFile -Path $script:WindowsOptionsFile -Label 'Windows options definition'
    # Windows PowerShell cannot read very large data files, so more options are in WindowsOptions-*.psd1.
    $all = @($main.Options)
    foreach ($file in @(Get-ChildItem -LiteralPath (Split-Path -Parent $script:WindowsOptionsFile) -Filter 'WindowsOptions-*.psd1' -File | Sort-Object Name)) {
        $all += @((Import-TweakDataFile -Path $file.FullName -Label $file.Name).Options)
    }
    $script:WindowsOptionsDefinition = @{ Groups = $main.Groups; Options = $all }
    return $script:WindowsOptionsDefinition
}

function Build-WindowsOptionsPlan {
    # -Only skips all other options, so a single switch is fast.
    param([string[]]$Only = @())
    $definition = Get-WindowsOptionsDefinition
    $groupNames = @{}
    if ($definition.ContainsKey('Groups')) {
        foreach ($group in @($definition.Groups)) { $groupNames[[string]$group.Key] = [string]$group.Name }
    }
    $options = New-Object System.Collections.ArrayList
    $registry = New-Object System.Collections.ArrayList
    $wallpaper = 'raspberry'
    foreach ($opt in @($definition.Options)) {
        $key = [string]$opt.Key
        if ($Only.Count -gt 0 -and $Only -notcontains $key) { continue }
        $kind = [string]$opt.Kind
        $value = $opt.Default
        $isSet = $script:Options.Windows.ContainsKey($key)
        if ($isSet) { $value = $script:Options.Windows[$key] }
        # OnlyWhenSet options never overwrite a Windows setting the user did not touch in the app.
        $writeRegistry = $isSet -or -not ($opt.ContainsKey('OnlyWhenSet') -and $opt.OnlyWhenSet)
        $entries = @()
        if ($kind -eq 'Toggle') {
            $boolValue = $false
            if ($value -is [bool]) { $boolValue = [bool]$value }
            elseif ([string]$value -match '^(?i:true|1|on|yes)$') { $boolValue = $true }
            $value = $boolValue
            if ($boolValue) { $entries = @($opt.On) } else { $entries = @($opt.Off) }
        }
        elseif ($kind -eq 'Choice') {
            $text = [string]$value
            $choiceValues = @()
            if ($opt.ContainsKey('Choices') -and $opt.Choices) { $choiceValues = @($opt.Choices | ForEach-Object { [string]$_.Value }) }
            if ($choiceValues -notcontains $text) { $text = [string]$opt.Default }
            $value = $text
            if ($key -eq 'win|background') {
                if ($text -eq 'custom' -and -not (Get-CustomWallpaperPath)) {
                    Write-Log 'The chosen wallpaper picture was not found. Using the Raspberry X wallpaper.' 'WARN'
                    $text = [string]$opt.Default
                    $value = $text
                }
                $wallpaper = $text
            }
            $selected = @($opt.Choices | Where-Object { [string]$_.Value -eq $text }) | Select-Object -First 1
            if ($selected -and $selected.ContainsKey('Registry')) { $entries = @($selected.Registry) }
        }
        if ($writeRegistry) {
            foreach ($entry in $entries) {
                $type = 'DWord'
                if ($entry.ContainsKey('Type') -and $entry.Type) { $type = [string]$entry.Type }
                [void]$registry.Add([pscustomobject]@{
                        Key   = ('opt|{0}|{1}|{2}|{3}' -f $key, [string]$entry.Scope, [string]$entry.Path, [string]$entry.Name)
                        Scope = [string]$entry.Scope
                        Path  = [string]$entry.Path
                        Name  = [string]$entry.Name
                        Type  = $type
                        Value = $(if ($entry.ContainsKey('Value')) { $entry.Value } else { '(Windows default)' })
                        Note  = ('Windows option: ' + [string]$opt.Name)
                        Part  = [string]$entry['Part']
                        Bit   = [int]$entry['Bit']
                        Base  = [string]$entry['Base']
                        Needs = [string]$entry['Needs']
                        Optional = [bool]$entry['Optional']
                        Action = $(if ($entry['RemoveKey']) { 'RemoveKey' } elseif ($entry['Remove']) { 'Remove' } else { 'Set' })
                    })
            }
        }
        $choiceList = @()
        if ($opt.ContainsKey('Choices') -and $opt.Choices) {
            foreach ($choice in @($opt.Choices)) {
                $choiceList += [pscustomobject]@{
                    Value       = [string]$choice.Value
                    Label       = [string]$choice.Label
                    Description = [string]$choice.Description
                    Warning     = [string]$choice['Warning']
                }
            }
        }
        $onText = ''
        $offText = ''
        if ($opt.ContainsKey('OnText')) { $onText = [string]$opt.OnText }
        if ($opt.ContainsKey('OffText')) { $offText = [string]$opt.OffText }
        $groupLabel = [string]$opt.Group
        if ($groupNames.ContainsKey($groupLabel) -and $groupNames[$groupLabel]) { $groupLabel = $groupNames[$groupLabel] }
        [void]$options.Add([pscustomobject]@{
                Key         = $key
                Group       = $groupLabel
                Name        = [string]$opt.Name
                Kind        = $kind
                Short       = [string]$opt.Short
                Description = [string]$opt.Description
                Value       = $value
                Default     = $opt.Default
                Restart     = $(if ($opt.ContainsKey('Restart')) { [string]$opt.Restart } else { '' })
                OnlyWhenSet = [bool]($opt.ContainsKey('OnlyWhenSet') -and $opt.OnlyWhenSet)
                Warning     = [string]$opt['Warning']
                WarnOn      = [bool]$opt['WarnOn']
                OnText      = $onText
                OffText     = $offText
                Choices     = @($choiceList)
            })
    }
    $script:WindowsOptionPlan = @($options)
    $script:OptionRegPlan = $registry
    $script:WallpaperMode = $wallpaper
}

# ---------- the values from before, for "Revert changes" ----------
# Config\before.json has the first value of everything Raspberry X changes. It is written right before a change and
# an entry is never replaced, so Revert always goes back to the time before Raspberry X.
$script:Before = $null
$script:BeforeNew = $false

# The app gives a temporary -ConfigRoot for a single switch, so this is always the folder next to this script.
function Get-BeforePath { return (Join-Path $script:ScriptRoot 'Config\before.json') }

function Read-Before {
    if ($script:Before) { return }
    $script:BeforeNew = $false
    $script:Before = @{ Schema = 1; At = (Get-Date).ToString('o'); Late = $false; PowerPlan = ''; Registry = @{}; Services = @{}; Tasks = @{}; Commands = @(); Work = @() }
    $path = Get-BeforePath
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        $saved = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($name in @('At', 'Late', 'PowerPlan')) { $script:Before[$name] = $saved.$name }
        foreach ($name in @('Commands', 'Work')) { $script:Before[$name] = @($saved.$name | Where-Object { $_ }) }
        foreach ($name in @('Registry', 'Services', 'Tasks')) { foreach ($item in $saved.$name.PSObject.Properties) { $script:Before[$name][$item.Name] = $item.Value } }
        return
    }
    # Applied by a version that saved nothing: the values of today are already the ones of Raspberry X.
    $script:Before.Late = Test-Path -LiteralPath (Join-Path (Split-Path -Parent $path) 'setup.json') -PathType Leaf
    $script:BeforeNew = $true
}

function Save-Before {
    if (-not $script:BeforeNew) { return }
    $path = Get-BeforePath
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
    # A PC that turns off in the middle must not leave half a file.
    [IO.File]::WriteAllText($path + '.new', ($script:Before | ConvertTo-Json -Depth 6 -Compress), (New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath ($path + '.new') -Destination $path -Force
    $script:BeforeNew = $false
}

function Add-BeforeRegistry {
    param([string]$Scope, [string]$Path, [string]$Name)
    if ($Name -in @('(key)', 'x')) { $Name = '(default)' }
    $id = '{0}|{1}|{2}' -f $Scope, $Path, $Name
    if ($script:Before.Registry.ContainsKey($id)) { return }
    $root = if ($Scope -eq 'HKCU') { [Microsoft.Win32.Registry]::CurrentUser } else { [Microsoft.Win32.Registry]::LocalMachine }
    $item = @{ Exists = $false; Type = ''; Value = $null; Made = '' }
    $key = $null
    try { $key = $root.OpenSubKey($Path) } catch { return }
    if ($key) {
        $real = if ($Name -eq '(default)') { '' } else { $Name }
        if (@($key.GetValueNames()) -contains $real) {
            $item.Exists = $true
            $item.Type = [string]$key.GetValueKind($real)
            $item.Value = $key.GetValue($real, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            if ($item.Value -is [byte[]]) { $item.Value = [Convert]::ToBase64String($item.Value) }
        }
        $key.Close()
    }
    else {
        # The first folder of the path that does not exist yet. Revert takes it away again when it is empty.
        $part = $Path
        while ($part) {
            $item.Made = $part
            $part = Split-Path -Parent $part
            if (-not $part) { break }
            $up = $null
            try { $up = $root.OpenSubKey($part) } catch { break }
            if ($up) { $up.Close(); break }
        }
    }
    $script:Before.Registry[$id] = $item
    $script:BeforeNew = $true
}

function Add-BeforeEntries {
    param($Entries)
    if ($script:IsDryRun) { return }
    Read-Before
    foreach ($entry in @($Entries)) {
        if (-not $entry) { continue }
        if (-not (Test-EntryFits -Path $entry.Path -Needs ([string]$entry.Needs))) { continue }
        Add-BeforeRegistry -Scope $entry.Scope -Path $entry.Path -Name $entry.Name
        if ($entry.PSObject.Properties['Action'] -and $entry.Action -eq 'Set' -and $entry.Key -match '^opt\|(win\|[^|]+)\|' -and $script:WorkOptions -contains $Matches[1] -and $script:Before.Work -notcontains $Matches[1]) {
            $script:Before.Work += $Matches[1]
            $script:BeforeNew = $true
        }
    }
    Close-RegistryNow
}

# Only one run may change Windows at a time, on the whole PC. When the app closes or crashes, its run goes on without it.
# Windows frees the lock when the process ends. The app looks at the same name (wait_for_other_run in lib.rs).
function Enter-OnlyRun {
    if ($script:IsDryRun -or $script:OnlyRun) { return }
    try { $script:OnlyRun = New-Object System.Threading.Mutex($false, 'Global\RaspberryXTweaker') }
    catch { Write-Log ('No lock for this run: ' + $_.Exception.Message) 'WARN'; return }
    try {
        if ($script:OnlyRun.WaitOne(0)) { return }
        Write-Log 'Another run is still changing Windows. This one starts after it.' 'STEP'
        Save-LogBuffer
        if ($script:OnlyRun.WaitOne([TimeSpan]::FromMinutes(20))) { return }
    }
    catch [System.Threading.AbandonedMutexException] { return }
    throw 'Another run is still changing Windows. Nothing was changed. Restart the PC and try again.'
}

function Save-BeforeApply {
    # Everything that a profile changes, right before it does.
    if ($script:IsDryRun) { return }
    Read-Before
    Add-BeforeEntries -Entries (@($script:RegPlan) + @($script:OptionRegPlan) + @(Get-PrintMenuEntries))
    foreach ($entry in $script:ServicePlan) {
        if ($script:Before.Services.ContainsKey($entry.Name)) { continue }
        $start = Get-RegistryNow -Scope 'HKLM' -Path ('SYSTEM\CurrentControlSet\Services\' + $entry.Name) -Name 'Start'
        if ($null -ne $start) { $script:Before.Services[$entry.Name] = [int]$start; $script:BeforeNew = $true }
    }
    Close-RegistryNow
    $scheduler = New-Object -ComObject Schedule.Service
    $scheduler.Connect()
    foreach ($entry in $script:TaskPlan) {
        $id = $entry.Path + $entry.Name
        if ($script:Before.Tasks.ContainsKey($id)) { continue }
        try { $script:Before.Tasks[$id] = [bool]$scheduler.GetFolder($entry.Path.TrimEnd('\')).GetTask($entry.Name).Enabled; $script:BeforeNew = $true } catch { }
    }
    foreach ($entry in $script:CommandPlan) {
        if ($entry.Program -eq 'reg.exe') { Add-BeforeRegistry -Scope 'HKCU' -Path ($entry.Arguments[1] -replace '^HKCU\\', '') -Name $entry.Arguments[3] }
        elseif ($entry.Program -eq 'setx.exe') { Add-BeforeRegistry -Scope 'HKLM' -Path 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name $entry.Arguments[0] }
        elseif ($script:Before.Commands -notcontains $entry.Key) { $script:Before.Commands += $entry.Key; $script:BeforeNew = $true }
    }
    # Written by the functions for the wallpaper, the accent color and the visual effects.
    foreach ($name in @('Wallpaper', 'WallpaperStyle', 'TileWallpaper', 'UserPreferencesMask')) { Add-BeforeRegistry -Scope 'HKCU' -Path 'Control Panel\Desktop' -Name $name }
    Add-BeforeRegistry -Scope 'HKCU' -Path 'Control Panel\Colors' -Name 'Background'
    foreach ($name in @('AccentPalette', 'AccentColorMenu', 'StartColorMenu')) { Add-BeforeRegistry -Scope 'HKCU' -Path 'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' -Name $name }
    foreach ($name in @('AccentColor', 'ColorizationColor', 'ColorizationAfterglow')) { Add-BeforeRegistry -Scope 'HKCU' -Path 'Software\Microsoft\Windows\DWM' -Name $name }
    foreach ($scope in @('HKLM', 'HKCU')) { Add-BeforeRegistry -Scope $scope -Path 'SOFTWARE\Policies\Microsoft\Windows\Explorer' -Name 'ConfigureStartPins' }
    Add-BeforeRegistry -Scope 'HKLM' -Path 'SOFTWARE\Microsoft\PolicyManager\current\device\Start' -Name 'ConfigureStartPins'
    $picture = 'SOFTWARE\Microsoft\Windows\CurrentVersion\AccountPicture\Users\' + [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    foreach ($size in @(32, 40, 48, 64, 96, 192, 208, 240, 424, 448, 1080)) { Add-BeforeRegistry -Scope 'HKLM' -Path $picture -Name ('Image' + $size) }
    if (-not $script:Before.PowerPlan) {
        $script:Before.PowerPlan = [string](Get-RegistryNow -Scope 'HKLM' -Path 'SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' -Name 'ActivePowerScheme')
        Close-RegistryNow
        $script:BeforeNew = $true
    }
    Save-Before
}

function Restore-RegistryValue {
    param([string]$Id, $Item)
    $scope, $path, $name = $Id -split '\|', 3
    $root = if ($scope -eq 'HKCU') { [Microsoft.Win32.Registry]::CurrentUser } else { [Microsoft.Win32.Registry]::LocalMachine }
    $real = if ($name -eq '(default)') { '' } else { $name }
    if ($Item.Exists) {
        $value = $Item.Value
        switch ($Item.Type) {
            'Binary' { $value = [Convert]::FromBase64String([string]$value) }
            'MultiString' { $value = [string[]]@($value) }
            'DWord' { $value = [BitConverter]::ToInt32([BitConverter]::GetBytes([int64]$value), 0) }
            'QWord' { $value = [int64]$value }
            default { $value = [string]$value }
        }
        $key = $root.CreateSubKey($path)
        $key.SetValue($real, $value, [Microsoft.Win32.RegistryValueKind]$Item.Type)
        $key.Close()
        Set-AppPermission -Scope $scope -Path $path -Name $name -Value $value
        return
    }
    $key = $root.OpenSubKey($path, $true)
    if ($key) { $key.DeleteValue($real, $false); $key.Close() }
    # Only folders that were not there before, and only while they are empty.
    $part = $path
    while ($Item.Made -and $part.Length -ge ([string]$Item.Made).Length) {
        $key = $root.OpenSubKey($part)
        if ($key) {
            $empty = $key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0
            $key.Close()
            if (-not $empty) { break }
            # An empty folder does nothing. Windows protects a few of them.
            try { $root.DeleteSubKey($part, $false) } catch { break }
        }
        $part = Split-Path -Parent $part
        if (-not $part) { break }
    }
}

function Invoke-Revert {
    if (-not (Test-Path -LiteralPath (Get-BeforePath) -PathType Leaf)) { throw 'The values from before were not saved on this PC.' }
    Read-Before
    $ok = 0
    $failed = New-Object System.Collections.ArrayList
    if ($script:IsDryRun) {
        [pscustomobject]@{ DryRun = $true; Restored = 0; Failed = @(); Planned = $script:Before.Registry.Count + $script:Before.Services.Count + $script:Before.Tasks.Count } |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $script:LogRoot 'revert-result.json') -Encoding UTF8
        return
    }
    # Shares, firewall rules and the guest account are no registry values.
    foreach ($key in @($script:Before.Work)) {
        $option = @((Get-WindowsOptionsDefinition).Options | Where-Object { $_.Key -eq $key })[0]
        if ($option) { try { Invoke-OptionWork -Key $key -Value $option.Windows } catch { [void]$failed.Add($key); Write-Log ('Revert failed: {0} - {1}' -f $key, $_.Exception.Message) 'WARN' } }
    }
    foreach ($id in @($script:Before.Registry.Keys)) {
        try { Restore-RegistryValue -Id $id -Item $script:Before.Registry[$id]; $ok++ }
        catch {
            $scope, $path, $name = $id -split '\|', 3
            if (Test-WidgetsEntry ([pscustomobject]@{ Path = $path; Name = $name })) { continue }
            # Windows protects the keys of a few services. Its own program for services may change them.
            if ($name -eq 'Start' -and $path -match '^SYSTEM\\CurrentControlSet\\Services\\([A-Za-z0-9_.]+)$' -and (Set-ServiceStart -Name $Matches[1] -Start $script:Before.Registry[$id].Value)) { $ok++; continue }
            [void]$failed.Add($id)
            Write-Log ('Revert failed: {0} - {1}' -f $id, $_.Exception.Message) 'WARN'
        }
    }
    foreach ($name in @($script:Before.Services.Keys)) {
        if (-not (Get-Service -Name $name -ErrorAction SilentlyContinue)) { continue }
        if (Set-ServiceStart -Name $name -Start $script:Before.Services[$name]) { $ok++ } else { [void]$failed.Add('svc|' + $name) }
    }
    $scheduler = New-Object -ComObject Schedule.Service
    $scheduler.Connect()
    foreach ($id in @($script:Before.Tasks.Keys)) {
        if (-not $script:Before.Tasks[$id]) { continue }
        $at = $id.LastIndexOf('\')
        $folder = $id.Substring(0, $at)
        try { $scheduler.GetFolder($folder).GetTask($id.Substring($at + 1)).Enabled = $true; $ok++ }
        catch { if ($_.Exception.HResult -ne -2147024894) { [void]$failed.Add('task|' + $id) } }
    }
    $undo = @{}
    foreach ($command in @((Get-OverallTweakDefinition).CommandsToRun)) { if ($command['Undo']) { $undo[('cmd|{0}|{1}' -f $command.Program, ($command.Arguments -join ' '))] = $command } }
    foreach ($key in @($script:Before.Commands)) {
        if (-not $undo.ContainsKey($key)) { continue }
        $start = New-Object System.Diagnostics.ProcessStartInfo $undo[$key].Program, (@($undo[$key].Undo) -join ' ')
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $process = [System.Diagnostics.Process]::Start($start)
        # Turning features of Windows on again takes a few minutes.
        $wait = if ($undo[$key].Program -eq 'dism.exe') { 600000 } else { 60000 }
        if (-not $process.WaitForExit($wait)) { $process.Kill() }
        elseif ($process.ExitCode -in @(0, 3010)) { $ok++ }
        # Many virtual machines and some PCs have no hibernation, so a refusal is no problem.
        else { Write-Log ('Undo exited with code {0}: {1}' -f $process.ExitCode, $key) 'WARN' }
    }
    if ($script:Before.PowerPlan -match '^[0-9a-f-]{36}$') {
        & "$env:SystemRoot\System32\powercfg.exe" /setactive $script:Before.PowerPlan 2>$null
        if ($LASTEXITCODE -ne 0) { & "$env:SystemRoot\System32\powercfg.exe" /setactive '381b4222-f694-41f0-9685-ff5bb260df2e' 2>$null }
    }
    $picture = [string](Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue).Wallpaper
    if ($picture) { Update-DesktopWallpaper -Path $picture }
    Write-Log ('Reverted {0} values, failed: {1}' -f $ok, $failed.Count) 'OK'
    [pscustomobject]@{ DryRun = $false; Restored = $ok; Failed = @($failed) } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $script:LogRoot 'revert-result.json') -Encoding UTF8
    # The next apply saves the values of that time again.
    if ($failed.Count -eq 0) { Remove-Item -LiteralPath (Get-BeforePath) -Force }
}

# ---------- work of an option that is more than a registry value ----------
$script:WorkOptions = @('win|remoteDesktop', 'win|publicFolder', 'win|sharePassword', 'win|timeServer', 'win|autoTime')

function Set-ServiceStart {
    param([string]$Name, [int]$Start)
    $mode = @{ 0 = 'boot'; 1 = 'system'; 2 = 'auto'; 3 = 'demand'; 4 = 'disabled' }[$Start]
    if ($Start -eq 2 -and (Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $Name) -ErrorAction SilentlyContinue).DelayedAutostart -eq 1) { $mode = 'delayed-auto' }
    $null = & "$env:SystemRoot\System32\sc.exe" config $Name start= $mode
    return ($LASTEXITCODE -eq 0)
}

function Set-GuestForShares {
    # The switch "Password-protected sharing" of the old Control Panel: the guest account and its right to come over the network.
    param([bool]$Allowed)
    $guest = Get-LocalUser | Where-Object { $_.SID.Value -like 'S-1-5-21-*-501' } | Select-Object -First 1
    if (-not $guest) { throw 'Windows has no guest account.' }
    if ($Allowed) { Enable-LocalUser -SID $guest.SID } else { Disable-LocalUser -SID $guest.SID }
    $work = Join-Path $script:LogRoot ('rights-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work | Out-Null
    try {
        $file = Join-Path $work 'rights.inf'
        $null = & "$env:SystemRoot\System32\secedit.exe" /export /cfg $file /areas USER_RIGHTS /quiet
        $line = @(Get-Content -LiteralPath $file | Where-Object { $_ -match '^SeDenyNetworkLogonRight\s*=' })[0]
        # The guest stands there as its number or with its name.
        $names = @(($line -split '=', 2)[1] -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -ne $guest.Name -and $_ -ne ('*' + $guest.SID.Value) -and $_ -ne '*S-1-5-32-546' })
        if (-not $Allowed) { $names += '*' + $guest.SID.Value }
        @('[Unicode]', 'Unicode=yes', '[Version]', 'signature="$CHICAGO$"', 'Revision=1', '[Privilege Rights]', ('SeDenyNetworkLogonRight = ' + ($names -join ','))) | Set-Content -LiteralPath $file -Encoding Unicode
        $null = & "$env:SystemRoot\System32\secedit.exe" /configure /db (Join-Path $work 'rights.sdb') /cfg $file /areas USER_RIGHTS /quiet
        if ($LASTEXITCODE -ne 0) { throw 'Windows did not change the right of the guest account.' }
    }
    finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}

function Invoke-OptionWork {
    # Runs after the registry values of an option were written.
    param([string]$Key, $Value)
    switch ($Key) {
        'win|remoteDesktop' {
            # The rules are called "Remote Desktop" in every language by this number.
            $enabled = if ($Value) { 'True' } else { 'False' }
            Set-NetFirewallRule -Group '@FirewallAPI.dll,-28752' -Enabled $enabled -ErrorAction Stop
        }
        'win|publicFolder' {
            $share = Get-SmbShare -Name 'Public' -ErrorAction SilentlyContinue
            if ($share -and $share.Path -ne $env:PUBLIC) { throw 'Another folder is already shared with the name Public.' }
            if ($Value -and -not $share) {
                $everyone = (New-Object Security.Principal.SecurityIdentifier 'S-1-1-0').Translate([Security.Principal.NTAccount]).Value
                New-SmbShare -Name 'Public' -Path $env:PUBLIC -FullAccess $everyone -ErrorAction Stop | Out-Null
                $null = & "$env:SystemRoot\System32\icacls.exe" $env:PUBLIC /grant '*S-1-1-0:(OI)(CI)M' /q
            }
            elseif (-not $Value -and $share) {
                Remove-SmbShare -Name 'Public' -Force -ErrorAction Stop
                $null = & "$env:SystemRoot\System32\icacls.exe" $env:PUBLIC /remove:g '*S-1-1-0' /q
            }
        }
        'win|sharePassword' { Set-GuestForShares -Allowed (-not $Value) }
        { $_ -in 'win|timeServer', 'win|autoTime' } {
            if ((Get-Service -Name W32Time -ErrorAction SilentlyContinue).Status -eq 'Running') { $null = & "$env:SystemRoot\System32\w32tm.exe" /config /update }
        }
    }
}

function Sync-OptionServices {
    # A service that was turned off stops now, and one that was turned on starts now. True when only a restart can finish it.
    param($Entries)
    $restart = $false
    foreach ($entry in @($Entries)) {
        if ($entry.Name -ne 'Start' -or $entry.Path -notmatch '^SYSTEM\\CurrentControlSet\\Services\\([A-Za-z0-9_.]+)$') { continue }
        $name = $Matches[1]
        $service = Get-Service -Name $name -ErrorAction SilentlyContinue
        # Drivers are not in this list. They change with the next start.
        if (-not $service -or [string]$service.ServiceType -match 'Driver') { continue }
        try {
            if ([int]$entry.Value -eq 4 -and [string]$service.Status -ne 'Stopped') { Stop-Service -InputObject $service -Force -NoWait -ErrorAction Stop -WarningAction SilentlyContinue }
            elseif ([int]$entry.Value -eq 2 -and [string]$service.Status -eq 'Stopped') { $service.Start() }
        }
        catch { $restart = $true; Write-Log ('Service {0} changes with the next restart: {1}' -f $name, $_.Exception.Message) 'INFO' }
    }
    return $restart
}

function Get-PrintMenuEntries {
    # Printing is off in every profile, so Print goes away from the right-click menus. The option "Printing" brings both back.
    if ($script:Options.Windows.ContainsKey('win|printing') -or @($script:ServicePlan | Where-Object { $_.Name -eq 'Spooler' }).Count -eq 0) { return @() }
    $option = @((Get-WindowsOptionsDefinition).Options | Where-Object { $_.Key -eq 'win|printing' })[0]
    return @($option.Off | Where-Object { $_['Optional'] } | ForEach-Object { [pscustomobject]@{ Key = 'print'; Scope = $_.Scope; Path = $_.Path; Name = $_.Name; Type = 'String'; Value = ''; Needs = $_.Needs; Action = 'Set'; Part = ''; Bit = 0; Base = '' } })
}

function Get-CustomWallpaperPath {
    $path = ''
    if ($script:Options.Windows.ContainsKey('win|backgroundPath')) { $path = [string]$script:Options.Windows['win|backgroundPath'] }
    if (-not $path -or $path -notmatch '\.(?i:png|jpg|jpeg|bmp)$') { return '' }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return '' }
    return $path
}

function Get-TextPart {
    # Reads one part of a value such as "VRROptimizeEnable=1;SwapEffectUpgradeEnable=0;".
    param([string]$Text, [string]$Part)
    foreach ($piece in ($Text -split ';')) {
        $name, $value = $piece -split '=', 2
        if ($name -eq $Part) { return [string]$value }
    }
    return ''
}

function Set-NumberBit {
    # Changes one bit of a number that is saved as text, such as the Flags of Filter Keys. The other bits stay.
    # Base is the stock value of Windows. It is used when the value is missing or is not a number.
    param([string]$Text, [int]$Bit, [bool]$On, [string]$Base)
    $number = 0
    if (-not [int]::TryParse($Text, [ref]$number)) { $number = [int]$Base }
    if ($On) { return [string]($number -bor $Bit) }
    return [string]($number -band (-bnot $Bit))
}

function Set-AppPermission {
    # Windows keeps the switches of Settings > Privacy in its own store and ignores the registry value alone.
    # This program of Windows changes both, as the switch in Settings does.
    param([string]$Scope, [string]$Path, [string]$Name, $Value)
    if ($Scope -ne 'HKLM' -or $Name -ne 'Value') { return }
    if ($Path -notmatch '\\CapabilityAccessManager\\ConsentStore\\([A-Za-z]+)$') { return }
    $permission = $Matches[1]
    $program = Join-Path $env:SystemRoot 'System32\SystemSettingsAdminFlows.exe'
    if (-not (Test-Path -LiteralPath $program -PathType Leaf)) { return }
    $start = New-Object System.Diagnostics.ProcessStartInfo $program, ('SetCamSystemGlobal {0} {1}' -f $permission, [int]([string]$Value -eq 'Allow'))
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $process = [System.Diagnostics.Process]::Start($start)
    if (-not $process.WaitForExit(10000)) {
        $process.Kill()
        throw ('Windows did not answer for the permission ' + $permission)
    }
    # E_INVALIDARG: this Windows version does not have the permission, so the registry value is enough.
    if ($process.ExitCode -ne 0 -and $process.ExitCode -ne -2147024809) { throw ('Windows did not change the permission {0} ({1})' -f $permission, $process.ExitCode) }
}

function Get-RegistryNow {
    # One registry value, or null. Get-ItemProperty needs seconds for all options together, this needs a few milliseconds.
    # Opened keys stay in $script:OpenKeys until Close-RegistryNow, so a report reads every key once.
    param([string]$Scope, [string]$Path, [string]$Name)
    $id = $Scope + '|' + $Path
    if (-not $script:OpenKeys.ContainsKey($id)) {
        $root = [Microsoft.Win32.Registry]::LocalMachine
        if ($Scope -eq 'HKCU') { $root = [Microsoft.Win32.Registry]::CurrentUser }
        $key = $null
        try { $key = $root.OpenSubKey($Path) } catch { }
        $script:OpenKeys[$id] = $key
    }
    $key = $script:OpenKeys[$id]
    if ($null -eq $key) { return $null }
    if ($Name -eq '(default)') { $Name = '' }
    return $key.GetValue($Name)
}

function Close-RegistryNow {
    foreach ($key in $script:OpenKeys.Values) { if ($null -ne $key) { $key.Close() } }
    $script:OpenKeys = @{}
}

function Test-RegistryKey {
    param([string]$Scope, [string]$Path)
    $null = Get-RegistryNow -Scope $Scope -Path $Path -Name 'x'
    return ($null -ne $script:OpenKeys[$Scope + '|' + $Path])
}

function Test-EntryFits {
    # False when this PC does not have the service or driver behind an entry. Nothing is written then.
    param([string]$Path, [string]$Needs)
    if ($Path -match '^(?i:SYSTEM\\CurrentControlSet\\Services\\[^\\]+)') { if (-not (Test-RegistryKey -Scope 'HKLM' -Path $Matches[0])) { return $false } }
    if ($Needs -and -not (Test-RegistryKey -Scope 'HKLM' -Path $Needs)) { return $false }
    return $true
}

function Set-OptionRegistryEntry {
    param($Entry)
    $target = '{0}:\{1}' -f $Entry.Scope, $Entry.Path
    if (-not (Test-EntryFits -Path $Entry.Path -Needs ([string]$Entry.Needs))) { return }
    if ($Entry.Action -eq 'RemoveKey') {
        # Deletes a whole key, so only the few keys that Raspberry X itself makes are allowed.
        if ($Entry.Path -notmatch '^(?i:Software\\Classes\\CLSID\\\{[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\}|SOFTWARE\\Classes\\ms-gam(ebar|ebarservices|ingoverlay)\\shell|SOFTWARE\\Classes\\(\*|Directory)\\shell\\runas|SYSTEM\\CurrentControlSet\\Control\\(Network\\NewNetworkWindowOff|SafeBoot\\(Minimal|Network)\\MSIServer))$') {
            throw 'This key must not be deleted.'
        }
        if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction Stop }
        return
    }
    if ($Entry.Action -eq 'Remove') {
        if ($null -ne (Get-ItemProperty -LiteralPath $target -Name $Entry.Name -ErrorAction SilentlyContinue)) {
            Remove-ItemProperty -LiteralPath $target -Name $Entry.Name -Force -ErrorAction Stop
        }
        return
    }
    if (-not (Test-Path -LiteralPath $target)) { New-Item -Path $target -Force | Out-Null }
    if ($Entry.Name -eq '(default)') {
        Set-Item -LiteralPath $target -Value ([string]$Entry.Value) -Force
        return
    }
    $value = $Entry.Value
    if ($Entry.Part) {
        # Windows keeps several settings in one text. The others must stay.
        $item = Get-ItemProperty -LiteralPath $target -Name $Entry.Name -ErrorAction SilentlyContinue
        $pieces = @()
        if ($item) { $pieces = @([string]$item.($Entry.Name) -split ';' | Where-Object { $_ -and ($_ -split '=', 2)[0] -ne $Entry.Part }) }
        $value = (@($pieces) + ('{0}={1}' -f $Entry.Part, $Entry.Value) -join ';') + ';'
    }
    if ($Entry.Bit -and $Entry.Type -eq 'Binary') {
        # Windows keeps many switches in the first four bytes of UserPreferencesMask. The others must stay.
        $value = [byte[]](Get-ItemProperty -LiteralPath $target -Name $Entry.Name -ErrorAction Stop).($Entry.Name)
        $number = [BitConverter]::ToInt32($value, 0)
        $number = if ([string]$Entry.Value -eq '1') { $number -bor $Entry.Bit } else { $number -band (-bnot $Entry.Bit) }
        [BitConverter]::GetBytes([int]$number).CopyTo($value, 0)
    }
    elseif ($Entry.Bit) {
        $item = Get-ItemProperty -LiteralPath $target -Name $Entry.Name -ErrorAction SilentlyContinue
        $text = ''
        if ($item) { $text = [string]$item.($Entry.Name) }
        $value = Set-NumberBit -Text $text -Bit $Entry.Bit -On ([string]$Entry.Value -eq '1') -Base $Entry.Base
    }
    try { New-ItemProperty -LiteralPath $target -Name $Entry.Name -Value $value -PropertyType $Entry.Type -Force -ErrorAction Stop | Out-Null }
    catch {
        # Windows protects the keys of a few services. Its own program for services may change them.
        if ($Entry.Name -ne 'Start' -or $Entry.Path -notmatch '^SYSTEM\\CurrentControlSet\\Services\\([A-Za-z0-9_.]+)$') { throw }
        $service = $Matches[1]
        $mode = @{ 2 = 'auto'; 3 = 'demand'; 4 = 'disabled' }[[int]$value]
        if (-not $mode) { throw }
        $null = & "$env:SystemRoot\System32\sc.exe" config $service start= $mode
        if ($LASTEXITCODE -ne 0) { throw ('Windows did not change the service ' + $service) }
    }
    Set-AppPermission -Scope $Entry.Scope -Path $Entry.Path -Name $Entry.Name -Value $value
}

function Test-OptionEntries {
    # True when every entry already has this value in the registry. Read only.
    param($Entries)
    $list = @($Entries)
    if ($list.Count -eq 0) { return $false }
    foreach ($entry in $list) {
        # Optional: the program can change this value itself, so it says nothing about the choice.
        if ($entry['Optional']) { continue }
        if (($entry['Needs'] -or $entry.Path.StartsWith('SYSTEM\CurrentControlSet\Services\')) -and -not (Test-EntryFits -Path $entry.Path -Needs ([string]$entry['Needs']))) { continue }
        if ($entry['RemoveKey']) {
            if (Test-RegistryKey -Scope $entry.Scope -Path $entry.Path) { return $false }
            continue
        }
        $item = Get-RegistryNow -Scope $entry.Scope -Path $entry.Path -Name $entry.Name
        if ($entry['Remove']) {
            if ($null -ne $item) { return $false }
            continue
        }
        if ($null -eq $item) { return $false }
        if ($entry['Part']) {
            if ((Get-TextPart -Text ([string]$item) -Part $entry.Part) -ne [string]$entry.Value) { return $false }
            continue
        }
        if ($entry['Bit']) {
            $number = 0
            if ($item -is [array]) { $number = [BitConverter]::ToInt32([byte[]]$item, 0) }
            elseif (-not [int]::TryParse([string]$item, [ref]$number)) { return $false }
            if ((($number -band $entry.Bit) -ne 0) -ne ([string]$entry.Value -eq '1')) { return $false }
            continue
        }
        if ([string]$item -ne [string]$entry.Value) { return $false }
    }
    return $true
}

function Test-DefenderOff {
    # What Windows Security shows for "Real-time protection". Read only.
    return ((Get-RegistryNow -Scope 'HKLM' -Path 'SOFTWARE\Microsoft\Windows Defender\Real-Time Protection' -Name 'DisableRealtimeMonitoring') -eq 1)
}

function Test-WidgetsGuarded {
    $guard = Get-Service -Name 'UCPD' -ErrorAction SilentlyContinue
    return ($null -ne $guard -and [string]$guard.Status -eq 'Running')
}

function Test-WidgetsEntry {
    # The Allow Widgets policy. Without the Widgets app, which every profile removes, the value changes nothing.
    param($Entry)
    return ($Entry.Path -eq 'SOFTWARE\Policies\Microsoft\Dsh' -and $Entry.Name -eq 'AllowNewsAndInterests')
}

function Test-OptionMissing {
    # True when this PC has nothing behind the option, for example no NVIDIA driver. The app then leaves it out.
    param($Option)
    $entries = @($Option['On'])
    if (-not $Option['On']) { $entries = @(@($Option['Choices'])[0]['Registry']) }
    if (-not $entries[0]) { return $false }
    # Windows Home can only connect to other PCs.
    if ([string]$Option.Key -eq 'win|remoteDesktop') { return ([string](Get-RegistryNow -Scope 'HKLM' -Path 'SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'EditionID') -like 'Core*') }
    # The guard driver of Windows (UCPD) lets no other program change this value, not even with administrator rights.
    if ([string]$Option.Key -eq 'win|taskbarWidgets') { return (Test-WidgetsGuarded) }
    foreach ($entry in $entries) { if (-not $entry['Needs'] -and -not $entry.Path.StartsWith('SYSTEM\CurrentControlSet\Services\')) { return $false } }
    return (@($entries | Where-Object { Test-EntryFits -Path $_.Path -Needs ([string]$_['Needs']) }).Count -eq 0)
}

function Get-OptionCurrentValue {
    # What Windows uses now. Null means Windows has a value that is not one of the choices.
    param($Option)
    if ([string]$Option.Key -eq 'win|background') {
        $desktop = Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name Wallpaper -ErrorAction SilentlyContinue
        $picture = ''
        if ($desktop) { $picture = [string]$desktop.Wallpaper }
        if (-not $picture) { return 'black' }
        if ($picture -like '*\raspberry-x-wallpaper.png') { return 'raspberry' }
        if ($picture -eq (Get-CustomWallpaperPath)) { return 'custom' }
        return 'keep'
    }
    if ([string]$Option.Key -eq 'win|publicFolder') { return ($null -ne (Get-RegistryNow -Scope 'HKLM' -Path 'SYSTEM\CurrentControlSet\Services\LanmanServer\Shares' -Name 'Public')) }
    # Real-time protection can also be turned off in Windows Security, without the policy of the app.
    if ([string]$Option.Key -eq 'win|defender' -and (Test-DefenderOff)) { return $false }
    if ([string]$Option.Kind -eq 'Toggle') {
        if (Test-OptionEntries -Entries $Option.On) { return $true }
        if (Test-OptionEntries -Entries $Option.Off) { return $false }
        return [bool]$Option.Windows
    }
    foreach ($choice in @($Option.Choices)) {
        if ($choice.ContainsKey('Registry') -and (Test-OptionEntries -Entries $choice.Registry)) { return [string]$choice.Value }
    }
    # Windows has not written this value yet, so it uses its own default.
    $first = @(@($Option.Choices)[0].Registry)[0]
    if ($null -eq (Get-RegistryNow -Scope $first.Scope -Path $first.Path -Name $first.Name)) { return [string]$Option.Default }
    return $null
}

function Get-WindowsVersionText {
    # "26300.10251". The second number goes up with every monthly update.
    $current = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    return ('{0}.{1}' -f [Environment]::OSVersion.Version.Build, $current.UBR)
}

function Get-OptionWatchList {
    # Every registry value behind the options, as "scope|path|name". The app looks at them to see changes at once.
    if ($script:OptionWatchList) { return $script:OptionWatchList }
    $list = New-Object 'System.Collections.Generic.SortedSet[string]'
    [void]$list.Add('HKCU|Control Panel\Desktop|Wallpaper')
    [void]$list.Add('HKLM|SOFTWARE\Microsoft\Windows Defender\Real-Time Protection|DisableRealtimeMonitoring')
    [void]$list.Add('HKLM|SYSTEM\CurrentControlSet\Services\LanmanServer\Shares|Public')
    foreach ($opt in @((Get-WindowsOptionsDefinition).Options)) {
        $entries = @($opt['On']) + @($opt['Off'])
        foreach ($choice in @($opt['Choices'])) { if ($choice) { $entries += @($choice['Registry']) } }
        foreach ($entry in $entries) {
            # Optional values do not decide what a switch shows, so nobody has to look at them all the time.
            if ($entry -and -not $entry['Optional']) { [void]$list.Add(('{0}|{1}|{2}' -f $entry.Scope, $entry.Path, $entry['Name'])) }
        }
    }
    $script:OptionWatchList = @($list)
    return $script:OptionWatchList
}

function Invoke-OptionsReport {
    Close-RegistryNow
    Build-WindowsOptionsPlan
    if (-not $script:IsDryRun) {
        $definitions = @{}
        foreach ($opt in @((Get-WindowsOptionsDefinition).Options)) { $definitions[[string]$opt.Key] = $opt }
    }
    foreach ($option in $script:WindowsOptionPlan) {
        $current = $option.Value
        if (-not $script:IsDryRun) { $current = Get-OptionCurrentValue -Option $definitions[$option.Key] }
        $option | Add-Member -NotePropertyName Current -NotePropertyValue $current -Force
        $option | Add-Member -NotePropertyName Missing -NotePropertyValue ((-not $script:IsDryRun) -and (Test-OptionMissing -Option $definitions[$option.Key])) -Force
    }
    # An open key could not be deleted and made again.
    Close-RegistryNow
    [pscustomobject]@{ DryRun = $script:IsDryRun; Build = (Get-WindowsVersionText); WindowsOptions = @($script:WindowsOptionPlan); OptionRegistry = @($script:OptionRegPlan); Watch = @(Get-OptionWatchList) } |
        ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $script:LogRoot 'options-report.json') -Encoding UTF8
}

function Invoke-OptionsApply {
    # Apply only the options the user just changed. Every other setting stays as it is.
    # The background is always in the plan, because it decides the wallpaper mode.
    Build-WindowsOptionsPlan -Only (@($script:Options.Apply) + 'win|background')
    $known = @($script:WindowsOptionPlan | ForEach-Object { $_.Key })
    $keys = @($script:Options.Apply | Where-Object { $known -contains $_ } | Select-Object -Unique)
    if ($keys.Count -eq 0) { throw 'No known Windows option was given in the "apply" list.' }
    $selected = New-Object System.Collections.ArrayList
    foreach ($entry in $script:OptionRegPlan) {
        foreach ($key in $keys) {
            if ($entry.Key.StartsWith('opt|' + $key + '|')) { [void]$selected.Add($entry); break }
        }
    }
    $script:OptionRegPlan = $selected
    $script:Before = $null
    Add-BeforeEntries -Entries $selected
    if (-not $script:IsDryRun) { Save-Before }
    $work = @($keys | Where-Object { -not $script:IsDryRun -and $script:WorkOptions -contains $_ })
    $later = @('win|timeServer', 'win|autoTime')
    # The work comes first, so nothing is written when Windows refuses it. The time service reads the new value itself.
    foreach ($key in @($work | Where-Object { $later -notcontains $_ })) { Invoke-OptionWork -Key $key -Value @($script:WindowsOptionPlan | Where-Object { $_.Key -eq $key })[0].Value }
    Invoke-OptionRegistryPlan
    $restart = $false
    if (-not $script:IsDryRun -and $script:OptRegFail -eq 0) {
        $restart = Sync-OptionServices -Entries $selected
        foreach ($key in @($work | Where-Object { $later -contains $_ })) { Invoke-OptionWork -Key $key -Value @($script:WindowsOptionPlan | Where-Object { $_.Key -eq $key })[0].Value }
    }
    if ($keys -contains 'win|background') { Set-RaspberryXWallpaper }
    elseif ($keys -contains 'win|backgroundFit') { Update-DesktopWallpaper }
    [pscustomobject]@{
        DryRun           = $script:IsDryRun
        Applied          = $keys
        Restart          = $restart
        RegistryApplied  = $script:OptRegOk
        RegistryFailed   = $script:OptRegFail
        WallpaperMode    = $script:WallpaperMode
        WallpaperApplied = $script:WallpaperApplied
        OptionRegistry   = @($script:OptionRegPlan)
    } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $script:LogRoot 'options-result.json') -Encoding UTF8
}

function Invoke-OptionsServer {
    # The app keeps this running while the user changes settings, so PowerShell and the data are loaded only once.
    # One request per line: "apply <folder>" or "report <folder>". The folder is inside -LogRoot and has the options.json.
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
    $base = $script:LogRoot
    $canApply = $script:IsDryRun -or ((Test-IsAdministrator) -and (Test-RaspberryXOS))
    Build-WindowsOptionsPlan
    while ($null -ne ($line = [Console]::In.ReadLine())) {
        try {
            if ($line -notmatch '^(apply|report) (r[0-9]{1,9})$') { throw 'Unknown request.' }
            $mode = $Matches[1]
            $script:LogRoot = Join-Path $base $Matches[2]
            $script:LogFile = Join-Path $script:LogRoot 'tweaker.log'
            $script:OptionsFile = Join-Path $script:LogRoot 'options.json'
            $script:WallpaperApplied = ''
            Read-OptionsFile
            if ($mode -eq 'report') { Invoke-OptionsReport }
            elseif ($canApply) { Invoke-OptionsApply }
            else { throw 'Administrator rights and Raspberry X OS are required.' }
            Save-LogBuffer
            [Console]::Out.WriteLine('RX:ok')
        }
        catch {
            $script:LogBuffer.Clear()
            [Console]::Out.WriteLine('RX:error ' + ($_.Exception.Message -replace '\s+', ' '))
        }
    }
    # Only the temporary folder that the app made for this helper.
    if ((Split-Path -Leaf $base) -like 'raspberryx-app-host-*') { Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue }
}

function Get-ProfileTweakDefinition {
    param([Parameter(Mandatory = $true)][ValidateSet('Low', 'Balanced', 'High')][string]$Profile)
    $folder = @{ Low = 'Low-End'; Balanced = 'Mid-End'; High = 'High-End' }[$Profile]
    $path = Join-Path $script:TweakRoot (Join-Path $folder 'Profile.psd1')
    $definition = Import-TweakDataFile -Path $path -Label ($folder + ' tweak definition')
    if ($definition.Key -ne $Profile) { throw "Profile definition key mismatch in $path" }
    return $definition
}

function Get-RaspberryPowerPlansDefinition {
    $definition = Import-TweakDataFile -Path $script:PowerPlanDefinitionFile -Label 'Raspberry X power plan definitions'
    if (-not $definition.TemplateGuid -or @($definition.Plans).Count -ne 3) {
        throw 'RaspberryX-Plans.psd1 must have TemplateGuid and exactly 3 plans.'
    }
    foreach ($key in @('Low', 'Balanced', 'High')) {
        $plan = @($definition.Plans | Where-Object { $_.Key -eq $key }) | Select-Object -First 1
        if (-not $plan) { throw ('RaspberryX-Plans.psd1 is missing the plan for profile: ' + $key) }
        if (-not $plan.Name -or -not $plan.PlanGuid -or -not $plan.ExportFile -or @($plan.Settings).Count -eq 0) {
            throw ('RaspberryX-Plans.psd1 plan is incomplete: ' + $key)
        }
    }
    return $definition
}

function Get-RaspberryPowerPlanDefinition {
    param([Parameter(Mandatory = $true)][ValidateSet('Low', 'Balanced', 'High')][string]$SelectedProfile, $Definition)
    if (-not $Definition) { $Definition = Get-RaspberryPowerPlansDefinition }
    $plan = @($Definition.Plans | Where-Object { $_.Key -eq $SelectedProfile }) | Select-Object -First 1
    if (-not $plan) { throw ('No Raspberry X power plan definition for profile: ' + $SelectedProfile) }
    return $plan
}

function Show-RaspberryXLogo {
    Write-Ui ''
    Write-Host '  RRRRRR  ' -NoNewline -ForegroundColor White
    Write-Host 'XX   XX' -ForegroundColor Magenta
    Write-Host '  RR   RR  ' -NoNewline -ForegroundColor White
    Write-Host ' XX XX ' -ForegroundColor Magenta
    Write-Host '  RRRRRR    ' -NoNewline -ForegroundColor White
    Write-Host '  XXX  ' -ForegroundColor Magenta
    Write-Host '  RR  RR   ' -NoNewline -ForegroundColor White
    Write-Host ' XX XX ' -ForegroundColor Magenta
    Write-Host '  RR   RR ' -NoNewline -ForegroundColor White
    Write-Host 'XX   XX' -ForegroundColor Magenta
    Write-Ui '  R A S P B E R R Y   X' 'DarkRed'
    Write-Ui ''
}

function Focus-TweakerWindow {
    # The Start menu can open on first sign-in and cover the tweaker. Bring this CMD window to the front once.
    if ($script:TweakerWindowFocused) { return }
    $script:TweakerWindowFocused = $true
    $activated = $false
    try {
        if (-not ('RaspberryX.WindowFocus' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace RaspberryX {
    public static class WindowFocus {
        [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] private static extern IntPtr GetConsoleWindow();
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
        [DllImport("user32.dll")] private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
        [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] private static extern bool BringWindowToTop(IntPtr hWnd);
        [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();
        public static bool Activate() {
            IntPtr console = GetConsoleWindow();
            if (console == IntPtr.Zero) return false;
            if (console == GetForegroundWindow()) return true;
            uint processId;
            IntPtr foreground = GetForegroundWindow();
            uint foregroundThread = GetWindowThreadProcessId(foreground, out processId);
            uint currentThread = GetCurrentThreadId();
            ShowWindow(console, 9);
            AttachThreadInput(currentThread, foregroundThread, true);
            BringWindowToTop(console);
            bool ok = SetForegroundWindow(console);
            AttachThreadInput(currentThread, foregroundThread, false);
            return ok;
        }
    }
}
'@
        }
        $activated = [RaspberryX.WindowFocus]::Activate()
    }
    catch { }
    if (-not $activated) {
        try {
            $shell = New-Object -ComObject WScript.Shell
            [void]$shell.AppActivate('Raspberry X OS Tweaker')
        }
        catch { }
    }
    Start-Sleep -Milliseconds 300
}

function Format-Number {
    param([double]$Value)
    return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:0.#}', $Value)
}

function Test-IsAdministrator {
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-OwnPc {
    # The user chose "Install on this PC" in the app (thispc.rs): a Windows that was in use before, without our ISO.
    $mark = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Raspberry X OS' -ErrorAction SilentlyContinue
    return [bool]($mark -and $mark.InstalledOnThisPc -eq 1 -and $mark.InstalledFromIso -ne 1)
}

function Test-RaspberryXOS {
    if (Test-OwnPc) { return $true }
    # The same check as is_marked_os in launch.rs: the mark of Windows Setup, or the answer file of our ISO that it keeps.
    $mark = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Raspberry X OS' -Name 'InstalledFromIso' -ErrorAction SilentlyContinue
    if ($mark -and $mark.InstalledFromIso -eq 1) { return $true }
    foreach ($file in @('Panther\unattend.xml', 'Panther\Unattend\unattend.xml', 'System32\Sysprep\unattend.xml')) {
        $text = Get-Content -LiteralPath (Join-Path $env:SystemRoot $file) -Raw -ErrorAction SilentlyContinue
        if ($text -and $text.Contains('RaspberryX\FirstLogonSetup.cmd')) { return $true }
    }
    return $false
}

# Only for Windows from our ISO or a PC that was set up with "Install on this PC". A dry run and the reports change nothing, so they work everywhere.
if (-not $script:IsDryRun -and -not $OptionsReport -and -not $OptionsServer -and -not $CheckTweaks -and -not (Test-RaspberryXOS)) {
    Write-Host 'Raspberry X is not set up on this PC, so nothing was changed. Open Raspberry X Manager first.' -ForegroundColor Red
    if (-not $script:IsNonInteractive) { [void](Read-Host 'Press Enter to close') }
    exit 1
}

# -OptionsReport only reads. -ApplyOptions must never fall through to a self-elevated full run.
if (($ApplyOptions -or $RepairTweaks) -and -not $script:IsDryRun -and -not (Test-IsAdministrator)) {
    Write-Host 'Administrator rights are required to change Windows options.' -ForegroundColor Red
    exit 1
}
if (-not $script:IsDryRun -and -not $OptionsReport -and -not $OptionsServer -and -not $CheckTweaks -and -not (Test-IsAdministrator)) {
    $parts = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath))
    if ($Profile -ne 'Auto') {
        $parts += @('-Profile', $Profile)
    }
    if ($NoReboot) {
        $parts += '-NoReboot'
    }
    if ($UnattendedApply) {
        $parts += @('-UnattendedApply', '-NonInteractive')
        if ($AfterUpdate) { $parts += '-AfterUpdate' }
        if ($PSBoundParameters.ContainsKey('OptionsFile')) { $parts += @('-OptionsFile', ('"{0}"' -f $script:OptionsFile)) }
        if ($PSBoundParameters.ContainsKey('ConfigRoot')) { $parts += @('-ConfigRoot', ('"{0}"' -f $script:ConfigRoot)) }
    }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList ($parts -join ' ') | Out-Null
        exit 0
    }
    catch {
        Write-Host 'Raspberry X OS Tweaker needs administrator rights.' -ForegroundColor Red
        exit 1
    }
}

function ConvertTo-HardwareObject {
    param($Raw)
    $gpuNames = @()
    if ($null -ne $Raw.GPUNames) {
        $gpuNames = @($Raw.GPUNames | ForEach-Object { [string]$_ })
    }
    $gpuName = ''
    if ($Raw.PSObject.Properties.Name -contains 'GPUName' -and $Raw.GPUName) {
        $gpuName = [string]$Raw.GPUName
    }
    else {
        $gpuName = ($gpuNames -join ', ')
    }
    if (-not $gpuName) { $gpuName = 'Unknown' }

    $supportsHags = $false
    if ($Raw.PSObject.Properties.Name -contains 'SupportsHagsCandidate') {
        $supportsHags = [bool]$Raw.SupportsHagsCandidate
    }
    else {
        $nonBasic = @($gpuNames | Where-Object { $_ -notmatch 'Microsoft Basic Display' })
        $supportsHags = (-not [bool]$Raw.IsVM) -and ($nonBasic.Count -gt 0)
    }

    $diskSummary = ''
    if ($Raw.PSObject.Properties.Name -contains 'DiskSummary' -and $Raw.DiskSummary) {
        $diskSummary = [string]$Raw.DiskSummary
    }
    else {
        $diskSummary = ('{0} - {1} ({2}, {3}, {4} GB)' -f [string]$Raw.DiskName, [string]$Raw.DiskClass, [string]$Raw.DiskMediaType, [string]$Raw.DiskBusType, (Format-Number ([double]$Raw.DiskSizeGB)))
    }

    return [pscustomobject]@{
        ComputerManufacturer = [string]$Raw.ComputerManufacturer
        ComputerModel        = [string]$Raw.ComputerModel
        IsVM                 = [bool]$Raw.IsVM
        IsLaptop             = [bool]$Raw.IsLaptop
        CPUName              = [string]$Raw.CPUName
        Cores                = [int]$Raw.Cores
        LogicalProcessors    = [int]$Raw.LogicalProcessors
        RAMGB                = [double]$Raw.RAMGB
        GPUNames             = @($gpuNames)
        GPUName              = $gpuName
        DiskName             = [string]$Raw.DiskName
        DiskClass            = [string]$Raw.DiskClass
        DiskMediaType        = [string]$Raw.DiskMediaType
        DiskBusType          = [string]$Raw.DiskBusType
        DiskSizeGB           = [double]$Raw.DiskSizeGB
        DiskSummary          = $diskSummary
        IsSlowDisk           = [bool]$Raw.IsSlowDisk
        IsFastDisk           = [bool]$Raw.IsFastDisk
        Firmware             = [string]$Raw.Firmware
        SecureBoot           = [string]$Raw.SecureBoot
        TPMSummary           = [string]$Raw.TPMSummary
        OSName               = [string]$Raw.OSName
        OSBuild              = [string]$Raw.OSBuild
        SupportsHagsCandidate = $supportsHags
    }
}

function Get-SimulatedHardware {
    param([string]$Path)
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    if (-not (Test-Path -LiteralPath $fullPath)) {
        throw "Hardware simulation file not found: $fullPath"
    }
    $raw = Get-Content -LiteralPath $fullPath -Raw | ConvertFrom-Json
    return ConvertTo-HardwareObject -Raw $raw
}

function Get-HardwareInfo {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
    $cpus = @(Get-CimInstance -ClassName Win32_Processor -Property Name, NumberOfCores, NumberOfLogicalProcessors -ErrorAction Stop)
    $gpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)
    $batteries = @()
    try {
        $batteries = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
    }
    catch { }

    $vmText = @($cs.Manufacturer, $cs.Model, $bios.Manufacturer, $bios.SerialNumber, $bios.SMBIOSBIOSVersion) -join ' '
    $vmPatterns = @(
        'VMware', 'VirtualBox', 'innotek', 'QEMU', 'KVM', 'Virtual Machine', 'Hyper-V',
        'Parallels', 'Xen', 'Bochs', 'HVM domU', 'OpenStack', 'Google Compute Engine',
        'Amazon EC2', 'Virtual Platform'
    )
    $isVm = $false
    foreach ($pattern in $vmPatterns) {
        if ($vmText -match [regex]::Escape($pattern)) {
            $isVm = $true
            break
        }
    }

    $cpuName = (@($cpus | ForEach-Object { ($_.Name -replace '\s+', ' ').Trim() } | Select-Object -Unique) -join ', ')
    if (-not $cpuName) { $cpuName = 'Unknown CPU' }
    $cores = 0
    $logical = 0
    foreach ($cpu in $cpus) {
        $cores += [int]$cpu.NumberOfCores
        $logical += [int]$cpu.NumberOfLogicalProcessors
    }
    if ($logical -le 0) { $logical = [int]$cs.NumberOfLogicalProcessors }
    $gpuNames = @($gpus | Where-Object { $_.Name } | ForEach-Object { ([string]$_.Name).Trim() } | Select-Object -Unique)
    if ($gpuNames.Count -eq 0) { $gpuNames = @('Unknown') }
    $ramGB = [math]::Round(([double]$cs.TotalPhysicalMemory / 1GB), 1)
    $isLaptop = ([int]$cs.PCSystemType -eq 2) -or ($batteries.Count -gt 0)

    $diskName = 'Unknown disk'
    $media = 'Unknown'
    $bus = 'Unknown'
    $sizeGB = 0.0
    try {
        $driveLetter = ($env:SystemDrive -replace ':', '')
        $partition = Get-Partition -DriveLetter $driveLetter -ErrorAction Stop | Select-Object -First 1
        $physical = Get-PhysicalDisk -DeviceNumber $partition.DiskNumber -ErrorAction Stop
        $diskName = [string]$physical.FriendlyName
        $media = [string]$physical.MediaType
        $bus = [string]$physical.BusType
        $sizeGB = [math]::Round(([double]$physical.Size / 1GB), 1)
    }
    catch {
        try {
            $drive = Get-CimInstance -ClassName Win32_DiskDrive -ErrorAction Stop | Sort-Object Index | Select-Object -First 1
            if ($drive) {
                $diskName = [string]$drive.Model
                $media = [string]$drive.MediaType
                $sizeGB = [math]::Round(([double]$drive.Size / 1GB), 1)
            }
        }
        catch { }
    }

    if ($isVm) {
        $isSlow = $false
        $isFast = $true
        $diskClass = 'Virtual disk (treated as fast)'
    }
    else {
        $isSlow = ($media -eq 'HDD') -or ($bus -in @('MMC', 'SD', 'USB'))
        $isFast = (-not $isSlow) -and (($media -in @('SSD', 'SCM')) -or ($bus -eq 'NVMe'))
        if ($media -eq 'HDD') { $diskClass = 'Hard disk (HDD)' }
        elseif ($bus -in @('MMC', 'SD')) { $diskClass = 'Flash / eMMC card' }
        elseif ($bus -eq 'NVMe') { $diskClass = 'NVMe SSD' }
        elseif ($media -eq 'SSD') { $diskClass = 'SSD' }
        else { $diskClass = 'Unconfirmed storage type' }
    }
    $diskSummary = '{0} - {1} ({2}, {3}, {4} GB)' -f $diskName, $diskClass, $media, $bus, (Format-Number $sizeGB)

    $firmware = 'Unknown'
    if ($env:firmware_type) { $firmware = [string]$env:firmware_type }
    $secureBoot = 'Unknown'
    if ($firmware -eq 'UEFI') {
        $secureBoot = 'Off'
        try {
            if (Confirm-SecureBootUEFI) { $secureBoot = 'On' }
        }
        catch { $secureBoot = 'Off' }
    }
    else {
        $secureBoot = 'Legacy BIOS / not UEFI'
    }

    $tpmSummary = 'Unknown'
    try {
        if (Get-Command -Name Get-Tpm -Module TrustedPlatformModule -ErrorAction SilentlyContinue) {
            $tpm = Get-Tpm -ErrorAction Stop
            if ($tpm.TpmPresent) { $tpmSummary = 'Present' } else { $tpmSummary = 'Not present' }
        }
    }
    catch { $tpmSummary = 'Not present / unavailable' }

    $nonBasicGpu = @($gpuNames | Where-Object { $_ -notmatch 'Microsoft Basic Display' }).Count -gt 0
    $supportsHags = (-not $isVm) -and $nonBasicGpu
    $manufacturer = ([string]$cs.Manufacturer).Trim()
    $model = ([string]$cs.Model).Trim()

    return [pscustomobject]@{
        ComputerManufacturer = $manufacturer
        ComputerModel        = $model
        IsVM                 = $isVm
        IsLaptop             = $isLaptop
        CPUName              = $cpuName
        Cores                = $cores
        LogicalProcessors    = $logical
        RAMGB                = $ramGB
        GPUNames             = @($gpuNames)
        GPUName              = ($gpuNames -join ', ')
        DiskName             = $diskName
        DiskClass            = $diskClass
        DiskMediaType        = $media
        DiskBusType          = $bus
        DiskSizeGB           = $sizeGB
        DiskSummary          = $diskSummary
        IsSlowDisk           = $isSlow
        IsFastDisk           = $isFast
        Firmware             = $firmware
        SecureBoot           = $secureBoot
        TPMSummary           = $tpmSummary
        OSName               = [string]$os.Caption
        OSBuild              = [string]$os.BuildNumber
        SupportsHagsCandidate = $supportsHags
    }
}

function Get-ProfileDecision {
    param($Hardware)
    $ram = [double]$Hardware.RAMGB
    $logical = [int]$Hardware.LogicalProcessors
    $reasons = New-Object System.Collections.Generic.List[string]

    if ($ram -lt 8) {
        $reasons.Add(('RAM: {0} GB - under 8 GB (Low-end rule)' -f (Format-Number $ram)))
    }
    elseif ($ram -ge 16) {
        $reasons.Add(('RAM: {0} GB - 16 GB or more (High-end RAM rule met)' -f (Format-Number $ram)))
    }
    else {
        $reasons.Add(('RAM: {0} GB - between 8 and 16 GB (Balanced range)' -f (Format-Number $ram)))
    }

    if ($logical -lt 4) {
        $reasons.Add(('CPU: {0} logical processors - under 4 (Low-end rule)' -f $logical))
    }
    elseif ($logical -ge 8) {
        $reasons.Add(('CPU: {0} logical processors - 8 or more (High-end rule met)' -f $logical))
    }
    else {
        $reasons.Add(('CPU: {0} logical processors - between 4 and 8 (Balanced range)' -f $logical))
    }

    if ($Hardware.IsSlowDisk) {
        $reasons.Add('Storage: HDD / eMMC / USB boot drive (Low-end rule)')
    }
    elseif ($Hardware.IsFastDisk) {
        $reasons.Add('Storage: SSD / NVMe / virtual boot drive (High-end storage rule met)')
    }
    else {
        $reasons.Add('Storage: speed not confirmed as fast (Balanced range)')
    }

    if ($Hardware.IsVM) {
        $reasons.Add('Virtual machine detected: VM-safe settings will be used')
    }

    $recommended = 'Balanced'
    if ($ram -lt 8 -or $logical -lt 4 -or $Hardware.IsSlowDisk) {
        $recommended = 'Low'
    }
    elseif ($ram -ge 16 -and $logical -ge 8 -and $Hardware.IsFastDisk) {
        $recommended = 'High'
    }

    return [pscustomobject]@{
        Recommended = $recommended
        Reasons     = @($reasons)
    }
}

function Get-ProfileTitle {
    param([string]$Name)
    switch ($Name) {
        'Low' { return 'LOW-END' }
        'High' { return 'HIGH-END' }
        default { return 'BALANCED' }
    }
}

function Show-HardwareReport {
    param($Hardware, $Decision)
    $machineType = 'Desktop / virtual PC'
    if ($Hardware.IsLaptop) { $machineType = 'Laptop / battery PC' }
    $vmText = ''
    if ($Hardware.IsVM) { $vmText = ' (virtual machine)' }

    Show-RaspberryXLogo
    Write-Ui '============================================================' 'DarkCyan'
    Write-Ui '  RASPBERRY X OS  -  FIRST-LAUNCH TWEAKER' 'Cyan'
    Write-Ui '============================================================' 'DarkCyan'
    Write-Ui (' PC       : {0} {1}{2}' -f $Hardware.ComputerManufacturer, $Hardware.ComputerModel, $vmText) 'White'
    Write-Ui (' Type     : {0}' -f $machineType) 'Gray'
    Write-Ui (' Windows  : {0} (build {1})' -f $Hardware.OSName, $Hardware.OSBuild) 'Gray'
    Write-Ui (' CPU      : {0}' -f $Hardware.CPUName) 'White'
    Write-Ui (' Cores    : {0} cores / {1} logical processors' -f $Hardware.Cores, $Hardware.LogicalProcessors) 'Gray'
    Write-Ui (' RAM      : {0} GB' -f (Format-Number ([double]$Hardware.RAMGB))) 'White'
    Write-Ui (' GPU      : {0}' -f $Hardware.GPUName) 'White'
    Write-Ui (' Storage  : {0}' -f $Hardware.DiskSummary) 'White'
    Write-Ui (' Firmware : {0} | Secure Boot: {1} | TPM: {2}' -f $Hardware.Firmware, $Hardware.SecureBoot, $Hardware.TPMSummary) 'Gray'
    Write-Ui '------------------------------------------------------------' 'DarkGray'
    Write-Ui (' RECOMMENDED PROFILE: {0}' -f (Get-ProfileTitle $Decision.Recommended)) 'Yellow'
    foreach ($reason in $Decision.Reasons) {
        Write-Ui ('  - {0}' -f $reason) 'Gray'
    }
    Write-Ui '============================================================' 'DarkCyan'
}

function Show-ProfileMenu {
    param([string]$Recommended)
    Write-Ui ''
    Write-Ui ' Profiles:' 'Cyan'
    Write-Ui '   [1] Low-end   - Raspberry X Low plan, SysMain off on slow drives' 'White'
    Write-Ui '   [2] Balanced  - Raspberry X Balanced plan, safe for most PCs' 'White'
    Write-Ui '   [3] High-end  - Raspberry X Ultimate plan, GPU scheduling on real PCs' 'White'
    Write-Ui '   All profiles: no animations, best-performance visuals, background apps off.' 'Gray'
    Write-Ui ('   Recommended: {0}' -f (Get-ProfileTitle $Recommended)) 'Yellow'
    Write-Ui ''
}

function Read-ProfileChoice {
    param(
        [string]$Recommended,
        $Hardware,
        [string]$Preferred = ''
    )
    $initial = $Preferred
    while ($true) {
        $selected = ''
        if ($initial) {
            $selected = $initial
            $initial = ''
        }
        else {
            Focus-TweakerWindow
            Show-ProfileMenu -Recommended $Recommended
            $answer = Read-Host ('Press Enter for {0}, or type 1, 2, 3 (Q to quit)' -f (Get-ProfileTitle $Recommended))
            if ($null -eq $answer) { return $null }
            $answer = $answer.Trim()
            if ($answer -eq '') { $selected = $Recommended }
            elseif ($answer -eq '1') { $selected = 'Low' }
            elseif ($answer -eq '2') { $selected = 'Balanced' }
            elseif ($answer -eq '3') { $selected = 'High' }
            elseif ($answer -match '^(q|quit)$') { return $null }
            else {
                Write-Ui 'Please type 1, 2, 3 or Q.' 'Red'
                continue
            }
        }

        Write-Ui ''
        Write-Ui (' Selected: {0}    Recommended: {1}' -f (Get-ProfileTitle $selected), (Get-ProfileTitle $Recommended)) 'Cyan'
        $confirm = Read-Host ('Apply the {0} profile and remove optional apps on this PC? [Y/N] (N = choose again, Q = quit)' -f (Get-ProfileTitle $selected))
        if ($null -eq $confirm) { return $null }
        $confirm = $confirm.Trim()
        if ($confirm -match '^(y|yes)$') { return $selected }
        if ($confirm -match '^(q|quit)$') { return $null }
        Write-Ui 'Not applied. Choose a profile again.' 'Yellow'
    }
}

function Get-AppRemovalList {
    if (-not (Test-Path -LiteralPath $script:AppListFile)) {
        throw "App removal list not found: $($script:AppListFile)"
    }
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($line in (Get-Content -LiteralPath $script:AppListFile)) {
        $item = $line.Trim()
        if (-not $item -or $item.StartsWith('#')) { continue }
        if (-not $names.Contains($item)) { $names.Add($item) }
    }
    $script:AppCatalog = @($names)
    $filtered = New-Object System.Collections.Generic.List[string]
    foreach ($name in $names) {
        $key = 'app|' + $name
        if ($script:DisabledKeys.Contains($key)) {
            if (-not $script:DisabledApplied.Contains($key)) { $script:DisabledApplied.Add($key) }
            Write-Log ('Tweak disabled by options: ' + $key) 'INFO'
            continue
        }
        $filtered.Add($name)
    }
    return @($filtered)
}

function Add-RegValue {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('HKLM', 'HKCU')][string]$Scope,
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]$Value,
        [ValidateSet('DWord', 'String')][string]$Type = 'DWord',
        [string]$Note = '',
        [string]$When = '',
        [string]$Level = '',
        [string]$Row = '',
        [string]$Needs = ''
    )
    [void]$script:RegPlan.Add([pscustomobject]@{
            Key   = ('reg|{0}|{1}|{2}|{3}' -f $Scope, $Path, $Name, $When)
            Scope = $Scope
            Path  = $Path
            Name  = $Name
            Type  = $Type
            Value = $Value
            When  = $When
            Note  = $Note
            Level = $Level
            Row   = $Row
            Needs = $Needs
        })
}

function Test-RegCondition {
    param([string]$Condition, $Hardware)
    switch ($Condition) {
        '' { return $true }
        'DesktopOrVM' { return (-not [bool]$Hardware.IsLaptop) }
        'Laptop' { return [bool]$Hardware.IsLaptop }
        'RealGpu' { return [bool]$Hardware.SupportsHagsCandidate }
        default { throw "Unknown registry condition: $Condition" }
    }
}

function Add-RegEntries {
    param($Entries, $Hardware)
    foreach ($entry in @($Entries)) {
        $condition = ''
        if ($entry.ContainsKey('When')) { $condition = [string]$entry.When }
        if (-not (Test-RegCondition -Condition $condition -Hardware $Hardware)) { continue }
        $key = 'reg|{0}|{1}|{2}|{3}' -f [string]$entry.Scope, [string]$entry.Path, [string]$entry.Name, $condition
        if ($script:DisabledKeys.Contains($key)) {
            if (-not $script:DisabledApplied.Contains($key)) { $script:DisabledApplied.Add($key) }
            Write-Log ('Tweak disabled by options: ' + $key) 'INFO'
            [void]$script:Skipped.Registry.Add([pscustomobject]@{
                    Key = $key; Scope = [string]$entry.Scope; Path = [string]$entry.Path; Name = [string]$entry.Name
                    Type = $(if ($entry.ContainsKey('Type') -and $entry.Type) { [string]$entry.Type } else { 'DWord' })
                    Value = $entry.Value; When = $condition; Note = [string]$entry['Note']; Level = [string]$entry['Level']; Row = [string]$entry['Row']
                })
            continue
        }
        $type = 'DWord'
        if ($entry.ContainsKey('Type') -and $entry.Type) { $type = [string]$entry.Type }
        $note = ''
        if ($entry.ContainsKey('Note')) { $note = [string]$entry.Note }
        Add-RegValue -Scope ([string]$entry.Scope) -Path ([string]$entry.Path) -Name ([string]$entry.Name) -Value $entry.Value -Type $type -Note $note -When $condition -Level ([string]$entry['Level']) -Row ([string]$entry['Row']) -Needs ([string]$entry['Needs'])
    }
}

function Build-RegistryPlan {
    param($Hardware, [string]$SelectedProfile)
    $script:RegPlan.Clear()
    $overallDefinition = Get-OverallTweakDefinition
    $profileDefinition = Get-ProfileTweakDefinition -Profile $SelectedProfile
    Add-RegEntries -Entries $overallDefinition.Registry -Hardware $Hardware
    Add-RegEntries -Entries $profileDefinition.Registry -Hardware $Hardware
}

function Get-ChangedTweaks {
    # The tweaks that this PC does not have (anymore). Read only. Both plans must be built before.
    Close-RegistryNow
    $changed = New-Object System.Collections.ArrayList
    # A Windows option overrides a tweak that sets the same value, like in an apply.
    $wanted = [ordered]@{}
    foreach ($entry in @($script:RegPlan) + @($script:OptionRegPlan)) {
        if ($null -eq $entry) { continue }
        $part = ''
        if ($entry.PSObject.Properties['Part']) { $part = '{0}|{1}' -f $entry.Part, $entry.Bit }
        $wanted[('{0}|{1}|{2}|{3}' -f $entry.Scope, $entry.Path, $entry.Name, $part).ToLowerInvariant()] = $entry
    }
    $options = @{}
    foreach ($option in $script:WindowsOptionPlan) { $options[$option.Key] = $option }
    foreach ($entry in $wanted.Values) {
        $test = @{ Scope = $entry.Scope; Path = $entry.Path; Name = $entry.Name; Value = $entry.Value }
        if ($entry.PSObject.Properties['Action']) {
            if ($entry.Action -ne 'Set') { $test[$entry.Action] = $true }
            if ($entry.Part) { $test['Part'] = $entry.Part }
            if ($entry.Bit) { $test['Bit'] = $entry.Bit }
            if ($entry.Needs) { $test['Needs'] = $entry.Needs }
            if ($entry.Optional) { $test['Optional'] = $true }
        }
        elseif ($entry.Needs) { $test['Needs'] = $entry.Needs }
        if (Test-OptionEntries -Entries @($test)) { continue }
        if ((Test-WidgetsEntry $entry) -and (Test-WidgetsGuarded)) { continue }
        $title = $entry.Note
        $warning = ''
        if ($entry.Key -match '^opt\|(win\|[^|]+)\|') {
            # Windows Security belongs to the user, and the app has its own reminder for it.
            if ($Matches[1] -eq 'win|defender') { continue }
            $option = $options[$Matches[1]]
            $title = $option.Name
            if ($option.Kind -eq 'Toggle') { if ([bool]$option.Value -eq $option.WarnOn) { $warning = $option.Warning } }
            else { $warning = [string](@($option.Choices | Where-Object { $_.Value -eq $option.Value })[0].Warning) }
        }
        [void]$changed.Add([pscustomobject]@{ Key = $entry.Key; Kind = 'setting'; Title = [string]$title; Name = [string]$entry.Name; Warning = [string]$warning })
    }
    Close-RegistryNow
    foreach ($entry in $script:ServicePlan) {
        $service = Get-Service -Name $entry.Name -ErrorAction SilentlyContinue
        if ($service -and [string]$service.StartType -ne 'Disabled') {
            [void]$changed.Add([pscustomobject]@{ Key = $entry.Key; Kind = 'service'; Title = [string]$entry.Reason; Name = [string]$entry.Name; Warning = '' })
        }
    }
    $scheduler = New-Object -ComObject Schedule.Service
    $scheduler.Connect()
    foreach ($entry in $script:TaskPlan) {
        # The task service answers at once. Get-ScheduledTask needs half a second for every task.
        $on = $false
        try { $on = [bool]$scheduler.GetFolder($entry.Path.TrimEnd('\')).GetTask($entry.Name).Enabled } catch { }
        if ($on) {
            [void]$changed.Add([pscustomobject]@{ Key = $entry.Key; Kind = 'task'; Title = 'Background task off'; Name = [string]$entry.Name; Warning = '' })
        }
    }
    return $changed
}

function Invoke-TweakCheck {
    param([switch]$Repair)
    $hardware = Get-HardwareInfo
    Build-RegistryPlan -Hardware $hardware -SelectedProfile $Profile
    Build-WindowsOptionsPlan
    Build-ServicePlan -Hardware $hardware -SelectedProfile $Profile
    Build-TaskPlan
    if (-not $Repair) {
        [pscustomobject]@{ DryRun = $script:IsDryRun; Profile = $Profile; Changed = @(Get-ChangedTweaks) } |
            ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $script:LogRoot 'tweak-check.json') -Encoding UTF8
        return
    }
    $keys = @($script:Options.Apply)
    $all = @{ Reg = @($script:RegPlan); Option = @($script:OptionRegPlan); Service = @($script:ServicePlan); Task = @($script:TaskPlan) }
    $script:RegPlan = New-Object System.Collections.ArrayList (, @($all.Reg | Where-Object { $keys -contains $_.Key }))
    $script:OptionRegPlan = New-Object System.Collections.ArrayList (, @($all.Option | Where-Object { $keys -contains $_.Key }))
    $script:ServicePlan = New-Object System.Collections.ArrayList (, @($all.Service | Where-Object { $keys -contains $_.Key }))
    $script:TaskPlan = New-Object System.Collections.ArrayList (, @($all.Task | Where-Object { $keys -contains $_.Key }))
    $planned = $script:RegPlan.Count + $script:OptionRegPlan.Count + $script:ServicePlan.Count + $script:TaskPlan.Count
    if ($planned -eq 0) { throw 'No known tweak was given in the "apply" list.' }
    Save-BeforeApply
    Invoke-RegistryPlan
    Invoke-OptionRegistryPlan
    Invoke-ServicePlan
    Invoke-TaskPlan
    $registry = @($script:OptionRegPlan)
    $failed = @()
    if (-not $script:IsDryRun) { $failed = @(Get-ChangedTweaks | ForEach-Object { $_.Key }) }
    [pscustomobject]@{ DryRun = $script:IsDryRun; Planned = $planned; Failed = $failed; OptionRegistry = $registry } |
        ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $script:LogRoot 'tweak-repair.json') -Encoding UTF8
}

function Invoke-RegistryPlan {
    $script:RegOk = 0
    $script:RegFail = 0
    foreach ($entry in $script:RegPlan) {
        $target = '{0}:\{1}' -f $entry.Scope, $entry.Path
        if ($script:IsDryRun) {
            Write-Log ('[DRY-RUN] REG {0} :: {1} = {2} ({3}) [{4}]' -f $target, $entry.Name, $entry.Value, $entry.Type, $entry.Note) 'INFO'
            $script:RegOk++
            continue
        }
        # This Windows version does not have it.
        if ($entry.Needs -and -not (Test-Path -LiteralPath ('HKLM:\' + $entry.Needs))) { $script:RegOk++; continue }
        try {
            if (-not (Test-Path -LiteralPath $target)) {
                New-Item -Path $target -Force | Out-Null
            }
            New-ItemProperty -Path $target -Name $entry.Name -Value $entry.Value -PropertyType $entry.Type -Force | Out-Null
            Set-AppPermission -Scope $entry.Scope -Path $entry.Path -Name $entry.Name -Value $entry.Value
            $script:RegOk++
        }
        catch {
            if ((Test-WidgetsEntry $entry) -and (Test-WidgetsGuarded)) {
                Write-Log 'Windows protects the Widgets setting. The Widgets app itself is removed, so nothing is missing.' 'INFO'
                $script:RegOk++
                continue
            }
            $script:RegFail++
            Write-Log ('Registry failed: {0} :: {1} - {2}' -f $target, $entry.Name, $_.Exception.Message) 'WARN'
        }
    }
    Write-Log ('Registry settings {0}: {1}; failed: {2}' -f $(if ($script:IsDryRun) { 'planned' } else { 'applied' }), $script:RegOk, $script:RegFail) 'OK'
}

function Invoke-OptionRegistryPlan {
    Close-RegistryNow
    $script:OptRegOk = 0
    $script:OptRegFail = 0
    foreach ($entry in $script:OptionRegPlan) {
        $target = '{0}:\{1}' -f $entry.Scope, $entry.Path
        if ($script:IsDryRun) {
            Write-Log ('[DRY-RUN] OPTION REG {0} :: {1} = {2} ({3}) [{4}]' -f $target, $entry.Name, $entry.Value, $entry.Type, $entry.Note) 'INFO'
            $script:OptRegOk++
            continue
        }
        try {
            Set-OptionRegistryEntry -Entry $entry
            $script:OptRegOk++
        }
        catch {
            if ((Test-WidgetsEntry $entry) -and (Test-WidgetsGuarded)) { $script:OptRegOk++; continue }
            $script:OptRegFail++
            Write-Log ('Windows option registry failed: {0} :: {1} - {2}' -f $target, $entry.Name, $_.Exception.Message) 'WARN'
        }
    }
    Write-Log ('Windows options {0}: {1}; failed: {2}' -f $(if ($script:IsDryRun) { 'planned' } else { 'applied' }), $script:OptRegOk, $script:OptRegFail) 'OK'
}

function Remove-ProtectedFile {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $true }
    try {
        Remove-Item -LiteralPath $Path -Force -ErrorAction Stop
        return $true
    }
    catch { }
    # Files such as OneDriveSetup.exe belong to TrustedInstaller and are read-only for administrators.
    # Take ownership, grant Administrators full control, and try the delete again.
    try {
        $takeown = Join-Path $env:SystemRoot 'System32\takeown.exe'
        $icacls = Join-Path $env:SystemRoot 'System32\icacls.exe'
        & $takeown /f $Path /a 2>&1 | Out-Null
        & $icacls $Path /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
        Remove-Item -LiteralPath $Path -Force -ErrorAction Stop
        return $true
    }
    catch {
        return $false
    }
}

function Stop-ListedAppUpdates {
    # Windows can be updating an app while it is removed, and the update then installs it again.
    # Cancels only the updates of the apps in the list. Returns how many were waiting.
    $count = 0
    try {
        $manager = [Windows.ApplicationModel.Store.Preview.InstallControl.AppInstallManager, Windows.ApplicationModel.Store.Preview, ContentType = WindowsRuntime]::new()
        foreach ($item in @($manager.AppInstallItems)) {
            $name = ([string]$item.PackageFamilyName -split '_')[0]
            if ($script:AppList -notcontains $name) { continue }
            $count++
            try { $item.Cancel() } catch { }
        }
    }
    catch { }
    return $count
}

function Get-ListedApps {
    # One call for all apps is much faster than one call per name.
    return @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $script:AppList -contains $_.Name })
}

function Remove-InstalledApp {
    param($Package)
    $lastError = ''
    # Windows can refuse the first try while the app is still closing. Try again, then the current user only.
    for ($try = 0; $try -lt 3; $try++) {
        try {
            if ($try -lt 2) { Remove-AppxPackage -Package $Package.PackageFullName -AllUsers -ErrorAction Stop }
            else { Remove-AppxPackage -Package $Package.PackageFullName -ErrorAction Stop }
            return ''
        }
        catch {
            $lastError = $_.Exception.Message
            Start-Sleep -Milliseconds 500
        }
    }
    return $lastError
}

function Invoke-ProgramRemoval {
    # Copilot and OneDrive are also normal programs with an own uninstaller. Files of the user stay.
    # The entry can come from the user's own registry, so only a file signed by Microsoft is started.
    $programs = @(
        @{ App = 'Microsoft.Copilot'; Name = 'Microsoft Copilot'; Key = 'Microsoft Copilot'; Process = @('mscopilot', 'Copilot'); Extra = ' --force-uninstall' },
        @{ App = 'Microsoft.OneDriveSync'; Name = 'Microsoft OneDrive'; Key = 'OneDriveSetup.exe'; Process = @('OneDrive', 'OneDriveSetup', 'FileCoAuth'); Extra = '' }
    )
    $roots = @('HKCU:\Software', 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node')
    foreach ($program in $programs) {
        if ($script:AppList -notcontains $program.App) { continue }
        foreach ($root in $roots) {
            $key = '{0}\Microsoft\Windows\CurrentVersion\Uninstall\{1}' -f $root, $program.Key
            $entry = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
            if (-not $entry -or [string]$entry.UninstallString -notmatch '^\s*"([^"]+\.exe)"\s*(.*)$') { continue }
            $file = $Matches[1]
            $arguments = ($Matches[2].Trim() + $program.Extra).Trim()
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { continue }
            $signature = Get-AuthenticodeSignature -LiteralPath $file
            if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notlike '*O=Microsoft Corporation*') {
                $script:AppsFailed++
                Write-Log ('{0}: the uninstaller is not signed by Microsoft and was not started.' -f $program.Name) 'WARN'
                continue
            }
            Get-Process -Name $program.Process -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            try {
                $process = Start-Process -FilePath $file -ArgumentList $arguments -PassThru -WindowStyle Hidden -ErrorAction Stop
                if (-not $process.WaitForExit(120000)) { Write-Log ('{0}: the uninstaller is still running.' -f $program.Name) 'WARN' }
            }
            catch {
                Write-Log ('{0}: the uninstaller did not start: {1}' -f $program.Name, $_.Exception.Message) 'WARN'
            }
            # The exit code differs between versions. The entry disappears when the program is gone.
            for ($wait = 0; $wait -lt 20 -and (Test-Path -LiteralPath $key); $wait++) { Start-Sleep -Milliseconds 500 }
            if (Test-Path -LiteralPath $key) {
                $script:AppsFailed++
                Write-Log ('{0} is still installed after its uninstaller ran.' -f $program.Name) 'WARN'
            }
            else {
                $script:AppsRemovedInstalled++
                Write-Log ('{0} was removed.' -f $program.Name) 'OK'
            }
        }
    }
}

function Remove-OneDriveFromNewAccounts {
    # Windows starts the OneDrive setup in every new account. The entry is in the settings that new accounts get.
    $hive = 'C:\Users\Default\NTUSER.DAT'
    if ($env:SystemDrive) { $hive = Join-Path $env:SystemDrive '\Users\Default\NTUSER.DAT' }
    $reg = Join-Path $env:SystemRoot 'System32\reg.exe'
    $load = Start-Process -FilePath $reg -ArgumentList 'load', 'HKU\RaspberryXDefault', ('"{0}"' -f $hive) -Wait -PassThru -WindowStyle Hidden
    if ($load.ExitCode -ne 0) { Write-Log 'The settings for new accounts could not be opened. OneDrive is removed with Apply.' 'WARN'; return }
    try {
        Start-Process -FilePath $reg -ArgumentList 'delete', 'HKU\RaspberryXDefault\Software\Microsoft\Windows\CurrentVersion\Run', '/v', 'OneDriveSetup', '/f' -Wait -WindowStyle Hidden
    }
    finally {
        Start-Process -FilePath $reg -ArgumentList 'unload', 'HKU\RaspberryXDefault' -Wait -WindowStyle Hidden
    }
}

function Remove-OneDriveLeftovers {
    foreach ($file in @((Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe'), (Join-Path $env:SystemRoot 'SysWOW64\OneDriveSetup.exe'))) {
        if (-not (Test-Path -LiteralPath $file)) { continue }
        if (Remove-ProtectedFile -Path $file) {
            Write-Log ('Removed OneDrive setup file: ' + $file) 'INFO'
        }
        else {
            $script:AppsFailed++
            Write-Log ('Could not remove OneDrive setup file: ' + $file) 'WARN'
        }
    }
    $shortcutPaths = @()
    if ($env:PUBLIC) { $shortcutPaths += (Join-Path $env:PUBLIC 'Desktop\OneDrive.lnk') }
    if ($env:USERPROFILE) { $shortcutPaths += (Join-Path $env:USERPROFILE 'Desktop\OneDrive.lnk') }
    if ($env:APPDATA) { $shortcutPaths += (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\OneDrive.lnk') }
    foreach ($shortcut in $shortcutPaths) {
        if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut -Force -ErrorAction SilentlyContinue }
    }
    $runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    if (Test-Path -LiteralPath $runKey) {
        foreach ($name in @('OneDrive', 'OneDriveSetup')) {
            Remove-ItemProperty -Path $runKey -Name $name -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-AppRemoval {
    # -BeforeFirstSignIn: Windows Setup still runs. There is no account yet, so nothing is installed for a user.
    param([switch]$BeforeFirstSignIn)
    $script:AppsRemovedProv = 0
    $script:AppsRemovedInstalled = 0
    $script:AppsMissing = 0
    $script:AppsFailed = 0

    if ($script:IsDryRun) {
        Write-Log ('[DRY-RUN] Would remove {0} optional app names from all users and from provisioning, plus the Copilot and OneDrive programs.' -f $script:AppList.Count) 'INFO'
        foreach ($app in $script:AppList) {
            Write-Log ('[DRY-RUN] APP {0}' -f $app) 'INFO'
        }
        return
    }

    Write-Log ('Removing optional apps ({0} names in list)...' -f $script:AppList.Count) 'STEP'
    $stopped = if ($BeforeFirstSignIn) { 0 } else { Stop-ListedAppUpdates }
    if ($stopped -gt 0) { Write-Log ('Stopped the updates of {0} app(s) that are removed.' -f $stopped) 'INFO' }

    # Installed copies go first. Removing the provisioned copy first can make the installed one fail.
    $found = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($package in @(if (-not $BeforeFirstSignIn) { Get-ListedApps })) {
        [void]$found.Add($package.Name)
        $problem = Remove-InstalledApp -Package $package
        if ($problem) { Write-Log ('App could not be removed yet: {0} - {1}' -f $package.Name, $problem) 'INFO' }
        else { $script:AppsRemovedInstalled++ }
    }

    # Removing an app for all users also takes it out of provisioning. These are the ones that are left.
    $provisioned = @()
    try {
        $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object {
                $script:AppList -contains $_.DisplayName -or $script:AppList -contains ($_.PackageName -split '_')[0]
            })
    }
    catch {
        Write-Log ('Could not read provisioned apps: ' + $_.Exception.Message) 'WARN'
    }
    foreach ($package in $provisioned) {
        [void]$found.Add([string]$package.DisplayName)
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null
            $script:AppsRemovedProv++
        }
        catch {
            $script:AppsFailed++
            Write-Log ('Provisioned app removal failed: {0} - {1}' -f $package.DisplayName, $_.Exception.Message) 'WARN'
        }
    }
    $script:AppsMissing = @($script:AppList | Where-Object { -not $found.Contains($_) }).Count

    if (-not $BeforeFirstSignIn) { Invoke-ProgramRemoval }
    if ($script:AppList -contains 'Microsoft.OneDriveSync') {
        if ($BeforeFirstSignIn) { Remove-OneDriveFromNewAccounts }
        Remove-OneDriveLeftovers
    }
    Write-Log ('Optional apps removed: provisioned {0}, installed {1}, not present {2}, failed {3}' -f $script:AppsRemovedProv, $script:AppsRemovedInstalled, $script:AppsMissing, $script:AppsFailed) 'OK'
}

function Invoke-SetupAppRemoval {
    # One part that fails must not stop Windows Setup. Apply removes what is left.
    $script:AppList = @(Get-AppRemovalList)
    try { Invoke-AppRemoval -BeforeFirstSignIn }
    catch { $script:AppsFailed++; Write-Log ('Apps could not be removed during the installation: ' + $_.Exception.Message) 'WARN' }
    try { Invoke-EdgeRemoval }
    catch { Write-Log ('Microsoft Edge could not be removed during the installation: ' + $_.Exception.Message) 'WARN' }
    # Windows looks for drivers at the first start already, long before Apply.
    $noDrivers = $script:Options.Windows['win|driverUpdates'] -eq $false
    if ($noDrivers) {
        try { Build-WindowsOptionsPlan -Only @('win|driverUpdates'); Invoke-OptionRegistryPlan }
        catch { Write-Log ('Drivers from Windows Update could not be turned off: ' + $_.Exception.Message) 'WARN' }
    }
    $result = [pscustomobject]@{
        DryRun      = $script:IsDryRun
        NoDrivers   = $noDrivers
        AppList     = @($script:AppList)
        Removed     = $script:AppsRemovedProv
        Failed      = $script:AppsFailed
        EdgePlanned = $script:EdgeRemovalPlanned
        EdgeRemoved = $script:EdgeRemoved
    }
    $result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $script:LogRoot 'apps-result.json') -Encoding UTF8
}

function Invoke-AppRemovalCheck {
    # Runs last. An update that was already installing can bring an app back a moment after it was removed.
    # Done when two looks in a row find nothing, or after about a minute.
    if ($script:IsDryRun -or $script:AppList.Count -eq 0) { return }
    $clean = 0
    $left = @()
    $again = 0
    $start = Get-Date
    while ($clean -lt 2 -and ((Get-Date) - $start).TotalSeconds -lt 75) {
        $waiting = Stop-ListedAppUpdates
        $left = @(Get-ListedApps)
        if ($left.Count -eq 0 -and $waiting -eq 0) { $clean++ } else { $clean = 0 }
        foreach ($package in $left) {
            if (-not (Remove-InstalledApp -Package $package)) { $again++ }
        }
        if ($clean -lt 2) { Start-Sleep -Seconds 3 }
    }
    if ($again -gt 0) { Write-Log ('Apps that Windows had installed again and that were removed: {0}' -f $again) 'INFO' }
    foreach ($package in @(Get-ListedApps)) {
        $script:AppsFailed++
        Write-Log ('App still installed after removal: {0}' -f $package.PackageFullName) 'WARN'
    }
}

function Clear-StartPinnedApps {
    $localStateRel = 'AppData\Local\Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
    if ($script:IsDryRun) {
        Write-Log '[DRY-RUN] Would clear the Start pins: stop StartMenuExperienceHost, delete start.bin and start2.bin for all user profiles, set ConfigureStartPins to an empty pinned list.' 'INFO'
        return
    }
    # Windows 11 Pro reads ConfigureStartPins from the PolicyManager path; the Explorer path is the Group Policy location.
    $pinPolicy = '{"applyOnce":true,"pinnedList":[]}'
    foreach ($target in @(
            @{ Path = 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start'; Name = 'ConfigureStartPins'; Value = $pinPolicy },
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Name = 'ConfigureStartPins'; Value = $pinPolicy },
            @{ Path = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Name = 'ConfigureStartPins'; Value = $pinPolicy }
        )) {
        try {
            if (-not (Test-Path -LiteralPath $target.Path)) { New-Item -Path $target.Path -Force | Out-Null }
            New-ItemProperty -Path $target.Path -Name $target.Name -Value $target.Value -PropertyType String -Force | Out-Null
        }
        catch {
            Write-Log ('Could not write Start pin policy: {0} - {1}' -f $target.Path, $_.Exception.Message) 'WARN'
        }
    }
    # An open Start menu rewrites the layout files when it closes. Stop it first.
    Get-Process -Name 'StartMenuExperienceHost' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
    $folders = New-Object System.Collections.Generic.List[string]
    if ($env:LOCALAPPDATA) { $folders.Add((Join-Path $env:LOCALAPPDATA $localStateRel)) }
    if ($env:USERPROFILE) {
        $usersRoot = Split-Path -Parent $env:USERPROFILE
        if ($usersRoot -and (Test-Path -LiteralPath $usersRoot -PathType Container)) {
            foreach ($dir in @(Get-ChildItem -LiteralPath $usersRoot -Directory -ErrorAction SilentlyContinue)) {
                $folder = Join-Path $dir.FullName $localStateRel
                if (-not $folders.Contains($folder)) { $folders.Add($folder) }
            }
        }
    }
    $removed = 0
    foreach ($folder in $folders) {
        foreach ($name in @('start.bin', 'start2.bin')) {
            $file = Join-Path $folder $name
            if (Test-Path -LiteralPath $file -PathType Leaf) {
                try {
                    Remove-Item -LiteralPath $file -Force -ErrorAction Stop
                    $removed++
                }
                catch {
                    Write-Log ('Could not delete Start layout file: {0} - {1}' -f $file, $_.Exception.Message) 'WARN'
                }
            }
        }
    }
    # The Start process starts again when Start is opened and builds an empty layout from the policy.
    Write-Log ('Start pins cleared: {0} layout file(s) removed.' -f $removed) 'OK'
}

function Build-ServicePlan {
    param($Hardware, [string]$SelectedProfile)
    $script:ServicePlan.Clear()
    $overallDefinition = Get-OverallTweakDefinition
    $profileDefinition = Get-ProfileTweakDefinition -Profile $SelectedProfile
    $candidates = New-Object System.Collections.ArrayList
    foreach ($svc in @($overallDefinition.ServicesToDisable)) {
        [void]$candidates.Add([pscustomobject]@{ Key = ('svc|' + [string]$svc.Name); Name = $svc.Name; StartupType = 'Disabled'; Reason = $svc.Reason; Level = [string]$svc['Level'] })
    }
    if ($profileDefinition.DisableSysMainWhenSlowStorage -and $Hardware.IsSlowDisk) {
        [void]$candidates.Add([pscustomobject]@{ Key = 'svc|SysMain'; Name = 'SysMain'; StartupType = 'Disabled'; Reason = 'Low-end profile with slow boot disk' })
    }
    # A service that the user turned on with a Windows option, for example printing, stays on.
    $wanted = @($script:OptionRegPlan | Where-Object { $_ -and $_.Name -eq 'Start' -and $_.Value -ne 4 -and $_.Path -like 'SYSTEM\CurrentControlSet\Services\*' } | ForEach-Object { $_.Path.Split('\')[-1] })
    foreach ($entry in $candidates) {
        if ($wanted -contains $entry.Name) {
            Write-Log ('Service stays on because of a Windows option: ' + $entry.Name) 'INFO'
            [void]$script:Skipped.Services.Add($entry)
            continue
        }
        if ($script:DisabledKeys.Contains($entry.Key)) {
            if (-not $script:DisabledApplied.Contains($entry.Key)) { $script:DisabledApplied.Add($entry.Key) }
            Write-Log ('Tweak disabled by options: ' + $entry.Key) 'INFO'
            [void]$script:Skipped.Services.Add($entry)
            continue
        }
        [void]$script:ServicePlan.Add($entry)
    }
}

function Invoke-ServicePlan {
    $script:SvcChanged = 0
    $script:SvcMissing = 0
    $script:SvcFail = 0
    foreach ($entry in $script:ServicePlan) {
        if ($script:IsDryRun) {
            Write-Log ('[DRY-RUN] SERVICE {0} -> {1} [{2}]' -f $entry.Name, $entry.StartupType, $entry.Reason) 'INFO'
            continue
        }
        $service = Get-Service -Name $entry.Name -ErrorAction SilentlyContinue
        if (-not $service) {
            $script:SvcMissing++
            continue
        }
        try {
            if ($service.Status -ne 'Stopped') {
                Stop-Service -Name $entry.Name -Force -ErrorAction SilentlyContinue
            }
            Set-Service -Name $entry.Name -StartupType $entry.StartupType -ErrorAction Stop
            $script:SvcChanged++
            Write-Log ('Service {0} -> {1}' -f $entry.Name, $entry.StartupType) 'INFO'
        }
        catch {
            $script:SvcFail++
            Write-Log ('Service change failed: {0} - {1}' -f $entry.Name, $_.Exception.Message) 'WARN'
        }
    }
    Write-Log ('Services {0}: changed {1}, missing {2}, failed {3}' -f $(if ($script:IsDryRun) { 'planned' } else { 'processed' }), $script:SvcChanged, $script:SvcMissing, $script:SvcFail) 'OK'
}

function Build-TaskPlan {
    $script:TaskPlan.Clear()
    $overallDefinition = Get-OverallTweakDefinition
    foreach ($task in @($overallDefinition.TasksToDisable)) {
        $key = 'task|{0}{1}' -f [string]$task.Path, [string]$task.Name
        if ($script:DisabledKeys.Contains($key)) {
            if (-not $script:DisabledApplied.Contains($key)) { $script:DisabledApplied.Add($key) }
            Write-Log ('Tweak disabled by options: ' + $key) 'INFO'
            [void]$script:Skipped.Tasks.Add([pscustomobject]@{ Key = $key; Path = $task.Path; Name = $task.Name; Action = 'Disabled' })
            continue
        }
        [void]$script:TaskPlan.Add([pscustomobject]@{ Key = $key; Path = $task.Path; Name = $task.Name; Action = 'Disabled' })
    }
}

function Invoke-TaskPlan {
    $script:TaskOk = 0
    $script:TaskMissing = 0
    $script:TaskFail = 0
    $scheduler = $null
    foreach ($entry in $script:TaskPlan) {
        if ($script:IsDryRun) {
            Write-Log ('[DRY-RUN] TASK {0}{1} -> Disabled' -f $entry.Path, $entry.Name) 'INFO'
            continue
        }
        try {
            # The task service itself. Get-ScheduledTask needs more than half a second for every task.
            if (-not $scheduler) { $scheduler = New-Object -ComObject Schedule.Service; $scheduler.Connect() }
            $task = $null
            try { $task = $scheduler.GetFolder($entry.Path.TrimEnd('\')).GetTask($entry.Name) } catch { }
            if (-not $task) {
                $script:TaskMissing++
                continue
            }
            if ($task.Enabled) { $task.Enabled = $false }
            $script:TaskOk++
        }
        catch {
            $script:TaskFail++
            Write-Log ('Task change failed: {0}{1} - {2}' -f $entry.Path, $entry.Name, $_.Exception.Message) 'WARN'
        }
    }
    Write-Log ('Scheduled tasks {0}: disabled {1}, missing {2}, failed {3}' -f $(if ($script:IsDryRun) { 'planned' } else { 'processed' }), $script:TaskOk, $script:TaskMissing, $script:TaskFail) 'OK'
}

function Build-CommandPlan {
    param($Hardware)
    $script:CommandPlan.Clear()
    $overallDefinition = Get-OverallTweakDefinition
    foreach ($command in @($overallDefinition.CommandsToRun)) {
        $condition = ''
        if ($command.ContainsKey('When')) { $condition = [string]$command.When }
        if (-not (Test-RegCondition -Condition $condition -Hardware $Hardware)) { continue }
        $arguments = @($command.Arguments | ForEach-Object { [string]$_ })
        $key = 'cmd|{0}|{1}' -f [string]$command.Program, ($arguments -join ' ')
        if ($script:DisabledKeys.Contains($key)) {
            if (-not $script:DisabledApplied.Contains($key)) { $script:DisabledApplied.Add($key) }
            Write-Log ('Tweak disabled by options: ' + $key) 'INFO'
            [void]$script:Skipped.Commands.Add([pscustomobject]@{ Key = $key; Program = [string]$command.Program; Arguments = $arguments; Note = [string]$command.Note; Level = [string]$command['Level'] })
            continue
        }
        [void]$script:CommandPlan.Add([pscustomobject]@{
                Key       = $key
                Program   = [string]$command.Program
                Arguments = $arguments
                Note      = [string]$command.Note
                Level     = [string]$command['Level']
                Later     = [bool]$command['Later']
            })
    }
}

function Register-LaterCommands {
    # Some work of Windows takes minutes and may not be cut off by the restart after an apply. A task of Windows does it
    # once, three minutes after the next start, and removes itself.
    param([object[]]$Commands)
    $name = 'Raspberry X finish'
    $system = Join-Path $env:SystemRoot 'System32'
    $lines = @($Commands | ForEach-Object { '{0}\{1} {2}' -f $system, $_.Program, (@($_.Arguments) -join ' ') })
    # The last command can fail while a Windows update is open. Then the task stays and tries it again at the next start.
    $lines[-1] += ' && {0}\schtasks.exe /delete /tn "{1}" /f' -f $system, $name
    $action = New-ScheduledTaskAction -Execute (Join-Path $system 'cmd.exe') -Argument ('/d /c ' + ($lines -join ' & '))
    $trigger = New-ScheduledTaskTrigger -AtStartup
    $trigger.Delay = 'PT3M'
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -Priority 7 -ExecutionTimeLimit (New-TimeSpan -Hours 1)
    Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings -User 'NT AUTHORITY\SYSTEM' -RunLevel Highest -Force -ErrorAction Stop | Out-Null
}

function Invoke-CommandPlan {
    $script:CommandOk = 0
    $script:CommandFail = 0
    foreach ($entry in $script:CommandPlan) {
        $arguments = @($entry.Arguments)
        if ($script:IsDryRun) {
            Write-Log ('[DRY-RUN] COMMAND {0} {1} [{2}]' -f $entry.Program, ($arguments -join ' '), $entry.Note) 'INFO'
            continue
        }
        if ($entry.Later) { continue }
        try {
            # Start-Process -Wait looks only once a second whether the program is done.
            $start = New-Object System.Diagnostics.ProcessStartInfo $entry.Program, ($arguments -join ' ')
            $start.UseShellExecute = $false
            $start.CreateNoWindow = $true
            $process = [System.Diagnostics.Process]::Start($start)
            if (-not $process.WaitForExit(60000)) {
                $process.Kill()
                throw 'No answer after one minute.'
            }
            # 3010: done, Windows finishes it at the next restart.
            if ($process.ExitCode -in @(0, 3010)) {
                $script:CommandOk++
                Write-Log ('Command OK: {0} {1}' -f $entry.Program, ($arguments -join ' ')) 'INFO'
            }
            else {
                $script:CommandFail++
                Write-Log ('Command exited with code {0}: {1} {2}' -f $process.ExitCode, $entry.Program, ($arguments -join ' ')) 'WARN'
            }
        }
        catch {
            $script:CommandFail++
            Write-Log ('Command failed: {0} {1} - {2}' -f $entry.Program, ($arguments -join ' '), $_.Exception.Message) 'WARN'
        }
    }
    $later = @($script:CommandPlan | Where-Object { $_.Later })
    if ($later.Count -gt 0 -and -not $script:IsDryRun) {
        try {
            Register-LaterCommands -Commands $later
            $script:CommandOk += $later.Count
            Write-Log ('{0} commands take longer. Windows runs them once after the next restart.' -f $later.Count) 'INFO'
        }
        catch {
            $script:CommandFail += $later.Count
            Write-Log ('Commands for the next start failed: ' + $_.Exception.Message) 'WARN'
        }
    }
    Write-Log ('Commands {0}: succeeded {1}, failed {2}' -f $(if ($script:IsDryRun) { 'planned' } else { 'processed' }), $script:CommandOk, $script:CommandFail) 'OK'
}

function Get-EdgeInstallerPaths {
    $roots = @()
    if (${env:ProgramFiles(x86)}) { $roots += (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application') }
    if ($env:ProgramFiles) { $roots += (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application') }
    $found = @()
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
            $setup = Join-Path $dir.FullName 'Installer\setup.exe'
            if (Test-Path -LiteralPath $setup -PathType Leaf) { $found += $setup }
        }
    }
    return @($found | Sort-Object -Descending)
}

function Get-EdgeInstallerPath {
    $found = @(Get-EdgeInstallerPaths)
    if ($found.Count -eq 0) { return '' }
    return $found[0]
}

function Test-EdgeInstalled {
    $bases = @()
    if (${env:ProgramFiles(x86)}) { $bases += ${env:ProgramFiles(x86)} }
    if ($env:ProgramFiles) { $bases += $env:ProgramFiles }
    foreach ($base in $bases) {
        $appDir = Join-Path $base 'Microsoft\Edge\Application'
        if (-not (Test-Path -LiteralPath $appDir -PathType Container)) { continue }
        if (Test-Path -LiteralPath (Join-Path $appDir 'msedge.exe') -PathType Leaf) { return $true }
        foreach ($dir in @(Get-ChildItem -LiteralPath $appDir -Directory -ErrorAction SilentlyContinue)) {
            if (Test-Path -LiteralPath (Join-Path $dir.FullName 'msedge.exe') -PathType Leaf) { return $true }
        }
    }
    return $false
}

function Set-EdgeDelivery {
    # Documented by Microsoft: 1 stops Windows Update from installing Edge again. The user can still install it.
    param([bool]$Blocked)
    $path = 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate'
    try {
        if ($Blocked) {
            if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }
            New-ItemProperty -LiteralPath $path -Name 'DoNotUpdateToEdgeWithChromium' -Value 1 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        }
        else { Remove-ItemProperty -LiteralPath $path -Name 'DoNotUpdateToEdgeWithChromium' -ErrorAction SilentlyContinue }
    }
    catch { Write-Log ('Could not change how Windows delivers Edge: ' + $_.Exception.Message) 'WARN' }
}

function Invoke-EdgeUninstallers {
    # The uninstaller of Edge refuses (exit code 93) in most countries unless it finds the file of the old Edge.
    # WinUtil uses the same empty file. It is there only while the uninstaller runs.
    # In the EU it refuses (exit code 532) unless Windows Settings starts it. AllowUninstall is the switch of the
    # uninstaller itself for this ("Uninstall allowed: Dev Env." in its log). It is there only while it runs, too.
    $folder = Join-Path $env:SystemRoot 'SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe'
    $marker = Join-Path $folder 'MicrosoftEdge.exe'
    $madeFolder = -not (Test-Path -LiteralPath $folder)
    $madeMarker = -not (Test-Path -LiteralPath $marker)
    $allowKeys = @('HKLM:\SOFTWARE\Microsoft\EdgeUpdateDev', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdateDev')
    $madeKeys = @()
    $madeValues = @()
    try {
        foreach ($key in $allowKeys) {
            try {
                if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force -ErrorAction Stop | Out-Null; $madeKeys += $key }
                if ($null -eq (Get-ItemProperty -LiteralPath $key -ErrorAction Stop).AllowUninstall) {
                    New-ItemProperty -LiteralPath $key -Name 'AllowUninstall' -Value '' -PropertyType String -Force -ErrorAction Stop | Out-Null
                    $madeValues += $key
                }
            }
            catch { Write-Log ('Could not allow the removal of Edge: ' + $_.Exception.Message) 'WARN' }
        }
        if ($madeFolder) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
        if ($madeMarker) { New-Item -ItemType File -Path $marker -Force | Out-Null }
        foreach ($setup in @(Get-EdgeInstallerPaths)) {
            # An earlier uninstaller can already have removed this folder.
            if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) { continue }
            try {
                $process = Start-Process -FilePath $setup -ArgumentList '--uninstall', '--msedge', '--channel=stable', '--system-level', '--verbose-logging', '--force-uninstall' -Wait:(-not $RemoveApps) -PassThru -WindowStyle Hidden -ErrorAction Stop
                if ($RemoveApps) {
                    # Windows Setup must never wait forever.
                    $null = $process.Handle
                    if (-not $process.WaitForExit(180000)) { Write-Log 'The uninstaller of Microsoft Edge took too long.' 'WARN'; $process.Kill(); continue }
                }
                Write-Log ('Microsoft Edge uninstall exit code: {0} ({1})' -f $process.ExitCode, $setup) 'INFO'
            }
            catch {
                Write-Log ('Microsoft Edge removal failed: ' + $_.Exception.Message) 'WARN'
            }
        }
    }
    finally {
        if ($madeMarker) { Remove-Item -LiteralPath $marker -Force -ErrorAction SilentlyContinue }
        if ($madeFolder) { Remove-Item -LiteralPath $folder -Force -ErrorAction SilentlyContinue }
        foreach ($key in $madeValues) { Remove-ItemProperty -LiteralPath $key -Name 'AllowUninstall' -ErrorAction SilentlyContinue }
        foreach ($key in $madeKeys) { Remove-Item -LiteralPath $key -Force -ErrorAction SilentlyContinue }
    }
}

function Invoke-EdgeRemoval {
    $script:EdgeRemovalPlanned = [bool]$script:Options.RemoveEdge
    $script:EdgeRemoved = $false
    if (-not $script:EdgeRemovalPlanned) {
        Write-Log 'Microsoft Edge removal is disabled in options.' 'INFO'
        if (-not $script:IsDryRun) { Set-EdgeDelivery -Blocked $false }
        return
    }
    $setup = Get-EdgeInstallerPath
    if ($script:IsDryRun) {
        $where = 'not installed on this PC'
        if ($setup) { $where = $setup }
        Write-Log ('[DRY-RUN] EDGE remove Microsoft Edge (system-level uninstall via {0}); WebView2 stays installed.' -f $where) 'INFO'
        return
    }
    Write-Log 'Removing Microsoft Edge (WebView2 runtime stays installed)...' 'STEP'
    if (-not $setup) {
        if (Test-EdgeInstalled) {
            Write-Log 'Microsoft Edge setup file was not found. Removal skipped.' 'WARN'
        }
        else {
            Write-Log 'Microsoft Edge is not installed. Nothing to remove.' 'INFO'
            $script:EdgeRemoved = $true
            Set-EdgeDelivery -Blocked $true
        }
        return
    }
    # The uninstaller can report success without removing Edge, or refuse while Edge is open or updating.
    # Close Edge, run the uninstaller of every version folder, check the files and try once more.
    for ($try = 0; $try -lt 2; $try++) {
        if (@(Get-EdgeInstallerPaths).Count -eq 0) { break }
        # Only msedge.exe. WebView2 is msedgewebview2.exe and must keep running, this app uses it.
        Get-Process -Name 'msedge' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 500
        Invoke-EdgeUninstallers
        Start-Sleep -Milliseconds 800
        if (-not (Test-EdgeInstalled)) { break }
    }
    $script:EdgeRemoved = (-not (Test-EdgeInstalled))
    if ($script:EdgeRemoved) {
        Set-EdgeDelivery -Blocked $true
        Write-Log 'Microsoft Edge was removed.' 'OK'
    }
    else {
        Write-Log 'Microsoft Edge is still installed after the uninstaller ran. Restart Windows, then turn Edge off and on again under Apps > Microsoft apps.' 'WARN'
    }
    $shortcuts = @()
    if ($env:PUBLIC) { $shortcuts += (Join-Path $env:PUBLIC 'Desktop\Microsoft Edge.lnk') }
    if ($env:USERPROFILE) { $shortcuts += (Join-Path $env:USERPROFILE 'Desktop\Microsoft Edge.lnk') }
    if ($env:ProgramData) { $shortcuts += (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk') }
    if ($script:EdgeRemoved -and $env:APPDATA) { $shortcuts += (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Microsoft Edge.lnk') }
    foreach ($shortcut in $shortcuts) {
        if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut -Force -ErrorAction SilentlyContinue }
    }
}

function Set-VisualEffects {
    # The switches of "Adjust for best performance" that Windows keeps together in one binary value (UserPreferencesMask).
    # Windows changes them itself here. The other switches of that list are normal registry values.
    $entry = @($script:OptionRegPlan | Where-Object { $_.Key -like 'opt|win|animations|*|MinAnimate' }) | Select-Object -First 1
    if (-not $entry) { return }
    $on = [string]$entry.Value -eq '1'
    $state = if ($on) { 'on' } else { 'off' }
    if ($script:IsDryRun) {
        Write-Log ('[DRY-RUN] VISUAL EFFECTS {0} (animations, fades, shadows, smooth scrolling)' -f $state) 'INFO'
        return
    }
    try {
        if (-not ('RaspberryX.Effects' -as [type])) {
            Add-Type -Namespace RaspberryX -Name Effects -MemberDefinition '[DllImport("user32.dll", SetLastError = true)] public static extern bool SystemParametersInfo(uint action, uint param, IntPtr value, uint flags);'
        }
        $effects = [ordered]@{
            'menu fades' = 0x1003; 'drop-down lists' = 0x1005; 'smooth scrolling lists' = 0x1007; 'fading menu items' = 0x1015
            'tooltips' = 0x1017; 'mouse pointer shadow' = 0x101B; 'window shadows' = 0x1025; 'controls inside windows' = 0x1043
        }
        $failed = @()
        foreach ($name in $effects.Keys) {
            # 3 = save and tell other windows.
            if (-not [RaspberryX.Effects]::SystemParametersInfo([uint32]$effects[$name], 0, [IntPtr][int]$on, 3)) { $failed += $name }
        }
        if ($failed.Count -gt 0) { Write-Log ('Visual effects not changed: ' + ($failed -join ', ')) 'WARN' }
        else { Write-Log ('Visual effects {0}.' -f $state) 'INFO' }
    }
    catch { Write-Log ('Visual effects not changed: ' + $_.Exception.Message) 'WARN' }
}

function Get-WallpaperStyle {
    foreach ($entry in $script:OptionRegPlan) {
        if ($entry.Key -like 'opt|win|backgroundFit|*|WallpaperStyle') { return [string]$entry.Value }
    }
    if ($script:Options.Windows.ContainsKey('win|backgroundFit')) {
        $styles = @{ fill = '10'; fit = '6'; stretch = '2'; center = '0'; span = '22' }
        $fit = [string]$script:Options.Windows['win|backgroundFit']
        if ($styles.ContainsKey($fit)) { return $styles[$fit] }
    }
    return '10'
}

function Update-DesktopWallpaper {
    # SPI_SETDESKWALLPAPER shows the picture at once. The rundll32 call is only the fallback.
    param([string]$Path = '')
    if ($script:IsDryRun) { return }
    if (-not $PSBoundParameters.ContainsKey('Path')) {
        $Path = [string](Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name Wallpaper -ErrorAction SilentlyContinue).Wallpaper
    }
    try {
        if (-not ('RaspberryX.Desktop' -as [type])) {
            Add-Type -Namespace RaspberryX -Name Desktop -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool SystemParametersInfo(uint action, uint param, string value, uint flags);
[DllImport("user32.dll")] public static extern bool SetSysColors(int count, int[] elements, int[] colors);'
        }
        # 20 = SPI_SETDESKWALLPAPER, 3 = save and tell other windows.
        if (-not [RaspberryX.Desktop]::SystemParametersInfo(20, 0, $Path, 3)) { throw 'SystemParametersInfo returned false' }
        if (-not $Path) { [void][RaspberryX.Desktop]::SetSysColors(1, @(1), @(0)) }
    }
    catch {
        $null = & "$env:SystemRoot\System32\RUNDLL32.EXE" 'user32.dll,UpdatePerUserSystemParameters' '1, True' 2>&1
    }
}

function Set-RaspberryXLockScreen {
    # The Raspberry X picture on the lock screen. Without a policy, so the user can choose another one.
    if ($script:IsDryRun) {
        Write-Log '[DRY-RUN] LOCK SCREEN apply Raspberry X picture' 'INFO'
        return
    }
    try {
        $source = Join-Path $script:ScriptRoot 'raspberry-x-wallpaper.png'
        $dir = Join-Path $env:PUBLIC 'Pictures\RaspberryX'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        $target = Join-Path $dir 'raspberry-x-lock-screen.png'
        Copy-Item -LiteralPath $source -Destination $target -Force -ErrorAction Stop
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
        $null = [Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
        $methods = @([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 })
        $forResult = @($methods | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
        $forAction = @($methods | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' })[0]
        $open = $forResult.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @([Windows.Storage.StorageFile]::GetFileFromPathAsync($target)))
        if (-not $open.Wait(15000)) { throw 'Windows did not open the picture.' }
        $set = $forAction.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($open.Result)))
        if (-not $set.Wait(15000)) { throw 'Windows did not set the picture.' }
        Write-Log 'Lock screen picture applied.' 'OK'
    }
    catch {
        Write-Log ('Lock screen picture failed: ' + $_.Exception.Message) 'WARN'
    }
}

function Set-RaspberryXAccent {
    # The accent color of Windows, the same red as the app. The user can choose another one under Look.
    if ($script:IsDryRun) {
        Write-Log '[DRY-RUN] ACCENT COLOR apply Raspberry X red' 'INFO'
        return
    }
    try {
        $rgb = @(0xE3, 0x11, 0x4B)
        $mix = { param([int]$To, [double]$Part) @($rgb | ForEach-Object { [byte][math]::Round($_ + ($To - $_) * $Part) }) }
        $colors = @((& $mix 255 0.62), (& $mix 255 0.4), (& $mix 255 0.18), $rgb, (& $mix 0 0.16), (& $mix 0 0.4), (& $mix 0 0.6), @(0xF7, 0x63, 0x0C))
        $palette = New-Object byte[] 32
        for ($i = 0; $i -lt 8; $i++) { for ($n = 0; $n -lt 3; $n++) { $palette[$i * 4 + $n] = $colors[$i][$n] } }
        # Windows keeps these numbers as blue, green, red.
        $number = { param($c) [BitConverter]::ToInt32([byte[]]@($c[0], $c[1], $c[2], 0xFF), 0) }
        $glass = [BitConverter]::ToInt32([byte[]]@($rgb[2], $rgb[1], $rgb[0], 0xC4), 0)
        $accent = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
        $dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
        foreach ($key in @($accent, $dwm)) { if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null } }
        New-ItemProperty -LiteralPath $accent -Name AccentPalette -Value $palette -PropertyType Binary -Force | Out-Null
        New-ItemProperty -LiteralPath $accent -Name AccentColorMenu -Value (& $number $colors[3]) -PropertyType DWord -Force | Out-Null
        New-ItemProperty -LiteralPath $accent -Name StartColorMenu -Value (& $number $colors[4]) -PropertyType DWord -Force | Out-Null
        New-ItemProperty -LiteralPath $dwm -Name AccentColor -Value (& $number $colors[3]) -PropertyType DWord -Force | Out-Null
        New-ItemProperty -LiteralPath $dwm -Name ColorizationColor -Value $glass -PropertyType DWord -Force | Out-Null
        New-ItemProperty -LiteralPath $dwm -Name ColorizationAfterglow -Value $glass -PropertyType DWord -Force | Out-Null
        Write-Log 'Accent color applied.' 'OK'
    }
    catch { Write-Log ('Accent color failed: ' + $_.Exception.Message) 'WARN' }
}

function Set-RaspberryXUserPicture {
    # The picture of every account that has no own one, on the sign-in screen and in Start. A picture that the user chose stays.
    if ($script:IsDryRun) {
        Write-Log '[DRY-RUN] ACCOUNT PICTURE apply Raspberry X logo' 'INFO'
        return
    }
    try {
        $folder = Join-Path $env:ProgramData 'Microsoft\User Account Pictures'
        $source = Join-Path $script:ScriptRoot 'raspberry-x-user.png'
        if (-not (Test-Path -LiteralPath $folder -PathType Container)) { return }
        Add-Type -AssemblyName System.Drawing
        $picture = [System.Drawing.Image]::FromFile($source)
        try {
            foreach ($item in @(@('user.png', 448), @('user.bmp', 448), @('user-192.png', 192), @('user-48.png', 48), @('user-40.png', 40), @('user-32.png', 32))) {
                $size = [int]$item[1]
                $format = [System.Drawing.Imaging.ImageFormat]::Png
                $depth = [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
                if ($item[0] -like '*.bmp') { $format = [System.Drawing.Imaging.ImageFormat]::Bmp; $depth = [System.Drawing.Imaging.PixelFormat]::Format24bppRgb }
                $small = New-Object System.Drawing.Bitmap $size, $size, $depth
                $draw = [System.Drawing.Graphics]::FromImage($small)
                $draw.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $draw.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $draw.DrawImage($picture, 0, 0, $size, $size)
                $draw.Dispose()
                $small.Save((Join-Path $folder $item[0]), $format)
                $small.Dispose()
            }
            # The sign-in screen shows only a picture that belongs to the account. It stays when the user has an own one.
            $sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AccountPicture\Users\' + $sid
            $now = [string](Get-ItemProperty -LiteralPath $key -Name 'Image192' -ErrorAction SilentlyContinue).Image192
            if (-not $now -or $now -like '*\raspberry-x-*' -or -not (Test-Path -LiteralPath $now)) {
                $own = Join-Path $env:PUBLIC ('AccountPictures\' + $sid)
                New-Item -ItemType Directory -Path $own -Force | Out-Null
                if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }
                foreach ($size in @(32, 40, 48, 64, 96, 192, 208, 240, 424, 448, 1080)) {
                    $file = Join-Path $own ('raspberry-x-{0}.jpg' -f $size)
                    $small = New-Object System.Drawing.Bitmap $picture, $size, $size
                    $small.Save($file, [System.Drawing.Imaging.ImageFormat]::Jpeg)
                    $small.Dispose()
                    New-ItemProperty -LiteralPath $key -Name ('Image' + $size) -Value $file -PropertyType String -Force | Out-Null
                }
            }
        }
        finally { $picture.Dispose() }
        Write-Log 'Account picture applied.' 'OK'
    }
    catch { Write-Log ('Account picture failed: ' + $_.Exception.Message) 'WARN' }
}

function Set-RaspberryXWallpaper {
    $mode = $script:WallpaperMode
    if (-not $mode) { $mode = 'raspberry' }
    if ($mode -eq 'keep') {
        if ($script:IsDryRun) {
            Write-Log '[DRY-RUN] WALLPAPER keep the current wallpaper (Windows option)' 'INFO'
            $script:WallpaperApplied = 'planned (keep)'
        }
        else {
            Write-Log 'Keeping the current wallpaper (Windows option).' 'INFO'
            $script:WallpaperApplied = 'Kept current wallpaper'
        }
        return
    }
    if ($mode -eq 'black') {
        if ($script:IsDryRun) {
            Write-Log '[DRY-RUN] WALLPAPER set a plain black background (Windows option)' 'INFO'
            $script:WallpaperApplied = 'planned (black)'
            return
        }
        try {
            $desktopKey = 'HKCU:\Control Panel\Desktop'
            if (-not (Test-Path -LiteralPath $desktopKey)) { New-Item -Path $desktopKey -Force | Out-Null }
            Remove-ItemProperty -Path $desktopKey -Name Wallpaper -ErrorAction SilentlyContinue
            New-ItemProperty -Path $desktopKey -Name WallpaperStyle -Value '0' -PropertyType String -Force | Out-Null
            New-ItemProperty -Path $desktopKey -Name TileWallpaper -Value '0' -PropertyType String -Force | Out-Null
            $colorsKey = 'HKCU:\Control Panel\Colors'
            if (-not (Test-Path -LiteralPath $colorsKey)) { New-Item -Path $colorsKey -Force | Out-Null }
            New-ItemProperty -Path $colorsKey -Name Background -Value '0 0 0' -PropertyType String -Force | Out-Null
            Update-DesktopWallpaper -Path ''
            $script:WallpaperApplied = 'black'
            Write-Log 'Wallpaper set to plain black.' 'OK'
        }
        catch {
            Write-Log ('Black background change failed: ' + $_.Exception.Message) 'WARN'
        }
        return
    }
    $source = Join-Path $script:ScriptRoot 'raspberry-x-wallpaper.png'
    if ($mode -eq 'custom') { $source = Get-CustomWallpaperPath }
    if ($script:IsDryRun -and $mode -eq 'custom') {
        Write-Log ('[DRY-RUN] WALLPAPER use the picture ' + $source) 'INFO'
        $script:WallpaperApplied = 'planned (custom)'
        return
    }
    if ($script:IsDryRun) {
        Write-Log '[DRY-RUN] WALLPAPER apply Raspberry X wallpaper after the profile is confirmed' 'INFO'
        $script:WallpaperApplied = 'planned'
        return
    }
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        Write-Log ('Wallpaper source not found: ' + $source) 'WARN'
        return
    }
    try {
        $target = $source
        if ($mode -ne 'custom') {
            $dir = Join-Path $env:PUBLIC 'Pictures\RaspberryX'
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
            $target = Join-Path $dir 'raspberry-x-wallpaper.png'
            Copy-Item -LiteralPath $source -Destination $target -Force
        }
        $desktopKey = 'HKCU:\Control Panel\Desktop'
        if (-not (Test-Path -LiteralPath $desktopKey)) { New-Item -Path $desktopKey -Force | Out-Null }
        New-ItemProperty -Path $desktopKey -Name Wallpaper -Value $target -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $desktopKey -Name WallpaperStyle -Value (Get-WallpaperStyle) -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $desktopKey -Name TileWallpaper -Value '0' -PropertyType String -Force | Out-Null
        Update-DesktopWallpaper -Path $target
        $script:WallpaperApplied = $target
        Write-Log ('Wallpaper applied: ' + $target) 'OK'
    }
    catch {
        Write-Log ('Wallpaper change failed: ' + $_.Exception.Message) 'WARN'
    }
}

function Get-ConfiguredPowerPlan {
    if (-not (Test-Path -LiteralPath $script:PowerPlanFile)) { return '' }
    try {
        foreach ($line in (Get-Content -LiteralPath $script:PowerPlanFile)) {
            $item = $line.Trim()
            if (-not $item -or $item.StartsWith('#')) { continue }
            return $item
        }
    }
    catch { }
    return ''
}

function Get-PowerPlanLabel {
    param($Hardware, [string]$SelectedProfile)
    $profileDefinition = Get-ProfileTweakDefinition -Profile $SelectedProfile
    $defaultLabel = [string]$profileDefinition.PowerPlan
    if ($script:ConfiguredPowerPlan) {
        return ('Custom plan: {0} (fallback: {1})' -f $script:ConfiguredPowerPlan, $defaultLabel)
    }
    return $defaultLabel
}

function ConvertFrom-PowerPlanText {
    # Windows translates the words of this list, so only the GUID and the name in brackets are used.
    # Looking for the English words made a new copy of the plan at every apply on a German Windows.
    param([string]$Text)
    foreach ($line in ($Text -split "`n")) {
        if ($line -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\s*(?:\((.*)\))?') {
            [pscustomobject]@{ Guid = $Matches[1]; Name = ([string]$Matches[2]).Trim(); IsUltimate = $false }
        }
    }
}

function Get-PowerPlanList {
    $plans = @(ConvertFrom-PowerPlanText -Text (@(& powercfg.exe /list 2>$null) -join "`n"))
    foreach ($plan in $plans) {
        # The name of Ultimate Performance is translated too. Its text number (19) is the same in every language.
        $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\' + $plan.Guid
        $friendly = [string](Get-ItemProperty -LiteralPath $key -Name FriendlyName -ErrorAction SilentlyContinue).FriendlyName
        $plan.IsUltimate = $friendly -match 'powrprof\.dll,-19(,|$)'
    }
    return @($plans)
}

function Find-PowerPlan {
    param($Plans, [string]$Wanted)
    if (-not $Wanted) { return $null }
    $clean = ($Wanted.Trim() -replace '^\{|\}$', '')
    if ($clean -match '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$') {
        $byGuid = @($Plans | Where-Object { $_.Guid -ieq $clean }) | Select-Object -First 1
        if ($byGuid) { return $byGuid }
    }
    return (@($Plans | Where-Object { $_.Name -and ($_.Name -ieq $Wanted -or $_.Name -match [regex]::Escape($Wanted)) }) | Select-Object -First 1)
}

function Find-ExactPowerPlan {
    param($Plans, [string]$Name, [string]$Guid)
    if ($Guid) {
        $byGuid = @($Plans | Where-Object { $_.Guid -ieq $Guid }) | Select-Object -First 1
        if ($byGuid) { return $byGuid }
    }
    if ($Name) {
        $byName = @($Plans | Where-Object { $_.Name -ieq $Name }) | Select-Object -First 1
        if ($byName) { return $byName }
    }
    return $null
}

function Select-PowerPlan {
    param($Plans, [string]$SelectedProfile, [bool]$UseUltimate = $true)
    $ultimateGuid = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
    $highGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    if ($SelectedProfile -eq 'High' -and $UseUltimate) {
        # Windows creates Ultimate Performance under a new random GUID. Match it by name or by its text number.
        $ultimate = @($Plans | Where-Object { $_.Name -ieq 'Ultimate Performance' -or ($_.PSObject.Properties['IsUltimate'] -and $_.IsUltimate) }) | Select-Object -First 1
        if ($ultimate) {
            return [pscustomobject]@{ Guid = $ultimate.Guid; Name = 'Ultimate Performance'; NeedsDuplicate = $false; FallbackGuid = $highGuid }
        }
        return [pscustomobject]@{ Guid = $ultimateGuid; Name = 'Ultimate Performance'; NeedsDuplicate = $true; FallbackGuid = $highGuid }
    }
    return [pscustomobject]@{ Guid = $highGuid; Name = 'High performance'; NeedsDuplicate = $false; FallbackGuid = $highGuid }
}

function Import-RaspberryPowerPlan {
    param($Definition, $Plans)
    $existing = Find-ExactPowerPlan -Plans $Plans -Name ([string]$Definition.Name) -Guid ([string]$Definition.PlanGuid)
    if ($existing) { return $existing }

    $source = Join-Path $script:TweakRoot ('Overall\' + [string]$Definition.ExportFile)
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        Write-Log ('Power plan file not found: {0}' -f $source) 'WARN'
        return $null
    }
    $temp = Join-Path ([System.IO.Path]::GetTempPath()) 'RaspberryX-Import.pow'
    try {
        # Byte copy drops any internet zone mark and gives powercfg an ASCII-only local path.
        [System.IO.File]::WriteAllBytes($temp, [System.IO.File]::ReadAllBytes($source))
    }
    catch {
        Write-Log ('Could not copy the power plan file: ' + $_.Exception.Message) 'WARN'
        return $null
    }
    try {
        $null = & powercfg.exe /import $temp ([string]$Definition.PlanGuid) 2>&1
        $after = @(Get-PowerPlanList)
        $found = Find-ExactPowerPlan -Plans $after -Name ([string]$Definition.Name) -Guid ([string]$Definition.PlanGuid)
        if ($found) { return $found }

        # Some Windows builds ignore the GUID argument. Retry without it and find the new plan.
        $beforeGuids = @($Plans | ForEach-Object { $_.Guid })
        $null = & powercfg.exe /import $temp 2>&1
        $afterAuto = @(Get-PowerPlanList)
        $newPlan = @($afterAuto | Where-Object { $beforeGuids -notcontains $_.Guid }) | Select-Object -First 1
        if ($newPlan) { return $newPlan }
        return Find-ExactPowerPlan -Plans $afterAuto -Name ([string]$Definition.Name) -Guid ''
    }
    catch {
        Write-Log ('Power plan import failed: ' + $_.Exception.Message) 'WARN'
        return $null
    }
    finally {
        Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
    }
}

function New-RaspberryPowerPlan {
    param($Definition, [string]$TemplateGuid)
    # Fallback if powercfg /import is rejected: duplicate the built-in Ultimate Performance
    # template, rename it and apply the same settings as the .pow file.
    $plansBefore = @(Get-PowerPlanList)
    $beforeGuids = @($plansBefore | ForEach-Object { $_.Guid })
    $null = & powercfg.exe /duplicatescheme ([string]$TemplateGuid) 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Log ('powercfg /duplicatescheme failed with exit code {0}' -f $LASTEXITCODE) 'WARN'
        return $null
    }
    $plansAfter = @(Get-PowerPlanList)
    $newPlan = @($plansAfter | Where-Object { $beforeGuids -notcontains $_.Guid }) | Select-Object -First 1
    if (-not $newPlan) {
        Write-Log 'powercfg did not create a new plan from the Ultimate Performance template.' 'WARN'
        return $null
    }
    $null = & powercfg.exe /changename $newPlan.Guid ([string]$Definition.Name) ([string]$Definition.Description) 2>&1
    $rejected = 0
    foreach ($setting in @($Definition.Settings)) {
        $null = & powercfg.exe /setacvalueindex $newPlan.Guid ([string]$setting.Sub) ([string]$setting.Id) ([string]$setting.AC) 2>&1
        if ($LASTEXITCODE -ne 0) { $rejected++ }
        $null = & powercfg.exe /setdcvalueindex $newPlan.Guid ([string]$setting.Sub) ([string]$setting.Id) ([string]$setting.DC) 2>&1
        if ($LASTEXITCODE -ne 0) { $rejected++ }
    }
    if ($rejected -gt 0) {
        Write-Log ('{0} power setting values were rejected on this PC (a setting may not exist on this hardware).' -f $rejected) 'WARN'
    }
    return (Find-ExactPowerPlan -Plans @(Get-PowerPlanList) -Name ([string]$Definition.Name) -Guid $newPlan.Guid)
}

function Set-RaspberryPowerPlan {
    param($Definition, [string]$TemplateGuid)
    $plans = @(Get-PowerPlanList)
    $plan = Import-RaspberryPowerPlan -Definition $Definition -Plans $plans
    if (-not $plan) {
        Write-Log ('Import of {0} failed. Building the plan from the Ultimate Performance template...' -f ([string]$Definition.Name)) 'WARN'
        $plan = New-RaspberryPowerPlan -Definition $Definition -TemplateGuid $TemplateGuid
    }
    if (-not $plan) { return $null }
    $null = & powercfg.exe /setactive $plan.Guid 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Log ('Could not activate {0} (powercfg exit code {1}).' -f ([string]$Definition.Name), $LASTEXITCODE) 'WARN'
        return $null
    }
    return $plan
}

function Invoke-PowerPlanInstall {
    # Installs one Raspberry X power plan and turns it on. No tweak or app is touched.
    param([string]$Key)
    $plansDefinition = Get-RaspberryPowerPlansDefinition
    $definition = Get-RaspberryPowerPlanDefinition -SelectedProfile $Key -Definition $plansDefinition
    $guid = [string]$definition.PlanGuid
    $ok = $true
    if ($script:IsDryRun) {
        Write-Log ('[DRY-RUN] POWERCFG install and activate -> {0}' -f [string]$definition.Name) 'INFO'
    }
    else {
        $plan = Set-RaspberryPowerPlan -Definition $definition -TemplateGuid ([string]$plansDefinition.TemplateGuid)
        $ok = [bool]$plan
        if ($plan) { $guid = [string]$plan.Guid }
    }
    [pscustomobject]@{ DryRun = $script:IsDryRun; Ok = $ok; Key = $Key; Name = [string]$definition.Name; Guid = $guid } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $script:LogRoot 'power-result.json') -Encoding UTF8
}

function Invoke-PowerPlan {
    param($Hardware, [string]$SelectedProfile)
    if ($script:IsDryRun) {
        $script:PowerPlanApplied = Get-PowerPlanLabel -Hardware $Hardware -SelectedProfile $SelectedProfile
        if ($script:ConfiguredPowerPlan) {
            Write-Log ('[DRY-RUN] POWERCFG custom plan -> {0} (fallback: profile plan)' -f $script:ConfiguredPowerPlan) 'INFO'
        }
        else {
            Write-Log ('[DRY-RUN] POWERCFG active plan -> {0}' -f $script:PowerPlanApplied) 'INFO'
        }
        return
    }

    $plans = @(Get-PowerPlanList)
    $customNote = ''

    # A plan name or GUID in Tweaks\Overall\power-plan.txt wins for every profile.
    if ($script:ConfiguredPowerPlan) {
        $wanted = $script:ConfiguredPowerPlan
        $match = Find-PowerPlan -Plans $plans -Wanted $wanted
        if ($match) {
            $null = & powercfg.exe /setactive $match.Guid 2>&1
            if ($LASTEXITCODE -eq 0) {
                $planName = $match.Name
                if (-not $planName) { $planName = $match.Guid }
                $script:PowerPlanApplied = '{0} (custom)' -f $planName
                Write-Log ('Power plan set to {0} (custom plan from Tweaks\Overall\power-plan.txt)' -f $planName) 'OK'
                return
            }
            Write-Log ('Custom power plan {0} could not be activated (powercfg exit code {1}).' -f $wanted, $LASTEXITCODE) 'WARN'
            $customNote = ' (custom plan could not be activated)'
        }
        else {
            Write-Log ('Custom power plan not found on this PC: {0}. Using the profile power plan.' -f $wanted) 'WARN'
            $customNote = ' (custom plan not found)'
        }
    }

    # Each profile has its own Raspberry X plan: Low, Balanced (Mid-End) or Ultimate
    # (High-End). It is imported from Tweaks\Overall\RaspberryX-<Key>.pow when missing.
    $plansDefinition = Get-RaspberryPowerPlansDefinition
    $raspberryDefinition = Get-RaspberryPowerPlanDefinition -SelectedProfile $SelectedProfile -Definition $plansDefinition
    $raspberryPlan = Set-RaspberryPowerPlan -Definition $raspberryDefinition -TemplateGuid ([string]$plansDefinition.TemplateGuid)
    if ($raspberryPlan) {
        $planName = $raspberryPlan.Name
        if (-not $planName) { $planName = [string]$raspberryDefinition.Name }
        $script:PowerPlanApplied = $planName + $customNote
        Write-Log ('Power plan set to {0}' -f $script:PowerPlanApplied) 'OK'
        return
    }
    Write-Log ('{0} is not available. Using the profile power plan.' -f ([string]$raspberryDefinition.Name)) 'WARN'
    $customNote = $customNote + (' (' + [string]$raspberryDefinition.Name + ' unavailable)')

    # Fallback plans: High performance everywhere; Ultimate Performance only for the
    # high-end profile on desktops and VMs, never by default on a laptop.
    $profileDefinition = Get-ProfileTweakDefinition -Profile $SelectedProfile
    $useUltimate = [bool]$profileDefinition.UseUltimatePerformance
    if ($Hardware.IsLaptop -and -not $profileDefinition.UseUltimatePerformanceOnLaptop) { $useUltimate = $false }
    $choice = Select-PowerPlan -Plans $plans -SelectedProfile $SelectedProfile -UseUltimate $useUltimate
    if ($choice.NeedsDuplicate) {
        $null = & powercfg.exe -duplicatescheme $choice.Guid 2>&1
        $plans = @(Get-PowerPlanList)
        $choice = Select-PowerPlan -Plans $plans -SelectedProfile $SelectedProfile -UseUltimate $useUltimate
    }
    $targetGuid = $choice.Guid
    $targetName = $choice.Name
    if ($choice.NeedsDuplicate) {
        # Ultimate Performance is not offered on this PC.
        $targetGuid = $choice.FallbackGuid
        $targetName = 'High performance (Ultimate not offered)'
    }

    $null = & powercfg.exe /setactive $targetGuid 2>&1
    if ($LASTEXITCODE -eq 0) {
        $script:PowerPlanApplied = $targetName + $customNote
        Write-Log ('Power plan set to {0}' -f $script:PowerPlanApplied) 'OK'
    }
    else {
        $script:PowerPlanApplied = 'Failed'
        $script:FatalFailures++
        Write-Log ('Power plan change failed with exit code {0}' -f $LASTEXITCODE) 'ERROR'
    }
}

try {
    Write-Log ('Raspberry X OS Tweaker started. DryRun={0} Profile={1}' -f $script:IsDryRun, $Profile) 'INFO'
    try {
        if (-not $script:IsNonInteractive) {
            $Host.UI.RawUI.WindowTitle = 'Raspberry X OS Tweaker'
        }
    }
    catch { }

    if ($OptionsServer) {
        Invoke-OptionsServer
        exit 0
    }
    if ($UnattendedApply -or $Revert -or $RepairTweaks) { Enter-OnlyRun }
    if ($OptionsReport -or $ApplyOptions -or $InstallPowerPlan -or $CheckTweaks -or $RepairTweaks -or $RemoveApps -or $Revert) {
        if ($Revert) { Invoke-Revert }
        elseif ($RemoveApps) { Invoke-SetupAppRemoval }
        elseif ($CheckTweaks -or $RepairTweaks) { Invoke-TweakCheck -Repair:$RepairTweaks }
        elseif ($InstallPowerPlan) { Invoke-PowerPlanInstall -Key $InstallPowerPlan }
        elseif ($OptionsReport) { Invoke-OptionsReport }
        else { Invoke-OptionsApply }
        Save-LogBuffer
        exit 0
    }

    if ($SimulateHardwareJson) {
        $hardware = Get-SimulatedHardware -Path $SimulateHardwareJson
    }
    else {
        $hardware = Get-HardwareInfo
    }
    $decision = Get-ProfileDecision -Hardware $hardware
    Show-HardwareReport -Hardware $hardware -Decision $decision

    if ($script:IsDryRun) {
        if ($Profile -eq 'Auto') { $selectedProfile = $decision.Recommended } else { $selectedProfile = $Profile }
        Write-Ui (' Dry run: profile {0} (recommended: {1})' -f (Get-ProfileTitle $selectedProfile), (Get-ProfileTitle $decision.Recommended)) 'Cyan'
    }
    elseif ($UnattendedApply) {
        $selectedProfile = $Profile
        Write-Log ('Unattended apply with profile: {0}' -f $selectedProfile) 'STEP'
    }
    else {
        $preferred = ''
        if ($Profile -ne 'Auto') { $preferred = $Profile }
        $selectedProfile = Read-ProfileChoice -Recommended $decision.Recommended -Hardware $hardware -Preferred $preferred
        if (-not $selectedProfile) {
            Write-Ui ''
            Write-Ui ' Cancelled. No settings were changed.' 'Yellow'
            Write-Log 'User cancelled. No settings were changed.' 'WARN'
            exit 0
        }
    }

    $script:AppList = @(Get-AppRemovalList)
    $script:ConfiguredPowerPlan = Get-ConfiguredPowerPlan
    Build-RegistryPlan -Hardware $hardware -SelectedProfile $selectedProfile
    Build-WindowsOptionsPlan
    Build-ServicePlan -Hardware $hardware -SelectedProfile $selectedProfile
    Build-TaskPlan
    Build-CommandPlan -Hardware $hardware
    $powerPlanLabel = Get-PowerPlanLabel -Hardware $hardware -SelectedProfile $selectedProfile

    Write-Log ('Selected profile: {0} (recommended: {1})' -f $selectedProfile, $decision.Recommended) 'STEP'

    if (-not $script:IsDryRun) {
        Write-Ui ''
        Write-Ui (' Applying the {0} profile. Please wait...' -f (Get-ProfileTitle $selectedProfile)) 'Cyan'
        Write-Ui ''
    }

    Enter-OnlyRun
    # Before the first change. The functions below write to Windows.
    Save-BeforeApply
    if (-not $AfterUpdate) {
        Invoke-AppRemoval
        Invoke-EdgeRemoval
        Clear-StartPinnedApps
    }
    Invoke-RegistryPlan
    Invoke-OptionRegistryPlan
    if (-not $script:IsDryRun) {
        foreach ($entry in @(Get-PrintMenuEntries)) { try { Set-OptionRegistryEntry -Entry $entry } catch { Write-Log ('Print menu: ' + $_.Exception.Message) 'WARN' } }
        # Only what the user set. The defaults of Windows need no work.
        foreach ($key in @($script:WorkOptions | Where-Object { $script:Options.Windows.ContainsKey($_) })) {
            $option = @($script:WindowsOptionPlan | Where-Object { $_.Key -eq $key })[0]
            try { Invoke-OptionWork -Key $key -Value $option.Value } catch { Write-Log ('{0}: {1}' -f $key, $_.Exception.Message) 'WARN' }
        }
    }
    Set-VisualEffects
    Invoke-ServicePlan
    Invoke-TaskPlan
    Invoke-CommandPlan
    if (-not $AfterUpdate) {
        Invoke-PowerPlan -Hardware $hardware -SelectedProfile $selectedProfile
        Set-RaspberryXWallpaper
        Set-RaspberryXLockScreen
        Set-RaspberryXAccent
        Set-RaspberryXUserPicture
        Invoke-AppRemovalCheck
    }

    $profileSummaries = @()
    foreach ($profileKey in @('Low', 'Balanced', 'High')) {
        $profileData = Get-ProfileTweakDefinition -Profile $profileKey
        $profileSummaries += [pscustomobject]@{
            Key         = $profileKey
            DisplayName = [string]$profileData.DisplayName
            IntendedFor = [string]$profileData.IntendedFor
            PowerPlan   = [string]$profileData.PowerPlan
            Recommended = ($profileKey -eq $decision.Recommended)
        }
    }

    $planObject = [pscustomobject]@{
        SchemaVersion     = 1
        DryRun            = $script:IsDryRun
        Timestamp         = (Get-Date).ToString('o')
        SelectedProfile   = $selectedProfile
        RecommendedProfile = $decision.Recommended
        Reasons           = @($decision.Reasons)
        Hardware          = $hardware
        PowerPlan         = $powerPlanLabel
        Profiles          = @($profileSummaries)
        AppList           = @($script:AppList)
        AppCatalog        = @($script:AppCatalog)
        Registry          = @($script:RegPlan)
        Services          = @($script:ServicePlan)
        Tasks             = @($script:TaskPlan)
        Commands          = @($script:CommandPlan)
        EdgeRemovalPlanned = $script:EdgeRemovalPlanned
        EdgeRemoved       = $script:EdgeRemoved
        RemoveEdgeOption  = [bool]$script:Options.RemoveEdge
        WallpaperMode     = $script:WallpaperMode
        WallpaperApplied  = $script:WallpaperApplied
        WindowsOptions    = @($script:WindowsOptionPlan)
        OptionRegistry    = @($script:OptionRegPlan)
        Skipped           = [pscustomobject]@{
            Registry = @($script:Skipped.Registry)
            Services = @($script:Skipped.Services)
            Tasks    = @($script:Skipped.Tasks)
            Commands = @($script:Skipped.Commands)
        }
        DisabledApplied   = @($script:DisabledApplied)
        DisabledRequested = @($script:DisabledKeys)
        Counts            = [pscustomobject]@{
            RegistryPlanned         = $script:RegPlan.Count
            ServicesPlanned         = $script:ServicePlan.Count
            TasksPlanned            = $script:TaskPlan.Count
            CommandsPlanned         = $script:CommandPlan.Count
            AppListEntries          = $script:AppList.Count
            AppsRemovedProvisioned  = $script:AppsRemovedProv
            AppsRemovedInstalled    = $script:AppsRemovedInstalled
            AppsMissing             = $script:AppsMissing
            AppsFailed              = $script:AppsFailed
            RegistryApplied         = $script:RegOk
            RegistryFailed          = $script:RegFail
            OptionRegistryPlanned   = $script:OptionRegPlan.Count
            OptionRegistryApplied   = $script:OptRegOk
            OptionRegistryFailed    = $script:OptRegFail
            ServicesChanged         = $script:SvcChanged
            ServicesMissing         = $script:SvcMissing
            ServicesFailed          = $script:SvcFail
            TasksDisabled           = $script:TaskOk
            TasksMissing            = $script:TaskMissing
            TasksFailed             = $script:TaskFail
            CommandsRun             = $script:CommandOk
            CommandsFailed          = $script:CommandFail
            DisabledTweaks          = $script:DisabledApplied.Count
            PowerPlanApplied        = $script:PowerPlanApplied
        }
    }

    if ($script:IsDryRun) {
        $planPath = Join-Path $script:LogRoot 'plan.json'
        $planObject | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $planPath -Encoding UTF8
        Write-Ui ''
        Write-Ui '------------------------------------------------------------' 'DarkGray'
        Write-Ui ' Dry run complete. No settings were changed.' 'Green'
        Write-Ui (' Profile: {0} | Registry: {1} | Services: {2} | Tasks: {3} | Commands: {4} | App names: {5}' -f $selectedProfile, $script:RegPlan.Count, $script:ServicePlan.Count, $script:TaskPlan.Count, $script:CommandPlan.Count, $script:AppList.Count) 'Green'
        Write-Ui (' Plan file: {0}' -f $planPath) 'Gray'
        Save-LogBuffer
        Write-Ui '------------------------------------------------------------' 'DarkGray'
        exit 0
    }

    $resultPath = Join-Path $script:LogRoot 'result.json'
    $planObject | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $resultPath -Encoding UTF8
    Copy-Item -LiteralPath $resultPath -Destination (Join-Path $script:LogRoot 'tweaks-last-run.json') -Force

    Write-Ui ''
    Write-Ui '------------------------------------------------------------' 'DarkGray'
    Write-Ui (' Profile applied: {0}' -f (Get-ProfileTitle $selectedProfile)) 'Green'
    Write-Ui (' Power plan: {0}' -f $script:PowerPlanApplied) 'Green'
    Write-Ui (' Apps removed: {0} provisioned, {1} installed; not present: {2}; failed: {3}' -f $script:AppsRemovedProv, $script:AppsRemovedInstalled, $script:AppsMissing, $script:AppsFailed) 'White'
    Write-Ui (' Registry values set: {0}; failed: {1}' -f $script:RegOk, $script:RegFail) 'White'
    Write-Ui (' Services changed: {0}; missing: {1}; failed: {2}' -f $script:SvcChanged, $script:SvcMissing, $script:SvcFail) 'White'
    Write-Ui (' Scheduled tasks disabled: {0}; missing: {1}; failed: {2}' -f $script:TaskOk, $script:TaskMissing, $script:TaskFail) 'White'
    Write-Ui (' Commands run: {0}; failed: {1}' -f $script:CommandOk, $script:CommandFail) 'White'
    if (($script:RegFail + $script:SvcFail + $script:TaskFail + $script:CommandFail + $script:AppsFailed + $script:FatalFailures) -gt 0) {
        Write-Ui ' Some optional items failed. See the log for details.' 'Yellow'
    }
    Write-Ui (' Logs: {0}' -f $script:LogRoot) 'Gray'
    Write-Ui '------------------------------------------------------------' 'DarkGray'

    if (-not $NoReboot -and -not $UnattendedApply) {
        Write-Ui ''
        Write-Ui ' A restart is needed to finish applying the tweaks.' 'Yellow'
        $restartAnswer = Read-Host 'Restart now? [Y/N]'
        if ($restartAnswer -match '^(y|yes)$') {
            Write-Log 'User chose to restart now.' 'INFO'
            & shutdown.exe /r /t 15 /c 'Raspberry X OS tweaks applied. Restarting in 15 seconds.' | Out-Null
            Write-Ui ' Windows will restart in 15 seconds.' 'Cyan'
        }
        else {
            Write-Ui ' Restart Windows later to finish applying the tweaks.' 'Yellow'
            [void](Read-Host 'Press Enter to close')
        }
    }
    else {
        if (-not $UnattendedApply) {
            Write-Ui ' Restart Windows to finish applying the tweaks.' 'Yellow'
        }
    }
    exit 0
}
catch {
    $script:FatalFailures++
    $message = $_.Exception.Message
    try {
        Write-Log ('FATAL: ' + $message) 'ERROR'
        Write-Log ($_.ScriptStackTrace) 'ERROR'
        Save-LogBuffer
    }
    catch { }
    if (-not $script:IsNonInteractive) {
        Write-Host ''
        Write-Host ('Tweaker failed: ' + $message) -ForegroundColor Red
        [void](Read-Host 'Press Enter to close')
    }
    exit 1
}
