#Requires -Version 5.1
<#
.SYNOPSIS
    Makes a Raspberry X OS ISO from an original Windows 11 ISO of Microsoft.

.DESCRIPTION
    Used by Raspberry X Manager. The original ISO is only read. The new ISO has the app
    next to the unchanged Windows and an answer file, so Windows installs without a Microsoft account and
    opens the app at the first sign-in. Windows Setup copies everything below sources\$OEM$\$1 to C:\ and
    everything below sources\$OEM$\$$ to C:\Windows. Uses only tools of Windows (DISM, WIMGAPI, IMAPI), because Smart App Control
    blocks programs that are not signed.
    Every line of the output is one JSON object: { stage, percent } while it works and
    { ok, message, ... } at the end.

.PARAMETER Inspect
    Only reads the ISO and says what is in it.

.PARAMETER NetworkDrivers
    Adds the Wi-Fi and Ethernet drivers of this PC, so the new Windows is online right away.

.PARAMETER Choices
    What the user chose in the app, as JSON in Base64 (UTF-8), so no name can be read as a parameter:
    { userName, pcName, timeZone, keyboard, keep: [app names that stay], removeEdge, browser, launcher, files,
    windows: { option key: value } }.
    Everything is optional.

.PARAMETER Cleanup
    Removes what a stopped build left behind.
#>
[CmdletBinding()]
param(
    [string]$SourceIso = '',
    [switch]$NetworkDrivers,
    [string]$OutputIso = '',
    [string]$Choices = '',
    [switch]$Inspect,
    [switch]$CheckMade,
    [switch]$Cleanup
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$appRoot = Split-Path -Parent $PSScriptRoot
$dism = Join-Path $env:SystemRoot 'System32\dism.exe'
$workDir = if ($OutputIso) { $OutputIso + '.work' } else { '' }
$partFile = if ($OutputIso) { $OutputIso + '.part.iso' } else { '' }

function Send {
    param($Data)
    [Console]::Out.WriteLine(([pscustomobject]$Data | ConvertTo-Json -Compress -Depth 4))
    [Console]::Out.Flush()
}

function Find-Part {
    # The setup file keeps these files in Iso, the ISO next to the app and the project one folder higher.
    param([string]$Name, [switch]$Optional)
    foreach ($folder in @($PSScriptRoot, $appRoot, (Split-Path -Parent $appRoot))) {
        $path = Join-Path $folder $Name
        if (Test-Path -LiteralPath $path) { return $path }
    }
    if (-not $Optional) { throw ('A file of the app is missing: ' + $Name) }
}

function Mount-Iso {
    # Returns the drive of the ISO and remembers whether this script has to eject it.
    param([string]$Path)
    $image = Get-DiskImage -ImagePath $Path
    $mine = -not $image.Attached
    if ($mine) { $image = Mount-DiskImage -ImagePath $Path -StorageType ISO -Access ReadOnly -PassThru }
    for ($i = 0; $i -lt 40; $i++) {
        $letter = (Get-DiskImage -ImagePath $Path | Get-Volume).DriveLetter
        if ($letter) { return [pscustomobject]@{ Root = ('{0}:\' -f $letter); Path = $Path; Mine = $mine } }
        Start-Sleep -Milliseconds 250
    }
    if ($mine) { Dismount-DiskImage -ImagePath $Path | Out-Null }
    throw 'Windows could not open the ISO.'
}

function Dismount-Iso {
    param($Mounted)
    if ($Mounted -and $Mounted.Mine) { Dismount-DiskImage -ImagePath $Mounted.Path -ErrorAction SilentlyContinue | Out-Null }
}

function Invoke-Dism {
    param([string[]]$Arguments, [string]$What)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $output = @(& $dism /English @Arguments 2>&1 | ForEach-Object { [string]$_ })
    $code = $LASTEXITCODE
    $ErrorActionPreference = $old
    if ($code -ne 0) { throw ('{0} {1}' -f $What, ((@($output | Where-Object { $_.Trim() -and $_ -notmatch '^\[|DISM log file' }) | Select-Object -Last 2) -join ' ')) }
    return $output
}

function Read-WimXml {
    # The description of a Windows image. It is plain text (UTF-16) at the place that byte 72 of the file names.
    param([string]$File)
    $stream = [System.IO.File]::Open($File, 'Open', 'Read', 'Read')
    try {
        $reader = New-Object System.IO.BinaryReader($stream)
        if ([System.Text.Encoding]::ASCII.GetString($reader.ReadBytes(5)) -ne 'MSWIM') { throw 'The Windows image could not be read.' }
        $stream.Position = 72
        $size = $reader.ReadInt64() -band 0xFFFFFFFFFFFFFF
        $place = $reader.ReadInt64()
        if ($size -lt 2 -or $size -gt 64MB -or $place -lt 208 -or $place + $size -gt $stream.Length) { throw 'The Windows image could not be read.' }
        $stream.Position = $place
        return [xml]([System.Text.Encoding]::Unicode.GetString($reader.ReadBytes([int]$size)).TrimStart([char]0xFEFF))
    }
    finally { $stream.Dispose() }
}

function Test-SupportedBuild {
    # 26200 is Windows 11 25H2. Version 24H2 (26100) Home and Pro got the last updates on 13 October 2026.
    # Raise this number when Microsoft stops the updates for 25H2.
    param([int]$Build)
    return $Build -ge 26200
}

function Get-IsoInfo {
    param([string]$Root)
    $file = @('install.wim', 'install.esd') | ForEach-Object { Join-Path $Root ('sources\' + $_) } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $file) { throw 'This is not a Windows 11 ISO from Microsoft.' }
    foreach ($boot in @('boot\etfsboot.com', 'efi\microsoft\boot\efisys.bin')) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root $boot))) { throw 'This ISO cannot start a PC.' }
    }
    $xml = Read-WimXml $file
    $pro = @($xml.WIM.IMAGE | Where-Object { $_.WINDOWS.EDITIONID -eq 'Professional' -and $_.WINDOWS.INSTALLATIONTYPE -eq 'Client' }) | Select-Object -First 1
    if (-not $pro) { throw 'Windows 11 Pro is not in this ISO. Download the normal Windows 11 ISO from Microsoft.' }
    if ([string]$pro.WINDOWS.ARCH -ne '9') { throw 'Only the x64 version of Windows 11 works.' }
    if (-not (Test-SupportedBuild ([int]$pro.WINDOWS.VERSION.BUILD))) { throw 'Microsoft makes no more security updates for this Windows version. Download the newest ISO from the Microsoft page.' }
    if (@($xml.WIM.IMAGE | Where-Object { $_.NAME -match 'Raspberry' }).Count -or (Test-Path -LiteralPath (Join-Path $Root 'autounattend.xml')) -or (Test-Path -LiteralPath (Join-Path $Root 'sources\$OEM$'))) {
        throw 'This ISO was already changed. Choose the original one from Microsoft.'
    }
    [pscustomobject]@{
        File     = $file
        Index    = [int]$pro.INDEX
        Name     = 'Windows 11 Pro'
        Build    = ('{0}.{1}' -f $pro.WINDOWS.VERSION.BUILD, $pro.WINDOWS.VERSION.SPBUILD)
        Language = [string]$pro.WINDOWS.LANGUAGES.DEFAULT
    }
}

function Read-Choices {
    # The page checks the same, but only this check counts. The names end up in the answer file of Windows Setup.
    param([string]$Text)
    $c = if ($Text) { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Text)) | ConvertFrom-Json } else { [pscustomobject]@{} }
    $user = ([string]$c.userName).Trim()
    $pc = ([string]$c.pcName).Trim()
    $reserved = @('Administrator', 'Guest', 'DefaultAccount', 'WDAGUtilityAccount', 'System', 'Local Service', 'Network Service', 'None', 'Public', 'Default', 'All Users', 'Default User')
    if ($user -and ($user.Length -gt 20 -or $user -match '["/\\\[\]:;|=<>+*?@,%&^!\x00-\x1f]' -or $user.EndsWith('.') -or $reserved -contains $user)) { throw 'Windows does not allow this user name.' }
    if ($pc -and ($pc -notmatch '^[A-Za-z0-9]([A-Za-z0-9-]{0,13}[A-Za-z0-9])?$' -or $pc -match '^\d+$')) { throw 'Windows does not allow this PC name.' }
    if ($(if ($user) { $user } else { 'RASPBERRY X' }) -eq $(if ($pc) { $pc } else { 'RASPBERRY-X' })) { throw 'The user name and the PC name must be different.' }
    $zone = [string]$c.timeZone
    if ($zone -and -not (Test-Path -LiteralPath ('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Time Zones\' + $zone))) { throw 'Unknown time zone.' }
    $keyboard = [string]$c.keyboard
    if ($keyboard -and $keyboard -notmatch '^[0-9a-fA-F]{4}:[0-9a-fA-F]{8}$') { throw 'Unknown keyboard.' }
    $browser = [string]$c.browser
    if ($browser -and $browser -notmatch '^[A-Za-z0-9.]{1,60}$') { throw 'Unknown browser.' }
    # Only the options of the Settings step.
    $allowed = @{
        'win|defender' = @($false); 'win|processorProtection' = @($false); 'win|memoryIntegrity' = @($true, $false)
        'win|windowsUpdates' = @('auto', 'manual', 'off'); 'win|driverUpdates' = @($false)
    }
    $windows = @{}
    if ($c.windows) {
        foreach ($option in $c.windows.PSObject.Properties) {
            $fits = @($allowed[$option.Name] | Where-Object { $null -ne $_ -and $_.GetType() -eq $option.Value.GetType() -and $_ -ceq $option.Value })
            if ($fits.Count -ne 1) { throw 'Unknown setting.' }
            $windows[$option.Name] = $option.Value
        }
    }
    [pscustomobject]@{
        UserName   = $user
        PcName     = $pc
        TimeZone   = $zone
        Keyboard   = $keyboard
        Keep       = @($c.keep | Where-Object { $_ -match '^[A-Za-z0-9.]+$' } | ForEach-Object { [string]$_ })
        HasApps    = $null -ne $c.PSObject.Properties['keep']
        RemoveEdge = $c.removeEdge -ne $false
        Browser    = $browser
        Launcher   = $c.launcher -eq $true
        Files      = [string]$c.files
        Windows    = $windows
    }
}

function Save-Choices {
    # The same files that the app writes, so the install, the setup and Apply all use the choices of the user.
    param([string]$Target, $Chosen)
    $folder = Join-Path $Target 'Config'
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $plain = New-Object System.Text.UTF8Encoding($false)
    if ($Chosen.HasApps) {
        $options = @{ removeEdge = $Chosen.RemoveEdge; disabled = @($Chosen.Keep | ForEach-Object { 'app|' + $_ }); windows = $Chosen.Windows }
        [System.IO.File]::WriteAllText((Join-Path $folder 'options.json'), ($options | ConvertTo-Json -Depth 4), $plain)
    }
    if ($Chosen.Browser -or $Chosen.Launcher) { [System.IO.File]::WriteAllText((Join-Path $folder 'iso.json'), (@{ browser = $Chosen.Browser; launcher = $Chosen.Launcher } | ConvertTo-Json), $plain) }
}

function Test-UserFiles {
    # Returns the size. With more than 4 GB the ISO would not fit on a 16 GB stick any more.
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Container) -or -not (Split-Path -Leaf $Path) -or [System.IO.Path]::GetPathRoot($Path) -eq $Path) { throw 'Your folder was not found. Choose it again.' }
    $size = 0L
    $start = [System.IO.Path]::GetDirectoryName($Path.TrimEnd('\')).TrimEnd('\').Length
    foreach ($file in [System.IO.Directory]::EnumerateFiles($Path, '*', 'AllDirectories')) {
        # The files go through a few more folders on their way to the desktop, and Windows stops at 260 letters.
        if ($file.Length - $start -gt 120) { throw ('The name of this file and its folders is too long: ' + [System.IO.Path]::GetFileName($file)) }
        $size += (New-Object System.IO.FileInfo($file)).Length
        if ($size -gt 4GB) { throw 'Your folder is bigger than 4 GB. Choose a smaller one.' }
    }
    return $size
}

function Copy-UserFiles {
    # FirstLogonSetup.cmd moves them to the desktop. No links, so nothing outside of the folder is copied.
    param([string]$Path, [string]$Target)
    $to = Join-Path $Target (Split-Path -Leaf $Path)
    & (Join-Path $env:SystemRoot 'System32\robocopy.exe') $Path $to /E /XJ /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw 'Your files could not be copied. Close the programs that use them and try again.' }
}

function Get-IsoApps {
    # The apps that Microsoft put into this Windows. Names of folders look like Name_1.0_x64__publisher.
    param([string]$File, [int]$Index)
    $names = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $empty = Join-Path ([System.IO.Path]::GetTempPath().TrimEnd('\')) ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $empty | Out-Null
    try { $found = [RxIso]::List($File, $Index, $empty, @('\Program Files\WindowsApps', '\Windows\System32')) }
    finally { Remove-Item -LiteralPath $empty -Recurse -Force -ErrorAction SilentlyContinue }
    foreach ($path in $found) {
        if ($path -match '^\\Program Files\\WindowsApps\\([^\\_]+)_') { [void]$names.Add($Matches[1]) }
        elseif ($path -eq '\Windows\System32\OneDriveSetup.exe') { [void]$names.Add('Microsoft.OneDriveSync') }
    }
    if (-not $names.Count) { throw 'The apps of this Windows could not be read.' }
    return @($names | Sort-Object)
}

function New-AnswerFile {
    # The image number and the language must fit the ISO. An empty name, time zone or keyboard keeps the default.
    param([string]$Path, [int]$Index, [string]$Language, $Chosen)
    $xml = New-Object System.Xml.XmlDocument
    $xml.PreserveWhitespace = $true
    $xml.Load((Find-Part 'autounattend.xml'))
    $ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
    $ns.AddNamespace('u', 'urn:schemas-microsoft-com:unattend')
    $xml.SelectSingleNode('//u:InstallFrom/u:MetaData[u:Key="/IMAGE/INDEX"]/u:Value', $ns).InnerText = [string]$Index
    foreach ($name in @('UILanguage', 'InputLocale', 'SystemLocale', 'UserLocale')) {
        foreach ($node in $xml.SelectNodes('//u:' + $name, $ns)) { $node.InnerText = $Language }
    }
    if ($Chosen.Keyboard -match '^[0-9a-fA-F]{4}:0') {
        # "0407:00000407" would also make German the first language of Windows, and apps such as Windows Security
        # open in it. So the layout goes to the language of the ISO. Layouts with an own input method (E0...) keep theirs.
        $Chosen.Keyboard = '{0:x4}:{1}' -f [System.Globalization.CultureInfo]::GetCultureInfo($Language).LCID, $Chosen.Keyboard.Substring(5)
    }
    if ($Chosen.Keyboard) { foreach ($node in $xml.SelectNodes('//u:InputLocale', $ns)) { $node.InnerText = $Chosen.Keyboard } }
    if ($Chosen.TimeZone) { $xml.SelectSingleNode('//u:TimeZone', $ns).InnerText = $Chosen.TimeZone }
    if ($Chosen.PcName) { $xml.SelectSingleNode('//u:ComputerName', $ns).InnerText = $Chosen.PcName }
    if ($Chosen.UserName) {
        foreach ($node in $xml.SelectNodes('//u:LocalAccount/u:Name | //u:LocalAccount/u:DisplayName | //u:AutoLogon/u:Username', $ns)) { $node.InnerText = $Chosen.UserName }
    }
    $xml.Save($Path)
}

function Copy-NetworkDrivers {
    # Only drivers that did not come with Windows. FirstLogonSetup.cmd installs them.
    param([string]$Target)
    $own = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceType -in @(6, 71) } | ForEach-Object { [string]$_.PnPDeviceID })
    $names = @(Get-CimInstance -ClassName Win32_PnPSignedDriver -Filter "DeviceClass = 'NET'" | Where-Object { $own -contains [string]$_.DeviceID -and $_.IsSigned -and $_.InfName -match '^oem\d+\.inf$' } | ForEach-Object { [string]$_.InfName } | Sort-Object -Unique)
    foreach ($name in $names) {
        $folder = Join-Path $Target ([System.IO.Path]::GetFileNameWithoutExtension($name))
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
        & (Join-Path $env:SystemRoot 'System32\pnputil.exe') /export-driver $name $folder | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Get-ChildItem -LiteralPath $folder -Filter '*.inf' -File)) { throw 'The network drivers of this PC could not be copied. Turn that switch off and try again.' }
    }
}

function Copy-AppFiles {
    # The app as it is on RX OS: with the first sign-in scripts next to it. No settings or logs of this PC.
    param([string]$Target)
    New-Item -ItemType Directory -Path (Join-Path $Target 'Iso') -Force | Out-Null
    foreach ($name in @('RaspberryX.exe', 'Tweaker.ps1', 'raspberry-x-wallpaper.png', 'raspberry-x-user.png', 'updates.json')) {
        Copy-Item -LiteralPath (Join-Path $appRoot $name) -Destination $Target
    }
    foreach ($name in @('raspberry-x-logo-transparent.png', 'RaspberryX-Info.txt')) {
        $path = Find-Part $name -Optional
        if ($path) { Copy-Item -LiteralPath $path -Destination $Target }
    }
    Copy-Item -LiteralPath (Join-Path $appRoot 'Tweaks') -Destination $Target -Recurse
    foreach ($name in @('FirstLogonSetup.cmd', 'FirstLogonCleanup.ps1')) { Copy-Item -LiteralPath (Find-Part $name) -Destination $Target }
    Copy-Item -LiteralPath (Find-Part 'autounattend.xml') -Destination (Join-Path $Target 'Iso')
    Get-ChildItem -LiteralPath $PSScriptRoot -File | Where-Object { $_.Name -match '^(IsoBuilder\.ps1|UsbWriter\.ps1|COPYING.*\.txt)$' } | Copy-Item -Destination (Join-Path $Target 'Iso')
}

Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
public static class RxIso {
    [DllImport("shlwapi.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHCreateStreamOnFileEx(string file, uint mode, uint attributes, bool create, IStream template, out IStream stream);
    static void Report(string stage, long done, long all, ref int last) {
        int percent = all > 0 ? (int)(done * 100 / all) : 0;
        if (percent == last) return;
        last = percent;
        Console.Out.WriteLine("{\"stage\":\"" + stage + "\",\"percent\":" + percent + "}");
        Console.Out.Flush();
    }
    public static object OpenRead(string file) { IStream s; SHCreateStreamOnFileEx(file, 0x20, 0, false, null, out s); return s; }
    delegate uint WimMessage(uint message, IntPtr path, IntPtr take, IntPtr user);
    [DllImport("wimgapi.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr WIMCreateFile(string file, uint access, uint open, uint flags, uint pack, out uint made);
    [DllImport("wimgapi.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool WIMSetTemporaryPath(IntPtr file, string folder);
    [DllImport("wimgapi.dll", SetLastError = true)]
    static extern IntPtr WIMLoadImage(IntPtr file, uint index);
    [DllImport("wimgapi.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool WIMApplyImage(IntPtr image, string folder, uint flags);
    [DllImport("wimgapi.dll", SetLastError = true)]
    static extern uint WIMRegisterMessageCallback(IntPtr file, WimMessage callback, IntPtr user);
    [DllImport("wimgapi.dll", SetLastError = true)]
    static extern bool WIMCloseHandle(IntPtr handle);
    // The names in some folders of a Windows image, without unpacking it. Windows asks for every file and folder whether
    // it should be taken. Only the folders on the way are, so "empty" gets a few empty folders. DISM needs most of a minute
    // for the same list, because it always prints every file.
    public static string[] List(string wim, uint index, string empty, string[] folders) {
        var found = new System.Collections.Generic.List<string>();
        uint made; bool ok = false; int error = 0; IntPtr image = IntPtr.Zero;
        IntPtr file = WIMCreateFile(wim, 0x80000000, 3, 0, 0, out made);
        if (file == IntPtr.Zero) throw new System.ComponentModel.Win32Exception();
        WimMessage callback = (message, path, take, user) => {
            if (message != 0x9479) return 0;
            string name = Marshal.PtrToStringUni(path);
            if (!name.StartsWith(empty, StringComparison.OrdinalIgnoreCase)) return 0;
            name = name.Substring(empty.Length).TrimEnd('\\');
            if (name.Length == 0) return 0;
            bool needed = false;
            foreach (string folder in folders) {
                if ((folder + "\\").StartsWith(name + "\\", StringComparison.OrdinalIgnoreCase)) needed = true;
                else if (name.StartsWith(folder + "\\", StringComparison.OrdinalIgnoreCase)) found.Add(name);
            }
            if (!needed) Marshal.WriteInt32(take, 0);
            return 0;
        };
        try {
            WIMSetTemporaryPath(file, empty);
            image = WIMLoadImage(file, index);
            if (image == IntPtr.Zero) throw new System.ComponentModel.Win32Exception();
            WIMRegisterMessageCallback(file, callback, IntPtr.Zero);
            // 0x30: the empty folders do not get the rights of Windows, so they can be deleted again.
            ok = WIMApplyImage(image, empty, 0x30);
            error = Marshal.GetLastWin32Error();
        } finally {
            if (image != IntPtr.Zero) WIMCloseHandle(image);
            WIMCloseHandle(file);
            GC.KeepAlive(callback);
        }
        if (!ok) throw new System.ComponentModel.Win32Exception(error);
        return found.ToArray();
    }
    // Old PCs start with the first entry, new ones (UEFI) with the second.
    public static void SetBoot(object image, object bios, object uefi) {
        image.GetType().InvokeMember("BootImageOptionsArray", System.Reflection.BindingFlags.SetProperty, null, image, new object[] { new object[] { bios, uefi } });
    }
    public static void Save(object image, string to, string stage) {
        var s = (IStream)image; System.Runtime.InteropServices.ComTypes.STATSTG stat; s.Stat(out stat, 1);
        int last = -1; long done = 0; byte[] buffer = new byte[2 << 20]; IntPtr read = Marshal.AllocHGlobal(4);
        try {
            using (var b = new FileStream(to, FileMode.CreateNew, FileAccess.Write)) {
                while (done < stat.cbSize) {
                    s.Read(buffer, (int)Math.Min(buffer.Length, stat.cbSize - done), read);
                    int n = Marshal.ReadInt32(read);
                    if (n <= 0) throw new IOException("The ISO data ended too early.");
                    b.Write(buffer, 0, n); done += n; Report(stage, done, stat.cbSize, ref last);
                }
            }
        } finally { Marshal.FreeHGlobal(read); }
    }
}
'@

function New-BootOption {
    param([string]$File, [int]$Platform)
    $option = New-Object -ComObject IMAPI2FS.BootOptions
    $option.AssignBootImage([RxIso]::OpenRead($File))
    $option.PlatformId = $Platform
    $option.Emulation = 0
    $option.Manufacturer = 'Microsoft'
    return $option
}

function Remove-Leftovers {
    # The ISO writer of Windows keeps its files open until its objects are gone.
    $script:image = $script:result = $script:sources = $null
    foreach ($path in @($workDir, $partFile)) {
        for ($i = 0; $i -lt 20 -and $path -and (Test-Path -LiteralPath $path); $i++) {
            [GC]::Collect(); [GC]::WaitForPendingFinalizers()
            Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue
            # PowerShell cannot delete paths over 260 letters.
            if (Test-Path -LiteralPath $path -PathType Container) { try { [System.IO.Directory]::Delete('\\?\' + $path, $true) } catch { } }
            if (Test-Path -LiteralPath $path) { Start-Sleep -Milliseconds 500 }
        }
    }
}

$source = $null
$made = $null
try {
    if ($Cleanup) {
        if ((Test-Path -LiteralPath $partFile) -and (Get-DiskImage -ImagePath $partFile).Attached) { Dismount-DiskImage -ImagePath $partFile | Out-Null }
        if ($SourceIso -and (Get-DiskImage -ImagePath $SourceIso).Attached) { Dismount-DiskImage -ImagePath $SourceIso | Out-Null }
        Remove-Leftovers
        Send @{ ok = $true }
        exit 0
    }
    if (-not (Test-Path -LiteralPath $SourceIso -PathType Leaf)) { throw 'The ISO was not found.' }
    if ($CheckMade) {
        # Is this an ISO that was made here? Only looks, before a USB stick is written.
        $source = Mount-Iso $SourceIso
        foreach ($need in @('autounattend.xml', 'bootmgr', 'efi\boot\bootx64.efi', 'sources\boot.wim', 'sources\install.wim')) {
            if (-not (Test-Path -LiteralPath (Join-Path $source.Root $need))) { throw 'This is not a Raspberry X OS ISO. Create one with this app first.' }
        }
        Send @{ ok = $true }
        exit 0
    }
    $chosen = Read-Choices $Choices
    if ($chosen.Files -and $OutputIso -and ([System.IO.Path]::GetFullPath($OutputIso)).StartsWith([System.IO.Path]::GetFullPath($chosen.Files).TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        # The work folder is next to the new ISO, so the folder would be copied into itself without an end.
        throw 'Save the ISO in another place. It cannot be inside the folder with your own files.'
    }
    $filesSize = if ($chosen.Files) { Test-UserFiles $chosen.Files } else { 0 }
    if (-not $Inspect) { Send @{ stage = 'read'; percent = -1 } }
    $source = Mount-Iso $SourceIso
    $info = Get-IsoInfo $source.Root
    if ($Inspect) {
        Send @{ ok = $true; name = $info.Name; build = $info.Build; language = $info.Language; sizeGb = [math]::Round((Get-Item -LiteralPath $SourceIso).Length / 1GB, 1); packages = @(Get-IsoApps $info.File $info.Index) }
        exit 0
    }

    if (-not $OutputIso -or $OutputIso -eq $SourceIso) { throw 'Choose another name for the new ISO.' }
    $drive = New-Object System.IO.DriveInfo([System.IO.Path]::GetPathRoot($OutputIso))
    # A packed Windows (install.esd) is unpacked next to the new ISO first.
    $packed = $info.File -like '*.esd'
    $need = $(if ($packed) { 2 } else { 1 }) * (Get-Item -LiteralPath $SourceIso).Length + 3 * $filesSize + 2GB
    if ($drive.DriveFormat -like 'FAT*') { throw 'This drive cannot hold files over 4 GB. Choose a drive with NTFS.' }
    if ($drive.AvailableFreeSpace -lt $need) { throw ('Not enough free space. {0} GB are needed while the ISO is made.' -f [math]::Ceiling($need / 1GB)) }
    if (Test-Path -LiteralPath $workDir) { throw ('Remove this folder first: ' + $workDir) }

    New-Item -ItemType Directory -Path (Join-Path $workDir 'iso\sources') -Force | Out-Null
    # Single quotes: $OEM$, $1 and $$ are the names of the folders.
    $app = Join-Path $workDir 'iso\sources\$OEM$\$1\RaspberryX'
    $wim = $info.File
    $index = $info.Index
    if ($packed) {
        # The packed form, for example from the Media Creation Tool. Only Windows 11 Pro is taken over.
        Send @{ stage = 'unpack'; percent = -1 }
        $wim = Join-Path $workDir 'iso\sources\install.wim'
        Invoke-Dism -Arguments @('/Export-Image', ('/SourceImageFile:' + $info.File), ('/SourceIndex:' + $info.Index), ('/DestinationImageFile:' + $wim), '/Compress:max', '/CheckIntegrity') -What 'Windows could not be unpacked.' | Out-Null
        $index = 1
    }

    if ($NetworkDrivers) {
        Send @{ stage = 'drivers'; percent = -1 }
        Copy-NetworkDrivers (Join-Path $app 'Drivers')
    }
    Send @{ stage = 'add'; percent = -1 }
    Copy-AppFiles $app
    Save-Choices -Target $app -Chosen $chosen
    if ($chosen.Files) { Copy-UserFiles $chosen.Files (Join-Path $app 'Files') }
    New-AnswerFile -Path (Join-Path $workDir 'iso\autounattend.xml') -Index $index -Language $info.Language -Chosen $chosen
    # Setup from inside Windows ("Keep nothing") does not take the answer file along. Windows also looks here.
    $sysprep = Join-Path $workDir 'iso\sources\$OEM$\$$\System32\Sysprep'
    New-Item -ItemType Directory -Path $sysprep -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $workDir 'iso\autounattend.xml') -Destination (Join-Path $sysprep 'unattend.xml')

    $image = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
    $image.FileSystemsToCreate = 4
    $image.FreeMediaBlocks = 0
    $image.VolumeName = 'RASPBERRYXOS'
    $image.Root.AddTree($source.Root, $false)
    # Everything of the original, and the app and the answer file.
    $sources = $image.Root.Item('sources')
    if ($packed) { $sources.Remove((Split-Path -Leaf $info.File)) }
    $sources.AddTree((Join-Path $workDir 'iso\sources'), $false)
    $image.Root.AddFile('autounattend.xml', [RxIso]::OpenRead((Join-Path $workDir 'iso\autounattend.xml')))
    [RxIso]::SetBoot($image, (New-BootOption (Join-Path $source.Root 'boot\etfsboot.com') 0), (New-BootOption (Join-Path $source.Root 'efi\microsoft\boot\efisys.bin') 0xEF))
    $result = $image.CreateResultImage()
    [RxIso]::Save($result.ImageStream, $partFile, 'write')

    # The new ISO is opened once more before the user gets it.
    Send @{ stage = 'check'; percent = -1 }
    $made = Mount-Iso $partFile
    $madeWim = Join-Path $made.Root 'sources\install.wim'
    if ((Get-Item -LiteralPath $madeWim).Length -ne (Get-Item -LiteralPath $wim).Length) { throw 'The new ISO is not complete.' }
    [void][xml](Get-Content -LiteralPath (Join-Path $made.Root 'autounattend.xml') -Raw)
    foreach ($name in @('RaspberryX.exe', 'Tweaker.ps1', 'FirstLogonSetup.cmd', 'Iso\IsoBuilder.ps1')) {
        if (-not (Test-Path -LiteralPath (Join-Path $app $name))) { throw ('The new ISO is not complete: ' + $name) }
    }
    $base = Join-Path $workDir 'iso'
    foreach ($file in Get-ChildItem -LiteralPath $base -Recurse -File -Force) {
        $copy = Get-Item -LiteralPath (Join-Path $made.Root $file.FullName.Substring($base.Length + 1)) -Force -ErrorAction SilentlyContinue
        if (-not $copy -or $copy.Length -ne $file.Length) { throw ('The new ISO is not complete: ' + $file.Name) }
    }
    Dismount-Iso $made
    $made = $null
    if (Test-Path -LiteralPath $OutputIso) { Remove-Item -LiteralPath $OutputIso -Force }
    Move-Item -LiteralPath $partFile -Destination $OutputIso
    Send @{ ok = $true; path = $OutputIso; sizeGb = [math]::Round((Get-Item -LiteralPath $OutputIso).Length / 1GB, 1) }
}
catch {
    Send @{ ok = $false; message = $_.Exception.Message; line = $_.InvocationInfo.ScriptLineNumber }
    exit 1
}
finally {
    if (-not $Cleanup) {
        Dismount-Iso $made
        Dismount-Iso $source
        # A failed start must not delete a folder that was there before.
        if (-not $Inspect -and $app) { Remove-Leftovers }
    }
}
