#Requires -Version 5.1
<#
.SYNOPSIS
    Builds the three Raspberry X .pow files from Tweaks\Overall\RaspberryX-Plans.psd1.

.DESCRIPTION
    Needs administrator rights. For each plan (Raspberry X Low, Raspberry X Balanced,
    Raspberry X Ultimate) it creates one temporary plan from the hidden Ultimate
    Performance template, renames it, applies every AC and DC value from the definition,
    exports the plan to its .pow file, deletes the temporary plan, then imports the .pow
    into the fixed plan GUID as a test, checks the name, deletes the test plan, and at the
    end confirms that the host power plan list and active plan are unchanged.

    The active plan is never changed. Run this only after editing RaspberryX-Plans.psd1.
    The output files are written next to the definition in payload\RaspberryX\Tweaks\Overall.
#>
[CmdletBinding()]
param(
    [string]$DefinitionPath = '',
    [string]$LogPath = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $DefinitionPath) {
    $DefinitionPath = Join-Path $root 'payload\RaspberryX\Tweaks\Overall\RaspberryX-Plans.psd1'
}
if (-not $LogPath) {
    $LogPath = Join-Path $root 'work\power-plan-export.log'
}
$DefinitionPath = [System.IO.Path]::GetFullPath($DefinitionPath)
$outputDir = Split-Path -Parent $DefinitionPath
$logDir = Split-Path -Parent $LogPath
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Force -Path $logDir | Out-Null }
Set-Content -LiteralPath $LogPath -Value '' -Encoding UTF8

function Write-Log {
    param([string]$Message)
    $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
    Write-Host $Message
}

function Test-IsAdministrator {
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-Plans {
    $plans = @()
    $text = (@(& powercfg.exe /list 2>&1) -join "`n")
    foreach ($line in ($text -split "`n")) {
        if ($line -match 'Power Scheme GUID:\s*([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\s*(?:\(([^)]*)\))?') {
            $plans += [pscustomobject]@{ Guid = $Matches[1].ToLower(); Name = ([string]$Matches[2]).Trim() }
        }
    }
    return @($plans)
}

function Get-ActiveGuid {
    $text = (@(& powercfg.exe /getactivescheme 2>&1) -join "`n")
    if ($text -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
        return $Matches[1].ToLower()
    }
    return ''
}

function Invoke-PowerCfg {
    param([string[]]$Arguments, [switch]$Yes)
    if ($Yes) {
        $out = @('Y' | & powercfg.exe @Arguments 2>&1)
    }
    else {
        $out = @(& powercfg.exe @Arguments 2>&1)
    }
    return [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = (($out | ForEach-Object { [string]$_ }) -join ' ') }
}

if (-not (Test-IsAdministrator)) {
    Write-Host 'This script needs administrator rights. Run it from an elevated PowerShell.' -ForegroundColor Red
    exit 1
}
if (-not (Test-Path -LiteralPath $DefinitionPath -PathType Leaf)) {
    Write-Host ('Plan definition not found: ' + $DefinitionPath) -ForegroundColor Red
    exit 1
}

$definition = Import-PowerShellDataFile -LiteralPath $DefinitionPath
$templateGuid = ([string]$definition.TemplateGuid).ToLower()
$plansDef = @($definition.Plans)
if (-not $templateGuid -or $plansDef.Count -ne 3) {
    Write-Host 'The plan definition must have TemplateGuid and exactly 3 plans.' -ForegroundColor Red
    exit 1
}
$expectedNames = @('Raspberry X Low', 'Raspberry X Balanced', 'Raspberry X Ultimate')
$expectedKeys = @('Low', 'Balanced', 'High')
for ($i = 0; $i -lt 3; $i++) {
    if ([string]$plansDef[$i].Key -ne $expectedKeys[$i] -or [string]$plansDef[$i].Name -ne $expectedNames[$i]) {
        Write-Host ('Plan {0} must be {1} / {2}.' -f $i, $expectedKeys[$i], $expectedNames[$i]) -ForegroundColor Red
        exit 1
    }
}

$before = @(Get-Plans)
$beforeGuids = @($before | ForEach-Object { $_.Guid })
$activeBefore = Get-ActiveGuid
Write-Log ('Plan definition: ' + $DefinitionPath)
Write-Log ('Active plan before: ' + $activeBefore)
Write-Log ('Plans before: ' + (($before | ForEach-Object { '{0} ({1})' -f $_.Name, $_.Guid }) -join '; '))

$createdScratch = New-Object System.Collections.Generic.List[string]
$createdTest = New-Object System.Collections.Generic.List[string]
$exported = 0
$failed = $false
$failureMessage = ''

try {
    foreach ($plan in $plansDef) {
        $planName = [string]$plan.Name
        $planGuid = ([string]$plan.PlanGuid).ToLower()
        $exportFile = [string]$plan.ExportFile
        $description = [string]$plan.Description
        $settings = @($plan.Settings)
        if (-not $planGuid -or -not $exportFile -or $settings.Count -eq 0) {
            throw ('Plan {0} is missing PlanGuid, ExportFile or Settings.' -f $planName)
        }
        $outputPath = Join-Path $outputDir $exportFile
        Write-Log ('--- ' + $planName + ' -> ' + $outputPath)
        if (@($before | Where-Object { $_.Guid -eq $planGuid }).Count -gt 0) {
            throw ('Plan GUID already exists on this PC before export: ' + $planGuid)
        }

        # 1. Create a temporary plan from the hidden Ultimate Performance template.
        $r = Invoke-PowerCfg @('/duplicatescheme', $templateGuid)
        $after = @(Get-Plans)
        $new = @($after | Where-Object { $beforeGuids -notcontains $_.Guid -and -not $createdScratch.Contains($_.Guid) }) | Select-Object -First 1
        if (-not $new) { throw ('powercfg /duplicatescheme did not create a plan: ' + $r.Output) }
        $scratchGuid = $new.Guid
        $createdScratch.Add($scratchGuid)

        # 2. Rename it.
        $r = Invoke-PowerCfg @('/changename', $scratchGuid, $planName, $description)
        if ($r.ExitCode -ne 0) { throw ('powercfg /changename failed: ' + $r.Output) }

        # 3. Apply every AC and DC value from the definition.
        $ok = 0
        $fail = 0
        foreach ($setting in $settings) {
            $ra = Invoke-PowerCfg @('/setacvalueindex', $scratchGuid, [string]$setting.Sub, [string]$setting.Id, [string]$setting.AC)
            $rd = Invoke-PowerCfg @('/setdcvalueindex', $scratchGuid, [string]$setting.Sub, [string]$setting.Id, [string]$setting.DC)
            if ($ra.ExitCode -eq 0) { $ok++ } else { $fail++; Write-Log ('AC setting rejected: ' + $setting.Name + ' - ' + $ra.Output) }
            if ($rd.ExitCode -eq 0) { $ok++ } else { $fail++; Write-Log ('DC setting rejected: ' + $setting.Name + ' - ' + $rd.Output) }
        }
        Write-Log ('Settings applied: {0}; rejected: {1}' -f $ok, $fail)
        if ($fail -gt 0) { throw ('Some settings were rejected for ' + $planName) }

        # 4. Export the plan.
        if (Test-Path -LiteralPath $outputPath) { Remove-Item -LiteralPath $outputPath -Force }
        $r = Invoke-PowerCfg @('/export', $outputPath, $scratchGuid)
        if ($r.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $outputPath)) { throw ('powercfg /export failed: ' + $r.Output) }
        $bytes = [System.IO.File]::ReadAllBytes($outputPath)
        $magic = [System.Text.Encoding]::ASCII.GetString($bytes, 0, 4)
        Write-Log ('Exported: {0} ({1} bytes, header {2})' -f $outputPath, $bytes.Length, $magic)
        if ($magic -ne 'regf' -or $bytes.Length -lt 1000) { throw 'The exported file is not a valid registry hive (.pow).' }

        # 5. Remove the temporary plan.
        $null = Invoke-PowerCfg @('/delete', $scratchGuid) -Yes
        if (@(Get-Plans | Where-Object { $_.Guid -eq $scratchGuid }).Count -gt 0) { throw ('Temporary plan still present: ' + $scratchGuid) }
        $createdScratch.Remove($scratchGuid)
        Write-Log ('Temporary plan deleted: ' + $scratchGuid)

        # 6. Import test: load the .pow into the fixed PlanGuid, check the name, then delete it.
        $tempCopy = Join-Path $env:TEMP ('RaspberryX-' + [string]$plan.Key + '-import-test.pow')
        try {
            [System.IO.File]::WriteAllBytes($tempCopy, [System.IO.File]::ReadAllBytes($outputPath))
            $r = Invoke-PowerCfg @('/import', $tempCopy, $planGuid)
            $plansNow = @(Get-Plans)
            $imported = @($plansNow | Where-Object { $_.Guid -eq $planGuid }) | Select-Object -First 1
            if (-not $imported) { throw ('Import test failed: ' + $r.Output) }
            $createdTest.Add($planGuid)
            Write-Log ('Import test OK: {0} ({1})' -f $imported.Name, $imported.Guid)
            if ($imported.Name -ne $planName) { throw ('Import test name mismatch: ' + $imported.Name) }
        }
        finally {
            Remove-Item -LiteralPath $tempCopy -Force -ErrorAction SilentlyContinue
            $null = Invoke-PowerCfg @('/delete', $planGuid) -Yes
            if (@(Get-Plans | Where-Object { $_.Guid -eq $planGuid }).Count -eq 0) {
                $createdTest.Remove($planGuid)
                Write-Log ('Import-test plan deleted: ' + $planGuid)
            }
        }
        $exported++
    }
}
catch {
    $failed = $true
    $failureMessage = $_.Exception.Message
    Write-Log ('ERROR: ' + $failureMessage)
}
finally {
    foreach ($guid in @($createdTest)) {
        $null = Invoke-PowerCfg @('/delete', $guid) -Yes
        if (@(Get-Plans | Where-Object { $_.Guid -eq $guid }).Count -gt 0) { Write-Log ('WARNING: test plan still present: ' + $guid) }
        else { Write-Log ('Cleaned up test plan: ' + $guid) }
    }
    foreach ($guid in @($createdScratch)) {
        $null = Invoke-PowerCfg @('/delete', $guid) -Yes
        if (@(Get-Plans | Where-Object { $_.Guid -eq $guid }).Count -gt 0) { Write-Log ('WARNING: temporary plan still present: ' + $guid) }
        else { Write-Log ('Cleaned up temporary plan: ' + $guid) }
    }
}

# 7. Confirm the host is back to its original power plan state.
$after = @(Get-Plans)
$afterGuids = @($after | ForEach-Object { $_.Guid })
$activeAfter = Get-ActiveGuid
$listSame = (($beforeGuids -join ',') -eq ($afterGuids -join ','))
Write-Log ('Active plan after: ' + $activeAfter + ' (unchanged: ' + ($activeAfter -eq $activeBefore) + ')')
Write-Log ('Plan list unchanged: ' + $listSame)
if (-not $listSame -or $activeAfter -ne $activeBefore) {
    Write-Log 'ERROR: Host power plan state changed. Check powercfg /list.'
    exit 1
}
if ($failed -or $exported -ne 3) {
    Write-Log ('FAILED: exported {0} of 3 plans. {1}' -f $exported, $failureMessage)
    exit 1
}
Write-Log ('DONE: exported {0} plans.' -f $exported)
exit 0
