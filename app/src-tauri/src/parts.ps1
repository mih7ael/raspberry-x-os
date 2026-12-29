# Windows settings that only have a PowerShell command. parts.rs runs this text and checks every value first.
# Values come from the environment, so nothing of the user becomes part of a command line.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$data = if ($env:RX_DATA) { $env:RX_DATA | ConvertFrom-Json } else { $null }
$answer = @{ ok = $true }

function Invoke-Tool {
    param([string]$Program, [string[]]$Arguments)
    & (Join-Path $env:SystemRoot "System32\$Program") @Arguments | Out-Null
    return $LASTEXITCODE
}

try {
    switch ($env:RX_PART) {
        'vpn/read' {
            $answer.list = @(Get-VpnConnection | ForEach-Object { @{ id = $_.Name; server = [string]$_.ServerAddress; connected = $_.ConnectionStatus -eq 'Connected' } })
        }
        'vpn/add' {
            $new = @{ Name = $data.id; ServerAddress = $data.server; TunnelType = $data.kind; RememberCredential = $true; Force = $true }
            if ($data.secret) { $new.L2tpPsk = $data.secret }
            Add-VpnConnection @new
        }
        'vpn/remove' {
            if ((Get-VpnConnection -Name $data.id).ConnectionStatus -eq 'Connected') { [void](Invoke-Tool 'rasdial.exe' @($data.id, '/disconnect')) }
            Remove-VpnConnection -Name $data.id -Force
        }
        'vpn/disconnect' { if ((Invoke-Tool 'rasdial.exe' @($data.id, '/disconnect')) -ne 0) { throw 'The VPN could not be disconnected.' } }

        'ip/dns' {
            if (@($data.servers).Count) { Set-DnsClientServerAddress -InterfaceAlias $data.id -ServerAddresses @($data.servers) }
            else { Set-DnsClientServerAddress -InterfaceAlias $data.id -ResetServerAddresses }
            Clear-DnsClientCache
        }
        'ip/dhcp' {
            [void](Invoke-Tool 'netsh.exe' @('interface', 'ipv4', 'set', 'address', "name=$($data.id)", 'source=dhcp'))
            Set-DnsClientServerAddress -InterfaceAlias $data.id -ResetServerAddresses
        }
        'ip/static' {
            $name = "name=$($data.id)"
            if ((Invoke-Tool 'netsh.exe' @('interface', 'ipv4', 'set', 'address', $name, 'source=static', "address=$($data.ip)", "mask=$($data.mask)", "gateway=$($data.gateway)")) -ne 0) { throw 'Windows did not accept this address.' }
            # Without DHCP there is no DNS server either, so the router is used.
            if (-not $data.ownDns) { Set-DnsClientServerAddress -InterfaceAlias $data.id -ServerAddresses $data.gateway }
            $found = $false
            for ($i = 0; $i -lt 10 -and -not $found; $i++) {
                Start-Sleep -Seconds 1
                $found = Test-Connection -ComputerName $data.gateway -Count 1 -Quiet
            }
            if (-not $found) {
                [void](Invoke-Tool 'netsh.exe' @('interface', 'ipv4', 'set', 'address', $name, 'source=dhcp'))
                if (-not $data.ownDns) { Set-DnsClientServerAddress -InterfaceAlias $data.id -ResetServerAddresses }
                throw 'The router did not answer, so the automatic address is back.'
            }
        }

        'eee/set' {
            $card = @(Get-NetAdapter -IncludeHidden | Where-Object { $_.InterfaceGuid -eq $data.guid })
            if ($card.Count -ne 1) { throw 'This network adapter was not found.' }
            # The star of *EEE is a wildcard for these commands, so the exact setting is picked first.
            $setting = @(Get-NetAdapterAdvancedProperty -AllProperties -Name ([WildcardPattern]::Escape($card[0].Name)) | Where-Object { $_.RegistryKeyword -eq '*EEE' })
            if ($setting.Count -ne 1) { throw 'The driver of this network card does not have this setting.' }
            $setting[0] | Set-NetAdapterAdvancedProperty -RegistryValue $data.value
        }

        'features/read' {
            $names = @($data.names)
            $answer.list = @(Get-CimInstance -ClassName Win32_OptionalFeature | Where-Object { $names -contains $_.Name } | ForEach-Object { @{ id = $_.Name; on = $_.InstallState -eq 1 } })
        }
        'features/set' {
            $result = if ($data.on) { Enable-WindowsOptionalFeature -Online -FeatureName $data.id -All -NoRestart -WarningAction SilentlyContinue } else { Disable-WindowsOptionalFeature -Online -FeatureName $data.id -NoRestart -WarningAction SilentlyContinue }
            $answer.restart = [bool]$result.RestartNeeded
        }

        'languages/add' {
            Install-Language -Language $data.id | Out-Null
            $list = Get-WinUserLanguageList
            if (-not ($list | Where-Object { $_.LanguageTag -eq $data.id })) { $list.Add($data.id); Set-WinUserLanguageList -LanguageList $list -Force }
        }
        'languages/remove' {
            $list = Get-WinUserLanguageList
            $gone = $list | Where-Object { $_.LanguageTag -eq $data.id }
            if ($gone -and $list.Count -gt 1) { [void]$list.Remove($gone); Set-WinUserLanguageList -LanguageList $list -Force }
            Uninstall-Language -Language $data.id | Out-Null
        }
        'languages/use' {
            Set-WinUILanguageOverride -Language $data.id
            Set-SystemPreferredUILanguage -Language $data.id
        }
        'keyboards/read' {
            # More languages can use the same layout (the part after the colon). It is one keyboard for the user.
            $answer.list = @(Get-WinUserLanguageList | ForEach-Object { $_.InputMethodTips } | Group-Object { $_.Substring(5).ToLowerInvariant() } | ForEach-Object { @{ id = $_.Group[0].ToLowerInvariant() } })
        }
        'keyboards/add' {
            $list = Get-WinUserLanguageList
            # The part before the colon is the language. Without it in the list, the first language gets the keyboard.
            $tag = [System.Globalization.CultureInfo]::GetCultureInfo([Convert]::ToInt32($data.id.Substring(0, 4), 16)).Name
            $owner = $list | Where-Object { $_.LanguageTag -eq $tag } | Select-Object -First 1
            if (-not $owner) { $owner = $list[0] }
            $owner.InputMethodTips.Add($data.id)
            Set-WinUserLanguageList -LanguageList $list -Force
        }
        'keyboards/remove' {
            $list = Get-WinUserLanguageList
            $layout = $data.id.Substring(5)
            $left = @($list | ForEach-Object { $_.InputMethodTips } | Where-Object { $_.Substring(5) -ne $layout })
            if ($left.Count -eq 0) { throw 'Windows needs one keyboard.' }
            # Windows gives a language without a keyboard its normal one back, so such a language gets a layout that stays.
            $other = @($left | Where-Object { $_ -match '^[0-9a-f]{4}:[0-9a-f]{8}$' } | ForEach-Object { $_.Substring(5) })[0]
            foreach ($language in $list) {
                $old = @($language.InputMethodTips | Where-Object { $_.Substring(5) -eq $layout })
                if ($old.Count -eq 0) { continue }
                foreach ($tip in $old) { [void]$language.InputMethodTips.Remove($tip) }
                if ($language.InputMethodTips.Count -gt 0) { continue }
                if (-not $other) { throw 'This language needs a keyboard. Add another one first.' }
                $language.InputMethodTips.Add($old[0].Substring(0, 5) + $other)
            }
            Set-WinUserLanguageList -LanguageList $list -Force
            if (@(Get-WinUserLanguageList | ForEach-Object { $_.InputMethodTips } | Where-Object { $_.Substring(5) -eq $layout }).Count -gt 0) { throw 'Windows added this keyboard again.' }
        }

        'license/read' {
            $product = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -Property Name, LicenseStatus, PartialProductKey | Select-Object -First 1
            $answer.active = $product.LicenseStatus -eq 1
            $answer.key = [string]$product.PartialProductKey
        }
        { $_ -in 'license/key', 'license/activate' } {
            if ($data.key) {
                $service = Get-CimInstance -ClassName SoftwareLicensingService
                try { Invoke-CimMethod -InputObject $service -MethodName InstallProductKey -Arguments @{ ProductKey = $data.key } | Out-Null } catch { throw 'Windows does not accept this product key.' }
                Invoke-CimMethod -InputObject $service -MethodName RefreshLicenseStatus | Out-Null
            }
            $product = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" | Select-Object -First 1
            if (-not $product) { throw 'Windows has no product key yet.' }
            try { Invoke-CimMethod -InputObject $product -MethodName Activate | Out-Null } catch { throw 'Microsoft did not activate Windows with this key. Check the key and your internet.' }
        }

        'repair/run' {
            $image = Invoke-Tool 'dism.exe' @('/Online', '/Cleanup-Image', '/RestoreHealth', '/Quiet', '/NoRestart')
            $files = Invoke-Tool 'sfc.exe' @('/scannow')
            if ($image -notin 0, 3010) { throw 'Windows could not repair its files. Check your internet and try again.' }
            if ($files -ne 0) { throw 'Windows found damaged files that it could not repair. Restart the PC and try again.' }
            $answer.restart = $image -eq 3010
        }
        'repair/counters' {
            # The 32 bit part needs its own call. Windows sometimes answers only the second one.
            foreach ($folder in 'System32', 'SysWOW64') {
                $program = Join-Path $env:SystemRoot "$folder\lodctr.exe"
                if (-not (Test-Path -LiteralPath $program)) { continue }
                & $program /R | Out-Null
                if ($LASTEXITCODE -ne 0) { & $program /R | Out-Null }
                if ($LASTEXITCODE -ne 0) { throw 'Windows could not rebuild the counters.' }
            }
        }
        'repair/allSettings' {
            $folder = Join-Path ([Environment]::GetFolderPath('Desktop')) 'All settings.{ED7BA470-8E54-465E-825C-99712043E01C}'
            if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder | Out-Null }
        }

        'account/read' {
            $user = Get-LocalUser -SID ([Security.Principal.WindowsIdentity]::GetCurrent().User)
            $answer.local = [string]$user.PrincipalSource -eq 'Local'
            $answer.login = [string]$user.Name
            $answer.name = if ($user.FullName) { [string]$user.FullName } else { [string]$user.Name }
        }
        'account/set' {
            $user = Get-LocalUser -SID ([Security.Principal.WindowsIdentity]::GetCurrent().User)
            if ([string]$user.PrincipalSource -ne 'Local') { throw 'This name belongs to your Microsoft account. Change it at account.microsoft.com.' }
            Set-LocalUser -SID $user.SID -FullName $data.name
        }
        'cleanup/updates' { if ((Invoke-Tool 'dism.exe' @('/Online', '/Cleanup-Image', '/StartComponentCleanup', '/Quiet', '/NoRestart')) -notin 0, 3010) { throw 'Windows could not remove the old update files.' } }

        'scan/quick' { Start-MpScan -ScanType QuickScan }
        'scan/update' { Update-MpSignature }
        default { throw 'Unknown action.' }
    }
}
catch { $answer = @{ ok = $false; message = [string]$_.Exception.Message } }
$answer | ConvertTo-Json -Depth 5 -Compress
