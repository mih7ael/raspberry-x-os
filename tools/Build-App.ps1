# Builds Raspberry X Manager and updates every copy of it in this project:
#   payload\RaspberryX\RaspberryX.exe                (goes into the ISO)
#   installer\RaspberryX-Manager.exe                 (one file that opens without an installation, for the release)
#   app\src-tauri\target\release                     (the Manager that is opened from the build folder)
# It builds in its own folder, so an open Manager cannot stop the build. A copy that is open cannot be
# replaced: the script says so and ends with exit code 2. It never closes a program.
[CmdletBinding()]
param([string]$BuildDir = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $BuildDir) { $BuildDir = Join-Path $root 'work\app-build' }
$app = Join-Path $root 'app'
$env:CARGO_TARGET_DIR = $BuildDir
# The program is public. Without this it holds the path of the build PC, with the name of its Windows account.
$env:CARGO_ENCODED_RUSTFLAGS = '--remap-path-prefix={0}=build' -f $env:USERPROFILE

Push-Location (Join-Path $app 'src-tauri')
# After a change of the UI alone Cargo can skip the link step and keep the old pages.
try { cmd.exe /c 'cargo clean --release -p raspberry-x-os >nul 2>&1' } finally { Pop-Location }
# A tweak file that does not exist anymore must not stay in the new version.
foreach ($part in @('Tweaks', 'Iso')) {
    $old = Join-Path $BuildDir ('release\' + $part)
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
}
Push-Location $app
try { cmd.exe /c 'npx tauri build --no-bundle 2>&1'; if ($LASTEXITCODE -ne 0) { throw "The build failed (exit $LASTEXITCODE)." } } finally { Pop-Location }

$version = (Get-Content -LiteralPath (Join-Path $app 'src-tauri\tauri.conf.json') -Raw | ConvertFrom-Json).version
$new = Join-Path $BuildDir 'release'
$exe = Join-Path $new 'RaspberryX.exe'
$openFolder = Join-Path $app 'src-tauri\target\release'

# NSIS packs the app into one file. Tauri downloads the same tool when it makes a setup file.
$makensis = Join-Path $root '.tools\nsis\makensis.exe'
if (-not (Test-Path -LiteralPath $makensis)) { throw 'NSIS is missing: put NSIS 3 into .tools\nsis.' }
$single = Join-Path $root 'installer\RaspberryX-Manager.exe'
New-Item -ItemType Directory -Path (Split-Path -Parent $single) -Force | Out-Null
$packed = Join-Path $new 'RaspberryX-Manager.exe'
& $makensis '/V2' "/DVERSION=$version" "/DSOURCE=$new" ('/DICON=' + (Join-Path $app 'src-tauri\icons\icon.ico')) "/DOUT=$packed" (Join-Path $app 'src-tauri\single-exe.nsi')
if ($LASTEXITCODE -ne 0) { throw "RaspberryX-Manager.exe could not be made (exit $LASTEXITCODE)." }

$locked = @()
try { Copy-Item -LiteralPath $packed -Destination $single -Force; Write-Host ('Updated: ' + $single) }
catch [System.IO.IOException], [System.UnauthorizedAccessException] { $locked += $single }
foreach ($folder in @((Join-Path $root 'payload\RaspberryX'), $openFolder)) {
    if (-not (Test-Path -LiteralPath $folder)) { continue }
    try { Copy-Item -LiteralPath $exe -Destination $folder -Force; Write-Host ('Updated: ' + $folder) }
    catch [System.IO.IOException], [System.UnauthorizedAccessException] { $locked += $folder; continue }
    if ($folder -eq $openFolder) {
        # The Manager uses the files next to it to build an ISO, so they must be new too.
        foreach ($part in @('Tweaks', 'Iso', 'Tweaker.ps1', 'updates.json', 'raspberry-x-wallpaper.png', 'raspberry-x-user.png')) {
            $old = Join-Path $folder $part
            if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
            Copy-Item -LiteralPath (Join-Path $new $part) -Destination $folder -Recurse -Force
        }
        $taskbar = Join-Path $folder 'RaspberryX-Taskbar.exe'
        if (Test-Path -LiteralPath $taskbar) { Remove-Item -LiteralPath $taskbar -Force }
    }
}
if ($locked) { Write-Host ('NOT updated, Raspberry X Manager is open there. Close it and run this again: ' + ($locked -join ', ')) -ForegroundColor Yellow; exit 2 }
Write-Host 'Every copy is up to date.'
exit 0
