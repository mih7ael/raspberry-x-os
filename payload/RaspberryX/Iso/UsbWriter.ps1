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
$dism = Join-Path $env:SystemRoot 'System32\dism.exe'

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

function Test-WimPart {
    # Reads a part of the Windows image again and compares it with the checksums that DISM saved in it:
    # one SHA-1 value for every 10 MB between the header (208 bytes) and the end of the file table.
    param([string]$File)
    $stream = New-Object System.IO.FileStream($File, 'Open', 'Read', 'Read', 1048576, 'SequentialScan')
    $sha = New-Object System.Security.Cryptography.SHA1CryptoServiceProvider
    try {
        $reader = New-Object System.IO.BinaryReader($stream)
        $stream.Position = 48
        $end = $reader.ReadInt64() -band 0xFFFFFFFFFFFFFF
        $end += $reader.ReadInt64()
        $stream.Position = 124
        $size = $reader.ReadInt64() -band 0xFFFFFFFFFFFFFF
        $place = $reader.ReadInt64()
        if ($size -lt 32 -or $place + $size -gt $stream.Length -or $end -le 208 -or $end -gt $stream.Length) { return $false }
        $stream.Position = $place
        $null = $reader.ReadInt32()
        $count = $reader.ReadInt32()
        $chunk = $reader.ReadInt32()
        if ($chunk -lt 1MB -or $chunk -gt 256MB -or $count -ne [math]::Ceiling(($end - 208) / $chunk) -or $size -lt 12 + 20 * [long]$count) { return $false }
        $sums = $reader.ReadBytes(20 * $count)
        $stream.Position = 208
        $buffer = New-Object byte[] $chunk
        for ($i = 0; $i -lt $count; $i++) {
            $need = [int][math]::Min([long]$chunk, $end - $stream.Position)
            $have = 0
            while ($have -lt $need) {
                $n = $stream.Read($buffer, $have, $need - $have)
                if ($n -le 0) { return $false }
                $have += $n
            }
            if ([BitConverter]::ToString($sha.ComputeHash($buffer, 0, $need)) -ne [BitConverter]::ToString($sums, 20 * $i, 20)) { return $false }
        }
        return $true
    }
    finally { $sha.Dispose(); $stream.Dispose() }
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
        $null = [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($target))
        [System.IO.File]::Copy($file.FullName, $target, $true)
        [System.IO.File]::SetAttributes($target, 'Normal')
        $done += $file.Length
        Send-Percent 'write' $done $total
    }
    $parts = Join-Path $stick 'sources\install.swm'
    $job = Start-Process -FilePath $dism -ArgumentList @('/English', '/Split-Image', ('"/ImageFile:{0}"' -f (Join-Path $from 'sources\install.wim')), ('"/SWMFile:{0}"' -f $parts), '/FileSize:3800', '/CheckIntegrity') -PassThru -NoNewWindow -RedirectStandardOutput ([System.IO.Path]::GetTempFileName())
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
    $made = @(Get-ChildItem -Path (Join-Path $stick 'sources\install*.swm'))
    # Every part knows how many there are (byte 42), so a missing one is noticed.
    $count = if ($made.Count) { $head = New-Object byte[] 44; $stream = [System.IO.File]::OpenRead($made[0].FullName); $null = $stream.Read($head, 0, 44); $stream.Dispose(); [BitConverter]::ToUInt16($head, 42) } else { 0 }
    if (-not $made.Count -or $count -ne $made.Count -or @($made | Where-Object { -not (Test-WimPart $_.FullName) }).Count) { throw 'The data on the USB stick is damaged. Try another stick.' }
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
