#Requires -Version 5.1
<#
.SYNOPSIS
    Builds the Raspberry X OS Windows 11 Pro ISO inside this project folder.

.DESCRIPTION
    Works without administrator rights. It extracts the source Windows 11 ISO
    with 7-Zip, injects the Raspberry X OS payload into install.wim image 6
    (Windows 11 Pro) with wimlib, adds autounattend.xml to the ISO root, and
    creates a BIOS + UEFI bootable ISO with Microsoft oscdimg.
    It does not install tools or change Windows settings on this PC.

.PARAMETER SourceIso
    Path to the unmodified Windows 11 x64 ISO. Defaults to the only *.iso in
    this folder that does not start with RaspberryX-.

.PARAMETER OutputIso
    Output path. Defaults to RaspberryX-OS-Windows11-Pro-x64-wallpaper.iso in this folder.

.PARAMETER WorkDir
    Working folder. Defaults to .\work.

.PARAMETER ForceExtract
    Extract the source ISO again and refresh the pristine install.wim copy.

.PARAMETER SkipVerify
    Skip the slow WIM integrity check and final ISO CRC test. For development only.
#>
[CmdletBinding()]
param(
    [string]$SourceIso = '',
    [string]$OutputIso = '',
    [string]$WorkDir = '',
    [switch]$ForceExtract,
    [switch]$SkipVerify
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$stepNumber = 0

function Write-Step {
    param([string]$Message)
    $script:stepNumber++
    Write-Host ''
    Write-Host ('[{0}] {1}' -f $script:stepNumber, $Message) -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host ('    OK: ' + $Message) -ForegroundColor Green
}

function Assert-File {
    param([string]$Path, [string]$Label)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw ("Missing {0}: {1}" -f $Label, $Path)
    }
}

function Invoke-ProcessLogged {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$LogPath,
        [string]$InputFile = ''
    )
    $errPath = $LogPath + '.err'
    $params = @{
        FilePath               = $FilePath
        ArgumentList           = $Arguments
        RedirectStandardOutput = $LogPath
        RedirectStandardError  = $errPath
        Wait                   = $true
        PassThru               = $true
        NoNewWindow            = $true
    }
    if ($InputFile) { $params['RedirectStandardInput'] = $InputFile }
    $process = Start-Process @params
    return [pscustomobject]@{ ExitCode = $process.ExitCode; StdOut = $LogPath; StdErr = $errPath }
}

function Show-LogTail {
    param([string]$Path, [int]$Lines = 25)
    if (Test-Path -LiteralPath $Path) {
        Write-Host ('--- tail: {0} ---' -f $Path) -ForegroundColor Yellow
        Get-Content -LiteralPath $Path -Tail $Lines | ForEach-Object { Write-Host $_ }
    }
}

# ---------------------------------------------------------------------------
# Paths and tools
# ---------------------------------------------------------------------------
$sevenZip = Join-Path $root '.tools\7zip\Files\7-Zip\7z.exe'
$wimlib = Join-Path $root '.tools\wimlib\wimlib-imagex.exe'
$oscdimg = ''
$adkExtract = Join-Path $root '.tools\adk-extract'
if (Test-Path -LiteralPath $adkExtract) {
    $candidate = Get-ChildItem -LiteralPath $adkExtract -Filter 'oscdimg.exe' -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match '\\amd64\\' } | Select-Object -First 1
    if ($candidate) { $oscdimg = $candidate.FullName }
}
Assert-File $sevenZip '7-Zip (7z.exe)'
Assert-File $wimlib 'wimlib-imagex.exe'
Assert-File $oscdimg 'Microsoft oscdimg.exe'

if (-not $WorkDir) { $WorkDir = Join-Path $root 'work' }
$WorkDir = [System.IO.Path]::GetFullPath($WorkDir)
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null

if (-not $SourceIso) {
    $candidates = @(Get-ChildItem -LiteralPath $root -Filter '*.iso' -File | Where-Object { $_.Name -notlike 'RaspberryX-*' })
    if ($candidates.Count -ne 1) {
        throw ('Expected one source *.iso in {0}, found {1}. Use -SourceIso to pick one.' -f $root, $candidates.Count)
    }
    $SourceIso = $candidates[0].FullName
}
elseif (-not [System.IO.Path]::IsPathRooted($SourceIso)) {
    $SourceIso = Join-Path $root $SourceIso
}
$SourceIso = [System.IO.Path]::GetFullPath($SourceIso)
Assert-File $SourceIso 'source Windows 11 ISO'

if (-not $OutputIso) { $OutputIso = Join-Path $root 'RaspberryX-OS-Windows11-Pro-x64-wallpaper.iso' }
elseif (-not [System.IO.Path]::IsPathRooted($OutputIso)) { $OutputIso = Join-Path $root $OutputIso }
$OutputIso = [System.IO.Path]::GetFullPath($OutputIso)

$isoDir = Join-Path $WorkDir 'iso'
$sourcesDir = Join-Path $isoDir 'sources'
$installWim = Join-Path $sourcesDir 'install.wim'
$pristineWim = Join-Path $WorkDir 'install.pristine.wim'
$payloadRoot = Join-Path $root 'payload'
$answerFile = Join-Path $payloadRoot 'autounattend.xml'
$payloadProduct = Join-Path $payloadRoot 'RaspberryX'

Assert-File $answerFile 'autounattend.xml'
Assert-File (Join-Path $payloadProduct 'Tweaker.ps1') 'Tweaker.ps1'
Assert-File (Join-Path $payloadProduct 'RaspberryX.exe') 'Raspberry X app (build it from app\ first)'
Assert-File (Join-Path $payloadProduct 'FirstLogonSetup.cmd') 'FirstLogonSetup.cmd'
Assert-File (Join-Path $payloadProduct 'FirstLogonCleanup.ps1') 'FirstLogonCleanup.ps1'
Assert-File (Join-Path $payloadProduct 'raspberry-x-wallpaper.png') 'Raspberry X wallpaper'
Assert-File (Join-Path $payloadProduct 'raspberry-x-user.png') 'Raspberry X account picture'
Assert-File (Join-Path $payloadProduct 'raspberry-x-logo-transparent.png') 'Raspberry X logo'
Assert-File (Join-Path $payloadProduct 'updates.json') 'app update settings'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\WindowsOptions.psd1') 'Windows options definition'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\WindowsOptions-Desktop.psd1') 'Windows options definition (desktop)'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\WindowsOptions-System.psd1') 'Windows options definition (system)'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\WindowsOptions-Extras.psd1') 'Windows options definition (extras)'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\WindowsOptions-Security.psd1') 'Windows options definition (security)'
foreach ($isoTool in @('IsoBuilder.ps1', 'UsbWriter.ps1', 'wimlib-imagex.exe', 'libwim-15.dll')) { Assert-File (Join-Path $payloadProduct ('Iso\' + $isoTool)) ('ISO builder: ' + $isoTool) }
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\WindowsOptions-Advanced.psd1') 'Windows options definition (advanced)'
Assert-File (Join-Path $payloadProduct 'Tweaks\README.md') 'tweak layout guide'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\Baseline.psd1') 'overall tweak definition'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\README.md') 'overall tweak guide'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\remove-apps.txt') 'optional app list'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\power-plan.txt') 'power plan override'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\RaspberryX-Plans.psd1') 'Raspberry X power plan definitions'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\RaspberryX-Low.pow') 'Raspberry X Low plan file'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\RaspberryX-Balanced.pow') 'Raspberry X Balanced plan file'
Assert-File (Join-Path $payloadProduct 'Tweaks\Overall\RaspberryX-Ultimate.pow') 'Raspberry X Ultimate plan file'
Assert-File (Join-Path $payloadProduct 'Tweaks\Low-End\Profile.psd1') 'low-end tweak definition'
Assert-File (Join-Path $payloadProduct 'Tweaks\Mid-End\Profile.psd1') 'mid-end tweak definition'
Assert-File (Join-Path $payloadProduct 'Tweaks\High-End\Profile.psd1') 'high-end tweak definition'
$appDistIndex = Join-Path $root 'app\dist\index.html'
if (Test-Path -LiteralPath $appDistIndex) {
    $payloadExeTime = (Get-Item -LiteralPath (Join-Path $payloadProduct 'RaspberryX.exe')).LastWriteTimeUtc
    if ($payloadExeTime -lt (Get-Item -LiteralPath $appDistIndex).LastWriteTimeUtc) {
        throw 'RaspberryX.exe is older than app\dist\index.html. Rebuild the app in app\ (npm run build, cargo build --release) and copy the new exe to payload\RaspberryX.'
    }
}

Write-Host ''
Write-Host '============================================================' -ForegroundColor DarkCyan
Write-Host '  RASPBERRY X OS ISO BUILDER' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor DarkCyan
Write-Host (' Source ISO : {0}' -f $SourceIso)
Write-Host (' Output ISO : {0}' -f $OutputIso)
Write-Host (' Work folder: {0}' -f $WorkDir)

# ---------------------------------------------------------------------------
# 1. Extract the source ISO if needed
# ---------------------------------------------------------------------------
Write-Step 'Checking the extracted source ISO'
$needExtract = $ForceExtract -or -not (Test-Path -LiteralPath $installWim)
if ($needExtract) {
    Write-Host '    Extracting the source ISO with 7-Zip. This can take a few minutes...'
    if (Test-Path -LiteralPath $isoDir) { Remove-Item -LiteralPath $isoDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $isoDir | Out-Null
    & $sevenZip x -y -bso0 -bsp0 ('-o' + $isoDir) $SourceIso
    if ($LASTEXITCODE -ne 0) { throw ('7-Zip failed to extract the source ISO (exit {0}).' -f $LASTEXITCODE) }
}
if (-not (Test-Path -LiteralPath $installWim)) {
    $esd = Join-Path $sourcesDir 'install.esd'
    if (Test-Path -LiteralPath $esd) { throw 'The source ISO has install.esd, not install.wim. Convert it to install.wim first.' }
    throw ('install.wim not found in {0}' -f $sourcesDir)
}
Write-Ok ('source files found: {0}' -f $isoDir)

# Check that image 6 is Windows 11 Pro.
# A stopped build leaves a broken install.wim in the work folder. It is replaced below, so check the clean copy.
$checkWim = if (-not $ForceExtract -and (Test-Path -LiteralPath $pristineWim)) { $pristineWim } else { $installWim }
$infoText = (@(& $wimlib info $checkWim 2>&1) -join "`n")
if ($LASTEXITCODE -ne 0) { throw 'wimlib could not read install.wim.' }
if ($infoText -notmatch '(?s)Index:\s+6\s+Name:\s+Windows 11 Pro\s') {
    throw 'install.wim image 6 is not "Windows 11 Pro". The answer file expects Windows 11 Pro at index 6.'
}
if ($infoText -notmatch 'Image Count:\s+11\b') {
    Write-Host '    Note: install.wim does not have the expected 11 images. Image 6 is still Pro.' -ForegroundColor Yellow
}
Write-Ok 'install.wim image 6 is Windows 11 Pro'

# ---------------------------------------------------------------------------
# 2. Restore or save the pristine install.wim
# ---------------------------------------------------------------------------
Write-Step 'Preparing a clean install.wim for this build'
if ($ForceExtract -or -not (Test-Path -LiteralPath $pristineWim)) {
    if (Test-Path -LiteralPath $pristineWim) { Remove-Item -LiteralPath $pristineWim -Force }
    Write-Host '    Saving a pristine copy of install.wim for safe rebuilds...'
    Copy-Item -LiteralPath $installWim -Destination $pristineWim -Force
}
else {
    Write-Host '    Restoring install.wim from the pristine copy...'
    Copy-Item -LiteralPath $pristineWim -Destination $installWim -Force
}
Write-Ok 'clean install.wim is ready'

# ---------------------------------------------------------------------------
# 3. Stage the payload and update image 6
# ---------------------------------------------------------------------------
Write-Step 'Injecting the Raspberry X OS payload into Windows 11 Pro (image 6)'
$stageRoot = Join-Path $WorkDir 'stage'
if (Test-Path -LiteralPath $stageRoot) { Remove-Item -LiteralPath $stageRoot -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stageRoot | Out-Null
$stageProduct = Join-Path $stageRoot 'RaspberryX'
Copy-Item -LiteralPath $payloadProduct -Destination $stageProduct -Recurse -Force
# The ISO builder of the app needs the answer file too.
Copy-Item -LiteralPath $answerFile -Destination (Join-Path $stageProduct 'Iso\autounattend.xml') -Force
foreach ($runtimeDir in @('dryrun-output', 'Config', 'Logs')) {
    $stageRuntime = Join-Path $stageProduct $runtimeDir
    if (Test-Path -LiteralPath $stageRuntime) { Remove-Item -LiteralPath $stageRuntime -Recurse -Force }
}

$updateFile = Join-Path $WorkDir 'wim-update.txt'
$updateLines = @(
    ('add "{0}" "/RaspberryX"' -f $stageProduct)
    # For the setup from inside Windows ("Keep nothing"), which does not take the answer file of the ISO along.
    ('add "{0}" "/Windows/System32/Sysprep/unattend.xml"' -f $answerFile)
)
Set-Content -LiteralPath $updateFile -Value $updateLines -Encoding ASCII

$wimLog = Join-Path $WorkDir 'wim-update.log'
$wimResult = Invoke-ProcessLogged -FilePath $wimlib -Arguments @('update', ('"{0}"' -f $installWim), '6') -LogPath $wimLog -InputFile $updateFile
if ($wimResult.ExitCode -ne 0) {
    Show-LogTail $wimLog 30
    Show-LogTail ($wimLog + '.err') 30
    throw ('wimlib update failed with exit code {0}.' -f $wimResult.ExitCode)
}
Write-Ok 'payload added to install.wim image 6'

$checkProduct = (@(& $wimlib dir $installWim 6 '--path=\RaspberryX' 2>&1) -join "`n")
if ($LASTEXITCODE -ne 0 -or $checkProduct -notmatch 'Tweaker\.ps1' -or $checkProduct -notmatch 'RaspberryX\.exe' -or $checkProduct -notmatch 'FirstLogonSetup\.cmd' -or $checkProduct -notmatch 'FirstLogonCleanup\.ps1' -or $checkProduct -notmatch 'raspberry-x-wallpaper\.png' -or $checkProduct -notmatch 'raspberry-x-logo-transparent\.png' -or $checkProduct -notmatch 'updates\.json') {
    throw 'Payload check failed: required Raspberry X files are missing from image 6.'
}
if ($checkProduct -match 'RaspberryX-Taskbar\.exe' -or $checkProduct -match 'Preview\.cmd' -or $checkProduct -match 'FirstLaunch\.cmd') {
    throw 'Payload check failed: a removed launcher is still in image 6.'
}
$checkTweaks = (@(& $wimlib dir $installWim 6 '--path=\RaspberryX\Tweaks' 2>&1) -join "`n")
if ($LASTEXITCODE -ne 0 -or $checkTweaks -notmatch 'Overall' -or $checkTweaks -notmatch 'Low-End' -or $checkTweaks -notmatch 'Mid-End' -or $checkTweaks -notmatch 'High-End') {
    throw 'Payload check failed: profile tweak folders are not at /RaspberryX/Tweaks in image 6.'
}
foreach ($profileFolder in @('Low-End', 'Mid-End', 'High-End')) {
    $checkProfile = (@(& $wimlib dir $installWim 6 ('--path=\RaspberryX\Tweaks\' + $profileFolder) 2>&1) -join "`n")
    if ($LASTEXITCODE -ne 0 -or $checkProfile -notmatch 'Profile\.psd1') {
        throw ('Payload check failed: Profile.psd1 is missing in ' + $profileFolder + '.') 
    }
}
$checkOverallTweaks = (@(& $wimlib dir $installWim 6 '--path=\RaspberryX\Tweaks\Overall' 2>&1) -join "`n")
if ($LASTEXITCODE -ne 0 -or $checkOverallTweaks -notmatch 'Baseline\.psd1' -or $checkOverallTweaks -notmatch 'WindowsOptions\.psd1' -or $checkOverallTweaks -notmatch 'WindowsOptions-Desktop\.psd1' -or $checkOverallTweaks -notmatch 'WindowsOptions-System\.psd1' -or $checkOverallTweaks -notmatch 'WindowsOptions-Extras\.psd1' -or $checkOverallTweaks -notmatch 'WindowsOptions-Security\.psd1' -or $checkOverallTweaks -notmatch 'WindowsOptions-Advanced\.psd1' -or $checkOverallTweaks -notmatch 'power-plan\.txt' -or $checkOverallTweaks -notmatch 'remove-apps\.txt' -or $checkOverallTweaks -notmatch 'RaspberryX-Plans\.psd1' -or $checkOverallTweaks -notmatch 'RaspberryX-Low\.pow' -or $checkOverallTweaks -notmatch 'RaspberryX-Balanced\.pow' -or $checkOverallTweaks -notmatch 'RaspberryX-Ultimate\.pow') {
    throw 'Payload check failed: overall tweak files or the three power plans are missing from image 6.'
}
$infoAfter = (@(& $wimlib info $installWim 2>&1) -join "`n")
if ($infoAfter -notmatch 'Image Count:\s+11\b' -or $infoAfter -notmatch '(?s)Index:\s+6\s+Name:\s+Windows 11 Pro\s') {
    throw 'install.wim structure changed unexpectedly after the update.'
}
Write-Ok 'Tweaker, app, first-logon scripts, branding, tweak folders, Windows options, update settings and three power plans are in image 6'

if (-not $SkipVerify) {
    Write-Host '    Verifying install.wim integrity. This can take a few minutes...'
    $verifyLog = Join-Path $WorkDir 'wim-verify.log'
    $verifyResult = Invoke-ProcessLogged -FilePath $wimlib -Arguments @('verify', ('"{0}"' -f $installWim)) -LogPath $verifyLog
    if ($verifyResult.ExitCode -ne 0) {
        Show-LogTail $verifyLog 30
        Show-LogTail ($verifyLog + '.err') 30
        throw ('install.wim verification failed with exit code {0}.' -f $verifyResult.ExitCode)
    }
    Write-Ok 'install.wim verified'
}

# ---------------------------------------------------------------------------
# 4. Put autounattend.xml at the ISO root
# ---------------------------------------------------------------------------
Write-Step 'Adding autounattend.xml to the ISO root'
try {
    [void][xml](Get-Content -LiteralPath $answerFile -Raw)
}
catch {
    throw ('autounattend.xml is not valid XML: ' + $_.Exception.Message)
}
$isoAnswer = Join-Path $isoDir 'autounattend.xml'
Copy-Item -LiteralPath $answerFile -Destination $isoAnswer -Force
Write-Ok 'autounattend.xml is valid and in place'

# ---------------------------------------------------------------------------
# 5. Build the bootable ISO
# ---------------------------------------------------------------------------
Write-Step 'Building the bootable BIOS + UEFI ISO with oscdimg'
$biosSource = Join-Path $isoDir 'boot\etfsboot.com'
$uefiSource = Join-Path $isoDir 'efi\microsoft\boot\efisys.bin'
$bootFix = Join-Path $isoDir 'boot\bootfix.bin'
if (-not (Test-Path -LiteralPath $bootFix)) {
    # Restore the prompt file if an older build removed it from the working folder.
    & $sevenZip x -y -bso0 -bsp0 ('-o' + $isoDir) $SourceIso 'boot\bootfix.bin' | Out-Null
}
Assert-File $biosSource 'BIOS boot image (etfsboot.com)'
Assert-File $uefiSource 'UEFI boot image (efisys.bin)'
Assert-File $bootFix 'BIOS boot prompt file (bootfix.bin)'

# Use the standard prompt boot images. After the first reboot, the VM boots the hard disk
# instead of starting Setup again while the ISO is still attached.
# Do not use TEMP here. Sandboxed environments can put a '#' in TEMP, which
# oscdimg interprets as a boot-data separator. Keep the temporary boot images
# inside the project and quote their paths in the oscdimg boot-data argument.
$tempBoot = Join-Path $WorkDir 'iso-boot'
if (Test-Path -LiteralPath $tempBoot) { Remove-Item -LiteralPath $tempBoot -Recurse -Force }
New-Item -ItemType Directory -Force -Path $tempBoot | Out-Null
$biosBoot = Join-Path $tempBoot 'etfsboot.com'
$uefiBoot = Join-Path $tempBoot 'efisys.bin'
Copy-Item -LiteralPath $biosSource -Destination $biosBoot -Force
Copy-Item -LiteralPath $uefiSource -Destination $uefiBoot -Force

if (Test-Path -LiteralPath $OutputIso) { Remove-Item -LiteralPath $OutputIso -Force }
$bootData = '2#p0,e,b"{0}"#pEF,e,b"{1}"' -f $biosBoot, $uefiBoot
$oscdArgs = @(
    '-m', '-o', '-u2', '-udfver102', '-h', '-lRASPBERRYXOS',
    ('-bootdata:' + $bootData),
    $isoDir,
    $OutputIso
)
try {
    & $oscdimg @oscdArgs
    if ($LASTEXITCODE -ne 0) { throw ('oscdimg failed with exit code {0}.' -f $LASTEXITCODE) }
}
finally {
    if (Test-Path -LiteralPath $tempBoot) { Remove-Item -LiteralPath $tempBoot -Recurse -Force -ErrorAction SilentlyContinue }
}
Assert-File $OutputIso 'built ISO'
$isoSize = (Get-Item -LiteralPath $OutputIso).Length
if ($isoSize -lt 4GB) { throw ('Built ISO is unexpectedly small: {0} bytes' -f $isoSize) }
Write-Ok ('ISO built: {0} ({1} GB)' -f $OutputIso, [math]::Round($isoSize / 1GB, 2))

# ---------------------------------------------------------------------------
# 6. Verify the final ISO and write its hash
# ---------------------------------------------------------------------------
Write-Step 'Verifying the final ISO'
$listLog = Join-Path $WorkDir 'iso-list.log'
$listResult = Invoke-ProcessLogged -FilePath $sevenZip -Arguments @('l', ('"{0}"' -f $OutputIso)) -LogPath $listLog
if ($listResult.ExitCode -ne 0) {
    Show-LogTail $listLog 20
    throw '7-Zip could not list the built ISO.'
}
$isoListing = Get-Content -LiteralPath $listLog -Raw
foreach ($requiredEntry in @('autounattend\.xml', 'boot\\etfsboot\.com', 'boot\\bootfix\.bin', 'efi\\microsoft\\boot\\efisys\.bin', 'sources\\install\.wim')) {
    if ($isoListing -notmatch $requiredEntry) {
        throw ('Final ISO listing is missing expected entry: ' + $requiredEntry)
    }
}
Write-Ok 'ISO listing contains the answer file, standard prompt boot images and install.wim (payload is inside install.wim image 6)'

if (-not $SkipVerify) {
    Write-Host '    Testing ISO data with 7-Zip. This reads the full ISO and can take a few minutes...'
    $testLog = Join-Path $WorkDir 'iso-test.log'
    $testErr = $testLog + '.err'
    $testProcess = Start-Process -FilePath $sevenZip -ArgumentList @('t', ('"{0}"' -f $OutputIso)) -RedirectStandardOutput $testLog -RedirectStandardError $testErr -Wait -PassThru -NoNewWindow
    if ($testProcess.ExitCode -ne 0) {
        Show-LogTail $testLog 20
        Show-LogTail $testErr 20
        throw ('7-Zip ISO test failed with exit code {0}.' -f $testProcess.ExitCode)
    }
    Write-Ok '7-Zip ISO CRC test passed'
}

$sha = (Get-FileHash -LiteralPath $OutputIso -Algorithm SHA256).Hash
$shaFile = $OutputIso + '.sha256'
Set-Content -LiteralPath $shaFile -Value ('{0} *{1}' -f $sha, (Split-Path -Leaf $OutputIso)) -Encoding ASCII
Write-Ok ('SHA256: {0}' -f $sha)
Write-Ok ('Hash file: {0}' -f $shaFile)

$buildInfo = [pscustomobject]@{
    BuiltAt        = (Get-Date).ToString('o')
    SourceIso      = $SourceIso
    SourceIsoBytes = (Get-Item -LiteralPath $SourceIso).Length
    OutputIso      = $OutputIso
    OutputIsoBytes = $isoSize
    Sha256         = $sha
    ProductName    = 'Raspberry X OS'
    Edition        = 'Windows 11 Pro (install.wim image 6)'
    LocalAccount   = 'RASPBERRY X'
    Verified       = (-not $SkipVerify)
}
$buildInfo | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $WorkDir 'build-info.json') -Encoding UTF8

Write-Host ''
Write-Host '============================================================' -ForegroundColor DarkCyan
Write-Host '  BUILD COMPLETE' -ForegroundColor Green
Write-Host ('  ISO : {0}' -f $OutputIso) -ForegroundColor White
Write-Host ('  Size: {0} GB' -f [math]::Round($isoSize / 1GB, 2)) -ForegroundColor White
Write-Host ('  SHA : {0}' -f $sha) -ForegroundColor Gray
Write-Host '============================================================' -ForegroundColor DarkCyan
exit 0
