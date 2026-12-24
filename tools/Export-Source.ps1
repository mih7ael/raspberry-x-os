# Copies the public part of the project into a folder, for the GitHub repository.
# Only the parts in this list are copied, so ISOs, build files, screenshots and notes never get out.
# The folder must be a clone of the repository. It is only changed here, nothing is uploaded.
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$Target)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $Target '.git'))) { throw 'The target is not a clone of the repository.' }

$parts = @('app', 'payload', 'tools', 'docs')
foreach ($part in $parts) {
    $old = Join-Path $Target $part
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
}
foreach ($part in @('app', 'payload', 'tools')) {
    robocopy.exe (Join-Path $root $part) (Join-Path $Target $part) /E /NFL /NDL /NJH /NJS /NP `
        /XD node_modules target dist gen Config Logs dryrun-output /XF RaspberryX.exe RaspberryX-Taskbar.exe *.log *.iso *.pdb | Out-Null
    if ($LASTEXITCODE -ge 8) { throw ('Could not copy ' + $part) }
}
$global:LASTEXITCODE = 0
Copy-Item -LiteralPath (Join-Path $root 'github\docs') -Destination $Target -Recurse -Force
Copy-Item -LiteralPath (Join-Path $root 'github\README.md') -Destination $Target -Force
Copy-Item -LiteralPath (Join-Path $root 'Build.ps1') -Destination $Target -Force
Copy-Item -LiteralPath (Join-Path $root 'payload\RaspberryX\Iso\COPYING.GPLv3.txt') -Destination (Join-Path $Target 'LICENSE') -Force
$utf8 = New-Object System.Text.UTF8Encoding($false)

# The rules for this PC are not for the public.
$rules = [System.IO.File]::ReadAllText((Join-Path $root 'AGENTS.md'))
$end = $rules.IndexOf('## User constraints')
if ($end -lt 0) { throw 'AGENTS.md has no part "User constraints".' }
[System.IO.File]::WriteAllText((Join-Path $Target 'AGENTS.md'), $rules.Substring(0, $end).TrimEnd() + "`n", $utf8)
[System.IO.File]::WriteAllText((Join-Path $Target '.gitignore'), (@('node_modules/', 'dist/', 'target/', 'app/src-tauri/gen/', 'work/', '.tools/', 'installer/', 'vault/', 'payload/RaspberryX/RaspberryX.exe', 'payload/RaspberryX/Config/', 'payload/RaspberryX/Logs/', '*.iso', '*.log') -join "`n") + "`n", $utf8)
[System.IO.File]::WriteAllText((Join-Path $Target '.gitattributes'), (@('* -text', '*.pow binary') -join "`n") + "`n", $utf8)

# A last look: nothing with the name of a Windows account may be in the copy.
$private = @($env:USERNAME, 'C:\\Users\\(?!Public|Preview|Default|You\b|<|\[|\(|\.\.|Name\b)[A-Za-z]')
$found = @(Get-ChildItem -LiteralPath $Target -Recurse -File | Where-Object { $_.FullName -notlike (Join-Path $Target '.git\*') -and $_.Length -lt 5MB } | Select-String -Pattern $private -List)
if ($found) { $found | ForEach-Object { Write-Host ('{0}:{1} {2}' -f $_.Path, $_.LineNumber, $_.Line.Trim()) }; throw 'Private text found in the copy.' }
Write-Host 'The copy is ready. Look at it with git diff before you publish it.'
