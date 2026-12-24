#Requires -Version 5.1
<#
.SYNOPSIS
    Writes a Raspberry X OS ISO to a USB stick that starts old PCs (BIOS) and new ones (UEFI).

.DESCRIPTION
    Used by Raspberry X Manager. ERASES THE STICK. Only USB drives are accepted, never a drive with
    Windows, and the number, the ID and the size must still be the ones the user confirmed.
    FAT32 starts on every PC but holds no file over 4 GB, so the Windows image is split. Windows
    Setup reads split images by itself.
    Output: one JSON object per line, like IsoBuilder.ps1.
#>
[CmdletBinding()]
param(
    [switch]$List,
    [string]$IsoFile = '',
    [int]$Disk = -1,
    [string]$Id = '',
    [long]$Size = 0,
    [switch]$Cleanup
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$wimlib = Join-Path $PSScriptRoot 'wimlib-imagex.exe'

function Send {
    param($Data)
    [Console]::Out.WriteLine(([pscustomobject]$Data | ConvertTo-Json -Compress -Depth 4))
    [Console]::Out.Flush()
}

function Test-UsbStick {
    # The only place that decides whether a drive may be erased.
    # 16 GB is needed. Windows counts such a stick as 14.3 to 14.9 GB, so the limit is 14.
    param($Drive)
    return [bool]($Drive -and [string]$Drive.BusType -eq 'USB' -and -not $Drive.IsBoot -and -not $Drive.IsSystem -and
        [int]$Drive.Number -ne 0 -and [long]$Drive.Size -ge 14GB -and [long]$Drive.Size -le 2TB)
}

function Get-DiskId {
    param($Drive)
    return ('{0}|{1}' -f ([string]$Drive.UniqueId).Trim(), ([string]$Drive.SerialNumber).Trim())
}

function Send-Percent {
    param([string]$Stage, [long]$Done, [long]$All)
    # The types are needed: with a plain 1 PowerShell uses Int32, and an ISO is bigger than that.
    $percent = [int][math]::Min([double]99, [math]::Floor([double]$Done * 100 / [math]::Max([long]1, $All)))
    if ($percent -ne $script:lastPercent) { $script:lastPercent = $percent; Send @{ stage = $Stage; percent = $percent } }
}

$mounted = $false
$erased = $false
try {
    if ($List) {
        $found = @(Get-Disk | Where-Object { Test-UsbStick $_ } | ForEach-Object {
                $letters = @(Get-Partition -DiskNumber $_.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | ForEach-Object { $_.DriveLetter + ':' })
                [pscustomobject]@{ disk = [int]$_.Number; id = (Get-DiskId $_); name = ([string]$_.FriendlyName).Trim(); size = [long]$_.Size; letters = ($letters -join ', ') }
            })
        Send @{ ok = $true; sticks = $found }
        exit 0
    }
    if ($Cleanup) {
        if ((Get-DiskImage -ImagePath $IsoFile).Attached) { Dismount-DiskImage -ImagePath $IsoFile | Out-Null }
        Send @{ ok = $true }
        exit 0
    }

    # Everything that can go wrong is checked before the stick is erased.
    if (-not (Test-Path -LiteralPath $IsoFile -PathType Leaf)) { throw 'The ISO was not found.' }
    $image = Get-DiskImage -ImagePath $IsoFile
    if (-not $image.Attached) { $image = Mount-DiskImage -ImagePath $IsoFile -StorageType ISO -Access ReadOnly -PassThru; $mounted = $true }
    $letter = $null
    for ($i = 0; $i -lt 40 -and -not $letter; $i++) {
        $letter = (Get-DiskImage -ImagePath $IsoFile | Get-Volume).DriveLetter
        if (-not $letter) { Start-Sleep -Milliseconds 250 }
    }
    if (-not $letter) { throw 'Windows could not open the ISO.' }
    $from = '{0}:\' -f $letter
    foreach ($need in @('autounattend.xml', 'bootmgr', 'efi\boot\bootx64.efi', 'sources\boot.wim', 'sources\install.wim')) {
        if (-not (Test-Path -LiteralPath (Join-Path $from $need))) { throw 'This is not a Raspberry X OS ISO. Make one here first.' }
    }
    $all = @(Get-ChildItem -LiteralPath $from -Recurse -File -Force)
    $files = @($all | Where-Object { $_.FullName -ne (Join-Path $from 'sources\install.wim') })
    $total = [long]($all | Measure-Object Length -Sum).Sum
    if (@($files | Where-Object { $_.Length -ge 4GB }).Count) { throw 'This ISO has another file over 4 GB.' }

    $drive = Get-Disk -Number $Disk
    if (-not (Test-UsbStick $drive) -or (Get-DiskId $drive) -ne $Id -or [long]$drive.Size -ne $Size) { throw 'The USB stick changed. Choose it again.' }
    if ($drive.IsReadOnly) { throw 'This USB stick is write-protected.' }
    if ([long]$drive.Size -lt $total + 500MB) { throw ('This USB stick is too small. {0} GB are needed.' -f [math]::Ceiling(($total + 500MB) / 1GB)) }
    $onStick = @(Get-Partition -DiskNumber $Disk -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | ForEach-Object { [string]$_.DriveLetter })
    if ($onStick -contains $IsoFile.Substring(0, 1) -or $onStick -contains $PSScriptRoot.Substring(0, 1)) { throw 'The ISO is on this USB stick. Copy it to the PC first.' }

    Send @{ stage = 'erase'; percent = -1 }
    $erased = $true
    if ([string]$drive.PartitionStyle -ne 'RAW') { Clear-Disk -Number $Disk -RemoveData -RemoveOEM -Confirm:$false }
    if ([string](Get-Disk -Number $Disk).PartitionStyle -eq 'RAW') { Initialize-Disk -Number $Disk -PartitionStyle MBR }
    elseif ([string](Get-Disk -Number $Disk).PartitionStyle -ne 'MBR') { Set-Disk -Number $Disk -PartitionStyle MBR }
    # Windows formats FAT32 only up to 32 GB. That is enough.
    $space = [long](Get-Disk -Number $Disk).LargestFreeExtent
    $partition = if ($space -gt 32GB) { New-Partition -DiskNumber $Disk -Size (32GB - 64MB) -IsActive -AssignDriveLetter } else { New-Partition -DiskNumber $Disk -UseMaximumSize -IsActive -AssignDriveLetter }
    $volume = $partition | Format-Volume -FileSystem FAT32 -NewFileSystemLabel 'RASPBERRYX' -Confirm:$false
    $stick = '{0}:\' -f (Get-Partition -DiskNumber $Disk -PartitionNumber $partition.PartitionNumber).DriveLetter
    if ($volume.FileSystem -ne 'FAT32' -or -not (Test-Path -LiteralPath $stick)) { throw 'The USB stick could not be formatted.' }

    $done = [long]0
    foreach ($file in $files) {
        $target = Join-Path $stick $file.FullName.Substring($from.Length)
        New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force -ErrorAction SilentlyContinue | Out-Null
        [System.IO.File]::Copy($file.FullName, $target, $true)
        [System.IO.File]::SetAttributes($target, 'Normal')
        $done += $file.Length
        Send-Percent 'write' $done $total
    }
    $parts = Join-Path $stick 'sources\install.swm'
    $job = Start-Process -FilePath $wimlib -ArgumentList @('split', ('"{0}"' -f (Join-Path $from 'sources\install.wim')), ('"{0}"' -f $parts), '3800') -PassThru -NoNewWindow -RedirectStandardOutput ([System.IO.Path]::GetTempFileName())
    $null = $job.Handle
    while (-not $job.WaitForExit(1500)) {
        $written = [long](Get-ChildItem -Path (Join-Path $stick 'sources\install*.swm') -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Send-Percent 'write' ($done + $written) $total
    }
    if ($job.ExitCode -ne 0) { throw 'Windows could not be copied to the USB stick.' }

    # Start code for old PCs. New PCs use the efi folder.
    $bootsect = Join-Path $from 'boot\bootsect.exe'
    if (Test-Path -LiteralPath $bootsect) { & $bootsect /nt60 $stick.Substring(0, 2) /mbr /force | Out-Null }

    Send @{ stage = 'check'; percent = -1 }
    foreach ($file in $files) {
        if ((Get-Item -LiteralPath (Join-Path $stick $file.FullName.Substring($from.Length)) -Force).Length -ne $file.Length) { throw 'The USB stick is not complete. Try another stick.' }
    }
    $ErrorActionPreference = 'Continue'
    & $wimlib verify $parts ('--ref=' + (Join-Path $stick 'sources\install*.swm')) 2>&1 | Out-Null
    $bad = $LASTEXITCODE -ne 0
    $ErrorActionPreference = 'Stop'
    if ($bad) { throw 'The data on the USB stick is damaged. Try another stick.' }
    Write-VolumeCache -DriveLetter $stick.Substring(0, 1) -ErrorAction SilentlyContinue
    # The same as "Eject" in Explorer.
    $ejected = $false
    try {
        (New-Object -ComObject Shell.Application).Namespace(17).ParseName($stick).InvokeVerb('Eject')
        for ($i = 0; $i -lt 20 -and -not $ejected; $i++) { Start-Sleep -Milliseconds 500; $ejected = -not (Test-Path -LiteralPath $stick) }
    }
    catch { $ejected = $false }
    Send @{ ok = $true; path = $stick.Substring(0, 2); ejected = $ejected }
}
catch {
    Send @{ ok = $false; message = ($_.Exception.Message + $(if ($erased) { ' The stick was already erased.' } else { '' })); line = $_.InvocationInfo.ScriptLineNumber }
    exit 1
}
finally {
    if ($mounted) { Dismount-DiskImage -ImagePath $IsoFile -ErrorAction SilentlyContinue | Out-Null }
}
