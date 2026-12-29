#Requires -Version 5.1
<#
.SYNOPSIS
    Checks the Raspberry X OS payload without changing Windows.
.DESCRIPTION
    Parses the scripts, data files and XML, checks the tweak folders, the app
    files, the first-logon cleanup and the three Raspberry X power plan files
    (Low, Balanced, Ultimate), runs the tweaker in DryRun mode with simulated
    hardware for Low, Balanced, High, laptop, VM and override cases, tests the
    disabled-tweaks options file, and confirms that sample host registry values
    and host power plans did not change.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$payloadDir = Join-Path $root 'payload\RaspberryX'
$tweaker = Join-Path $payloadDir 'Tweaker.ps1'
$answer = Join-Path $root 'payload\autounattend.xml'
$cleanupPs1 = Join-Path $payloadDir 'FirstLogonCleanup.ps1'
$appExe = Join-Path $payloadDir 'RaspberryX.exe'
$taskbarExe = Join-Path $payloadDir 'RaspberryX-Taskbar.exe'
$tweaksDir = Join-Path $payloadDir 'Tweaks'
$overallDir = Join-Path $tweaksDir 'Overall'
$testRoot = Join-Path $root '.tools\test-output\payload-tests'
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
$script:Pass = 0
$script:Fail = 0
$script:Failures = New-Object System.Collections.Generic.List[string]

function Assert-Equal {
    param($Actual, $Expected, [string]$Label)
    $a = [string]$Actual
    $e = [string]$Expected
    if ($a -eq $e) {
        $script:Pass++
    }
    else {
        $script:Fail++
        $line = '{0}: expected [{1}], got [{2}]' -f $Label, $e, $a
        $script:Failures.Add($line)
        Write-Host ('FAIL ' + $line) -ForegroundColor Red
    }
}

function Get-RegEntry {
    param($Plan, [string]$Scope, [string]$Path, [string]$Name)
    $found = @($Plan.Registry | Where-Object { $_.Scope -eq $Scope -and $_.Path -eq $Path -and $_.Name -eq $Name })
    if ($found.Count -eq 0) { return $null }
    return $found[0]
}

function Assert-Reg {
    param($Plan, [string]$Scope, [string]$Path, [string]$Name, $Expected, [string]$Label)
    $entry = Get-RegEntry -Plan $Plan -Scope $Scope -Path $Path -Name $Name
    if ($null -eq $Expected) {
        Assert-Equal ($null -ne $entry) $false ($Label + ' absent')
    }
    else {
        if ($null -eq $entry) {
            Assert-Equal 'missing' $Expected ($Label + ' present')
        }
        else {
            Assert-Equal $entry.Value $Expected $Label
        }
    }
}

function Get-HostSnapshot {
    $keys = @(
        @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; N = 'EnableTransparency' },
        @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; N = 'StartupDelayInMSec' },
        @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; N = 'GlobalUserDisabled' },
        @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; N = 'VisualFXSetting' },
        @{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N = 'HwSchMode' },
        @{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; N = 'PowerThrottlingOff' },
        @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; N = 'TailoredExperiencesWithDiagnosticDataEnabled' },
        @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N = 'AllowTelemetry' }
    )
    $snapshot = @()
    foreach ($k in $keys) {
        $value = '<missing>'
        try {
            if (Test-Path -LiteralPath $k.P) {
                $item = Get-ItemProperty -LiteralPath $k.P -Name $k.N -ErrorAction Stop
                $value = [string]$item.($k.N)
            }
        }
        catch { }
        $snapshot += ('{0}\{1}={2}' -f $k.P, $k.N, $value)
    }
    $planList = (@(& powercfg.exe /list 2>&1) -join "`n")
    $activePlan = (@(& powercfg.exe /getactivescheme 2>&1) -join "`n")
    return (($snapshot -join '|') + '||' + $planList + '||' + $activePlan)
}

function New-HardwareFixture {
    param(
        [string]$Name,
        [double]$Ram,
        [int]$Logical,
        [bool]$IsVm = $false,
        [bool]$IsLaptop = $false,
        [bool]$SlowDisk = $false,
        [bool]$FastDisk = $true,
        [bool]$Hags = $true,
        [string]$Cpu = 'Test CPU'
    )
    $cores = [math]::Max(1, [int]($Logical / 2))
    if ($IsVm) {
        $manufacturer = 'VMware, Inc.'
        $model = 'VMware Virtual Platform'
        $diskName = 'VMware Virtual disk'
        $diskClass = 'Virtual disk (treated as fast)'
        $media = 'Unspecified'
        $bus = 'Virtual'
        $diskSummary = 'VMware Virtual disk - Virtual disk (treated as fast) (Unspecified, Virtual, 80 GB)'
        $gpu = 'VMware SVGA II Adapter'
    }
    elseif ($SlowDisk) {
        $manufacturer = 'Test Vendor'
        $model = 'Test PC'
        $diskName = 'Test Hard Disk'
        $diskClass = 'Hard disk (HDD)'
        $media = 'HDD'
        $bus = 'SATA'
        $diskSummary = 'Test Hard Disk - Hard disk (HDD) (HDD, SATA, 500 GB)'
        $gpu = 'Test Discrete Graphics'
    }
    else {
        $manufacturer = 'Test Vendor'
        $model = 'Test PC'
        $diskName = 'Test SSD'
        $diskClass = 'NVMe SSD'
        $media = 'SSD'
        $bus = 'NVMe'
        $diskSummary = 'Test SSD - NVMe SSD (SSD, NVMe, 1024 GB)'
        $gpu = 'Test Discrete Graphics'
    }
    return [pscustomobject]@{
        ComputerManufacturer  = $manufacturer
        ComputerModel         = $model
        IsVM                  = $IsVm
        IsLaptop              = $IsLaptop
        CPUName               = $Cpu
        Cores                 = $cores
        LogicalProcessors     = $Logical
        RAMGB                 = $Ram
        GPUNames              = @($gpu)
        GPUName               = $gpu
        DiskName              = $diskName
        DiskClass             = $diskClass
        DiskMediaType         = $media
        DiskBusType           = $bus
        DiskSizeGB            = 100
        DiskSummary           = $diskSummary
        IsSlowDisk            = $SlowDisk
        IsFastDisk            = $FastDisk
        Firmware              = 'UEFI'
        SecureBoot            = 'Off'
        TPMSummary            = 'Not present'
        OSName                = 'Microsoft Windows 11 Pro'
        OSBuild               = '26300'
        SupportsHagsCandidate = $Hags
    }
}

function Invoke-PlanTest {
    param(
        [string]$Name,
        $Hardware,
        [string]$ProfileArg = 'Auto',
        [string]$ExpectSelected,
        [string]$ExpectRecommended,
        [string]$ExpectPower = '',
        [bool]$ExpectSysMain,
        $ExpectHags,
        $ExpectThrottle,
        $ExpectFx = 2,
        $ExpectTransparency = 0,
        $ExpectTaskbar = 0,
        $ExpectIconsOnly = 1,
        $ExpectMenuDelay = '0',
        $ExpectBackground = 1,
        [bool]$ExpectHibernate = $true,
        [int]$ExpectRegistryCount = 0
    )
    $caseDir = Join-Path $testRoot $Name
    if (Test-Path -LiteralPath $caseDir) { Remove-Item -LiteralPath $caseDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $caseDir | Out-Null
    $fixturePath = Join-Path $caseDir 'hardware.json'
    $Hardware | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $fixturePath -Encoding UTF8

    $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweaker -DryRun -NonInteractive -Profile $ProfileArg -SimulateHardwareJson $fixturePath -LogRoot $caseDir 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host ("Child output for {0}:" -f $Name) -ForegroundColor Yellow
        $output | ForEach-Object { Write-Host $_ }
        Assert-Equal $LASTEXITCODE 0 ($Name + ' exit code')
        return
    }
    $planPath = Join-Path $caseDir 'plan.json'
    Assert-Equal (Test-Path -LiteralPath $planPath) $true ($Name + ' plan file exists')
    if (-not (Test-Path -LiteralPath $planPath)) { return }
    $plan = Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json
    $powerNames = @{ Low = 'Raspberry X Low'; Balanced = 'Raspberry X Balanced'; High = 'Raspberry X Ultimate' }
    if (-not $ExpectPower) { $ExpectPower = $powerNames[$ExpectSelected] }

    Assert-Equal $plan.DryRun $true ($Name + ' dry run flag')
    Assert-Equal $plan.SelectedProfile $ExpectSelected ($Name + ' selected profile')
    Assert-Equal $plan.RecommendedProfile $ExpectRecommended ($Name + ' recommended profile')
    Assert-Equal $plan.PowerPlan $ExpectPower ($Name + ' power plan label')
    Assert-Equal @($plan.Profiles).Count 3 ($Name + ' profile summaries count')
    foreach ($profileKey in @('Low', 'Balanced', 'High')) {
        $summary = @($plan.Profiles | Where-Object { $_.Key -eq $profileKey }) | Select-Object -First 1
        Assert-Equal $summary.PowerPlan $powerNames[$profileKey] ($Name + ' profile power plan: ' + $profileKey)
        Assert-Equal $summary.Recommended ([bool]($profileKey -eq $ExpectRecommended)) ($Name + ' profile recommended flag: ' + $profileKey)
    }
    Assert-Equal $plan.EdgeRemovalPlanned $true ($Name + ' Edge removal planned by default')
    Assert-Equal $plan.RemoveEdgeOption $true ($Name + ' removeEdge default option')
    Assert-Equal $plan.WallpaperApplied 'planned' ($Name + ' wallpaper applied after profile confirm')
    Assert-Equal $plan.WallpaperMode 'raspberry' ($Name + ' default background mode')
    Assert-Equal @($plan.WindowsOptions).Count 273 ($Name + ' Windows option count')
    Assert-Equal @($plan.WindowsOptions | Where-Object { $_.Key -notmatch '^win\|' -or -not $_.Short -or -not $_.Description -or -not $_.Group -or -not $_.Name }).Count 0 ($Name + ' Windows options have short and full explanations')
    Assert-Equal @($plan.WindowsOptions | Where-Object { $_.Kind -eq 'Toggle' -and ($_.Value -isnot [bool]) }).Count 0 ($Name + ' toggle option values are booleans')
    Assert-Equal @($plan.WindowsOptions | Where-Object { $_.Kind -eq 'Choice' -and -not (@($_.Choices | ForEach-Object { $_.Value }) -contains [string]$_.Value) }).Count 0 ($Name + ' choice option values are valid')
    Assert-Equal @($plan.OptionRegistry).Count 87 ($Name + ' option registry entry count')
    Assert-Equal @($plan.OptionRegistry | Where-Object { $_.Key -notmatch '^opt\|' -or $_.Note -notlike 'Windows option:*' }).Count 0 ($Name + ' option registry keys and notes')
    Assert-Equal $plan.Counts.OptionRegistryPlanned 87 ($Name + ' option registry planned count')
    Assert-Equal @($plan.AppCatalog).Count 66 ($Name + ' app catalog count')
    Assert-Equal @($plan.Registry | Where-Object { -not $_.Key }).Count 0 ($Name + ' registry entries have keys')
    Assert-Equal @($plan.Services | Where-Object { -not $_.Key }).Count 0 ($Name + ' services have keys')
    Assert-Equal @($plan.Tasks | Where-Object { -not $_.Key }).Count 0 ($Name + ' tasks have keys')
    Assert-Equal @($plan.Commands | Where-Object { -not $_.Key }).Count 0 ($Name + ' commands have keys')
    $logTextDefault = (@(Get-ChildItem -LiteralPath $caseDir -Filter 'tweaker-*.log' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw })) -join "`n"
    Assert-Equal ($logTextDefault.Contains('[DRY-RUN] EDGE remove Microsoft Edge')) $true ($Name + ' Edge removal logged in dry run')
    Assert-Equal ($logTextDefault.Contains('[DRY-RUN] WALLPAPER apply Raspberry X wallpaper')) $true ($Name + ' wallpaper logged in dry run')

    # Shared privacy and performance settings from Tweaks\Overall\Baseline.psd1.
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0 ($Name + ' telemetry')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowSearchHighlights' 0 ($Name + ' search highlights off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowSearchToUseLocation' 0 ($Name + ' search location off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 0 ($Name + ' Cortana off')
    Assert-Reg $plan 'HKCU' 'Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchHistory' 1 ($Name + ' search history off')
    Assert-Reg $plan 'HKCU' 'Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1 ($Name + ' search suggestions off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\FindMyDevice' 'AllowFindMyDevice' 0 ($Name + ' find my device off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization' 0 ($Name + ' input personalization off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessTasks' 2 ($Name + ' tasks access denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessSystemAIModels' 2 ($Name + ' text and image generation denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsActivateWithVoice' 2 ($Name + ' voice activation denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsActivateWithVoiceAboveLock' 2 ($Name + ' voice activation above lock denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessGraphicsCaptureWithoutBorder' 2 ($Name + ' screenshot border stays on')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\systemAIModels' 'Value' 'Deny' ($Name + ' system AI models denied (machine)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\systemAIModels' 'Value' 'Deny' ($Name + ' system AI models denied (user)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\generativeAI' 'Value' 'Deny' ($Name + ' generative AI denied (user)')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userDataTasks' 'Value' 'Deny' ($Name + ' tasks capability denied (machine)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userDataTasks' 'Value' 'Deny' ($Name + ' tasks capability denied (user)')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0 ($Name + ' Recall off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1 ($Name + ' Recall snapshots off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0 ($Name + ' delivery optimization')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 0 ($Name + ' Edge startup boost')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Edge' 'ConfigureDoNotTrack' 1 ($Name + ' Edge Do Not Track')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Edge' 'DiagnosticData' 0 ($Name + ' Edge diagnostics off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 1 ($Name + ' OneDrive policy')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0 ($Name + ' Widgets off policy')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\System' 'DisableAutomaticRestartSignOn' 1 ($Name + ' no automatic sign-in after restart')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoAdminLogon' '0' ($Name + ' auto-logon disabled after first logon')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed' 1 ($Name + ' local activity feed kept for clipboard')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' 0 ($Name + ' activity publishing off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\System' 'UploadUserActivities' 0 ($Name + ' activity upload off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0 ($Name + ' tailored experiences off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAccepted' 0 ($Name + ' online speech off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Input\TIPC' 'Enabled' 0 ($Name + ' typing insights off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0 ($Name + ' feedback frequency off')
    Assert-Reg $plan 'HKLM' 'SYSTEM\CurrentControlSet\Control\Session Manager' 'DisableWpbtExecution' 1 ($Name + ' WPBT off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\Device Metadata' 'PreventDeviceMetadataFromNetwork' 1 ($Name + ' device companion apps off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 1 ($Name + ' taskbar End Task')

    # Location and app permissions.
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Deny' ($Name + ' location denied (machine)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Deny' ($Name + ' location denied (user)')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}' 'SensorPermissionState' 0 ($Name + ' location sensor off')
    Assert-Reg $plan 'HKLM' 'SYSTEM\Maps' 'AutoUpdateEnabled' 0 ($Name + ' maps auto-update off')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\phoneCall' 'Value' 'Deny' ($Name + ' phone calls denied')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appointments' 'Value' 'Deny' ($Name + ' calendar denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\chat' 'Value' 'Deny' ($Name + ' messaging denied')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\radios' 'Value' 'Deny' ($Name + ' radios denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\appDiagnostics' 'Value' 'Deny' ($Name + ' app diagnostics denied')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener' 'Value' 'Deny' ($Name + ' notification access denied')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userAccountInformation' 'Value' 'Deny' ($Name + ' account info denied')
    foreach ($deniedCapability in @('webcam', 'documentsLibrary', 'picturesLibrary', 'videosLibrary', 'musicLibrary', 'broadFileSystemAccess', 'bluetoothSync')) {
        Assert-Reg $plan 'HKLM' ('SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\' + $deniedCapability) 'Value' 'Deny' ($Name + ' capability denied (machine): ' + $deniedCapability)
        Assert-Reg $plan 'HKCU' ('Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\' + $deniedCapability) 'Value' 'Deny' ($Name + ' capability denied (user): ' + $deniedCapability)
    }
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged' 'Value' 'Deny' ($Name + ' camera denied for desktop apps (machine)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged' 'Value' 'Deny' ($Name + ' camera denied for desktop apps (user)')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone' 'Value' $null ($Name + ' microphone not denied (machine)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone' 'Value' $null ($Name + ' microphone not denied (user)')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged' 'Value' $null ($Name + ' desktop apps microphone not denied (machine)')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged' 'Value' $null ($Name + ' desktop apps microphone not denied (user)')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessMicrophone' $null ($Name + ' no policy blocks microphone')

    # Start menu, visuals, gaming and hardware-specific values.
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' $null ($Name + ' system-managed TaskbarDa not planned')
    Assert-Equal @($plan.OptionRegistry | Where-Object { $_.Name -eq 'TaskbarDa' }).Count 0 ($Name + ' options leave the protected TaskbarDa alone')
    Assert-Equal @($plan.OptionRegistry | Where-Object { $_.Key -like 'opt|win|taskbarWidgets|*' -and $_.Name -eq 'AllowNewsAndInterests' -and $_.Value -eq 0 }).Count 1 ($Name + ' Widgets off by default')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1 ($Name + ' Game Mode on')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\GameBar' 'ShowStartupPanel' 0 ($Name + ' Game Bar startup tips off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 0 ($Name + ' controller button does not open Game Bar')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec' 0 ($Name + ' startup delay')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' $ExpectFx ($Name + ' visual FX')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' $ExpectTransparency ($Name + ' transparency')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' $ExpectTaskbar ($Name + ' taskbar animations')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'IconsOnly' $ExpectIconsOnly ($Name + ' thumbnails setting')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 0 ($Name + ' listview shadow off')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 0 ($Name + ' Aero Peek off')
    Assert-Reg $plan 'HKCU' 'Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' ($Name + ' window animations off')
    Assert-Reg $plan 'HKCU' 'Control Panel\Desktop' 'DragFullWindows' '0' ($Name + ' drag contents off')
    Assert-Reg $plan 'HKCU' 'Control Panel\Desktop' 'MenuShowDelay' $ExpectMenuDelay ($Name + ' menu delay')
    Assert-Reg $plan 'HKCU' 'Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' $ExpectBackground ($Name + ' background apps')
    Assert-Reg $plan 'HKLM' 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' $ExpectHags ($Name + ' HAGS')
    Assert-Reg $plan 'HKLM' 'SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' $ExpectThrottle ($Name + ' power throttling')

    # Hibernation is turned off for desktops and VMs only.
    Assert-Reg $plan 'HKLM' 'SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HibernateEnabled' $(if ($ExpectHibernate) { 0 } else { $null }) ($Name + ' hibernate registry')
    Assert-Reg $plan 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings' 'ShowHibernateOption' $(if ($ExpectHibernate) { 0 } else { $null }) ($Name + ' hibernate menu')
    $commands = @($plan.Commands | Where-Object { $null -ne $_ })
    Assert-Equal $commands.Count $(if ($ExpectHibernate) { 24 } else { 23 }) ($Name + ' command count')
    if ($ExpectHibernate) {
        Assert-Equal $commands[0].Program 'powercfg.exe' ($Name + ' hibernate command program')
        Assert-Equal (@($commands[0].Arguments) -join ' ') '/hibernate off' ($Name + ' hibernate command arguments')
        Assert-Equal $plan.Counts.CommandsPlanned 24 ($Name + ' commands planned')
    }
    Assert-Equal @($plan.Services | Where-Object { $_.Name -eq 'Spooler' -and $_.Level -eq 'Feature' }).Count 1 ($Name + ' plan shows the level of a tweak')
    Assert-Reg $plan 'HKCU' 'Control Panel\Keyboard' 'KeyboardDelay' '0' ($Name + ' keyboard delay short')
    Assert-Reg $plan 'HKCU' 'Control Panel\Keyboard' 'KeyboardSpeed' '31' ($Name + ' keyboard repeat fast')
    Assert-Equal @($commands | Where-Object { ($_.Program + ' ' + (@($_.Arguments) -join ' ')) -eq 'fsutil.exe behavior set disablelastaccess 1' }).Count 1 ($Name + ' file access time command')
    Assert-Equal $plan.Counts.CommandsFailed 0 ($Name + ' no command failures in dry run')

    # Services.
    $hasSysMain = @($plan.Services | Where-Object { $_.Name -eq 'SysMain' }).Count -gt 0
    Assert-Equal $hasSysMain $ExpectSysMain ($Name + ' SysMain plan')
    $serviceNames = @($plan.Services | ForEach-Object { $_.Name })
    Assert-Equal @($serviceNames).Count (23 + $(if ($ExpectSysMain) { 1 } else { 0 })) ($Name + ' service plan count')
    foreach ($requiredService in @('DiagTrack', 'dmwappushservice', 'MapsBroker', 'lfsvc', 'RetailDemo', 'Fax', 'Spooler', 'PrintNotify', 'WMPNetworkSvc', 'RemoteRegistry', 'RemoteAccess', 'WerSvc', 'AJRouter', 'TrkWks', 'PushToInstall', 'WalletService', 'CscService', 'workfolderssvc')) {
        Assert-Equal ($serviceNames -contains $requiredService) $true ($Name + ' service included: ' + $requiredService)
    }
    foreach ($keptService in @('wuauserv', 'WinDefend', 'MpsSvc', 'WSearch', 'BFE', 'Dnscache', 'Dhcp', 'Audiosrv', 'bthserv', 'SharedAccess', 'StorSvc', 'icssvc', 'wlansvc', 'LanmanWorkstation', 'XblAuthManager', 'XblGameSave', 'XboxGipSvc', 'XboxNetApiSvc')) {
        Assert-Equal ($serviceNames -contains $keptService) $false ($Name + ' protected service not in plan: ' + $keptService)
    }

    # Counts, tasks, apps and logs.
    if ($ExpectRegistryCount -gt 0) {
        Assert-Equal $plan.Counts.RegistryPlanned $ExpectRegistryCount ($Name + ' registry plan count')
    }
    Assert-Equal $plan.Counts.TasksPlanned 31 ($Name + ' task plan count')
    Assert-Equal $plan.Counts.RegistryFailed 0 ($Name + ' no registry failures in dry run')
    Assert-Equal ($plan.Counts.RegistryApplied -eq $plan.Counts.RegistryPlanned) $true ($Name + ' all registry entries planned')
    Assert-Equal $plan.Counts.AppListEntries 64 ($Name + ' app list count')
    $appNames = @($plan.AppList)
    Assert-Equal ($appNames -contains 'Microsoft.Copilot') $true ($Name + ' removes Copilot')
    Assert-Equal ($appNames -contains 'Microsoft.OneDriveSync') $true ($Name + ' removes OneDrive Sync')
    Assert-Equal ($appNames -contains 'Clipchamp.Clipchamp') $true ($Name + ' removes Clipchamp')
    Assert-Equal ($appNames -contains 'Microsoft.WidgetsPlatformRuntime') $true ($Name + ' removes Widgets platform')
    Assert-Equal ($appNames -contains 'MicrosoftWindows.Client.WebExperience') $true ($Name + ' removes Widgets web experience')
    foreach ($removedApp in @('Microsoft.Windows.Photos', 'Microsoft.OneDrive.Photos', 'Microsoft.WindowsCamera', 'Microsoft.ZuneMusic', 'Microsoft.WindowsCalculator', 'Microsoft.WindowsAlarms', 'Microsoft.WindowsNotepad', 'Microsoft.ScreenSketch', 'Microsoft.WindowsTerminal', '5319275A.WhatsAppDesktop', 'AdobeSystemsIncorporated.AdobePhotoshopExpress', '7EE7776C.LinkedInforWindows')) {
        Assert-Equal ($appNames -contains $removedApp) $true ($Name + ' removes app: ' + $removedApp)
    }
    foreach ($keptApp in @('Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp', 'Microsoft.Paint', 'Microsoft.SecHealthUI', 'Microsoft.XboxIdentityProvider', 'Microsoft.DesktopAppInstaller')) {
        Assert-Equal ($appNames -contains $keptApp) $false ($Name + ' keeps app: ' + $keptApp)
    }
    Assert-Equal (@($appNames | Sort-Object -Unique).Count) $appNames.Count ($Name + ' app list has no duplicates')
}

function Invoke-DisabledTweaksTest {
    $caseRoot = Join-Path $testRoot 'disabled-tweaks'
    if (Test-Path -LiteralPath $caseRoot) { Remove-Item -LiteralPath $caseRoot -Recurse -Force }
    $copyRoot = Join-Path $caseRoot 'RaspberryX'
    New-Item -ItemType Directory -Force -Path $caseRoot | Out-Null
    Copy-Item -LiteralPath $payloadDir -Destination $copyRoot -Recurse -Force
    foreach ($runtimeDir in @('Config', 'Logs', 'dryrun-output')) {
        $runtime = Join-Path $copyRoot $runtimeDir
        if (Test-Path -LiteralPath $runtime) { Remove-Item -LiteralPath $runtime -Recurse -Force }
    }
    $fixturePath = Join-Path $caseRoot 'hardware.json'
    (New-HardwareFixture -Name 'disabled_tweaks' -Ram 16 -Logical 8 -Hags $true) | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $fixturePath -Encoding UTF8
    $tweakerCopy = Join-Path $copyRoot 'Tweaker.ps1'
    $baseDir = Join-Path $caseRoot 'base'
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -DryRun -NonInteractive -SimulateHardwareJson $fixturePath -LogRoot $baseDir 2>&1
    Assert-Equal $LASTEXITCODE 0 'disabled tweaks base dry run exit code'
    $basePlanPath = Join-Path $baseDir 'plan.json'
    Assert-Equal (Test-Path -LiteralPath $basePlanPath) $true 'disabled tweaks base plan file exists'
    if (-not (Test-Path -LiteralPath $basePlanPath)) { return }
    $basePlan = Get-Content -LiteralPath $basePlanPath -Raw | ConvertFrom-Json
    $taskKey = [string]$basePlan.Tasks[0].Key
    $commandKey = [string]$basePlan.Commands[0].Key
    $registryKey = 'reg|HKLM|SOFTWARE\Policies\Microsoft\Windows\DataCollection|AllowTelemetry|'
    Assert-Equal (@($basePlan.Registry | Where-Object { $_.Key -eq $registryKey }).Count) 1 'disabled tweaks: registry key exists in base plan'
    $disabledKeys = @($registryKey, 'svc|Spooler', $taskKey, $commandKey, 'app|Microsoft.Copilot')
    $optionsPath = Join-Path $caseRoot 'options.json'
    @{ removeEdge = $false; disabled = $disabledKeys } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $optionsPath -Encoding UTF8
    $caseDir = Join-Path $caseRoot 'run'
    $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -DryRun -NonInteractive -SimulateHardwareJson $fixturePath -LogRoot $caseDir -OptionsFile $optionsPath 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Child output for disabled_tweaks:' -ForegroundColor Yellow
        $output | ForEach-Object { Write-Host $_ }
    }
    Assert-Equal $LASTEXITCODE 0 'disabled tweaks dry run exit code'
    $planPath = Join-Path $caseDir 'plan.json'
    Assert-Equal (Test-Path -LiteralPath $planPath) $true 'disabled tweaks plan file exists'
    if (-not (Test-Path -LiteralPath $planPath)) { return }
    $plan = Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json
    Assert-Equal $plan.PowerPlan 'Raspberry X Ultimate' 'disabled tweaks: power plan label unchanged'
    Assert-Equal $plan.EdgeRemovalPlanned $false 'disabled tweaks: removeEdge=false skips Edge'
    Assert-Equal $plan.RemoveEdgeOption $false 'disabled tweaks: removeEdge option stored'
    Assert-Equal $plan.Counts.RegistryPlanned 249 'disabled tweaks: registry count reduced by one'
    Assert-Equal (@($plan.Registry | Where-Object { $_.Key -eq $registryKey }).Count) 0 'disabled tweaks: registry entry removed'
    Assert-Equal $plan.Counts.ServicesPlanned 22 'disabled tweaks: service count reduced by one'
    Assert-Equal (@($plan.Services | Where-Object { $_.Name -eq 'Spooler' }).Count) 0 'disabled tweaks: Spooler removed'
    Assert-Equal ($plan.Services -contains 'SysMain') $false 'disabled tweaks: High profile has no SysMain'
    Assert-Equal $plan.Counts.TasksPlanned 30 'disabled tweaks: task count reduced by one'
    Assert-Equal (@($plan.Tasks | Where-Object { $_.Key -eq $taskKey }).Count) 0 'disabled tweaks: task removed'
    Assert-Equal $plan.Counts.CommandsPlanned 23 'disabled tweaks: hibernate command removed'
    Assert-Equal $plan.Counts.AppListEntries 65 'disabled tweaks: app count reduced by one'
    Assert-Equal (@($plan.AppList | Where-Object { $_ -eq 'Microsoft.Copilot' }).Count) 0 'disabled tweaks: Copilot kept'
    Assert-Equal @($plan.AppCatalog).Count 66 'disabled tweaks: app catalog stays full'
    Assert-Equal $plan.Counts.DisabledTweaks 5 'disabled tweaks: applied count'
    Assert-Equal @($plan.DisabledApplied).Count 5 'disabled tweaks: applied key list'
    foreach ($key in $disabledKeys) {
        Assert-Equal (@($plan.DisabledApplied | Where-Object { $_ -eq $key }).Count) 1 ('disabled tweaks: applied ' + $key)
    }
    $logText = (@(Get-ChildItem -LiteralPath $caseDir -Filter 'tweaker-*.log' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw })) -join "`n"
    Assert-Equal ($logText -like '*Microsoft Edge removal is disabled in options*') $true 'disabled tweaks: Edge skip logged'
    Assert-Equal ($logText.Contains('[DRY-RUN] EDGE remove Microsoft Edge')) $false 'disabled tweaks: no Edge removal line'
}

function Invoke-WindowsOptionsTest {
    $caseRoot = Join-Path $testRoot 'windows-options'
    if (Test-Path -LiteralPath $caseRoot) { Remove-Item -LiteralPath $caseRoot -Recurse -Force }
    $copyRoot = Join-Path $caseRoot 'RaspberryX'
    New-Item -ItemType Directory -Force -Path $caseRoot | Out-Null
    Copy-Item -LiteralPath $payloadDir -Destination $copyRoot -Recurse -Force
    foreach ($runtimeDir in @('Config', 'Logs')) {
        $runtime = Join-Path $copyRoot $runtimeDir
        if (Test-Path -LiteralPath $runtime) { Remove-Item -LiteralPath $runtime -Recurse -Force }
    }
    $fixturePath = Join-Path $caseRoot 'hardware.json'
    (New-HardwareFixture -Name 'windows_options' -Ram 16 -Logical 8 -Hags $true) | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $fixturePath -Encoding UTF8
    $tweakerCopy = Join-Path $copyRoot 'Tweaker.ps1'

    $optionsPath = Join-Path $caseRoot 'options.json'
    @{
        removeEdge = $true
        disabled   = @()
        windows    = @{
            'win|background'       = 'black'
            'win|showDesktopIcons' = $true
            'win|darkMode'         = $false
            'win|gameMode'         = $false
            'win|animations'       = $true
            'win|taskbarSearch'    = $false
            'win|fileExtensions'   = $false
            'win|taskbarAlignment' = $false
            'win|autoplay'         = $true
            'win|notifications'    = $false
            'win|mouseAcceleration' = $true
            'win|backgroundBad'    = 'ignored'
        }
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $optionsPath -Encoding UTF8
    $caseDir = Join-Path $caseRoot 'run'
    $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -DryRun -NonInteractive -Profile High -SimulateHardwareJson $fixturePath -LogRoot $caseDir -OptionsFile $optionsPath 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Child output for windows_options:' -ForegroundColor Yellow
        $output | ForEach-Object { Write-Host $_ }
    }
    Assert-Equal $LASTEXITCODE 0 'Windows options dry run exit code'
    $planPath = Join-Path $caseDir 'plan.json'
    Assert-Equal (Test-Path -LiteralPath $planPath) $true 'Windows options plan file exists'
    if (Test-Path -LiteralPath $planPath) {
        $plan = Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json
        Assert-Equal $plan.WallpaperMode 'black' 'Windows options: black background mode'
        Assert-Equal $plan.Counts.RegistryPlanned 250 'Windows options: overlay does not remove baseline registry entries'
        Assert-Equal @($plan.WindowsOptions).Count 273 'Windows options: count unchanged by overrides'
        $byKey = @{}
        foreach ($option in @($plan.WindowsOptions)) { $byKey[[string]$option.Key] = $option }
        Assert-Equal $byKey['win|background'].Value 'black' 'Windows options: background value saved'
        Assert-Equal $byKey['win|showDesktopIcons'].Value $true 'Windows options: desktop icons on'
        Assert-Equal $byKey['win|darkMode'].Value $false 'Windows options: dark mode off'
        Assert-Equal $byKey['win|gameMode'].Value $false 'Windows options: Game Mode off'
        Assert-Equal $byKey['win|animations'].Value $true 'Windows options: animations on'
        Assert-Equal $byKey['win|taskbarSearch'].Value $false 'Windows options: taskbar search off'
        Assert-Equal $byKey['win|fileExtensions'].Value $false 'Windows options: file extensions hidden'
        Assert-Equal $byKey['win|taskbarAlignment'].Value $false 'Windows options: taskbar left alignment saved'
        Assert-Equal $byKey['win|autoplay'].Value $true 'Windows options: AutoPlay on saved'
        Assert-Equal $byKey['win|notifications'].Value $false 'Windows options: notification banners off saved'
        Assert-Equal $byKey['win|mouseAcceleration'].Value $true 'Windows options: mouse acceleration on saved'
        Assert-Equal $byKey['win|transparency'].Value $false 'Windows options: unchanged option keeps default'
        Assert-Equal (@($plan.WindowsOptions | Where-Object { $_.Key -eq 'win|background' }).Count) 1 'Windows options: background option present once'
        $optMap = @{}
        foreach ($entry in @($plan.OptionRegistry)) { $optMap[[string]$entry.Key] = $entry }
        Assert-Equal $optMap['opt|win|showDesktopIcons|HKCU|Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced|HideIcons'].Value 0 'Windows options: desktop icons registry on value'
        Assert-Equal $optMap['opt|win|darkMode|HKCU|Software\Microsoft\Windows\CurrentVersion\Themes\Personalize|AppsUseLightTheme'].Value 1 'Windows options: light theme registry value'
        Assert-Equal $optMap['opt|win|darkMode|HKCU|Software\Microsoft\Windows\CurrentVersion\Themes\Personalize|SystemUsesLightTheme'].Value 1 'Windows options: light system theme registry value'
        Assert-Equal $optMap['opt|win|gameMode|HKCU|Software\Microsoft\GameBar|AutoGameModeEnabled'].Value 0 'Windows options: Game Mode registry off value'
        Assert-Equal $optMap['opt|win|gameMode|HKCU|Software\Microsoft\GameBar|AllowAutoGameMode'].Value 0 'Windows options: Game Mode allow registry off value'
        Assert-Equal $optMap['opt|win|animations|HKCU|Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects|VisualFXSetting'].Value 1 'Windows options: animations registry on value'
        Assert-Equal $optMap['opt|win|animations|HKCU|Control Panel\Desktop\WindowMetrics|MinAnimate'].Value '1' 'Windows options: animations MinAnimate string value'
        Assert-Equal $optMap['opt|win|animations|HKCU|Control Panel\Desktop\WindowMetrics|MinAnimate'].Type 'String' 'Windows options: animations MinAnimate string type'
        Assert-Equal $optMap['opt|win|taskbarSearch|HKCU|Software\Microsoft\Windows\CurrentVersion\Search|SearchboxTaskbarMode'].Value 0 'Windows options: taskbar search registry off value'
        Assert-Equal $optMap['opt|win|fileExtensions|HKCU|Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced|HideFileExt'].Value 1 'Windows options: file extensions registry off value'
        Assert-Equal $optMap['opt|win|taskbarAlignment|HKCU|Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced|TaskbarAl'].Value 0 'Windows options: taskbar left registry value'
        Assert-Equal $optMap['opt|win|autoplay|HKCU|Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers|DisableAutoplay'].Value 0 'Windows options: AutoPlay on registry value'
        Assert-Equal $optMap['opt|win|notifications|HKCU|Software\Microsoft\Windows\CurrentVersion\PushNotifications|ToastEnabled'].Value 0 'Windows options: notification ToastEnabled off value'
        Assert-Equal $optMap['opt|win|notifications|HKCU|Software\Microsoft\Windows\CurrentVersion\Notifications\Settings|NOC_GLOBAL_SETTING_TOASTS_ENABLED'].Value 0 'Windows options: notification center banners off value'
        Assert-Equal $optMap['opt|win|mouseAcceleration|HKCU|Control Panel\Mouse|MouseSpeed'].Value '1' 'Windows options: mouse acceleration speed string value'
        Assert-Equal $optMap['opt|win|mouseAcceleration|HKCU|Control Panel\Mouse|MouseSpeed'].Type 'String' 'Windows options: mouse acceleration speed string type'
        Assert-Equal $optMap['opt|win|mouseAcceleration|HKCU|Control Panel\Mouse|MouseThreshold1'].Value '6' 'Windows options: mouse acceleration threshold 1 value'
        Assert-Equal $optMap['opt|win|mouseAcceleration|HKCU|Control Panel\Mouse|MouseThreshold2'].Value '10' 'Windows options: mouse acceleration threshold 2 value'
        Assert-Equal @($plan.OptionRegistry | Where-Object { $_.Key -notmatch '^opt\|' }).Count 0 'Windows options: option registry keys use opt prefix'
        Assert-Equal @($plan.OptionRegistry | Where-Object { $_.Scope -notin @('HKLM', 'HKCU') }).Count 0 'Windows options: option registry scopes valid'
        Assert-Equal @($plan.OptionRegistry | Where-Object { $_.Type -notin @('DWord', 'String') }).Count 0 'Windows options: option registry types valid'
        $logText = (@(Get-ChildItem -LiteralPath $caseDir -Filter 'tweaker-*.log' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw })) -join "`n"
        Assert-Equal ($logText.Contains('[DRY-RUN] WALLPAPER set a plain black background')) $true 'Windows options: black background logged'
        Assert-Equal ($logText.Contains('[DRY-RUN] OPTION REG HKCU:\Software\Microsoft\GameBar :: AutoGameModeEnabled = 0')) $true 'Windows options: Game Mode registry log line'
        Assert-Equal ($logText.Contains('[DRY-RUN] VISUAL EFFECTS on')) $true 'Windows options: all visual effects follow the animations option'
        Assert-Equal ($logText.Contains('Windows options planned: 87; failed: 0')) $true 'Windows options: planned count logged'
    }

    $badPath = Join-Path $caseRoot 'options-bad.json'
    @{ removeEdge = $true; disabled = @(); windows = @{ 'win|background' = 'not-a-choice' } } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $badPath -Encoding UTF8
    $badDir = Join-Path $caseRoot 'run-bad'
    $outputBad = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -DryRun -NonInteractive -Profile High -SimulateHardwareJson $fixturePath -LogRoot $badDir -OptionsFile $badPath 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Child output for windows_options_bad:' -ForegroundColor Yellow
        $outputBad | ForEach-Object { Write-Host $_ }
    }
    Assert-Equal $LASTEXITCODE 0 'Windows options fallback dry run exit code'
    $badPlanPath = Join-Path $badDir 'plan.json'
    Assert-Equal (Test-Path -LiteralPath $badPlanPath) $true 'Windows options fallback plan file exists'
    if (Test-Path -LiteralPath $badPlanPath) {
        $badPlan = Get-Content -LiteralPath $badPlanPath -Raw | ConvertFrom-Json
        Assert-Equal $badPlan.WallpaperMode 'raspberry' 'Windows options: invalid background choice falls back to Raspberry X wallpaper'
        Assert-Equal @($badPlan.WindowsOptions | Where-Object { $_.Key -eq 'win|gameMode' -and $_.Value -eq $true }).Count 1 'Windows options: other options keep defaults'
    }

    $keepPath = Join-Path $caseRoot 'options-keep.json'
    @{ removeEdge = $true; disabled = @(); windows = @{ 'win|background' = 'keep' } } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $keepPath -Encoding UTF8
    $keepDir = Join-Path $caseRoot 'run-keep'
    $outputKeep = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -DryRun -NonInteractive -Profile High -SimulateHardwareJson $fixturePath -LogRoot $keepDir -OptionsFile $keepPath 2>&1
    Assert-Equal $LASTEXITCODE 0 'Windows options keep wallpaper dry run exit code'
    $keepPlanPath = Join-Path $keepDir 'plan.json'
    if (Test-Path -LiteralPath $keepPlanPath) {
        $keepPlan = Get-Content -LiteralPath $keepPlanPath -Raw | ConvertFrom-Json
        Assert-Equal $keepPlan.WallpaperMode 'keep' 'Windows options: keep background mode'
        $keepLog = (@(Get-ChildItem -LiteralPath $keepDir -Filter 'tweaker-*.log' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw })) -join "`n"
        Assert-Equal ($keepLog.Contains('[DRY-RUN] WALLPAPER keep the current wallpaper (Windows option)')) $true 'Windows options: keep wallpaper logged'
    }
    # Single settings from the app: only the listed options are planned.
    $applyPath = Join-Path $caseRoot 'options-apply.json'
    @{ removeEdge = $true; disabled = @(); windows = @{ 'win|darkMode' = $false; 'win|gameMode' = $false }; apply = @('win|darkMode') } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $applyPath -Encoding UTF8
    $applyDir = Join-Path $caseRoot 'run-apply'
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -ApplyOptions -DryRun -NonInteractive -LogRoot $applyDir -OptionsFile $applyPath 2>&1
    Assert-Equal $LASTEXITCODE 0 'apply options dry run exit code'
    $applyResultPath = Join-Path $applyDir 'options-result.json'
    Assert-Equal (Test-Path -LiteralPath $applyResultPath) $true 'apply options result exists'
    if (Test-Path -LiteralPath $applyResultPath) {
        $applyResult = Get-Content -LiteralPath $applyResultPath -Raw | ConvertFrom-Json
        Assert-Equal (@($applyResult.OptionRegistry).Count -ge 2) $true 'apply options: dark mode values are planned'
        Assert-Equal @($applyResult.OptionRegistry | Where-Object { $_.Key -notlike 'opt|win|darkMode|*' }).Count 0 'apply options: no other option is touched'
    }
    Assert-Equal (Test-Path -LiteralPath (Join-Path $applyDir 'plan.json')) $false 'apply options never builds a full profile plan'

    # The helper of the app: several requests in one process, with the same answers as -ApplyOptions.
    $serverDir = Join-Path $caseRoot 'run-server'
    foreach ($n in 1, 2) { New-Item -ItemType Directory -Force -Path (Join-Path $serverDir ('r' + $n)) | Out-Null }
    Copy-Item -LiteralPath $applyPath -Destination (Join-Path $serverDir 'r1\options.json')
    @{ windows = @{ 'win|taskbarWidgets' = $true }; apply = @('win|taskbarWidgets') } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $serverDir 'r2\options.json') -Encoding UTF8
    $answers = @('apply r1', 'apply r2', 'apply ..\r1' | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -OptionsServer -DryRun -LogRoot $serverDir -ConfigRoot $serverDir | Where-Object { $_ -like 'RX:*' })
    Assert-Equal (@($answers | Where-Object { $_ -eq 'RX:ok' }).Count) 2 'options server answers every request'
    Assert-Equal ($answers -contains 'RX:error Unknown request.') $true 'options server refuses other folders'
    $first = Get-Content -LiteralPath (Join-Path $serverDir 'r1\options-result.json') -Raw | ConvertFrom-Json
    Assert-Equal (@($first.OptionRegistry | ForEach-Object Key) -join ',') (@($applyResult.OptionRegistry | ForEach-Object Key) -join ',') 'options server plans the same as -ApplyOptions'
    $second = Get-Content -LiteralPath (Join-Path $serverDir 'r2\options-result.json') -Raw | ConvertFrom-Json
    Assert-Equal (@($second.OptionRegistry).Count -eq 1 -and $second.OptionRegistry[0].Action -eq 'Remove' -and $second.OptionRegistry[0].Name -eq 'AllowNewsAndInterests') $true 'options server keeps nothing of the last request, Widgets on removes the policy'

    # New entry kinds: one part of a text value, and back to the Windows default.
    $kindsPath = Join-Path $caseRoot 'options-kinds.json'
    @{ removeEdge = $true; disabled = @(); windows = @{ 'win|windowedGames' = $true; 'win|classicMenu' = $false; 'win|driverUpdates' = $true }; apply = @('win|windowedGames', 'win|classicMenu', 'win|driverUpdates') } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $kindsPath -Encoding UTF8
    $kindsDir = Join-Path $caseRoot 'run-kinds'
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -ApplyOptions -DryRun -NonInteractive -LogRoot $kindsDir -OptionsFile $kindsPath 2>&1
    Assert-Equal $LASTEXITCODE 0 'option kinds dry run exit code'
    $kinds = @((Get-Content -LiteralPath (Join-Path $kindsDir 'options-result.json') -Raw | ConvertFrom-Json).OptionRegistry)
    Assert-Equal @($kinds | Where-Object { $_.Action -eq 'Set' -and $_.Part -eq 'SwapEffectUpgradeEnable' -and $_.Value -eq '1' }).Count 1 'option kinds: part of a text value'
    Assert-Equal @($kinds | Where-Object { $_.Action -eq 'RemoveKey' -and $_.Path -like 'Software\Classes\CLSID\{*}' }).Count 2 'option kinds: classic menu keys are removed when off'
    Assert-Equal @($kinds | Where-Object { $_.Action -eq 'Remove' -and $_.Name -eq 'ExcludeWUDriversInQualityUpdate' }).Count 1 'option kinds: value goes back to the Windows default'

    # A Raspberry X power plan can be installed without a profile.
    foreach ($planKey in @('Low', 'Balanced', 'High')) {
        $powerDir = Join-Path $caseRoot ('run-power-' + $planKey)
        $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -InstallPowerPlan $planKey -DryRun -NonInteractive -LogRoot $powerDir 2>&1
        Assert-Equal $LASTEXITCODE 0 ('install power plan dry run exit code: ' + $planKey)
        $power = Get-Content -LiteralPath (Join-Path $powerDir 'power-result.json') -Raw | ConvertFrom-Json
        Assert-Equal ($power.Ok -and $power.DryRun) $true ('install power plan is planned: ' + $planKey)
        Assert-Equal $power.Name @{ Low = 'Raspberry X Low'; Balanced = 'Raspberry X Balanced'; High = 'Raspberry X Ultimate' }[$planKey] ('install power plan name: ' + $planKey)
        Assert-Equal (Test-Path -LiteralPath (Join-Path $powerDir 'plan.json')) $false ('install power plan applies no profile: ' + $planKey)
    }

    # The report reads the PC and changes nothing.
    $reportDir = Join-Path $caseRoot 'run-report'
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tweakerCopy -OptionsReport -NonInteractive -LogRoot $reportDir 2>&1
    Assert-Equal $LASTEXITCODE 0 'options report exit code'
    $reportPath = Join-Path $reportDir 'options-report.json'
    Assert-Equal (Test-Path -LiteralPath $reportPath) $true 'options report exists'
    if (Test-Path -LiteralPath $reportPath) {
        $report = Get-Content -LiteralPath $reportPath -Raw | ConvertFrom-Json
        $reportOptions = if ($report.PSObject.Properties['WindowsOptions']) { @($report.WindowsOptions) } else { @($report) }
        Assert-Equal $reportOptions.Count 273 'options report lists every option'
        Assert-Equal @($reportOptions | Where-Object { $_.Kind -eq 'Toggle' -and $_.Current -isnot [bool] }).Count 0 'options report: toggles have a live value'
        Assert-Equal @($reportOptions | Where-Object { $null -eq $_.Default -or ($_.Kind -eq 'Toggle' -and $_.Default -isnot [bool]) }).Count 0 'options report: every option has a Raspberry X value for Apply'
    }
}

function Invoke-TweakCheckTest {
    # The check after a Windows update: reads this PC, the repair runs only as a dry run.
    $dir = Join-Path $testRoot 'tweak-check'
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $common = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $tweaker, '-NonInteractive', '-LogRoot', $dir, '-ConfigRoot', $dir)
    $optionsPath = Join-Path $dir 'options.json'
    @{ disabled = @('svc|DiagTrack'); windows = @{ 'win|windowsUpdates' = 'off' } } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $optionsPath -Encoding UTF8
    $null = & powershell.exe @common -CheckTweaks -Profile High -OptionsFile $optionsPath 2>&1
    Assert-Equal $LASTEXITCODE 0 'tweak check exit code'
    $changed = @((Get-Content -LiteralPath (Join-Path $dir 'tweak-check.json') -Raw | ConvertFrom-Json).Changed)
    Assert-Equal @($changed | Where-Object { -not $_.Key -or -not $_.Title -or @('setting', 'service', 'task') -notcontains $_.Kind }).Count 0 'tweak check: every entry has a key, a title and a kind'
    Assert-Equal @($changed | Group-Object Key | Where-Object { $_.Count -gt 1 }).Count 0 'tweak check: every tweak is listed once'
    Assert-Equal @($changed | Where-Object { $_.Key -eq 'svc|DiagTrack' }).Count 0 'tweak check: a tweak that is turned off is not listed'
    Assert-Equal @($changed | Where-Object { $_.Key -like 'opt|win|defender|*' }).Count 0 'tweak check: Defender is left to the user'
    $updates = @($changed | Where-Object { $_.Key -like 'opt|win|windowsUpdates|*' })
    Assert-Equal ($updates.Count -gt 0 -and @($updates | Where-Object { -not $_.Warning }).Count -eq 0) $true 'tweak check: a less safe choice carries its warning'

    $keys = @('svc|lfsvc', 'reg|HKLM|SOFTWARE\Policies\Microsoft\Windows\DataCollection|AllowTelemetry|', 'made|up')
    @{ apply = $keys } | ConvertTo-Json | Set-Content -LiteralPath $optionsPath -Encoding UTF8
    $null = & powershell.exe @common -RepairTweaks -DryRun -Profile High -OptionsFile $optionsPath 2>&1
    Assert-Equal $LASTEXITCODE 0 'tweak repair exit code'
    $repair = Get-Content -LiteralPath (Join-Path $dir 'tweak-repair.json') -Raw | ConvertFrom-Json
    Assert-Equal $repair.Planned 2 'tweak repair: only the chosen tweaks are set'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $dir 'plan.json')) $false 'tweak repair applies no profile'
    $ErrorActionPreference = 'Continue'
    $null = & powershell.exe @common -CheckTweaks 2>&1
    Assert-Equal ($LASTEXITCODE -ne 0) $true 'tweak check needs a profile'
}

function Invoke-CustomPowerPlanTest {
    $caseRoot = Join-Path $testRoot 'custom-power-plan'
    if (Test-Path -LiteralPath $caseRoot) { Remove-Item -LiteralPath $caseRoot -Recurse -Force }
    $copyRoot = Join-Path $caseRoot 'RaspberryX'
    New-Item -ItemType Directory -Force -Path $caseRoot | Out-Null
    Copy-Item -LiteralPath $payloadDir -Destination $copyRoot -Recurse -Force
    $planConfig = Join-Path $copyRoot 'Tweaks\Overall\power-plan.txt'
    Set-Content -LiteralPath $planConfig -Value @('# test custom plan', '', 'My Custom Plan') -Encoding ASCII
    $fixturePath = Join-Path $caseRoot 'hardware.json'
    (New-HardwareFixture -Name 'custom_power_plan' -Ram 16 -Logical 8 -Hags $true) | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $fixturePath -Encoding UTF8
    $caseDir = Join-Path $caseRoot 'run'
    $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $copyRoot 'Tweaker.ps1') -DryRun -NonInteractive -SimulateHardwareJson $fixturePath -LogRoot $caseDir 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Child output for custom_power_plan:' -ForegroundColor Yellow
        $output | ForEach-Object { Write-Host $_ }
    }
    Assert-Equal $LASTEXITCODE 0 'custom power plan dry run exit code'
    $planPath = Join-Path $caseDir 'plan.json'
    Assert-Equal (Test-Path -LiteralPath $planPath) $true 'custom power plan plan file exists'
    if (Test-Path -LiteralPath $planPath) {
        $plan = Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json
        Assert-Equal $plan.PowerPlan 'Custom plan: My Custom Plan (fallback: Raspberry X Ultimate)' 'custom power plan label'
        $logText = (@(Get-ChildItem -LiteralPath $caseDir -Filter 'tweaker-*.log' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw })) -join "`n"
        Assert-Equal ($logText -like '*POWERCFG custom plan -> My Custom Plan*') $true 'custom power plan logged in dry run'
    }
}

# 1. Static checks: required files exist and removed preview files stay gone.
$requiredFiles = @(
    $tweaker,
    $appExe,
    $cleanupPs1,
    (Join-Path $payloadDir 'FirstLogonSetup.cmd'),
    (Join-Path $payloadDir 'raspberry-x-wallpaper.png'),
    (Join-Path $payloadDir 'raspberry-x-user.png'),
    (Join-Path $payloadDir 'raspberry-x-logo-transparent.png'),
    (Join-Path $payloadDir 'RaspberryX-Info.txt'),
    (Join-Path $payloadDir 'updates.json'),
    (Join-Path $tweaksDir 'README.md'),
    (Join-Path $overallDir 'README.md'),
    (Join-Path $overallDir 'Baseline.psd1'),
    (Join-Path $overallDir 'remove-apps.txt'),
    (Join-Path $overallDir 'power-plan.txt'),
    (Join-Path $overallDir 'RaspberryX-Plans.psd1'),
    (Join-Path $overallDir 'RaspberryX-Low.pow'),
    (Join-Path $overallDir 'RaspberryX-Balanced.pow'),
    (Join-Path $overallDir 'RaspberryX-Ultimate.pow'),
    (Join-Path $overallDir 'WindowsOptions.psd1'),
    (Join-Path $overallDir 'WindowsOptions-Desktop.psd1'),
    (Join-Path $overallDir 'WindowsOptions-System.psd1'),
    (Join-Path $overallDir 'WindowsOptions-Extras.psd1'),
    (Join-Path $overallDir 'WindowsOptions-Security.psd1'),
    (Join-Path $payloadDir 'Iso\IsoBuilder.ps1'),
    (Join-Path $payloadDir 'Iso\UsbWriter.ps1'),
    (Join-Path $payloadDir 'Iso\COPYING.GPLv3.txt'),
    (Join-Path $overallDir 'WindowsOptions-Advanced.psd1'),
    (Join-Path $overallDir 'WindowsOptions-Performance.psd1'),
    (Join-Path $overallDir 'WindowsOptions-Network.psd1'),
    (Join-Path $overallDir 'WindowsOptions-Programs.psd1'),
    (Join-Path $tweaksDir 'Low-End\Profile.psd1'),
    (Join-Path $tweaksDir 'Mid-End\Profile.psd1'),
    (Join-Path $tweaksDir 'High-End\Profile.psd1'),
    (Join-Path $root 'app\package.json'),
    (Join-Path $root 'app\src\App.tsx'),
    (Join-Path $root 'app\src\styles.css'),
    (Join-Path $root 'app\src-tauri\Cargo.toml'),
    (Join-Path $root 'app\src-tauri\tauri.conf.json'),
    (Join-Path $root 'app\src-tauri\src\lib.rs'),
    (Join-Path $root 'app\src-tauri\src\main.rs'),
    (Join-Path $root 'app\src-tauri\src\taskbar.rs'),
    (Join-Path $root 'app\src-tauri\src\tray.rs'),
    (Join-Path $root 'app\src-tauri\src\gadgets.rs'),
    (Join-Path $root 'app\src\terms.txt'),
    (Join-Path $root 'app\bar.html'),
    (Join-Path $root 'README.md'),
    (Join-Path $root 'tools\Export-RaspberryXPowerPlans.ps1')
)
foreach ($file in $requiredFiles) {
    if (-not (Test-Path -LiteralPath $file)) { Assert-Equal $true $false ('file exists: ' + $file) }
}
foreach ($removedFile in @(
        (Join-Path $payloadDir 'Preview.cmd'),
        (Join-Path $root 'payload\desktop\Raspberry X Preview.cmd'),
        (Join-Path $payloadDir 'FirstLaunch.cmd'),
        (Join-Path $root 'payload\desktop\Raspberry X Tweaker.cmd'),
        (Join-Path $root 'payload\desktop'),
        (Join-Path $overallDir 'RaspberryX-Performance.psd1'),
        (Join-Path $overallDir 'RaspberryX-Performance.pow'),
        (Join-Path $root 'tools\Export-RaspberryXPowerPlan.ps1'),
        (Join-Path $root 'Preview-RaspberryX-Menu.cmd'),
        (Join-Path $payloadDir 'dryrun-output')
    )) {
    Assert-Equal (Test-Path -LiteralPath $removedFile) $false ('removed old file absent: ' + (Split-Path -Leaf $removedFile))
}

foreach ($scriptFile in @($tweaker, (Join-Path $root 'Build.ps1'), (Join-Path $root 'tools\Export-RaspberryXPowerPlans.ps1'), $cleanupPs1)) {
    if (Test-Path -LiteralPath $scriptFile) {
        $tokens = $null
        $parseErrors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($scriptFile, [ref]$tokens, [ref]$parseErrors)
        Assert-Equal $parseErrors.Count 0 ((Split-Path -Leaf $scriptFile) + ' has no PowerShell syntax errors')
    }
}

$namedFiles = @($tweaker, $cleanupPs1, (Join-Path $payloadDir 'FirstLogonSetup.cmd'), $answer, (Join-Path $payloadDir 'RaspberryX-Info.txt'), (Join-Path $root 'Build.ps1'), (Join-Path $overallDir 'Baseline.psd1'), (Join-Path $overallDir 'remove-apps.txt'), (Join-Path $overallDir 'power-plan.txt'), (Join-Path $overallDir 'RaspberryX-Plans.psd1'), (Join-Path $tweaksDir 'README.md'), (Join-Path $overallDir 'README.md'), (Join-Path $root 'README.md'), (Join-Path $root 'AGENTS.md'))
foreach ($namedFile in $namedFiles) {
    if (Test-Path -LiteralPath $namedFile) {
        $namedText = Get-Content -LiteralPath $namedFile -Raw
        Assert-Equal ($namedText -match 'Nebula') $false ('old product name removed from ' + (Split-Path -Leaf $namedFile))
    }
}
$previewFreeFiles = @($tweaker, $cleanupPs1, (Join-Path $payloadDir 'FirstLogonSetup.cmd'), $answer)
foreach ($previewFreeFile in $previewFreeFiles) {
    if (Test-Path -LiteralPath $previewFreeFile) {
        # Windows has a namespace with this word. It has nothing to do with the old preview app.
        $previewFreeText = (Get-Content -LiteralPath $previewFreeFile -Raw).Replace('Windows.ApplicationModel.Store.Preview', '')
        Assert-Equal ($previewFreeText -match 'Preview') $false ('separate preview app removed from ' + (Split-Path -Leaf $previewFreeFile))
    }
}
$infoFilePath = Join-Path $payloadDir 'RaspberryX-Info.txt'
if (Test-Path -LiteralPath $infoFilePath) {
    $infoFileText = Get-Content -LiteralPath $infoFilePath -Raw
    Assert-Equal ($infoFileText -notmatch 'Preview\.cmd|Preview-RaspberryX-Menu|Raspberry X Preview') $true 'old preview launchers removed from RaspberryX-Info.txt'
}
$removedLauncherRefFiles = @((Join-Path $root 'README.md'), (Join-Path $root 'AGENTS.md'), (Join-Path $tweaksDir 'README.md'), (Join-Path $overallDir 'README.md'))
foreach ($docFile in $removedLauncherRefFiles) {
    if (Test-Path -LiteralPath $docFile) {
        $docText = Get-Content -LiteralPath $docFile -Raw
        Assert-Equal ($docText -notmatch 'Preview\.cmd|Preview-RaspberryX-Menu|Raspberry X Preview') $true ('docs do not point to removed preview launchers: ' + (Split-Path -Leaf $docFile))
    }
}

$buildPath = Join-Path $root 'Build.ps1'
if (Test-Path -LiteralPath $buildPath) {
    $buildText = Get-Content -LiteralPath $buildPath -Raw
    Assert-Equal ($buildText -like '*Raspberry X Preview*') $false 'Build.ps1 does not stage the removed preview launcher'
    Assert-Equal ($buildText -like '*payloadDesktopPreview*') $false 'Build.ps1 has no preview launcher variable'
    Assert-Equal ($buildText -like '*RaspberryX-Performance*') $false 'Build.ps1 has no old single-plan references'
    Assert-Equal ($buildText -like '*FirstLaunch.cmd*') $false 'Build.ps1 does not stage the removed CMD launcher'
    Assert-Equal ($buildText -like '*RaspberryX.exe*') $true 'Build.ps1 checks the Raspberry X app'
    Assert-Equal ($buildText -like '*FirstLogonCleanup.ps1*') $true 'Build.ps1 checks the first-logon cleanup script'
    Assert-Equal ($buildText -like '*RaspberryX-Low.pow*') $true 'Build.ps1 checks the Low plan'
    Assert-Equal ($buildText -like '*RaspberryX-Balanced.pow*') $true 'Build.ps1 checks the Balanced plan'
    Assert-Equal ($buildText -like '*RaspberryX-Ultimate.pow*') $true 'Build.ps1 checks the Ultimate plan'
    Assert-Equal ($buildText -like '*WindowsOptions.psd1*') $true 'Build.ps1 checks the Windows options data file'
    Assert-Equal ($buildText -like '*updates.json*') $true 'Build.ps1 checks the app update settings file'
}
if (Test-Path -LiteralPath $tweaker) {
    $tweakerText = Get-Content -LiteralPath $tweaker -Raw
    Assert-Equal ($tweakerText -like '*function Show-RaspberryXLogo*') $true 'tweaker renders Raspberry X console logo'
    Assert-Equal ($tweakerText -like '*Import-RaspberryPowerPlan*') $true 'tweaker imports the profile Raspberry X plan'
    Assert-Equal ($tweakerText -like '*New-RaspberryPowerPlan*') $true 'tweaker has a plan rebuild fallback'
    Assert-Equal ($tweakerText -like '*Get-RaspberryPowerPlansDefinition*') $true 'tweaker reads the three plan definitions'
    Assert-Equal ($tweakerText.Contains('[switch]$UnattendedApply')) $true 'tweaker has an unattended apply mode for the app'
    Assert-Equal ($tweakerText -like '*function Invoke-EdgeRemoval*') $true 'tweaker removes Microsoft Edge when options allow it'
    Assert-Equal ($tweakerText -match '(?s)Get-Process -Name ''msedge'' [^\n]*Stop-Process[^\n]*\r?\n[^\n]*Start-Sleep[^\n]*\r?\n\s+Invoke-EdgeUninstallers') $true 'Edge is closed first'
    Assert-Equal ($tweakerText -match '(?s)foreach \(\$setup in @\(Get-EdgeInstallerPaths\)\).*?finally \{\s+if \(\$madeMarker\) \{ Remove-Item') $true 'every Edge version folder is uninstalled and the marker file is removed again'
    Assert-Equal ($tweakerText -match '(?s)\$signature\.Status -ne ''Valid''.*?Start-Process -FilePath \$file') $true 'only signed Microsoft uninstallers of Copilot and OneDrive are started'
    Assert-Equal ($tweakerText -match 'if \(\$script:AppList -contains ''Microsoft\.OneDriveSync''\) \{\s+if \(\$BeforeFirstSignIn\) \{ Remove-OneDriveFromNewAccounts \}\s+Remove-OneDriveLeftovers\s+\}') $true 'OneDrive stays when the user keeps it'
    Assert-Equal ($tweakerText -match '(?s)-Name ''AllowUninstall'' -Value.*?finally \{.*?foreach \(\$key in \$madeValues\) \{ Remove-ItemProperty[^\r\n]*\s+foreach \(\$key in \$madeKeys\) \{ Remove-Item ') $true 'Edge may be removed in the EU too, and the switch for it is taken away again'
    Assert-Equal ($tweakerText -match 'Set-LocalUser|Rename-LocalUser') $false 'no apply changes the account name'
    Assert-Equal ($tweakerText -match '-Name ''msedgewebview2|msedge\*') $false 'WebView2 is never closed'
    Assert-Equal ($tweakerText -like '*function Clear-StartPinnedApps*') $true 'tweaker clears Start pinned apps after apply'
    Assert-Equal ($tweakerText -like '*start2.bin*') $true 'tweaker deletes the Start pin database'
    Assert-Equal ($tweakerText -like '*PolicyManager\current\device\Start*') $true 'tweaker writes the Windows 11 Start pin policy'
    Assert-Equal ($tweakerText -like '*function Set-RaspberryXWallpaper*') $true 'tweaker applies the wallpaper after profile confirm'
    Assert-Equal ($tweakerText -like '*function Get-WindowsOptionsDefinition*') $true 'tweaker reads the Windows options file'
    Assert-Equal ($tweakerText -like '*function Build-WindowsOptionsPlan*') $true 'tweaker builds the Windows options plan'
    Assert-Equal ($tweakerText -like '*function Invoke-OptionRegistryPlan*') $true 'tweaker applies the Windows option registry after baseline'
    Assert-Equal ($tweakerText -like '*WindowsOptions.psd1*') $true 'tweaker names the Windows options data file'
    Assert-Equal ($tweakerText -like '*WindowsOptionPlan*') $true 'tweaker stores the Windows option plan'
    Assert-Equal ($tweakerText -like '*WallpaperMode*') $true 'tweaker stores the wallpaper mode'
    Assert-Equal ($tweakerText -like '*plain black background*') $true 'tweaker supports a plain black background'
    Assert-Equal ($tweakerText -like '*keep the current wallpaper*') $true 'tweaker supports keeping the current wallpaper'
    Assert-Equal ($tweakerText -like '*WebView2 stays installed*') $true 'Edge removal keeps WebView2'
    Assert-Equal ($tweakerText -like '*Read-ProfileChoice*') $true 'tweaker keeps the Y/N profile confirmation for console runs'
    Assert-Equal ($tweakerText -match 'RaspberryX-Performance\.psd1') $false 'old single plan definition not referenced'
    Assert-Equal ($tweakerText -match 'RaspberryPerformancePlan') $false 'old performance plan function names removed'
    Assert-Equal ($tweakerText -match 'Read-PreviewChoice') $false 'preview choice code removed'
    Assert-Equal ($tweakerText -like '*[switch]$Preview*') $false 'preview switch removed'
}
if (Test-Path -LiteralPath $cleanupPs1) {
    $cleanupText = Get-Content -LiteralPath $cleanupPs1 -Raw
    # The first sign-in only adds the app and makes the taskbar clean. Everything else waits for Apply.
    foreach ($other in @('Remove-Item', 'Taskband', 'ConfigureStartPins', 'HideRecommendedSection', 'start2.bin', 'Microsoft Edge', 'CloudContent', 'ContentDeliveryManager', 'Windows Search', 'Remove-Appx')) {
        Assert-Equal ($cleanupText.Contains($other)) $false ('first sign-in changes nothing else: ' + $other)
    }
    Assert-Equal @([regex]::Matches($cleanupText, '-Name (\w+)') | ForEach-Object { $_.Groups[1].Value } | Where-Object { @('StartLayoutFile', 'LockedStartLayout', 'explorer') -notcontains $_ }).Count 0 'first sign-in writes only the values of the pin'
    Assert-Equal ($tweakerText.Contains('"applyOnce":true')) $true 'own Start pins are not removed again at every sign-in'
    Assert-Equal ($cleanupText -like '*Raspberry X Manager.lnk*') $true 'first-logon cleanup adds the Start menu shortcut'
    Assert-Equal ($cleanupText.Contains('Desktop\Raspberry X Manager.lnk')) $true 'first-logon cleanup adds the desktop shortcut'
    Assert-Equal ($cleanupText -match '(?s)LockedStartLayout -Value 1.*?4\. Restart Explorer.*?LockedStartLayout -Value 0') $true 'first-logon cleanup pins the app and unlocks the taskbar after Explorer has read the pin'
    Assert-Equal ($cleanupText.Contains('--register-launch-task')) $true 'first-logon cleanup makes the start task'
    Assert-Equal ($cleanupText -match '(?s)InputMethodTips -contains \$keyboard.*InputMethodTips\.Clear\(\).*InputMethodTips\.Add\(\$keyboard\).*Copy-UserInternationalSettingsToSystem') $true 'only the keyboard chosen for the ISO stays'
    $layoutMatch = [regex]::Match($cleanupText, '(?s)<\?xml.*?</LayoutModificationTemplate>')
    $layoutPins = @(([xml]$layoutMatch.Value).GetElementsByTagName('taskbar:DesktopApp'))
    Assert-Equal $layoutPins.Count 2 'taskbar layout has two pins'
    Assert-Equal $layoutPins[0].DesktopApplicationID 'Microsoft.Windows.Explorer' 'the first taskbar pin is File Explorer'
    Assert-Equal ($layoutPins[1].DesktopApplicationLinkPath -like '*\Start Menu\Programs\Raspberry X Manager.lnk') $true 'taskbar pin is Raspberry X Manager'
    Assert-Equal ($cleanupText -like '*--first-run*') $true 'first-logon cleanup shortcut opens the setup app'
    Assert-Equal ($cleanupText -like '*Get-Process -Name explorer*') $true 'first-logon cleanup restarts Explorer'
    Assert-Equal ($cleanupText -like "*Start-Process -FilePath 'explorer.exe'*") $true 'first-logon cleanup starts Explorer again'
    Assert-Equal ($cleanupText -match 'Remove-Item.*WebView2') $false 'first-logon cleanup never touches WebView2'
    Assert-Equal ($cleanupText -match 'FirstLaunch\.cmd') $false 'first-logon cleanup has no CMD launcher reference'
}
if (Test-Path -LiteralPath $appExe) {
    $exeBytes = [System.IO.File]::ReadAllBytes($appExe)
    Assert-Equal ([System.Text.Encoding]::ASCII.GetString($exeBytes, 0, 2)) 'MZ' 'RaspberryX.exe is a Windows executable'
    Assert-Equal ($exeBytes.Length -gt 500000) $true 'RaspberryX.exe has real content'
    $exeTime = (Get-Item -LiteralPath $appExe).LastWriteTimeUtc
    # The mock is not part of the exe, every other source file is.
    $freshFiles = @(Get-ChildItem -LiteralPath (Join-Path $root 'app\src'), (Join-Path $root 'app\src-tauri\src') -Recurse -File | Where-Object { $_.Name -notlike 'mock*' } | ForEach-Object { $_.FullName })
    $freshFiles += (Join-Path $root 'app\dist\index.html'), (Join-Path $root 'app\src-tauri\tauri.conf.json'), (Join-Path $root 'app\src-tauri\Cargo.toml')
    $freshFiles += (Join-Path $root 'app\dist\bar.html')
    # The custom taskbar and the widgets are off, so their program is not shipped.
    Assert-Equal (Test-Path -LiteralPath $taskbarExe) $false 'RaspberryX-Taskbar.exe is not in the payload'
    Assert-Equal ((Get-Content -LiteralPath (Join-Path $payloadDir 'Iso\IsoBuilder.ps1') -Raw) -match 'RaspberryX-Taskbar') $false 'the ISO builder does not copy RaspberryX-Taskbar.exe'
    foreach ($freshFile in $freshFiles) {
        if (Test-Path -LiteralPath $freshFile) {
            Assert-Equal ($exeTime -ge (Get-Item -LiteralPath $freshFile).LastWriteTimeUtc) $true ('RaspberryX.exe is newer than ' + (Split-Path -Leaf $freshFile))
        }
    }
    $distAssets = Join-Path $root 'app\dist\assets'
    if (Test-Path -LiteralPath $distAssets) {
        $bundleText = (@(Get-ChildItem -LiteralPath $distAssets -Filter '*.js' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw })) -join "`n"
        Assert-Equal ($bundleText -match 'Test CPU') $false 'production bundle does not contain the browser mock plan'
        Assert-Equal ($bundleText -match 'browserrefresh') $true 'browser menu and reload keys are turned off in the app'
        Assert-Equal ($bundleText -like '*preview:mock*') $false 'production bundle has no mock preview instructions'
    }
    $mainRsPath = Join-Path $root 'app\src-tauri\src\lib.rs'
    if (Test-Path -LiteralPath $mainRsPath) {
        $mainRsText = Get-Content -LiteralPath $mainRsPath -Raw
        Assert-Equal ($mainRsText -like '*"elevated": is_admin()*') $true 'app reports the real elevation state'
        Assert-Equal ($mainRsText -like '*Administrator rights are required*') $true 'app blocks apply without administrator rights'
        Assert-Equal ($mainRsText -like '*remove_file(&result_path)*') $true 'app clears stale result.json before apply'
        Assert-Equal ($mainRsText -like '*not a real apply result*') $true 'app validates the apply result profile and dry-run flag'
        Assert-Equal ($mainRsText -like '*"--preview"*') $true 'app supports --preview safe preview mode'
        Assert-Equal ($mainRsText -like '*Preview mode: Apply is turned off*') $false 'preview mode no longer blocks apply'
        Assert-Equal ($mainRsText -like '*preview_plan_for*') $true 'preview mode uses simulated hardware dry runs'
        Assert-Equal ($mainRsText -like '*PREVIEW_APPLIED*') $true 'preview mode keeps the applied profile in memory'
        Assert-Equal ($mainRsText -like '*PREVIEW_ACTIVE_POWER*') $true 'preview mode keeps the active power plan in memory'
        Assert-Equal ($mainRsText -like '*Simulate a complete apply in memory only*') $true 'preview apply is simulated in memory'
        Assert-Equal ($mainRsText -like '*"elevated": true*') $true 'preview state looks like a normal elevated app'
        Assert-Equal ($mainRsText -like '*"DryRun".to_string(), json!(false)*') $true 'preview apply looks like a real apply result'
        Assert-Equal ($mainRsText -like '*"windows": Value::Object(windows)*') $true 'app passes Windows option values to the tweaker'
        Assert-Equal ($mainRsText -like '*fn set_active_power_plan(guid: String)*') $true 'app can switch the active power plan'
        Assert-Equal ($mainRsText -like '*fn check_update(force: Option<bool>, wait: Option<u32>)*') $true 'app checks GitHub releases for updates'
        Assert-Equal ($mainRsText.Contains('if result["ok"] == json!(true) {') -and $mainRsText.Contains('check_update_patient(&root, force, wait)')) $true 'a failed update check is asked again and never kept'
        Assert-Equal ($mainRsText -like '*api.github.com/repos*') $true 'update check reads the GitHub releases API'
        Assert-Equal ($mainRsText -like '*fn open_link(link: String)*') $true 'app opens Discord and GitHub release links'
        Assert-Equal ($mainRsText.Contains('const WEBSITE_URL: &str = "https://raspberryx.net";')) $true 'the RX logo opens the website'
        Assert-Equal ($mainRsText -like '*fn open_data_folder()*') $true 'app opens the data folder'
        Assert-Equal ($mainRsText -like '*fn get_boot()*') $true 'app opens before the tweaker has run'
        Assert-Equal ($mainRsText -like '*"-ApplyOptions"*') $true 'single settings are applied through the tweaker'
        Assert-Equal ($mainRsText -like '*fn set_focus_mode(*') $true 'setup can cover the screen'
        Assert-Equal ($mainRsText -like '*if on && !preview_mode()*') $true 'preview mode never hides the taskbar of the host'
        $shellRs = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\shell.rs') -Raw
        Assert-Equal ($shellRs -like '*fn close_first_start_menu()*press_escape()*' -and $mainRsText -match 'if first_setup && !preview_mode\(\) \{\s+setuplock::lock\(\);\s+shell::close_first_start_menu\(\)') $true 'the Start menu that Windows opens at the first sign-in does not cover the setup'
        $lockRs = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\setuplock.rs') -Raw
        Assert-Equal ($lockRs -like '*!preview_mode() && rx_os() && saved_setup(&app_root()).profile.is_none()*') $true 'only the unfinished setup of Raspberry X OS is locked'
        Assert-Equal ($lockRs -like '*if !unfinished() || !is_admin()*') $true 'the lock never starts in preview or after the setup'
        Assert-Equal ($lockRs -like '*fn close_start() {*SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED | ES_SYSTEM_REQUIRED)*while is_locked()*') $true 'the screen stays on during the first setup'
        Assert-Equal ($lockRs -like '*UnhookWindowsHookEx(hook)*') $true 'the Windows key comes back after the setup'
        Assert-Equal ($mainRsText -like '*setuplock::unlock();*shell::restore_shell();*') $true 'leaving the setup unlocks the window'
        Assert-Equal ($mainRsText -match 'is_locked\(\) \{\s+setuplock::unlock\(\);\s+manager::forget_resume\(root\)') $true 'after apply the setup does not open again by itself'
        Assert-Equal ($mainRsText -like '*--restore-shell-after*') $true 'taskbar and desktop come back when the app crashes'
        Assert-Equal ($mainRsText -like '*fn windows_update_status(*') $true 'app reads the state of Windows Update'
        Assert-Equal ($mainRsText -like '*"previewMode": true*') $true 'app state reports preview mode'
        $updatesRs = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\updates.rs') -Raw
        $managerRs = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\manager.rs') -Raw
        Assert-Equal ($updatesRs.Contains('SHUTDOWN_RESTART | SHUTDOWN_INSTALL_UPDATES') -and $managerRs.Contains('updates::restart_windows(') -and [regex]::Matches($mainRsText, 'updates::restart_windows\(').Count -eq 2 -and -not $managerRs.Contains('"/r"')) $true 'a restart installs the waiting Windows updates'
        Assert-Equal ($updatesRs.Contains('"UpdateAndRestartDevice"') -and $updatesRs.Contains('updatework::commit()')) $true 'waiting updates are finished by the restart of Windows Update, with an own one after a minute'
        $apiTs = Get-Content -LiteralPath (Join-Path $root 'app\src\api.ts') -Raw
        Assert-Equal ($apiTs.Contains('if (inTauri) return saved<T>(command, args);') -and [regex]::Matches($apiTs, 'invoke[<(]').Count -eq 2 -and $mainRsText.Contains('errorlog::log_error,') -and $mainRsText.Contains('errorlog::note("crash"')) $true 'every error of the app goes into errors.log'
        Assert-Equal ($apiTs.Contains('.join("***")')) $true 'errors.log never holds a password'
        Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src\pages\updates.tsx') -Raw).Contains('now?.working')) $false 'the Updates page does not wait for a Windows that only says it works'
        $workRs = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\updatework.rs') -Raw
        Assert-Equal ($updatesRs -like '*StartScan(true)*' -and $workRs -like '*BeginDownload*' -and $workRs -like '*BeginInstall*') $true 'app searches, downloads and installs Windows updates without Settings'
        Assert-Equal ($workRs -like '*IsInstalled=0 and IsHidden=0 and BrowseOnly=0*') $true 'optional Windows updates are never installed by the app'
        Assert-Equal ($workRs -match 'if preview_mode\(\) \{\s+updates::opened_in_preview\(SEARCH_PAGE\);\s+return ok\(\);\s+\}\s+if !rx_os\(\)') $true 'updates are only installed on Raspberry X OS and never in preview'
        Assert-Equal ($lockRs -like '*THREAD_PRIORITY_TIME_CRITICAL*' -and $lockRs -like '*fresh.elapsed() >= HOOK_AGE*' -and $lockRs -like '*shell::close_start_menu()*') $true 'the Windows key stays locked on a busy PC'
        Assert-Equal ($updatesRs -like '*"reboot": restart && !busy*' -and $updatesRs -like '*"upToDate": settled && !busy && !restart*') $true 'a restart is asked for only when every update is ready'
        Assert-Equal ($updatesRs -like '*!restart && paused.is_none()*' -and $updatesRs -like '*PauseUpdatesExpiryTime*') $true 'paused updates never count as up to date'
        Assert-Equal ($mainRsText -like '*preview=simulated*') $true 'self-test checks preview apply simulation'
        Assert-Equal ($mainRsText -like '*Preview mode simulation wrote files*') $true 'self-test checks preview simulation writes no files'
        Assert-Equal ($mainRsText -like '*fs::create_dir_all(config_dir)*') $false 'dry-run helper does not create the Config folder'
    }
    $cargoTomlPath = Join-Path $root 'app\src-tauri\Cargo.toml'
    if (Test-Path -LiteralPath $cargoTomlPath) {
        $cargoTomlText = Get-Content -LiteralPath $cargoTomlPath -Raw
        Assert-Equal ($cargoTomlText.Contains('features = ["custom-protocol"]')) $true 'Tauri app embeds the frontend with the custom-protocol feature'
    }
    $tauriConfPath = Join-Path $root 'app\src-tauri\tauri.conf.json'
    if (Test-Path -LiteralPath $tauriConfPath) {
        $tauriConfText = Get-Content -LiteralPath $tauriConfPath -Raw
        Assert-Equal ($tauriConfText -like '*"title": "Raspberry X Manager"*') $true 'window title is Raspberry X Manager'
        Assert-Equal ($tauriConfText -notlike '*Raspberry X OS*') $true 'window config has no OS name'
        Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\lib.rs') -Raw) -match 'fit_screen\(&mut config\);\s+tauri::WebviewWindowBuilder::from_config') $true 'the window is never bigger than the free part of the screen'
    }
    $uiFiles = @(Get-ChildItem -LiteralPath (Join-Path $root 'app\src') -Recurse -File | Where-Object { $_.Extension -in @('.ts', '.tsx') -and $_.Name -notlike 'mock*' })
    Assert-Equal ($uiFiles.Count -ge 10) $true 'app UI source files found'
    $uiText = (@($uiFiles | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 })) -join "`n"
    foreach ($oldText in @('Raspberry X Settings', 'Preview mode', 'previewMode', 'windowsUpdateScan', 'windowsUpdateInstall', 'Skip updates', 'Go on without', 'Open in Settings', 'Open Windows Update')) {
        Assert-Equal ($uiText.Contains($oldText)) $false ('app UI does not contain: ' + $oldText)
    }
    foreach ($uiCheck in @(
            @('Welcome to', 'welcome screen'),
            @('Shut down or restart', 'setup has a power button'),
            @('openLink("files")', 'a network driver can be started without internet'),
            @('alt="Raspberry X Manager"', 'Raspberry X Manager logo'),
            @('Continue & apply', 'setup applies from the profile page'),
            @('at my own risk', 'setup asks to accept the terms'),
            @('changePart("updates", "resume", {})', 'paused updates go on without Settings'),
            @('run(setupRestart)', 'setup goes on after a restart'),
            @('saveSetupStep(step', 'setup goes on at the same step after a restart'),
            @('Connect to the internet', 'setup offers Wi-Fi when the PC is offline'),
            @('"Windows Security", "Apply"', 'setup has the Windows Security step before the tweaks'),
            @('disabled={!checked} onClick={onOff}', 'unreadable switches need the word of the user'),
            @('Turn your protection back on', 'users who keep Defender are reminded'),
            @('restartPc(true)', 'the app opens again after the setup, for the reminder'),
            @('if (read.upToDate)', 'setup waits until Windows is up to date'),
            @('Windows updates are paused', 'setup says when the updates are paused'),
            @('setupWatch()', 'setup opens again after a restart from Settings'),
            @('Turn off Tamper Protection', 'only the user turns off Tamper Protection'),
            @('Flash USB', 'the USB section is called Flash USB'),
            @('Erase this USB stick?', 'the user confirms that the stick is erased'),
            @('await applyProfile(profile, removeEdge, disabled, windows, afterUpdate)', 'setup applies the chosen options'),
            @('function Quick(', 'own quick settings'),
            @('function Notifications(', 'own notifications'),
            @('function BackgroundApps(', 'own background apps'),
            @('RaspberryX.Launcher', 'RX Launcher under Get apps'),
            @('Windows updates are off', 'the Updates page says when updates are off'),
            @('You turned Microsoft Defender off, but it is on', 'the app says when Defender came back'),
            @('Update first, so your ISO', 'the builder page asks for an update first'),
            @('Choose the ISO', 'picture guide for the Windows ISO'),
            @('Finish the update', 'new tweaks are applied after an update'),
            @('<OsLogo className="welcome-word" />', 'setup says Welcome to RX OS'),
            @('useState(state.rxOs && !state.setupDone', 'the welcome page opens only on Raspberry X OS'),
            @('!state.rxOs ? <Maker />', 'a normal Windows has only the start page with the two ways, without a sidebar'),
            @('<Maker embedded />', 'the build page of the full app is the same as the ISO maker'),
            @('state.copiedOs ? "locked" : "welcome"', 'a copied app folder opens a locked page, the ISO maker has no warning'),
            @('Raspberry X OS is always Pro', 'the ISO maker says that it is Windows 11 Pro'),
            @('How a reinstall works', 'the ISO maker opens with its own welcome page'),
            @('badge={!embedded && <span className="chip chip-ok">Recommended</span>}', 'the start page recommends the fresh install'),
            @('onClick={() => setView("here")}', 'the start page offers Install on this PC'),
            @('Removed apps stay removed.', 'Install on this PC says what can be undone'),
            @('Apps and settings you already have may stop working.', 'Install on this PC warns before it starts'),
            @('<AppCheck name="Microsoft Edge" checked={!own.removeEdge}', 'a tick keeps Edge, for the ISO and for this PC'),
            @('(tab === "apps" ? isOff(item) : !isOff(item))', 'a switch that is on keeps an app under Microsoft apps'),
            @('openLink("docs")', 'the documentation is on the start page'),
            @('games.webp', 'game artwork on the welcome screen'),
            @('setFocusMode(true)', 'setup covers the screen'),
            @('setFocusMode(false)', 'setup gives the desktop back'),
            @('class ErrorBoundary', 'a crash shows an error, not an empty window'),
            @('plan.Skipped', 'tweaks that are turned off stay in the list'),
            @('Changes already made to Windows stay', 'Tweaks page says that changes are not reverted'),
            @('function InfoModal', 'info popup'),
            @('registryDetail', 'registry tweak popup'),
            @('serviceDetail', 'service popup'),
            @('taskDetail', 'scheduled task popup'),
            @('commandDetail', 'command popup'),
            @('appDetail', 'app removal popup'),
            @('edgeDetail', 'Edge popup'),
            @('windowsOptionDetail', 'Windows option popup'),
            @('windowsUpdateStatus', 'state of Windows Update'),
            @('function RemoveUpdateCard(', 'updates are removed in the app'),
            @('windowsUpdateHistory', 'Windows Update history'),
            @('revertDisplayMode', 'display changes can go back'),
            @('setActivePowerPlan', 'power plan switch'),
            @('checkUpdate', 'app update check'),
            @('pickWallpaper', 'own wallpaper'),
            @('role="listbox"', 'own dropdown'),
            @('wifiConnect', 'Wi-Fi'),
            @('bluetoothPair', 'Bluetooth'),
            @('installApp', 'app installs'),
            @('cancelInstall', 'an install can be cancelled'),
            @('export function MenuView', 'own Start menu'),
            @('PROFILE_DETAILS', 'profile info')
        )) {
        Assert-Equal ($uiText.Contains($uiCheck[0])) $true ('app UI: ' + $uiCheck[1])
    }
    Assert-Equal ($uiText.Contains('Skip for now') -or $mainRsText.Contains('skip_setup')) $false 'the setup cannot be skipped'
    Assert-Equal ($uiText.Contains('restorePoint') -or $mainRsText.Contains('Checkpoint-Computer')) $false 'the setup of a fresh install makes no restore point'
    # "Install on this PC": the app on a Windows that was in use before (user decision).
    $ownText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\thispc.rs') -Raw
    $ownLaunch = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\launch.rs') -Raw
    $ownTweaker = Get-Content -LiteralPath $tweaker -Raw
    Assert-Equal ($ownText -match 'UnattendedApply|ApplyOptions|RemoveApps') $false 'Install on this PC runs no tweak itself, the setup does it after the click of the user'
    Assert-Equal ($ownText -match 'InstalledFromIso') $false 'Install on this PC never uses the mark of a fresh install'
    Assert-Equal ($ownText.Contains('std::fs::create_dir(target)') -and $ownText -match '(?s)fn fill\(.*?set_folder_rights\(\).*?read_dir\(target\).*?copy_app.*?set_mark\(true\)') $true 'Install on this PC copies the app only into a new, protected and empty folder'
    Assert-Equal ($ownText.Contains('Checkpoint-Computer') -and $ownText.IndexOf('restore_point()?;') -lt $ownText.IndexOf('std::fs::create_dir(target)')) $true 'the restore point comes before the first change'
    Assert-Equal ($ownText -match '(?s)fn fill\(.*?set_mark\(true\).*?stop_drivers\(options\)' -and $ownText.Contains('"ExcludeWUDriversInQualityUpdate", &1u32')) $true 'Install on this PC turns drivers from Windows Update off before the setup looks for updates'
    Assert-Equal ($ownText.Contains('else if !crate::launch::in_safe_place()')) $true 'Install on this PC copies only from a protected folder'
    Assert-Equal ($ownLaunch.Contains('"InstalledOnThisPc"') -and $ownTweaker.Contains('InstalledOnThisPc -eq 1 -and $mark.InstalledFromIso -ne 1')) $true 'app and tweaker look for the same mark of a tuned PC'
    Assert-Equal ($ownLaunch.Contains('crate::rx_os() && !is_own_pc() && !has_mark()')) $true 'a tuned PC never gets the mark of a fresh install'
    Assert-Equal ($lockRs.Contains('.profile.is_none() && !crate::own_pc()') -and $mainRsText.Contains('let first_setup = rx_os() && !own_pc()')) $true 'the setup never locks or covers a PC that was in use before'
    Assert-Equal ($uiText.Contains('if (afterUpdate || state.ownPc) return void windowReady();') -and $uiText.Contains('!afterUpdate && !state?.ownPc')) $true 'a tuned PC keeps its taskbar and restarts only after a click'
    Assert-Equal ($uiText.Contains('restore: true, launcher: true, browser: "", removeEdge: true, keep: KEPT_APPS, windows: {} }')) $true 'Install on this PC does everything the OS does unless the user keeps something'
    Assert-Equal ([regex]::Matches($uiText, '<SettingsChoices windows=').Count) 2 'the ISO steps and Install on this PC ask the same questions'
    Assert-Equal ([regex]::Matches($mainRsText, 'if !rx_os\(\) \{\s+return (Ok\(fail\(NOT_RX_OS\)\)|Err\(NOT_RX_OS)').Count) 3 'a normal Windows is never tuned: options, profiles and power plans'
    Assert-Equal ($tauriConfText -like '*"productName": "Raspberry X Manager"*') $true 'the program is called Raspberry X Manager'
    Assert-Equal ($uiText.Contains('export function TaskbarEditor')) $false 'custom taskbar editor removed from the app'
    Assert-Equal ($uiText.Contains('enableTaskbar')) $false 'custom taskbar cannot be turned on from the app'
    Assert-Equal ($uiText.Contains('enable_taskbar')) $false 'custom taskbar command is not called by the app'
    $termsText = Get-Content -LiteralPath (Join-Path $root 'app\src\terms.txt') -Raw
    Assert-Equal ($termsText.Contains('Limitation of Liability')) $true 'terms include a limitation of liability'
    Assert-Equal ($termsText.Contains('AS IS')) $true 'terms include the warranty disclaimer'
    Assert-Equal ($termsText.Contains('GNU General Public License') -and $termsText -notmatch 'may not: sell') $true 'the terms do not take back what the open source licence allows'
    Assert-Equal ($mainRsText.Contains('fn enable_taskbar')) $false 'custom taskbar command removed from the backend'
    Assert-Equal ($mainRsText.Contains('fn enable_desk')) $false 'desktop widgets cannot be turned on for now'
    Assert-Equal ($uiText -cmatch '<select[ >]') $false 'app UI has no native dropdown'
    Assert-Equal ($uiText.Contains('sidebar-status')) $false 'sidebar has no power plan box'
    $barText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\bar.rs') -Raw
    Assert-Equal ($barText -like '*--restore-taskbar-after*') $true 'Windows taskbar comes back when the Raspberry X taskbar crashes'
    Assert-Equal ($barText -like '*"lock" | "sleep" | "restart" | "shutdown" | "signout" if preview_mode()*') $true 'preview Start menu never turns the PC off'
    Assert-Equal ($barText -match 'WH_KEYBOARD') $false 'taskbar has no keyboard hook'
    Assert-Equal ($barText.Contains('closed_by_this_click')) $true 'a second click on a taskbar button closes its panel'
    Assert-Equal ($barText.Contains('let bar_on = false')) $true 'custom taskbar stays off'
    Assert-Equal ($barText.Contains('const WIDGETS: bool = false;') -and $mainRsText.Contains('bar::turn_off();')) $true 'desktop widgets stay off and an old copy is ended'
    $launchText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\launch.rs') -Raw
    Assert-Equal ($launchText.Contains('*S-1-5-32-545:(OI)(CI)RX') -and $launchText.Contains('/inheritance:r')) $true 'users can only read and run files in C:\RaspberryX'
    Assert-Equal ($launchText -match '(?s)pub fn register\(\).*?!safe_place\(&exe\).*?!protect_os_folder\(\).*?"/create"') $true 'the start task is only made for a protected folder'
    Assert-Equal ($launchText -match 'if at_sign_in \{.+\} else \{ "<Triggers />"') $true 'the start task starts by itself only when asked'
    Assert-Equal ($launchText.Contains('&sid, opens_at_sign_in())') -and $launchText -match 'fn opens_at_sign_in\(\) -> bool \{\s+crate::setuplock::unfinished\(\) \|\| crate::setuplock::comes_back\(\)\s+\}') $true 'only an unfinished setup starts at the sign-in'
    Assert-Equal ($launchText.Contains('<Priority>4</Priority>')) $true 'the start task runs with normal priority'
    Assert-Equal ($mainRsText -match 'let only = launch::only_window\(\);\s+if !in_setup && !only \{\s+return;' -and $mainRsText.IndexOf('launch::only_window()') -gt $mainRsText.IndexOf('relaunch_elevated(&args)) {')) $true 'the app opens only one window'
    Assert-Equal ($mainRsText -match 'launch::open_elevated\(&args\)\) \|\| relaunch_elevated\(&args\)') $true 'the app asks Windows for rights when the start task is missing'
    Assert-Equal ($mainRsText -match 'if \(rx_os\(\) && !from_task && launch::open_elevated' -and $launchText -match 'if !crate::rx_os\(\) \{\s+unregister\(\);') $true 'a normal Windows asks for administrator rights at every start'
    Assert-Equal ($barText -match 'ms-actioncenter|VK_LWIN') $false 'taskbar opens no Windows panels'
    $storeText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\store.rs') -Raw
    Assert-Equal ($storeText.Contains('"Mozilla.Firefox"') -and -not $storeText.Contains('Microsoft.Edge')) $true 'Get apps has Firefox and no Edge'
    Assert-Equal ($storeText -match 'is_admin\(\) && !AS_USER\.contains' -and $storeText -match '(?s)fn protected_winget.*?ProgramFiles.*?WindowsApps' -and $storeText -match '(?s)fn install_as_admin.*?protected_winget\(\)') $true 'apps install without a hidden question of Windows, and only winget from the protected folder gets administrator rights'
    Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src\setup.tsx') -Raw).Contains('Continue without it')) $true 'a slow browser install never blocks the setup'
    Assert-Equal ($storeText.Contains('O=NVIDIA Corporation(,|$)') -and $storeText.Contains('app_root().join("Download")')) $true 'NVIDIA App must be signed and is saved in the protected folder'
    Assert-Equal ($storeText.Contains('Official launcher from Raspberry X') -and $storeText.Contains('selfupdate::download_release')) $true 'RX Launcher download is checked before it runs'
    Assert-Equal ($uiText.Contains('<TermsLink />')) $true 'the start page has the terms'
    Assert-Equal ($mainRsText -like '*bar::restore_windows_taskbar()*') $true 'guard process restores the Windows taskbar'
    # One exe that opens without an installation (user decision).
    Assert-Equal ($tauriConfText -match '"active": false' -and $tauriConfText -notmatch 'nsis') $true 'no setup file is built'
    $singleText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\single-exe.nsi') -Raw
    Assert-Equal ($singleText.Contains('SilentInstall silent') -and $singleText -notmatch 'CreateShort|WriteUninstaller|WriteReg|MUI') $true 'the single exe installs nothing: no pages, shortcuts, uninstaller or registry values'
    Assert-Equal ($singleText.Contains('StrCpy $INSTDIR "$PROGRAMFILES64\RaspberryX-Manager-Temp"') -and $launchText.Contains('name == "RaspberryX-Manager-Temp"')) $true 'the single exe unpacks only into the protected folder that the app knows'
    Assert-Equal ($singleText -match '(?s)ExecWait ''"\$INSTDIR\\RaspberryX.exe" \$Params''.*Call CleanUp') $true 'the unpacked files are removed when the app closes'
    Assert-Equal ($singleText -match '(?s)Function UpdateRaspberryXOS.*?OS_FOLDER.*?--quit.*?RMDir /r "\$INSTDIR\\Tweaks".*?UNPACK.*?--register-launch-task') $true 'on Raspberry X OS the single exe updates C:\RaspberryX'
    Assert-Equal ($singleText.Contains('"InstalledOnThisPc"')) $true 'the single exe updates the app on a tuned PC too'
    Assert-Equal ($singleText -match '\$Replace == ""\s+\$\{AndIf\} \$\{FileExists\} "\$INSTDIR\\Update\\Ready.exe"') $true 'an update never starts itself again'
    Assert-Equal ($singleText -match 'File [^\r\n]*(Config|Logs|FirstLogon)') $false 'the single exe holds no settings and no first sign-in file next to the app'
    Assert-Equal ($singleText.IndexOf('\RaspberryX.exe"') -gt $singleText.IndexOf('File /r "${SOURCE}\Iso"')) $true 'an update writes the program last'
    Assert-Equal ($mainRsText -match 'is_locked\(\) \|\| \(manager::busy\(\)') $true 'the app does not close while it makes an ISO or a USB stick'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $root 'installer\RaspberryX-Manager.exe')) $true 'the single exe is built'
    # Every group of WindowsOptions.psd1 needs a page, otherwise its options cannot be found in the app.
    $sectionsText = Get-Content -LiteralPath (Join-Path $root 'app\src\sections.ts') -Raw -Encoding UTF8
    foreach ($group in @((Import-PowerShellDataFile -LiteralPath (Join-Path $overallDir 'WindowsOptions.psd1')).Groups)) {
        Assert-Equal ($sectionsText.Contains('group: "' + $group.Name + '"')) $true ('settings page exists for option group: ' + $group.Name)
    }
}
if (Test-Path -LiteralPath (Join-Path $payloadDir 'FirstLogonSetup.cmd')) {
    $setupCmdText = Get-Content -LiteralPath (Join-Path $payloadDir 'FirstLogonSetup.cmd') -Raw
    Assert-Equal ($setupCmdText -like '*if defined OURS net.exe user "%USERNAME%" ""*') $true 'first-logon setup removes the account password, only on a Windows from our ISO'
    Assert-Equal ($setupCmdText.IndexOf('set "OURS="') -gt 0 -and $setupCmdText.IndexOf('set "OURS="') -lt $setupCmdText.IndexOf('net.exe user')) $true 'first-logon setup checks the PC before it touches a password'
    Assert-Equal ($setupCmdText -like '*robocopy.exe "C:\RaspberryX\Files" "%USERPROFILE%\Desktop" /E /MOVE*' -and $setupCmdText.IndexOf('robocopy.exe') -gt $setupCmdText.IndexOf('--first-run')) $true 'own files go to the desktop, behind the open app'
    Assert-Equal ($setupCmdText -like '*AutoAdminLogon*') $true 'first-logon setup disables automatic sign-in'
    Assert-Equal ($setupCmdText -like '*AutoLogonCount*') $true 'first-logon setup removes the logon count'
    Assert-Equal ($setupCmdText -like '*DefaultPassword*') $true 'first-logon setup removes the saved password value'
    Assert-Equal ($setupCmdText -like '*firstlogon.log*') $true 'first-logon setup writes firstlogon.log'
    Assert-Equal ($setupCmdText.Contains('icacls.exe "C:\RaspberryX" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-5-32-545:(OI)(CI)RX"')) $true 'first-logon setup lets users only read and run C:\RaspberryX'
    Assert-Equal ($setupCmdText -like '*FirstLogonCleanup.ps1*') $true 'first-logon setup runs FirstLogonCleanup.ps1'
    $opensApp = $setupCmdText.IndexOf('start "" "C:\RaspberryX\RaspberryX.exe" --first-run')
    Assert-Equal ($opensApp -gt 0 -and [regex]::Matches($setupCmdText, 'RaspberryX\.exe" --first-run').Count -eq 1) $true 'first-logon setup opens the app once'
    Assert-Equal ($opensApp -gt $setupCmdText.LastIndexOf('icacls.exe') -and $opensApp -gt $setupCmdText.LastIndexOf('reg.exe')) $true 'the app opens after the folder rights and the sign-in settings'
    Assert-Equal ($opensApp -lt $setupCmdText.IndexOf('pnputil.exe') -and $opensApp -lt $setupCmdText.IndexOf('-File "C:\RaspberryX\FirstLogonCleanup.ps1"')) $true 'the app does not wait for drivers and the cleanup'
    Assert-Equal ($setupCmdText -like '*Control Panel*') $false 'first-logon setup keeps the Windows background'
    Assert-Equal ($setupCmdText -like '*raspberry-x-wallpaper*') $false 'the Raspberry X wallpaper comes with Apply'
}
if (Test-Path -LiteralPath (Join-Path $overallDir 'power-plan.txt')) {
    $activePlanLines = @(Get-Content -LiteralPath (Join-Path $overallDir 'power-plan.txt') | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') })
    Assert-Equal $activePlanLines.Count 0 'default power-plan.txt has no active custom plan'
}

# 2. Tweak data files.
$baseline = Import-PowerShellDataFile -LiteralPath (Join-Path $overallDir 'Baseline.psd1')
Assert-Equal $baseline.Name 'Overall baseline' 'baseline name'
Assert-Equal @($baseline.SafetyRules).Count 7 'baseline has safety rules'
Assert-Equal @($baseline.Registry).Count 250 'baseline registry value count'
Assert-Equal @($baseline.Registry | Where-Object { $_.Name -eq 'FontSmoothing' -and $_.Value -eq '0' }).Count 1 'smooth text is off by default (user decision)'
Assert-Equal @($baseline.Registry | Where-Object { $_.Name -eq 'SystemResponsiveness' -and $_.Value -eq 10 }).Count 1 'SystemResponsiveness is 10, because Windows treats lower values as 20'
Assert-Equal @($baseline.ServicesToDisable).Count 23 'baseline service count'
Assert-Equal @($baseline.TasksToDisable).Count 31 'baseline task count'
Assert-Equal @($baseline.TasksToDisable | Where-Object { -not $_.Reason }).Count 0 'every task says what it does'
$vaultFile = Join-Path $root 'vault\data\raspberry-x.json'
if (Test-Path -LiteralPath $vaultFile) {
    # Not part of the public source. Run tools\Build-Vault.ps1 when this fails.
    $vault = [IO.File]::ReadAllText($vaultFile) | ConvertFrom-Json
    Assert-Equal ((@($vault.tweaks | ForEach-Object { '{0}|{1}|{2}={3}' -f $_.scope, $_.path, $_.name, $_.value }) | Sort-Object) -join ';') ((@($baseline.Registry | ForEach-Object { '{0}|{1}|{2}={3}' -f $_.Scope, $_.Path, $_.Name, $_.Value }) | Sort-Object) -join ';') 'the vault has the same tweaks as the app'
    Assert-Equal (@($vault.services).Count, @($vault.tasks).Count, @($vault.commands).Count, @($vault.apps).Count -join ',') (@($baseline.ServicesToDisable).Count, @($baseline.TasksToDisable).Count, @($baseline.CommandsToRun).Count, 66 -join ',') 'the vault has every service, task, command and app'
}
# The website reads the docs and this JSON from GitHub. Run tools\Build-Docs.ps1 and tools\Build-Vault.ps1 when this fails.
$docsDir = Join-Path $root 'github\docs'
if (-not (Test-Path -LiteralPath $docsDir)) { $docsDir = Join-Path $root 'docs' }
$siteText = [IO.File]::ReadAllText((Join-Path $docsDir 'raspberry-x.json'))
$site = $siteText | ConvertFrom-Json
Assert-Equal $site.version ([IO.File]::ReadAllText((Join-Path $root 'app\src-tauri\tauri.conf.json')) | ConvertFrom-Json).version 'website data: version of the app'
Assert-Equal ((@($site.tweaks | ForEach-Object { $_; $_.also } | Where-Object { $_ } | ForEach-Object { '{0}|{1}|{2}={3}' -f $_.scope, $_.path, $_.name, $_.value }) | Sort-Object) -join ';') ((@($baseline.Registry | ForEach-Object { '{0}|{1}|{2}={3}' -f $_.Scope, $_.Path, $_.Name, $_.Value }) | Sort-Object) -join ';') 'website data: the same tweaks as the app'
$siteOptions = @(Get-ChildItem (Join-Path $overallDir 'WindowsOptions*.psd1') | ForEach-Object { (Import-PowerShellDataFile $_.FullName).Options } | Where-Object { $_ })
$siteApps = @(Get-Content -LiteralPath (Join-Path $overallDir 'remove-apps.txt') | Where-Object { $_.Trim() -and $_ -notmatch '^\s*#' })
# Values for all users and for the account are one tweak: 221 rows for 250 values.
$realCounts = [ordered]@{ tweaks = 221; commands = @($baseline.CommandsToRun).Count; services = @($baseline.ServicesToDisable).Count; tasks = @($baseline.TasksToDisable).Count
    apps = $siteApps.Count; appsRemovedByDefault = @($siteApps | Where-Object { $_.Trim() -notin 'Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp' }).Count; settings = $siteOptions.Count }
Assert-Equal (@($site.counts.PSObject.Properties.Name) -join ',') (@($realCounts.Keys) -join ',') 'website data: every count is checked'
foreach ($name in $realCounts.Keys) {
    Assert-Equal $site.counts.$name $realCounts[$name] ('website data: count of ' + $name)
    if ($name -ne 'appsRemovedByDefault') { Assert-Equal @($site.$name).Count $realCounts[$name] ('website data: list of ' + $name) }
}
Assert-Equal @($site.profiles).Count 3 'website data: three profiles'
if (Test-Path -LiteralPath $vaultFile) { Assert-Equal ([IO.File]::ReadAllText($vaultFile) -ceq $siteText) $true 'the vault and the public docs have the same JSON' }
# Links between the pages, and the headlines they point to, as GitHub names them.
function Get-Anchor([string]$Text) { ((($Text -replace '[*`]', '').Trim().ToLower() -replace '[^\p{L}\p{N} _-]', '') -replace ' ', '-') }
$docBroken = @()
$repoDir = Split-Path -Parent $docsDir
foreach ($page in @(Get-ChildItem -LiteralPath $docsDir -Recurse -Filter '*.md') + @(Get-Item -LiteralPath (Join-Path $repoDir 'README.md'))) {
    $text = [IO.File]::ReadAllText($page.FullName)
    foreach ($m in [regex]::Matches(($text -replace '(?s)```.*?```', ''), '\]\(([^)\s]+)\)|(?:src|href)="([^"]+)"')) {
        $link = $m.Groups[1].Value + $m.Groups[2].Value
        if ($link -match '^(https?:|mailto:)') { continue }
        $file, $anchor = $link -split '#', 2
        $target = if ($file) { [IO.Path]::GetFullPath((Join-Path $page.DirectoryName $file)) } else { $page.FullName }
        # The source folders are next to the docs only in the public repository.
        if (-not (Test-Path -LiteralPath $target)) { $target = $target.Replace($repoDir, $root) }
        if (-not (Test-Path -LiteralPath $target)) { if ((Split-Path -Leaf $target) -ne 'LICENSE') { $docBroken += ('{0}: {1}' -f $page.Name, $link) }; continue }
        if ($anchor -and @([regex]::Matches([IO.File]::ReadAllText($target), '(?m)^#+ (.+?)\s*$') | Where-Object { (Get-Anchor $_.Groups[1].Value) -eq $anchor }).Count -eq 0) { $docBroken += ('{0}: {1}' -f $page.Name, $link) }
    }
}
Assert-Equal ($docBroken -join '; ') '' 'no link in the docs is broken'
Assert-Equal @($baseline.CommandsToRun).Count 24 'baseline command count'
Assert-Equal @($baseline.CommandsToRun | Where-Object { $_.Program -eq 'reg.exe' -and $_.Arguments[1] -match 'quietmoment(postoobe|game|fullscreen|presentation)$' -and $_.Arguments[7] -match '^434201000A02.*CA500000000000$' }).Count 4 'Do not disturb never turns on by itself (user decision)'
Assert-Equal @($baseline.CommandsToRun | Where-Object { ($_.Program -eq 'dism.exe') -ne [bool]$_['Later'] }).Count 0 'slow commands run after the restart, so Apply does not wait for them'
$programs = @('powercfg.exe', 'fsutil.exe', 'dism.exe', 'net.exe', 'setx.exe', 'chkntfs.exe', 'powershell.exe', 'wevtutil.exe', 'reg.exe')
Assert-Equal @($baseline.CommandsToRun | Where-Object { $_.Program -notin $programs -or -not $_.Note }).Count 0 'commands use only tools of Windows and say what they do'
Assert-Equal @($baseline.CommandsToRun | Where-Object { $_.Program -eq 'reg.exe' -and $_.Arguments[1] -notmatch 'donotdisturb' }).Count 0 'registry values belong into the registry list, only the Do not disturb rules need reg.exe'
Assert-Equal @($baseline.CommandsToRun | Where-Object { (@($_.Arguments) -join ' ') -match 'Security|Defender|WindowsUpdate|bcdedit|timeout|https?:' }).Count 0 'no command touches protection, its logs or the start of Windows'
foreach ($item in @($baseline.Registry)) {
    Assert-Equal ($item.Scope -in @('HKLM', 'HKCU')) $true ('registry scope valid: ' + $item.Name)
    Assert-Equal ([bool]($item.Path -and $item.Name)) $true ('registry path and name present: ' + $item.Name)
    if ($item.ContainsKey('Type')) { Assert-Equal ($item.Type -in @('DWord', 'String')) $true ('registry type valid: ' + $item.Name) }
    if ($item.ContainsKey('When')) { Assert-Equal ($item.When -in @('DesktopOrVM', 'Laptop', 'RealGpu')) $true ('registry condition valid: ' + $item.Name) }
}
$windowsOptionsDef = Import-PowerShellDataFile -LiteralPath (Join-Path $overallDir 'WindowsOptions.psd1')
Assert-Equal $windowsOptionsDef.Name 'Raspberry X Windows options' 'Windows options definition name'
Assert-Equal @($windowsOptionsDef.Groups).Count 23 'Windows options group count'
Assert-Equal @($windowsOptionsDef.Options).Count 52 'main Windows options count'
# The other files add options to the same groups. Import-PowerShellDataFile cannot read one file of this size.
$allWindowsOptions = @($windowsOptionsDef.Options)
$looksOff = @('snap', 'snapFlyout', 'snapBar', 'snapSuggest', 'snapGroups', 'taskbarBadges', 'navGallery', 'touchFeedback', 'dynamicLighting', 'signInBlur', 'frequentFolders', 'autocorrect', 'spellcheck', 'stickyKeysShortcut', 'filterKeysShortcut', 'toggleKeysShortcut', 'trayBell', 'menuShare', 'menuVersions', 'menuCast', 'menuCompat', 'edgeSwipe', 'startupSound', 'diagnostics', 'dataUsage', 'searchIndex')
# User decision (30 December): what games do not need is off, also when it is new.
$gamesFirst = @('lockScreen', 'fastStartup', 'sleepStudy', 'storeBackground', 'insiderService', 'diagnosticsHub', 'folderSizeTip', 'oldPlayerOnline', 'highContrastShortcut', 'defenderPriority')
$alwaysWritten = @(@('nvidiaReports', 'securityIcon', 'altTabTabs', 'classicMenu', 'explorerOpenTo', 'storageSense') + $looksOff + $gamesFirst | ForEach-Object { "win|$_" })
foreach ($optionFile in @(Get-ChildItem -LiteralPath $overallDir -Filter 'WindowsOptions-*.psd1')) {
    $moreOptions = @((Import-PowerShellDataFile -LiteralPath $optionFile.FullName).Options)
    # User decision: games come before other apps, and everything that is only for looks is off. These are written by every apply.
    Assert-Equal @($moreOptions | Where-Object { -not $_.OnlyWhenSet -and $_.Key -notin $alwaysWritten }).Count 0 ('added options are written only when the user sets them: ' + $optionFile.Name)
    $allWindowsOptions += $moreOptions
}
Assert-Equal $allWindowsOptions.Count 273 'Windows options count'
Assert-Equal @($allWindowsOptions | Where-Object { $_.Key -eq 'win|windowedGames' -and $_.Default -and -not $_.OnlyWhenSet }).Count 1 'optimizations for windowed games are on by default (less input lag)'
# Apply on the Profiles page writes the default of every option. A default that is not the value of the tweak
# would turn the tweak off again: this turned all app permissions on.
$tweakValues = @{}
foreach ($item in @($baseline.Registry)) { $tweakValues[('{0}|{1}|{2}' -f $item.Scope, $item.Path, $item.Name)] = [string]$item.Value }
foreach ($option in $allWindowsOptions) {
    $entries = if ($option.Kind -eq 'Toggle') { if ($option.Default) { $option.On } else { $option.Off } } else { @($option.Choices | Where-Object { $_.Value -eq $option.Default })[0].Registry }
    foreach ($entry in @($entries | Where-Object { $_ })) {
        $tweakKey = '{0}|{1}|{2}' -f $entry.Scope, $entry.Path, $entry.Name
        # Laptops and desktops have another value. A profile leaves this option alone (PROFILE_OWNS).
        if (-not $tweakValues.ContainsKey($tweakKey) -or $option.Key -eq 'win|powerThrottling') { continue }
        Assert-Equal ([string]$entry['Value']) $tweakValues[$tweakKey] ('the default of an option is the value of the tweak: ' + $option.Key + ' ' + $entry.Name)
    }
}
Assert-Equal @($allWindowsOptions | Where-Object { $_.Key -like 'win|perm*' -and $_.Default }).Count 0 'no app permission is on by default'
Assert-Equal @($baseline.Registry | Where-Object { $_.Path -like '*\ConsentStore\graphicsCapture*' }).Count 0 'screen capture stays on (Discord, OBS)'
$tweakerText = Get-Content -LiteralPath $tweaker -Raw
Assert-Equal ([regex]::Matches($tweakerText, 'Set-AppPermission -Scope').Count) 3 'tweaks, options and revert all change the real switch of an app permission'
Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src\pages\applyprofile.tsx') -Raw).Contains('FORMATS = ["win|clockFormat", "win|firstDay", "win|dateFormat"]')) $true 'a profile never changes the clock and date format'
Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src\pages\applyprofile.tsx') -Raw).Contains('PROFILE_OWNS = ["win|gpuScheduling", "win|preload", "win|powerThrottling"]')) $true 'the profile decides about GPU scheduling and SysMain'
$cleanupText = Get-Content -LiteralPath $cleanupPs1 -Raw
Assert-Equal ($cleanupText.Contains('PinListPlacement="Replace"') -and $cleanupText.Contains('Microsoft.Windows.Explorer') -and $cleanupText.Contains("'SearchboxTaskbarMode', 1") -and $cleanupText.Contains("'ShowTaskViewButton', 0")) $true 'the ISO has a clean taskbar with the search icon'
Assert-Equal @($allWindowsOptions | Where-Object { $_.Key -eq 'win|fontSmoothing' -and -not $_.Default }).Count 1 'smooth text can be turned on in the app'
$winOptionKeys = @{}
foreach ($winOption in $allWindowsOptions) {
    $keyName = [string]$winOption.Key
    Assert-Equal ($keyName -match '^win\|[A-Za-z]+$') $true ('Windows option key format: ' + $keyName)
    Assert-Equal $winOptionKeys.ContainsKey($keyName) $false ('Windows option key unique: ' + $keyName)
    $winOptionKeys[$keyName] = $true
    Assert-Equal ([bool]($winOption.Name -and $winOption.Group -and $winOption.Short -and $winOption.Description)) $true ('Windows option has name, group, short and full description: ' + $keyName)
    Assert-Equal ($winOption.Kind -in @('Toggle', 'Choice')) $true ('Windows option kind valid: ' + $keyName)
    Assert-Equal (@($windowsOptionsDef.Groups | Where-Object { $_.Key -eq $winOption.Group }).Count) 1 ('Windows option group exists: ' + $keyName)
    if ($winOption.Kind -eq 'Toggle') {
        Assert-Equal ($winOption.Default -is [bool]) $true ('toggle option default is boolean: ' + $keyName)
        Assert-Equal ([bool]($winOption.Short -and $winOption.Description -and $winOption.OnText -and $winOption.OffText)) $true ('toggle option explains on and off states: ' + $keyName)
        foreach ($stateName in @('On', 'Off')) {
            $entries = @($winOption[$stateName])
            Assert-Equal ($entries.Count -ge 1) $true ('toggle option has ' + $stateName + ' registry entries: ' + $keyName)
            foreach ($entry in $entries) {
                Assert-Equal ($entry.Scope -in @('HKLM', 'HKCU')) $true ('option registry scope valid: ' + $keyName + ' ' + $stateName)
                Assert-Equal ([bool]($entry.Path -and $entry.Name)) $true ('option registry path and name present: ' + $keyName + ' ' + $stateName)
                Assert-Equal (@('Value', 'Remove', 'RemoveKey' | Where-Object { $entry.ContainsKey($_) }).Count) 1 ('option registry entry does one thing: ' + $keyName + ' ' + $stateName)
                if ($entry.ContainsKey('RemoveKey')) { Assert-Equal ($entry.Path -match '^(Software\\Classes\\CLSID\\\{[0-9a-f-]{36}\}|SOFTWARE\\Classes\\ms-gam(ebar|ebarservices|ingoverlay)\\shell|SOFTWARE\\Classes\\(\*|Directory)\\shell\\runas|SYSTEM\\CurrentControlSet\\Control\\(Network\\NewNetworkWindowOff|SafeBoot\\(Minimal|Network)\\MSIServer))$') $true ('only keys made by Raspberry X are deleted: ' + $keyName) }
                if ($entry.ContainsKey('Type')) { Assert-Equal ($entry.Type -in @('DWord', 'String') -or ($entry.Type -eq 'Binary' -and $entry.Bit)) $true ('option registry type valid: ' + $keyName + ' ' + $stateName) }
            }
        }
    }
    else {
        Assert-Equal (@($winOption.Choices).Count -ge 2) $true ('choice option has choices: ' + $keyName)
        Assert-Equal (@($winOption.Choices | Where-Object { $_.Value -eq $winOption.Default }).Count) 1 ('choice option default is valid: ' + $keyName)
        foreach ($choice in @($winOption.Choices)) {
            Assert-Equal ([bool]($choice.Value -and $choice.Label -and $choice.Description)) $true ('choice option item is complete: ' + $keyName + ' ' + $choice.Value)
        }
    }
}
foreach ($requiredOptionKey in @('win|background', 'win|showDesktopIcons', 'win|darkMode', 'win|transparency', 'win|animations', 'win|gameMode', 'win|gameBar', 'win|taskbarWidgets', 'win|taskbarSearch', 'win|startRecommendations', 'win|fileExtensions', 'win|hiddenFiles', 'win|clipboardHistory', 'win|showSeconds', 'win|taskbarAlignment', 'win|autoplay', 'win|notifications', 'win|mouseAcceleration')) {
    Assert-Equal $winOptionKeys.ContainsKey($requiredOptionKey) $true ('required Windows option present: ' + $requiredOptionKey)
}
$memoryOption = @($allWindowsOptions | Where-Object { $_.Key -eq 'win|memoryIntegrity' }) | Select-Object -First 1
Assert-Equal ($memoryOption.OnlyWhenSet -and $memoryOption.Default -and [bool]$memoryOption.Warning) $true 'memory integrity is never turned off by default and the app warns first'
$updateOption = @($allWindowsOptions | Where-Object { $_.Key -eq 'win|windowsUpdates' }) | Select-Object -First 1
Assert-Equal ($updateOption.OnlyWhenSet -and $updateOption.Default -eq 'auto') $true 'Windows updates stay automatic until the user changes them'
$updateChoices = @{}
foreach ($choice in $updateOption.Choices) { $updateChoices[$choice.Value] = $choice }
Assert-Equal @($updateChoices.auto.Registry | Where-Object { -not $_['Remove'] }).Count 0 'automatic updates remove every value again'
Assert-Equal ([bool]$updateChoices.manual.Warning -and [bool]$updateChoices.off.Warning) $true 'the app warns before updates are limited'
Assert-Equal ((@($updateChoices.manual.Registry | Where-Object { -not $_['Remove'] } | ForEach-Object { $_.Name })) -join ',') 'NoAutoUpdate' 'manual updates stop only the automatic ones'
Assert-Equal ((@($updateChoices.off.Registry | ForEach-Object { '{0}={1}' -f $_.Name, $_.Value })) -join ',') 'NoAutoUpdate=1,UseWUServer=1,DoNotConnectToWindowsUpdateInternetLocations=1,DisableWindowsUpdateAccess=1,WUServer= ,WUStatusServer= ,UpdateServiceUrlAlternate= ' 'updates off uses the values of Microsoft'
foreach ($choice in $updateOption.Choices) { Assert-Equal ((@($choice.Registry | ForEach-Object { $_.Path + $_.Name })) -join '|') ((@($updateChoices.auto.Registry | ForEach-Object { $_.Path + $_.Name })) -join '|') ('every update choice sets the same values: ' + $choice.Value) }
foreach ($key in $gamesFirst) {
    $option = @($allWindowsOptions | Where-Object { $_.Key -eq "win|$key" })[0]
    Assert-Equal (-not $option.OnlyWhenSet -and [bool]$option.Default -eq ($key -eq 'defenderPriority')) $true ('every apply sets it for games: ' + $key)
}
# There are only the three main profiles (user decision).
foreach ($gone in @('app\src-tauri\src\myprofiles.rs', 'app\src\pages\myprofiles.tsx')) { Assert-Equal (Test-Path -LiteralPath (Join-Path $root $gone)) $false ('custom profiles are gone: ' + $gone) }
# The user can turn protection off. Raspberry X never does it by itself and always warns first.
$moreProtection = @('networkProtection', 'folderProtection', 'defenderLoad', 'firewallNotices', 'blockIncoming', 'healthReports' | ForEach-Object { "win|$_" })
foreach ($key in $moreProtection) {
    $option = @($allWindowsOptions | Where-Object { $_.Key -eq $key })[0]
    Assert-Equal ($option.Group -eq 'Protection' -and $option.OnlyWhenSet -and $option.Default -eq $option.Windows) $true ('extra protection keeps the value of Windows until the user changes it: ' + $key)
}
# WarnOn: the warning comes when the user turns it on, so it must be off by default.
foreach ($option in @($allWindowsOptions | Where-Object { $_.WarnOn })) { Assert-Equal ($option.Kind -eq 'Toggle' -and [bool]$option.Warning -and -not $option.Default -and -not $option.Windows -and $option.OnlyWhenSet) $true ('risky to turn on, so it is off by default: ' + $option.Key) }
foreach ($optionFile in @('WindowsOptions-Control.psd1', 'WindowsOptions-Safety.psd1')) {
    foreach ($option in (Import-PowerShellDataFile -LiteralPath (Join-Path $overallDir $optionFile)).Options) { if ($option.Key -replace '^win\|' -in $gamesFirst) { continue }; Assert-Equal ($option.OnlyWhenSet -and ($option.Default -eq $option.Windows -or $option.Key -eq 'win|powerThrottling')) $true ('nothing changes until the user changes it: ' + $option.Key) }
}
Assert-Equal @($baseline.CommandsToRun | Where-Object { $_.Program -notin @('reg.exe', 'setx.exe') -and -not $_.Undo }).Count 0 'every command has a way back for Revert changes'
Assert-Equal ($tweakerText.LastIndexOf('    Save-BeforeApply') -lt $tweakerText.LastIndexOf('        Clear-StartPinnedApps') -and $tweakerText.LastIndexOf('    Save-BeforeApply') -gt $tweakerText.IndexOf('# Before the first change.')) $true 'the old values are saved before the first change'
Assert-Equal ($tweakerText.Contains("Global\RaspberryXTweaker") -and $tweakerText.Contains('if ($UnattendedApply -or $Revert -or $RepairTweaks) { Enter-OnlyRun }') -and (Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\lib.rs') -Raw).Contains('"Global\\RaspberryXTweaker\0"')) $true 'only one run changes Windows at a time, app and tweaker use the same lock'
Assert-Equal ($tweakerText.Contains("'Config\before.json'") -and $tweakerText.Contains('if ($Revert) { Invoke-Revert }')) $true 'Revert changes uses the saved values'
$protectionOptions = @($allWindowsOptions | Where-Object { $_.Group -eq 'Protection' -and $_.Key -notin (@($moreProtection) + 'win|defenderPriority') })
Assert-Equal $protectionOptions.Count 9 'protection option count'
foreach ($option in $protectionOptions) {
    Assert-Equal ($option.OnlyWhenSet -and $option.Default -and $option.Windows -and [bool]$option.Warning) $true ('protection stays on by default and warns first: ' + $option.Key)
}
# Everything can be turned off, but Raspberry X never turns off the network or a service people need by itself.
foreach ($key in @('win|wifi', 'win|bluetooth', 'win|networkDiscovery', 'win|fileSharing', 'win|networkFolders', 'win|netbios', 'win|localNames', 'win|ipSix', 'win|preload', 'win|nvidiaContainer', 'win|compatEngine', 'win|faultHeap', 'win|shortNames', 'win|restorePoints')) {
    $option = @($allWindowsOptions | Where-Object { $_.Key -eq $key })[0]
    Assert-Equal ($option.OnlyWhenSet -and $option.Default -and $option.Windows) $true ('stays on until the user turns it off: ' + $key)
}
foreach ($key in @('win|wifi', 'win|bluetooth', 'win|networkFolders', 'win|ipSix', 'win|compatEngine')) { Assert-Equal ([bool]@($allWindowsOptions | Where-Object { $_.Key -eq $key })[0].Warning) $true ('the app warns first: ' + $key) }
foreach ($name in $looksOff) { Assert-Equal @($allWindowsOptions | Where-Object { $_.Key -eq "win|$name" -and -not $_.Default -and -not $_.OnlyWhenSet }).Count 1 ('off by default and written by every apply: ' + $name) }
Assert-Equal @($allWindowsOptions | Where-Object { $_.Key -in 'win|appAcceleration', 'win|gamePriority', 'win|appPriority', 'win|runPriority' }).Count 0 'apps keep their own graphics setting and priority (user decision)'
Assert-Equal @($allWindowsOptions | ForEach-Object { @($_['On']) + @($_['Off']) + @(@($_['Choices']) | Where-Object { $_ } | ForEach-Object { $_['Registry'] }) } | Where-Object { $_ -and $_['Name'] -eq 'CpuPriorityClass' }).Count 0 'the app never changes the priority of a program (user decision)'
Assert-Equal @($allWindowsOptions | Where-Object { $_.Key -eq 'win|trayBell' -and -not $_.Windows }).Count 1 'without a value Windows hides the bell'
$fits = [scriptblock]::Create('$script:OpenKeys = @{}' + "`n" + [regex]::Match($tweakerText, '(?s)function Get-RegistryNow \{.*?\n\}\s+function Close-RegistryNow.*?function Test-EntryFits \{.*?\n\}').Value + "`nTest-EntryFits -Path `$args[0] -Needs `$args[1]")
Assert-Equal $tweakerText.Contains('if ($wanted -contains $entry.Name)') $true 'a service that the user turned on, such as printing, stays on after an apply'
# Filter Keys and Toggle Keys: the switch and its shortcut share one number, so each may change only its own bit.
$setBit = [scriptblock]::Create([regex]::Match($tweakerText, '(?s)function Set-NumberBit \{.*?\n\}').Value + "`nSet-NumberBit -Text `$args[0] -Bit `$args[1] -On `$args[2] -Base `$args[3]")
Assert-Equal (& $setBit '126' 4 $false '126') '122' 'Filter Keys shortcut off: 126 becomes 122'
Assert-Equal (& $setBit '62' 4 $false '62') '58' 'Toggle Keys shortcut off: 62 becomes 58'
Assert-Equal (& $setBit '127' 4 $false '126') '123' 'the shortcut off keeps Filter Keys on'
Assert-Equal (& $setBit '63' 4 $false '62') '59' 'the shortcut off keeps Toggle Keys on'
Assert-Equal (& $setBit '122' 1 $true '126') '123' 'Filter Keys on does not turn its shortcut back on'
Assert-Equal (& $setBit '59' 1 $false '62') '58' 'Toggle Keys off does not turn its shortcut back on'
Assert-Equal (& $setBit '122' 4 $true '126') '126' 'the shortcut can be turned on again'
Assert-Equal (& $setBit '' 4 $false '126') '122' 'a missing value starts with the one of Windows'
Assert-Equal (& $setBit 'abc' 4 $false '62') '58' 'a value that is no number starts with the one of Windows'
foreach ($pair in @(@('win|filterKeys', 1, '126', 'Keyboard Response'), @('win|filterKeysShortcut', 4, '126', 'Keyboard Response'), @('win|toggleKeys', 1, '62', 'ToggleKeys'), @('win|toggleKeysShortcut', 4, '62', 'ToggleKeys'))) {
    $option = @($allWindowsOptions | Where-Object { $_.Key -eq $pair[0] })[0]
    foreach ($entry in @($option.On[0], $option.Off[0])) { Assert-Equal ('{0}|{1}|{2}|{3}' -f $entry.Bit, $entry.Base, $entry.Type, $entry.Path) ('{0}|{1}|String|Control Panel\Accessibility\{2}' -f $pair[1], $pair[2], $pair[3]) ('changes only its own bit: ' + $pair[0]) }
    Assert-Equal ($option.On[0].Value + $option.Off[0].Value) '10' ('on sets the bit and off clears it: ' + $pair[0])
}
$readBit = [scriptblock]::Create("function Get-RegistryNow { return `$script:sample }`n" + [regex]::Match($tweakerText, '(?s)function Test-OptionEntries \{.*?\n\}').Value + "`n`$script:sample = `$args[0]; Test-OptionEntries -Entries @(@{ Scope = 'HKCU'; Path = 'x'; Name = 'Flags'; Bit = `$args[1]; Value = `$args[2] })")
Assert-Equal ((& $readBit '123' 4 '0') -and (& $readBit '123' 1 '1') -and -not (& $readBit '123' 4 '1') -and -not (& $readBit $null 4 '0')) $true 'the switch and its shortcut are read on their own'

# Network card power saving: never changed by itself, only the exact driver setting, and the old value is kept.
$partsRust = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\parts.rs') -Raw
$partsScript = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\parts.ps1') -Raw
Assert-Equal $partsScript.Contains("Where-Object { `$_.RegistryKeyword -eq '*EEE' }") $true 'only the exact setting *EEE is changed'
Assert-Equal ($partsRust.IndexOf('crate::write_json(&file, &before)') -gt 0 -and $partsRust.IndexOf('crate::write_json(&file, &before)') -lt $partsRust.IndexOf('script("eee/set"')) $true 'the old value of the network card is saved before the change'
Assert-Equal (@(Get-ChildItem -LiteralPath $tweaksDir -Recurse -File -Include '*.psd1' | Select-String -SimpleMatch '*EEE').Count + [int]$tweakerText.Contains('*EEE')) 0 'no profile changes the power saving of the network card'
Assert-Equal (Get-Content -LiteralPath (Join-Path $root 'app\src\pages\parts.tsx') -Raw).Contains('The internet drops for a few seconds') $true 'the app warns before the network card restarts'

Assert-Equal (& $fits 'SYSTEM\CurrentControlSet\Services\EventLog' '') $true 'an entry of a service that exists is used'
Assert-Equal (& $fits 'SYSTEM\CurrentControlSet\Services\RxNoSuchService' '') $false 'no key is made for a service that does not exist'
Assert-Equal (& $fits 'SOFTWARE\Anything' 'SOFTWARE\RxNoSuchMaker') $false 'no key is made for a driver that does not exist'
Assert-Equal $tweakerText.Contains("Real-Time Protection' -Name 'DisableRealtimeMonitoring'") $true 'the Defender switch shows what Windows Security shows'
Assert-Equal @((Import-PowerShellDataFile -LiteralPath (Join-Path $overallDir 'Baseline.psd1')).Registry | Where-Object { $_.Path -match 'Windows Defender' -or $_.Name -in @('EnableSmartScreen', 'ConsentPromptBehaviorAdmin', 'EnableLUA') }).Count 0 'no profile turns off protection'
Assert-Equal @($allWindowsOptions | Where-Object { $_.Kind -eq 'Toggle' } | ForEach-Object { $_.On; $_.Off } | Where-Object { $_.Name -in @('EnableLUA', 'TamperProtection', 'DisableAntiSpyware') }).Count 0 'no option touches Tamper Protection or User Account Control itself'

# USB writer: the check that decides which drive may be erased, with made-up drives only.
$usbAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $payloadDir 'Iso\UsbWriter.ps1'), [ref]$null, [ref]$null)
. ([scriptblock]::Create($usbAst.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Test-UsbStick' }, $true).Extent.Text))
$goodStick = @{ BusType = 'USB'; IsBoot = $false; IsSystem = $false; Number = 2; Size = 32GB }
Assert-Equal (Test-UsbStick ([pscustomobject]$goodStick)) $true 'USB writer accepts a USB stick'
Assert-Equal (Test-UsbStick ([pscustomobject]@{ BusType = 'USB'; IsBoot = $false; IsSystem = $false; Number = 2; Size = 15400000000 })) $true 'USB writer accepts a small 16 GB stick'
Assert-Equal (Test-UsbStick $null) $false 'USB writer refuses a missing drive'
foreach ($change in @(@{ BusType = 'NVMe' }, @{ BusType = 'SATA' }, @{ BusType = 'File Backed Virtual' }, @{ IsBoot = $true }, @{ IsSystem = $true }, @{ Number = 0 }, @{ Size = 8000000000 }, @{ Size = 4TB })) {
    $badStick = $goodStick.Clone()
    foreach ($k in $change.Keys) { $badStick[$k] = $change[$k] }
    Assert-Equal (Test-UsbStick ([pscustomobject]$badStick)) $false ('USB writer refuses: ' + (@($change.Keys)[0]) + ' ' + (@($change.Values)[0]))
}
# An ISO is bigger than Int32 allows. The percent failed there, after the stick was erased.
& {
    . ([scriptblock]::Create($usbAst.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Send-Percent' }, $true).Extent.Text))
    $sent = New-Object System.Collections.ArrayList
    function Send { param($Data) $null = $sent.Add($Data.percent) }
    $script:lastPercent = -1
    foreach ($done in @(0, 1000, 4538050713, 9076101426)) { Send-Percent 'write' $done 9076101426 }
    Send-Percent 'write' 0 0
    Assert-Equal ($sent -join ',') '0,50,99,0' 'USB writer shows the percent of an ISO over 2 GB'
}
$usbText = Get-Content -LiteralPath (Join-Path $payloadDir 'Iso\UsbWriter.ps1') -Raw
Assert-Equal ($usbText.IndexOf('The USB stick changed.') -gt 0 -and $usbText.IndexOf('The USB stick changed.') -lt $usbText.IndexOf('Clear-Disk -Number')) $true 'USB writer checks the stick again before it erases it'

# ISO builder: the answer file fits the language and the image of the ISO.
$isoAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $payloadDir 'Iso\IsoBuilder.ps1'), [ref]$null, [ref]$null)
. ([scriptblock]::Create($isoAst.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'New-AnswerFile' }, $true).Extent.Text))
function Find-Part { return $answer }
$answerCopy = Join-Path $testRoot 'answer-de.xml'
New-AnswerFile -Path $answerCopy -Index 1 -Language 'de-DE'
$answerText = Get-Content -LiteralPath $answerCopy -Raw
Assert-Equal ($answerText -match '<Value>1</Value>' -and $answerText -notmatch 'en-US') $true 'ISO builder sets the image and the language in the answer file'
Assert-Equal ([regex]::Matches($answerText, 'de-DE').Count) 9 'ISO builder sets every language field'
$isoText = Get-Content -LiteralPath (Join-Path $payloadDir 'Iso\IsoBuilder.ps1') -Raw
$bootFiles = "foreach \(\`$need in @\(([^)]+)\)"
Assert-Equal ([regex]::Match($isoText, $bootFiles).Groups[1].Value) ([regex]::Match($usbText, $bootFiles).Groups[1].Value) 'the page and the USB writer accept the same ISOs'

# ISO builder: names, time zone, keyboard, apps, browser and own files.
foreach ($name in @('Read-Choices', 'Save-Choices', 'Test-UserFiles', 'Copy-UserFiles')) {
    . ([scriptblock]::Create($isoAst.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq $name }.GetNewClosure(), $true).Extent.Text))
}
function Read-TestChoices {
    param($Data)
    return Read-Choices ([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes(($Data | ConvertTo-Json -Compress))))
}
$ownName = 'J' + [char]0xFC + 'rgen ''X'''
$ownFiles = Join-Path $testRoot 'My files & more'
New-Item -ItemType Directory -Path (Join-Path $ownFiles 'Sub') -Force | Out-Null
Set-Content -LiteralPath (Join-Path $ownFiles 'Sub\a.txt') -Value 'a'
$chosen = Read-TestChoices @{ userName = $ownName; pcName = 'GAMING-PC1'; timeZone = 'W. Europe Standard Time'; keyboard = '0407:00000407'; keep = @('Microsoft.WindowsStore', 'Microsoft.WindowsNotepad'); removeEdge = $false; browser = 'Mozilla.Firefox'; launcher = $true; files = $ownFiles; windows = @{ 'win|driverUpdates' = $false; 'win|windowsUpdates' = 'manual' } }
New-AnswerFile -Path $answerCopy -Index 6 -Language 'en-US' -Chosen $chosen
$own = [xml][System.IO.File]::ReadAllText($answerCopy)
$ownNs = New-Object System.Xml.XmlNamespaceManager($own.NameTable)
$ownNs.AddNamespace('u', 'urn:schemas-microsoft-com:unattend')
foreach ($path in @('//u:LocalAccount/u:Name', '//u:LocalAccount/u:DisplayName', '//u:AutoLogon/u:Username')) { Assert-Equal $own.SelectSingleNode($path, $ownNs).InnerText $ownName ('own user name in ' + $path) }
Assert-Equal $own.SelectSingleNode('//u:ComputerName', $ownNs).InnerText 'GAMING-PC1' 'own PC name in the answer file'
Assert-Equal $own.SelectSingleNode('//u:TimeZone', $ownNs).InnerText 'W. Europe Standard Time' 'own time zone in the answer file'
Assert-Equal @($own.SelectNodes('//u:InputLocale', $ownNs) | Where-Object { $_.InnerText -eq '0409:00000407' }).Count 2 'own keyboard in the answer file, without its language'
Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src\maker.tsx') -Raw).Contains('keyboards.find((k) => layout && k.id.endsWith(":" + layout))')) $true 'a German keyboard on an English Windows is found'
$makerPage = Get-Content -LiteralPath (Join-Path $root 'app\src\maker.tsx') -Raw
Assert-Equal ($makerPage.Contains('label: "Only the ISO file"') -and $makerPage -notmatch '(?i)mount|setup\.exe') $true 'the ISO maker offers no install from a mounted ISO'
Assert-Equal @($own.SelectNodes('//u:UILanguage', $ownNs) | Where-Object { $_.InnerText -eq 'en-US' }).Count 3 'the keyboard does not change the language'
$ownTarget = Join-Path $testRoot 'own-iso'
Save-Choices -Target $ownTarget -Chosen $chosen
$ownOptions = Get-Content -LiteralPath (Join-Path $ownTarget 'Config\options.json') -Raw | ConvertFrom-Json
Assert-Equal ($ownOptions.removeEdge -eq $false -and (@($ownOptions.disabled) -join ',') -eq 'app|Microsoft.WindowsStore,app|Microsoft.WindowsNotepad') $true 'kept apps and Edge are saved for the install and the setup'
Assert-Equal (Get-Content -LiteralPath (Join-Path $ownTarget 'Config\iso.json') -Raw | ConvertFrom-Json).browser 'Mozilla.Firefox' 'the browser is saved for the setup'
Assert-Equal (Get-Content -LiteralPath (Join-Path $ownTarget 'Config\iso.json') -Raw | ConvertFrom-Json).launcher $true 'RX Launcher is saved for the setup'
Assert-Equal ((Read-TestChoices @{ launcher = 'x' }).Launcher -or (Read-TestChoices @{ launcher = $false }).Launcher) $false 'RX Launcher is installed only when it was ticked'
Assert-Equal ($ownOptions.windows.'win|driverUpdates' -eq $false -and $ownOptions.windows.'win|windowsUpdates' -eq 'manual') $true 'the settings are saved for the setup'
Assert-Equal ((Test-UserFiles $ownFiles) -gt 0) $true 'the size of the own files is counted'
Copy-UserFiles $ownFiles (Join-Path $ownTarget 'Files')
Assert-Equal (Test-Path -LiteralPath (Join-Path $ownTarget 'Files\My files & more\Sub\a.txt')) $true 'own files are copied with their folder'
$empty = Read-Choices ''
Assert-Equal ($empty.RemoveEdge -and -not $empty.HasApps -and -not $empty.UserName) $true 'without choices everything keeps its default'
foreach ($bad in @(@{ userName = 'a"b' }, @{ userName = 'a&b' }, @{ userName = '%x%' }, @{ userName = 'Administrator' }, @{ userName = ('a' * 21) }, @{ userName = 'dot.' }, @{ pcName = 'MY PC' }, @{ pcName = '12345' }, @{ pcName = '-PC' }, @{ pcName = ('a' * 16) }, @{ userName = 'Same'; pcName = 'SAME' }, @{ timeZone = 'Nowhere' }, @{ keyboard = 'x' }, @{ browser = 'a b' }, @{ windows = @{ 'win|smartScreen' = $false } }, @{ windows = @{ 'win|defender' = 'off' } }, @{ windows = @{ 'win|windowsUpdates' = 'x' } })) {
    $refused = $false
    try { $null = Read-TestChoices $bad } catch { $refused = $true }
    Assert-Equal $refused $true ('ISO builder refuses: ' + ($bad | ConvertTo-Json -Compress))
}
$refused = $false
try { $null = Test-UserFiles 'C:\' } catch { $refused = $true }
Assert-Equal $refused $true 'a whole drive cannot be added to the ISO'

# Apps are taken out while Windows installs, with the choices of the user.
$removeRoot = Join-Path $testRoot 'remove-apps'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $payloadDir 'Tweaker.ps1') -DryRun -RemoveApps -LogRoot $removeRoot -ConfigRoot (Join-Path $ownTarget 'Config') | Out-Null
$removePlan = Get-Content -LiteralPath (Join-Path $removeRoot 'apps-result.json') -Raw | ConvertFrom-Json
Assert-Equal (@($removePlan.AppList).Count -eq 64 -and $removePlan.AppList -notcontains 'Microsoft.WindowsNotepad' -and $removePlan.AppList -contains 'Microsoft.StorePurchaseApp' -and $removePlan.EdgePlanned -eq $false -and $removePlan.NoDrivers) $true 'the install removes only the apps that the user ticked'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $payloadDir 'Tweaker.ps1') -DryRun -RemoveApps -LogRoot $removeRoot -ConfigRoot (Join-Path $testRoot 'no-config') | Out-Null
$removePlan = Get-Content -LiteralPath (Join-Path $removeRoot 'apps-result.json') -Raw | ConvertFrom-Json
Assert-Equal (@($removePlan.AppList).Count -eq 64 -and $removePlan.AppList -notcontains 'Microsoft.WindowsStore' -and $removePlan.EdgePlanned -and -not $removePlan.NoDrivers) $true 'without choices the Store stays and the rest goes'
$keptText = (Get-Content -LiteralPath (Join-Path $root 'app\src\apps.ts') -Raw) + '#' + (Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\lib.rs') -Raw)
Assert-Equal ($keptText.Contains('KEPT_APPS = ["Microsoft.WindowsStore", "Microsoft.StorePurchaseApp"]') -and $keptText.Contains('= ["app|Microsoft.WindowsStore", "app|Microsoft.StorePurchaseApp"]')) $true 'app and tweaker keep the same apps by default'
Assert-Equal ($isoText.Contains('\$$\System32\Sysprep') -and (Get-Content -LiteralPath (Join-Path $root 'Build.ps1') -Raw).Contains('/Windows/System32/Sysprep/unattend.xml')) $true 'the setup answers are also inside Windows, for a reinstall without a stick'
Assert-Equal ($isoText -match 'IsoBuilder\\\.ps1\|UsbWriter\\\.ps1\|COPYING') $true 'a new ISO holds the ISO builder and the USB writer'
# Smart App Control blocks programs that are not signed, so the ISO and USB tools use only programs of Windows.
Assert-Equal @(Get-ChildItem -LiteralPath (Join-Path $payloadDir 'Iso') -File | Where-Object { $_.Extension -in @('.exe', '.dll', '.sys') }).Count 0 'the ISO tools bring no programs of their own'
$usbText = Get-Content -LiteralPath (Join-Path $payloadDir 'Iso\UsbWriter.ps1') -Raw
Assert-Equal ($isoText.Contains("'System32\dism.exe'") -and $usbText.Contains("'System32\dism.exe'")) $true 'the ISO builder and the USB writer use DISM of Windows'
Assert-Equal ($isoText -match 'Mount-Image|Mount-WindowsImage') $false 'the ISO builder never opens the Windows image, which is slow and leaves folders behind when it is stopped'
Assert-Equal ($isoText.Contains('sources\$OEM$\$1\RaspberryX') -and $isoText.Contains('sources\$OEM$\$$\System32\Sysprep')) $true 'Windows Setup copies the app and the setup answers'
Assert-Equal ((Get-Content -LiteralPath (Join-Path $payloadDir 'FirstLogonSetup.cmd') -Raw).Contains('attrib.exe -R "C:\RaspberryX\*" /S /D')) $true 'files from the ISO do not stay read-only'
$longRoot = Join-Path $testRoot 'long'
$longFolder = Join-Path $longRoot ('a' * 60)
[void][System.IO.Directory]::CreateDirectory($longFolder)
[System.IO.File]::WriteAllText('\\?\' + (Join-Path $longFolder ('b' * 70)), 'x')
$refused = $false
try { $null = Test-UserFiles $longFolder } catch { $refused = $_.Exception.Message -match 'too long' }
Assert-Equal $refused $true 'own files with too long names are refused before the ISO is made'
# The new ISO inside the folder with the own files: the folder was copied into itself without an end (seen on a real PC).
$ownFolder = Join-Path $env:TEMP ('rx-own-' + [guid]::NewGuid().ToString('N'))
$deep = '\\?\' + $ownFolder + '\new.iso.work'
foreach ($i in 1..12) { $deep += '\' + ('d' * 40) }
[void][System.IO.Directory]::CreateDirectory($deep)
[System.IO.File]::WriteAllText($deep + '\x.txt', 'x')
[System.IO.File]::WriteAllText((Join-Path $ownFolder 'source.iso'), 'x')
$builder = Join-Path $payloadDir 'Iso\IsoBuilder.ps1'
$ownChoice = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes((@{ files = $ownFolder } | ConvertTo-Json -Compress)))
$ownAnswer = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $builder -SourceIso (Join-Path $ownFolder 'source.iso') -OutputIso (Join-Path $ownFolder 'new.iso') -Choices $ownChoice | Select-Object -Last 1) | ConvertFrom-Json
Assert-Equal ($ownAnswer.ok -eq $false -and $ownAnswer.message -match 'cannot be inside the folder') $true 'the ISO is not saved inside the folder with the own files'
$null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $builder -OutputIso (Join-Path $ownFolder 'new.iso') -Cleanup
Assert-Equal ((Test-Path -LiteralPath (Join-Path $ownFolder 'new.iso.work')) -or -not (Test-Path -LiteralPath (Join-Path $ownFolder 'source.iso'))) $false 'the cleanup deletes work folders with very long paths and nothing else'
[System.IO.Directory]::Delete('\\?\' + $ownFolder, $true)
Assert-Equal ($isoText.Contains('/export-driver') -and (Get-Content -LiteralPath (Join-Path $payloadDir 'FirstLogonSetup.cmd') -Raw).Contains('/add-driver')) $true 'network drivers are copied and installed'
Assert-Equal ($isoText -match 'fwlink|WebRequest') $false 'the ISO builder downloads nothing'
. ([scriptblock]::Create($isoAst.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Test-SupportedBuild' }, $true).Extent.Text))
foreach ($build in @(@(22631, $false), @(26100, $false), @(26200, $true), @(26300, $true))) {
    Assert-Equal (Test-SupportedBuild $build[0]) $build[1] ('ISO builder checks for a Windows with updates: ' + $build[0])
}
$updateText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\selfupdate.rs') -Raw
$pinText = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\launch.rs') -Raw
$pinXml = [xml][regex]::Match($pinText, '(?s)<\?xml version="1.0" encoding="utf-8"\?>.*?</LayoutModificationTemplate>').Value
Assert-Equal ($pinXml.LayoutModificationTemplate.CustomTaskbarLayoutCollection.TaskbarLayout.TaskbarPinList.DesktopApp.DesktopApplicationLinkPath -like '*\Raspberry X Manager.lnk') $true 'Install on this PC pins the app to the taskbar'
Assert-Equal ($pinXml.OuterXml -match 'PinListPlacement') $false 'Install on this PC keeps the taskbar icons of the user'
# An update is also found when the version stays the same: the text of the release names its build.
$news = Get-Content -LiteralPath (Join-Path $root 'app\src\news.json') -Raw -Encoding UTF8 | ConvertFrom-Json
Assert-Equal ($news.build -ge 2 -and $news.date -match '^20\d\d-\d\d-\d\d$') $true 'the news name a build number and a date'
Assert-Equal (@($news.news).Count -le 20 -and @($news.news | Where-Object { $_.Length -gt 160 -or -not $_.EndsWith('.') }).Count -eq 0) $true 'the list of news has at most 20 short sentences'
$updateLib = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\lib.rs') -Raw
Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src\styles.css') -Raw) -match '\.news-scroll \{\s+max-height: [^;]+;\s+overflow-y: auto;') $true 'a long list of news scrolls and keeps the buttons in the window'
Assert-Equal ($updateLib.Contains('l > c || (l == c && build > build_number())') -and $updateLib.Contains('&& !prerelease')) $true 'a higher build is an update, a pre-release never is'
$buildPattern = [regex]::Match($updateLib, "\`$r\.body -match '([^']+)'").Groups[1].Value.Replace('\\', '\').Replace('{{', '{').Replace('}}', '}')
Assert-Equal $(if ("Text`r`n<!-- rx-build: 12 -->" -match $buildPattern) { $Matches[1] }) '12' 'the build is read from the text of the release'
Assert-Equal ('A release without it' -match $buildPattern) $false 'a release without a build is no update'
Assert-Equal ($updateText.Contains('-ne $a.digest.Substring(7)') -and $updateText.Contains("'^sha256:[0-9a-f]")) $true 'a downloaded update is checked before it runs'
Assert-Equal ($updateText.Contains('root.join("Update")') -and $updateText.Contains('in_safe_place()') -and $updateText -notmatch 'temp_dir') $true 'an update is saved only in the protected app folder'
Assert-Equal ($updateText.IndexOf('join("Ready.exe")') -gt $updateText.IndexOf('match download_release(')) $true 'only a checked update gets the name that is started'
$tweakerText = Get-Content -LiteralPath (Join-Path $payloadDir 'Tweaker.ps1') -Raw
Assert-Equal ($tweakerText -match 'if \(-not \$AfterUpdate\) \{\s+Invoke-AppRemoval\s+Invoke-EdgeRemoval\s+Clear-StartPinnedApps\s+\}') $true 'an update removes no apps and no Start pins'
Assert-Equal ($tweakerText -match 'if \(-not \$AfterUpdate\) \{\s+Invoke-PowerPlan [^\r\n]+\s+Set-RaspberryXWallpaper\s+Set-RaspberryXLockScreen\s+Set-RaspberryXAccent\s+Set-RaspberryXUserPicture\s+Invoke-AppRemovalCheck\s+\}') $true 'an update keeps the power plan, the pictures, the accent color and the apps'
Assert-Equal ((Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\lib.rs') -Raw).Contains('args.push("-AfterUpdate".into())')) $true 'the app applies new tweaks with -AfterUpdate'

$allOptionPaths = @($allWindowsOptions | Where-Object { $_.Group -ne 'Protection' -and $_.Key -notin @('win|securityIcon', 'win|ipSix') -and $_.Kind -eq 'Toggle' } | ForEach-Object { $_.On; $_.Off } | ForEach-Object { [string]$_.Path })
Assert-Equal @($allOptionPaths | Where-Object { $_ -match 'Windows Defender|WindowsFirewall|SmartScreen|Tcpip|Dnscache' }).Count 0 'only the protection options change Defender or SmartScreen, and none changes the network stack'
$backgroundOption = @($windowsOptionsDef.Options | Where-Object { $_.Key -eq 'win|background' }) | Select-Object -First 1
Assert-Equal ($backgroundOption.Kind) 'Choice' 'home background is a choice option'
Assert-Equal $backgroundOption.Default 'raspberry' 'home background default is Raspberry X wallpaper'
Assert-Equal (@($backgroundOption.Choices | Where-Object { $_.Value -in @('raspberry', 'black', 'custom', 'keep') }).Count) 4 'home background offers raspberry, black, own picture and keep'

$updatesConfigPath = Join-Path $payloadDir 'updates.json'
if (Test-Path -LiteralPath $updatesConfigPath) {
    $updatesConfig = Get-Content -LiteralPath $updatesConfigPath -Raw | ConvertFrom-Json
    Assert-Equal ([string]$updatesConfig.githubRepo -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') $true 'updates.json has an owner/repo GitHub repository'
    Assert-Equal ($updatesConfig.checkUpdates -is [bool]) $true 'updates.json has a boolean checkUpdates flag'
}
$mainRsForUpdates = Join-Path $root 'app\src-tauri\src\lib.rs'
if (Test-Path -LiteralPath $mainRsForUpdates) {
    $mainRsUpdatesText = Get-Content -LiteralPath $mainRsForUpdates -Raw
    Assert-Equal ($mainRsUpdatesText -like '*or_else(|| read_json(&root.join("updates.json")))*') $true 'app reads updates.json from the app folder when Config has none'
}

$manifestPath = Join-Path $PSScriptRoot 'Baseline-Manifest.txt'
Assert-Equal (Test-Path -LiteralPath $manifestPath) $true 'baseline manifest exists'
$manifest = @{}
if (Test-Path -LiteralPath $manifestPath) {
    foreach ($line in @(Get-Content -LiteralPath $manifestPath)) {
        if (-not $line.Trim()) { continue }
        $parts = $line -split '\|', 6
        if ($parts.Count -eq 6) {
            $manifest[('{0}|{1}|{2}|{3}' -f $parts[0], $parts[1], $parts[2], $parts[5])] = @{ Type = $parts[3]; Value = $parts[4] }
        }
    }
}
Assert-Equal $manifest.Count 250 'baseline manifest line count'
$seenBaseline = @{}
foreach ($item in @($baseline.Registry)) {
    $actualType = if ($item.ContainsKey('Type')) { [string]$item.Type } else { 'DWord' }
    $actualWhen = if ($item.ContainsKey('When')) { [string]$item.When } else { '' }
    $entryKey = '{0}|{1}|{2}|{3}' -f $item.Scope, $item.Path, $item.Name, $actualWhen
    Assert-Equal ($seenBaseline.ContainsKey($entryKey)) $false ('baseline entry unique: ' + $item.Name + ' ' + $actualWhen)
    $seenBaseline[$entryKey] = $true
    if (-not $manifest.ContainsKey($entryKey)) {
        Assert-Equal 'missing' 'present' ('baseline manifest entry: ' + $entryKey)
    }
    else {
        Assert-Equal ($actualType + '=' + [string]$item.Value) ($manifest[$entryKey].Type + '=' + $manifest[$entryKey].Value) ('baseline manifest value: ' + $item.Name + ' ' + $actualWhen)
    }
}
$missingFromBaseline = @($manifest.Keys | Where-Object { -not $seenBaseline.ContainsKey($_) })
Assert-Equal $missingFromBaseline.Count 0 'baseline manifest has no stale entries'
foreach ($capability in @('location', 'phoneCall', 'phoneCallHistory', 'contacts', 'appointments', 'email', 'chat', 'radios', 'userNotificationListener', 'appDiagnostics', 'userAccountInformation', 'generativeAI', 'systemAIModels', 'userDataTasks', 'webcam', 'documentsLibrary', 'picturesLibrary', 'videosLibrary', 'musicLibrary', 'broadFileSystemAccess', 'bluetoothSync')) {
    foreach ($scope in @('HKLM', 'HKCU')) {
        if ($scope -eq 'HKLM') { $capPath = 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\' + $capability }
        else { $capPath = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\' + $capability }
        $capEntry = @($baseline.Registry | Where-Object { $_.Scope -eq $scope -and $_.Path -eq $capPath -and $_.Name -eq 'Value' -and $_.Value -eq 'Deny' -and $_.Type -eq 'String' })
        Assert-Equal $capEntry.Count 1 ('capability denied: ' + $scope + ' ' + $capability)
    }
}
foreach ($keptCapability in @('microphone')) {
    $capLeaks = @($baseline.Registry | Where-Object { ($_.Path -split '\\')[-1] -eq $keptCapability })
    Assert-Equal $capLeaks.Count 0 ('capability kept for normal apps: ' + $keptCapability)
}
$microphoneChanges = @($baseline.Registry | Where-Object { $_.Path -match 'ConsentStore\\microphone(\\|$)' -or $_.Name -eq 'LetAppsAccessMicrophone' })
Assert-Equal $microphoneChanges.Count 0 'microphone stays enabled: baseline does not deny microphone or desktop-app microphone'
Assert-Equal @($baseline.Registry | Where-Object { $_.Scope -eq 'HKLM' -and $_.Path -eq 'SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged' -and $_.Value -eq 'Deny' -and $_.Type -eq 'String' }).Count 1 'camera denied for desktop apps (machine)'
Assert-Equal @($baseline.Registry | Where-Object { $_.Scope -eq 'HKCU' -and $_.Path -eq 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged' -and $_.Value -eq 'Deny' -and $_.Type -eq 'String' }).Count 1 'camera denied for desktop apps (user)'
Assert-Equal @($baseline.Registry | Where-Object { $_.Name -eq 'HwSchMode' }).Count 0 'HAGS value is profile-specific, not in baseline'
$levels = @(@($baseline.Registry) + @($baseline.ServicesToDisable) + @($baseline.CommandsToRun) | Where-Object { $_.ContainsKey('Level') })
Assert-Equal @($levels | Where-Object { $_.Level -ne 'Feature' }).Count 0 'default tweaks are safe or turn off a feature, never risky'
foreach ($name in @('Spooler', 'lfsvc', 'HibernateEnabled', 'GlobalUserDisabled')) { Assert-Equal @($levels | Where-Object { $_.Name -eq $name }).Count 1 ('tweak is marked as feature off: ' + $name) }
Assert-Equal @($baseline.Registry | Where-Object { $_.Path -match 'ConsentStore' -and $_['Level'] -ne 'Feature' }).Count 0 'every denied app permission is marked as feature off'
$biosPage = Get-Content -LiteralPath (Join-Path $root 'app\src\pages\bios.tsx') -Raw
Assert-Equal ($biosPage.Contains('The app never changes your BIOS') -and $biosPage.Contains('BitLocker')) $true 'BIOS page only explains and warns about the recovery key'
$hibernateCommand = @($baseline.CommandsToRun)[0]
Assert-Equal $hibernateCommand.Program 'powercfg.exe' 'baseline hibernate command program'
Assert-Equal (@($hibernateCommand.Arguments) -join ' ') '/hibernate off' 'baseline hibernate command arguments'
Assert-Equal $hibernateCommand.When 'DesktopOrVM' 'baseline hibernate command is desktop/VM only'

$profileExpectations = @(
    @{ Folder = 'Low-End'; Key = 'Low'; Hags = 1; UseUltimate = $false; SysMain = $true; PowerPlan = 'Raspberry X Low' },
    @{ Folder = 'Mid-End'; Key = 'Balanced'; Hags = 1; UseUltimate = $false; SysMain = $false; PowerPlan = 'Raspberry X Balanced' },
    @{ Folder = 'High-End'; Key = 'High'; Hags = 2; UseUltimate = $true; SysMain = $false; PowerPlan = 'Raspberry X Ultimate' }
)
foreach ($expectedProfile in $profileExpectations) {
    $profileDef = Import-PowerShellDataFile -LiteralPath (Join-Path $tweaksDir ($expectedProfile.Folder + '\Profile.psd1'))
    Assert-Equal $profileDef.Key $expectedProfile.Key ($expectedProfile.Folder + ' key')
    Assert-Equal $profileDef.PowerPlan $expectedProfile.PowerPlan ($expectedProfile.Folder + ' power plan')
    Assert-Equal $profileDef.UseUltimatePerformance $expectedProfile.UseUltimate ($expectedProfile.Folder + ' fallback ultimate flag')
    Assert-Equal $profileDef.DisableSysMainWhenSlowStorage $expectedProfile.SysMain ($expectedProfile.Folder + ' SysMain rule')
    Assert-Equal ([bool]($profileDef.DisplayName -and $profileDef.IntendedFor -and $profileDef.ContainsKey('UseUltimatePerformanceOnLaptop') -and -not $profileDef.UseUltimatePerformanceOnLaptop)) $true ($expectedProfile.Folder + ' profile metadata and laptop fallback flag')
    $profileHags = @($profileDef.Registry | Where-Object { $_.Name -eq 'HwSchMode' })
    Assert-Equal $profileHags.Count 1 ($expectedProfile.Folder + ' has one HAGS entry')
    Assert-Equal $profileHags[0].Value $expectedProfile.Hags ($expectedProfile.Folder + ' HAGS value')
    Assert-Equal $profileHags[0].When 'RealGpu' ($expectedProfile.Folder + ' HAGS applies to real GPUs only')
}

$plansDefinition = Import-PowerShellDataFile -LiteralPath (Join-Path $overallDir 'RaspberryX-Plans.psd1')
Assert-Equal $plansDefinition.TemplateGuid 'e9a42b02-d5df-448d-aa00-03f14749eb61' 'power plans template GUID'
Assert-Equal @($plansDefinition.Plans).Count 3 'power plan definition count'
$expectedPlans = @(
    @{ Key = 'Low'; Name = 'Raspberry X Low'; PlanGuid = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e51'; ExportFile = 'RaspberryX-Low.pow' },
    @{ Key = 'Balanced'; Name = 'Raspberry X Balanced'; PlanGuid = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52'; ExportFile = 'RaspberryX-Balanced.pow' },
    @{ Key = 'High'; Name = 'Raspberry X Ultimate'; PlanGuid = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53'; ExportFile = 'RaspberryX-Ultimate.pow' }
)
$planSettingsMaps = @{}
foreach ($expectedPlan in $expectedPlans) {
    $planDef = @($plansDefinition.Plans | Where-Object { $_.Key -eq $expectedPlan.Key }) | Select-Object -First 1
    Assert-Equal ([bool]$planDef) $true ('plan definition present: ' + $expectedPlan.Key)
    if (-not $planDef) { continue }
    Assert-Equal $planDef.Name $expectedPlan.Name ('plan name: ' + $expectedPlan.Key)
    Assert-Equal $planDef.PlanGuid $expectedPlan.PlanGuid ('plan fixed GUID: ' + $expectedPlan.Key)
    Assert-Equal $planDef.ExportFile $expectedPlan.ExportFile ('plan export file: ' + $expectedPlan.Key)
    Assert-Equal @($planDef.Settings).Count 18 ('plan tuning setting count: ' + $expectedPlan.Key)
    $planSettingsById = @{}
    foreach ($setting in @($planDef.Settings)) {
        Assert-Equal ($setting.Sub -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') $true ('plan subgroup GUID valid: ' + $expectedPlan.Key + ' ' + $setting.Name)
        Assert-Equal ($setting.Id -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') $true ('plan setting GUID valid: ' + $expectedPlan.Key + ' ' + $setting.Name)
        Assert-Equal ($planSettingsById.ContainsKey($setting.Id)) $false ('plan setting unique: ' + $expectedPlan.Key + ' ' + $setting.Name)
        $planSettingsById[$setting.Id] = $setting
    }
    $planSettingsMaps[$expectedPlan.Key] = $planSettingsById
}
$expectedPlanValues = @{
    Low = [ordered]@{
        '893dee8e-2bef-41e0-89c6-b55d0929964c' = '5/5'
        'bc5038f7-23e0-4960-96da-33abaf5935ec' = '100/100'
        'be337238-0d82-4146-a960-4f3749d470c7' = '1/1'
        '45bcc044-d885-43e2-8605-ee0ec6e96b59' = '100/50'
        '0cc5b647-c1df-4637-891a-dec35c318583' = '50/25'
        '94d3a615-a899-4ac5-ae2b-e4d8f634367f' = '1/0'
        '5d76a2ca-e8c0-402f-a133-2158492d58ad' = '0/0'
        '36687f9e-e3a5-4dbf-b1dc-15eb381c6863' = '50/50'
        '6738e2c4-e8a5-4a42-b16a-e040e769756e' = '0/0'
        '29f6c1db-86da-48c5-9fdb-f2b67b1f44da' = '0/600'
        '9d7815a6-7ee4-497e-8888-515a05f02364' = '0/0'
        'bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d' = '0/0'
        '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' = '0/1'
        'ee12f906-d277-404b-b6da-e5fa1a576df5' = '0/2'
        '12bbebe6-58d6-4636-95bb-3217ef867c1a' = '0/2'
        '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e' = '0/180'
        'fbd9aa66-9553-4097-ba44-ed6e9d65eab8' = '0/0'
        '309dce9b-bef4-4119-9921-a851fb12f0f4' = '1/1'
    }
    Balanced = [ordered]@{
        '893dee8e-2bef-41e0-89c6-b55d0929964c' = '10/5'
        'bc5038f7-23e0-4960-96da-33abaf5935ec' = '100/100'
        'be337238-0d82-4146-a960-4f3749d470c7' = '2/2'
        '45bcc044-d885-43e2-8605-ee0ec6e96b59' = '100/50'
        '0cc5b647-c1df-4637-891a-dec35c318583' = '50/25'
        '94d3a615-a899-4ac5-ae2b-e4d8f634367f' = '1/0'
        '5d76a2ca-e8c0-402f-a133-2158492d58ad' = '0/0'
        '36687f9e-e3a5-4dbf-b1dc-15eb381c6863' = '0/50'
        '6738e2c4-e8a5-4a42-b16a-e040e769756e' = '0/0'
        '29f6c1db-86da-48c5-9fdb-f2b67b1f44da' = '0/600'
        '9d7815a6-7ee4-497e-8888-515a05f02364' = '0/0'
        'bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d' = '0/0'
        '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' = '0/1'
        'ee12f906-d277-404b-b6da-e5fa1a576df5' = '0/1'
        '12bbebe6-58d6-4636-95bb-3217ef867c1a' = '0/2'
        '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e' = '0/180'
        'fbd9aa66-9553-4097-ba44-ed6e9d65eab8' = '0/0'
        '309dce9b-bef4-4119-9921-a851fb12f0f4' = '1/1'
    }
    High = [ordered]@{
        '893dee8e-2bef-41e0-89c6-b55d0929964c' = '100/5'
        'bc5038f7-23e0-4960-96da-33abaf5935ec' = '100/100'
        'be337238-0d82-4146-a960-4f3749d470c7' = '2/2'
        '45bcc044-d885-43e2-8605-ee0ec6e96b59' = '100/40'
        '0cc5b647-c1df-4637-891a-dec35c318583' = '100/10'
        '94d3a615-a899-4ac5-ae2b-e4d8f634367f' = '1/0'
        '5d76a2ca-e8c0-402f-a133-2158492d58ad' = '0/0'
        '36687f9e-e3a5-4dbf-b1dc-15eb381c6863' = '0/50'
        '6738e2c4-e8a5-4a42-b16a-e040e769756e' = '0/0'
        '29f6c1db-86da-48c5-9fdb-f2b67b1f44da' = '0/600'
        '9d7815a6-7ee4-497e-8888-515a05f02364' = '0/0'
        'bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d' = '0/0'
        '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' = '0/1'
        'ee12f906-d277-404b-b6da-e5fa1a576df5' = '0/2'
        '12bbebe6-58d6-4636-95bb-3217ef867c1a' = '0/2'
        '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e' = '0/180'
        'fbd9aa66-9553-4097-ba44-ed6e9d65eab8' = '0/0'
        '309dce9b-bef4-4119-9921-a851fb12f0f4' = '1/1'
    }
}
foreach ($planKey in @('Low', 'Balanced', 'High')) {
    $settingsById = $planSettingsMaps[$planKey]
    Assert-Equal (@($expectedPlanValues[$planKey].Keys).Count) 18 ('expected plan setting count: ' + $planKey)
    Assert-Equal $settingsById.Count 18 ('actual plan setting count: ' + $planKey)
    foreach ($settingId in @($expectedPlanValues[$planKey].Keys)) {
        if (-not $settingsById.ContainsKey($settingId)) {
            Assert-Equal 'missing' 'present' ('plan setting present: ' + $planKey + ' ' + $settingId)
        }
        else {
            $actual = $settingsById[$settingId]
            Assert-Equal ($actual.AC.ToString() + '/' + $actual.DC.ToString()) $expectedPlanValues[$planKey][$settingId] ('plan AC/DC values: ' + $planKey + ' ' + $actual.Name)
        }
    }
}
foreach ($expectedPlan in $expectedPlans) {
    $powPath = Join-Path $overallDir $expectedPlan.ExportFile
    Assert-Equal (Test-Path -LiteralPath $powPath) $true ('power plan .pow exists: ' + $expectedPlan.ExportFile)
    if (Test-Path -LiteralPath $powPath) {
        $powBytes = [System.IO.File]::ReadAllBytes($powPath)
        Assert-Equal ([System.Text.Encoding]::ASCII.GetString($powBytes, 0, 4)) 'regf' ('power plan .pow is a registry hive: ' + $expectedPlan.ExportFile)
        Assert-Equal ($powBytes.Length -ge 1000) $true ('power plan .pow has real content: ' + $expectedPlan.ExportFile)
    }
}

# 3. XML checks.
try {
    [xml]$xml = Get-Content -LiteralPath $answer -Raw
    Assert-Equal $xml.unattend.settings.Count 3 'autounattend.xml has 3 passes'
    $ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
    $ns.AddNamespace('u', 'urn:schemas-microsoft-com:unattend')
    $account = $xml.SelectSingleNode('//u:LocalAccount/u:Name', $ns).InnerText
    Assert-Equal $account 'RASPBERRY X' 'autounattend local account name'
    # The account starts with a temporary setup password so the first auto sign-in works.
    # The first-logon command removes it before the tweaker opens.
    $pwB64 = $xml.SelectSingleNode('//u:LocalAccount/u:Password/u:Value', $ns).InnerText
    $pw = [System.Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($pwB64))
    Assert-Equal $pw 'raspberryPassword' 'autounattend temporary account password decodes with required suffix'
    $autoPwB64 = $xml.SelectSingleNode('//u:AutoLogon/u:Password/u:Value', $ns).InnerText
    $autoPw = [System.Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($autoPwB64))
    Assert-Equal $autoPw 'raspberryPassword' 'autounattend temporary auto-logon password decodes with required suffix'
    Assert-Equal ($xml.SelectSingleNode('//u:LocalAccount/u:Password/u:PlainText', $ns).InnerText) 'false' 'autounattend account password is hidden'
    Assert-Equal ($xml.SelectSingleNode('//u:AutoLogon/u:Password/u:PlainText', $ns).InnerText) 'false' 'autounattend auto-logon password is hidden'
    Assert-Equal ($xml.SelectSingleNode('//u:AutoLogon/u:Enabled', $ns).InnerText) 'true' 'autounattend auto-logon enabled'
    Assert-Equal ($xml.SelectSingleNode('//u:AutoLogon/u:LogonCount', $ns).InnerText) '1' 'autounattend auto-logon count'
    $autoLogon = $xml.SelectSingleNode('//u:AutoLogon/u:Username', $ns).InnerText
    Assert-Equal $autoLogon 'RASPBERRY X' 'autounattend auto-logon user'
    Assert-Equal ($xml.SelectSingleNode('//u:ComputerName', $ns).InnerText) 'RASPBERRY-X' 'autounattend computer name'
    # Raspberry X OS is only a Windows from our ISO. Setup, app and tweaker must use the same mark.
    $osMark = 'reg.exe add "HKLM\SOFTWARE\Raspberry X OS" /v InstalledFromIso /t REG_DWORD /d 1 /f'
    Assert-Equal (@($xml.SelectNodes('//u:settings[@pass="specialize"]//u:RunSynchronousCommand/u:Path', $ns) | Where-Object { $_.InnerText -eq $osMark }).Count) 1 'Windows Setup marks the PC as Raspberry X OS'
    Assert-Equal ((Get-Content -LiteralPath (Join-Path $payloadDir 'FirstLogonSetup.cmd') -Raw).Contains('if defined OURS ' + $osMark)) $true 'the first sign-in sets the mark again, only on a Windows from our ISO'
    $setupCommands = @($xml.SelectNodes('//u:settings[@pass="specialize"]//u:RunSynchronousCommand', $ns) | Sort-Object { [int]$_.Order } | ForEach-Object { $_.Path })
    Assert-Equal ($setupCommands.Count -eq 3 -and $setupCommands[1] -eq $osMark -and $setupCommands[2] -match 'Tweaker\.ps1 -RemoveApps & exit /b 0$') $true 'Windows Setup removes the apps after the mark, and a problem there does not stop it'
    $launchCheck = Get-Content -LiteralPath (Join-Path $root 'app\src-tauri\src\launch.rs') -Raw
    Assert-Equal ($launchCheck.Contains('r"SOFTWARE\Raspberry X OS"') -and $launchCheck.Contains('"InstalledFromIso"')) $true 'the app looks for the same mark'
    # Without -DryRun the tweaker must stop on this PC before it changes anything or asks for rights.
    if (-not (Test-Path 'HKLM:\SOFTWARE\Raspberry X OS')) {
        $tweakerText = Get-Content -LiteralPath (Join-Path $payloadDir 'Tweaker.ps1') -Raw
        $guardAt = $tweakerText.IndexOf('-not (Test-RaspberryXOS)) {')
        Assert-Equal ($guardAt -gt 0 -and $guardAt -lt $tweakerText.IndexOf('-not (Test-IsAdministrator)) {')) $true 'the tweaker checks for Raspberry X OS before it asks for administrator rights'
    }
    $firstLogonCommands = @($xml.SelectNodes('//u:FirstLogonCommands/u:SynchronousCommand/u:CommandLine', $ns) | ForEach-Object { $_.InnerText })
    Assert-Equal $firstLogonCommands.Count 1 'autounattend first-logon command count'
    Assert-Equal (@($firstLogonCommands | Where-Object { $_ -like '*FirstLaunch.cmd*' }).Count) 0 'autounattend has no CMD launcher'
    Assert-Equal (@($firstLogonCommands | Where-Object { $_ -like '*C:\RaspberryX\FirstLogonSetup.cmd*' }).Count) 1 'autounattend first-logon command runs FirstLogonSetup.cmd'
    $edition = $xml.SelectSingleNode('//u:ImageInstall/u:OSImage/u:InstallFrom/u:MetaData[u:Key="/IMAGE/INDEX"]/u:Value', $ns).InnerText
    Assert-Equal $edition '6' 'autounattend image index'
    $key = $xml.SelectSingleNode('//u:UserData/u:ProductKey/u:Key', $ns).InnerText
    Assert-Equal $key 'W269N-WFGWX-YVC9B-4J6C9-T83GX' 'autounattend Pro setup key'
}
catch {
    Assert-Equal $_.Exception.Message 'no XML error' 'autounattend.xml parses'
}

# 4. Power plan helper checks using pure functions from the tweaker.
$planAst = [System.Management.Automation.Language.Parser]::ParseFile($tweaker, [ref]$null, [ref]$null)
foreach ($fnName in @('ConvertFrom-PowerPlanText', 'Find-PowerPlan', 'Select-PowerPlan', 'Find-ExactPowerPlan')) {
    $fnAst = $planAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $fnName }, $true)
    if ($fnAst) { Invoke-Expression $fnAst.Extent.Text }
    else { Assert-Equal $true $false ('power plan helper present: ' + $fnName) }
}
$samplePlans = @(
    [pscustomobject]@{ Guid = '381b4222-f694-41f0-9685-ff5bb260df2e'; Name = 'Balanced' },
    [pscustomobject]@{ Guid = '7dd2d7ec-5327-4f1d-9f3f-66a1ae9e15e5'; Name = 'Ultimate Performance' },
    [pscustomobject]@{ Guid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'; Name = 'High performance' },
    [pscustomobject]@{ Guid = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e51'; Name = 'Raspberry X Low' },
    [pscustomobject]@{ Guid = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52'; Name = 'Raspberry X Balanced' },
    [pscustomobject]@{ Guid = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53'; Name = 'Raspberry X Ultimate' }
)
# Windows translates the list. On a German Windows no plan was found, so every apply made copies.
$germanPlans = @(ConvertFrom-PowerPlanText -Text "Bestehende Energieschemen (* Aktiv)`n-----------------------------------`nGUID des Energieschemas: 381b4222-f694-41f0-9685-ff5bb260df2e  (Ausbalanciert)`nGUID des Energieschemas: a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53  (Raspberry X Ultimate) *`nGUID des Energieschemas: 7dd2d7ec-5327-4f1d-9f3f-66a1ae9e15e5  (Mein Plan (alt))")
Assert-Equal $germanPlans.Count 3 'power plans are found on a German Windows'
Assert-Equal $germanPlans[2].Name 'Mein Plan (alt)' 'a plan name can have brackets'
Assert-Equal (Find-ExactPowerPlan -Plans $germanPlans -Name 'Raspberry X Ultimate' -Guid 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53').Name 'Raspberry X Ultimate' 'the Raspberry X plan is found on a German Windows'
$translatedUltimate = @([pscustomobject]@{ Guid = '7dd2d7ec-5327-4f1d-9f3f-66a1ae9e15e5'; Name = 'Ultimative Leistung'; IsUltimate = $true })
Assert-Equal (Select-PowerPlan -Plans $translatedUltimate -SelectedProfile 'High').NeedsDuplicate $false 'a translated Ultimate Performance plan is not copied again'
$pickHigh = Select-PowerPlan -Plans $samplePlans -SelectedProfile 'High'
Assert-Equal $pickHigh.Guid '7dd2d7ec-5327-4f1d-9f3f-66a1ae9e15e5' 'High fallback picks Ultimate Performance with a new GUID'
Assert-Equal $pickHigh.Name 'Ultimate Performance' 'High fallback picks Ultimate Performance name'
Assert-Equal $pickHigh.NeedsDuplicate $false 'High fallback uses an existing Ultimate Performance plan'
$pickLow = Select-PowerPlan -Plans $samplePlans -SelectedProfile 'Low'
Assert-Equal $pickLow.Guid '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' 'Low fallback picks High performance'
$pickBalanced = Select-PowerPlan -Plans $samplePlans -SelectedProfile 'Balanced'
Assert-Equal $pickBalanced.Name 'High performance' 'Balanced fallback picks High performance'
$plansNoUltimate = @($samplePlans | Where-Object { $_.Name -ne 'Ultimate Performance' })
$pickMissing = Select-PowerPlan -Plans $plansNoUltimate -SelectedProfile 'High'
Assert-Equal $pickMissing.NeedsDuplicate $true 'High fallback asks to create Ultimate Performance when missing'
Assert-Equal $pickMissing.FallbackGuid '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' 'Ultimate Performance fallback is High performance'
$pickLaptopHigh = Select-PowerPlan -Plans $samplePlans -SelectedProfile 'High' -UseUltimate $false
Assert-Equal $pickLaptopHigh.Name 'High performance' 'laptop fallback stays on High performance'
$foundByName = Find-PowerPlan -Plans $samplePlans -Wanted 'Ultimate Performance'
Assert-Equal $foundByName.Guid '7dd2d7ec-5327-4f1d-9f3f-66a1ae9e15e5' 'custom power plan matched by name'
$foundByGuid = Find-PowerPlan -Plans $samplePlans -Wanted '{7dd2d7ec-5327-4f1d-9f3f-66a1ae9e15e5}'
Assert-Equal $foundByGuid.Name 'Ultimate Performance' 'custom power plan matched by GUID with braces'
$foundByPart = Find-PowerPlan -Plans $samplePlans -Wanted 'High perf'
Assert-Equal $foundByPart.Guid '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' 'custom power plan matched by part of the name'
$foundRaspberry = Find-PowerPlan -Plans $samplePlans -Wanted 'Raspberry X Low'
Assert-Equal $foundRaspberry.Guid 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e51' 'Raspberry X Low matched by name'
$foundRaspberryBalanced = Find-PowerPlan -Plans $samplePlans -Wanted 'Raspberry X Balanced'
Assert-Equal $foundRaspberryBalanced.Guid 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52' 'Raspberry X Balanced matched by name'
$foundRaspberryUltimate = Find-PowerPlan -Plans $samplePlans -Wanted 'Raspberry X Ultimate'
Assert-Equal $foundRaspberryUltimate.Guid 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53' 'Raspberry X Ultimate matched by name'
$foundNone = Find-PowerPlan -Plans $samplePlans -Wanted 'Plan That Does Not Exist'
Assert-Equal ($null -eq $foundNone) $true 'unknown custom power plan returns nothing'
$exactByGuid = Find-ExactPowerPlan -Plans $samplePlans -Name '' -Guid 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53'
Assert-Equal $exactByGuid.Name 'Raspberry X Ultimate' 'exact plan match by GUID'
$exactByName = Find-ExactPowerPlan -Plans $samplePlans -Name 'Raspberry X Balanced' -Guid ''
Assert-Equal $exactByName.Guid 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52' 'exact plan match by name'
$exactNone = Find-ExactPowerPlan -Plans $samplePlans -Name 'Raspberry' -Guid ''
Assert-Equal ($null -eq $exactNone) $true 'exact plan match ignores partial names'

# 5. Dry-run plan tests with simulated hardware.
$hostBefore = Get-HostSnapshot

Invoke-PlanTest -Name 'low_hdd_laptop' -ProfileArg 'Auto' -ExpectSelected 'Low' -ExpectRecommended 'Low' -ExpectSysMain $true -ExpectHags 1 -ExpectThrottle 0 -ExpectBackground 1 -ExpectHibernate $false -ExpectRegistryCount 248 -Hardware (New-HardwareFixture -Name 'low_hdd_laptop' -Ram 4 -Logical 2 -IsLaptop $true -SlowDisk $true -FastDisk $false -Hags $true)
Invoke-PlanTest -Name 'low_4gb_ssd_desktop' -ProfileArg 'Auto' -ExpectSelected 'Low' -ExpectRecommended 'Low' -ExpectSysMain $false -ExpectHags 1 -ExpectThrottle 1 -ExpectBackground 1 -ExpectHibernate $true -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'low_4gb_ssd_desktop' -Ram 4 -Logical 4 -Hags $true)
Invoke-PlanTest -Name 'balanced_8gb' -ProfileArg 'Auto' -ExpectSelected 'Balanced' -ExpectRecommended 'Balanced' -ExpectSysMain $false -ExpectHags 1 -ExpectThrottle 1 -ExpectBackground 1 -ExpectHibernate $true -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'balanced_8gb' -Ram 8 -Logical 4 -Hags $true)
Invoke-PlanTest -Name 'high_16gb' -ProfileArg 'Auto' -ExpectSelected 'High' -ExpectRecommended 'High' -ExpectSysMain $false -ExpectHags 2 -ExpectThrottle 1 -ExpectBackground 1 -ExpectHibernate $true -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'high_16gb' -Ram 16 -Logical 8 -Hags $true)
Invoke-PlanTest -Name 'high_vm' -ProfileArg 'Auto' -ExpectSelected 'High' -ExpectRecommended 'High' -ExpectSysMain $false -ExpectHags $null -ExpectThrottle 1 -ExpectBackground 1 -ExpectHibernate $true -ExpectRegistryCount 249 -Hardware (New-HardwareFixture -Name 'high_vm' -Ram 16 -Logical 8 -IsVm $true -Hags $false)
Invoke-PlanTest -Name 'high_16gb_laptop' -ProfileArg 'Auto' -ExpectSelected 'High' -ExpectRecommended 'High' -ExpectSysMain $false -ExpectHags 2 -ExpectThrottle 0 -ExpectBackground 1 -ExpectHibernate $false -ExpectRegistryCount 248 -Hardware (New-HardwareFixture -Name 'high_16gb_laptop' -Ram 16 -Logical 8 -IsLaptop $true -Hags $true)
Invoke-PlanTest -Name 'balanced_16gb_6threads' -ProfileArg 'Auto' -ExpectSelected 'Balanced' -ExpectRecommended 'Balanced' -ExpectSysMain $false -ExpectHags 1 -ExpectThrottle 1 -ExpectBackground 1 -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'balanced_16gb_6threads' -Ram 16 -Logical 6 -Hags $true)
Invoke-PlanTest -Name 'low_32gb_hdd' -ProfileArg 'Auto' -ExpectSelected 'Low' -ExpectRecommended 'Low' -ExpectSysMain $true -ExpectHags 1 -ExpectThrottle 1 -ExpectBackground 1 -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'low_32gb_hdd' -Ram 32 -Logical 16 -SlowDisk $true -FastDisk $false -Hags $true)
Invoke-PlanTest -Name 'low_vm_4gb' -ProfileArg 'Auto' -ExpectSelected 'Low' -ExpectRecommended 'Low' -ExpectSysMain $false -ExpectHags $null -ExpectThrottle 1 -ExpectBackground 1 -ExpectRegistryCount 249 -Hardware (New-HardwareFixture -Name 'low_vm_4gb' -Ram 4 -Logical 2 -IsVm $true -Hags $false)
Invoke-PlanTest -Name 'override_high_to_low' -ProfileArg 'Low' -ExpectSelected 'Low' -ExpectRecommended 'High' -ExpectSysMain $false -ExpectHags 1 -ExpectThrottle 1 -ExpectBackground 1 -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'override_high_to_low' -Ram 32 -Logical 16 -Hags $true)
Invoke-PlanTest -Name 'override_high_to_balanced' -ProfileArg 'Balanced' -ExpectSelected 'Balanced' -ExpectRecommended 'High' -ExpectSysMain $false -ExpectHags 1 -ExpectThrottle 1 -ExpectBackground 1 -ExpectRegistryCount 250 -Hardware (New-HardwareFixture -Name 'override_high_to_balanced' -Ram 32 -Logical 16 -Hags $true)
Invoke-CustomPowerPlanTest
Invoke-TweakCheckTest
Invoke-DisabledTweaksTest
Invoke-WindowsOptionsTest

$hostAfter = Get-HostSnapshot
Assert-Equal $hostAfter $hostBefore 'host registry sample values and power plan list did not change during dry runs'

Write-Host ''
Write-Host ('Payload checks: {0} passed, {1} failed' -f $script:Pass, $script:Fail) -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
if ($script:Fail -gt 0) {
    $script:Failures | ForEach-Object { Write-Host ('  - ' + $_) -ForegroundColor Red }
    exit 1
}
exit 0
