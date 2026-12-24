@{
    # Wi-Fi, Bluetooth and the network. Everything is on by default. No profile turns any of it off.
    Options = @(
        @{
            Key         = 'win|wifi'
            Group       = 'Wifi'
            Name        = 'Wi-Fi in Windows'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'After the next restart there is no Wi-Fi until you turn this on again. Only do this when the PC uses a network cable.'
            Short       = 'Off removes Wi-Fi completely, not only the connection.'
            Description = 'Turns off the Wi-Fi service (WlanSvc). Windows then finds no networks and shows no Wi-Fi button. Good for a PC that always uses a cable. A cable works as before.'
            OnText      = 'Wi-Fi can be used.'
            OffText     = 'Wi-Fi is off completely.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WlanSvc'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\WlanSvc'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|bluetooth'
            Group       = 'Bluetooth'
            Name        = 'Bluetooth in Windows'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'After the next restart no Bluetooth mouse, keyboard, controller or headset works until you turn this on again. Have a mouse with a cable ready.'
            Short       = 'Off removes Bluetooth completely, not only the connection.'
            Description = 'Turns off the Bluetooth services and drivers. Windows then has no Bluetooth button and finds no devices.'
            OnText      = 'Bluetooth can be used.'
            OffText     = 'Bluetooth is off completely.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\bthserv'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTAGService'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthAvctpSvc'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BluetoothUserService'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTHUSB'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTHPORT'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthEnum'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthLEEnum'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthMini'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTHMODEM'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\RFCOMM'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\HidBth'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthHidEnum'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthA2dp'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthHFEnum'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthHFAud'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthPan'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\Microsoft_Bluetooth_AvrcpTransport'; Name = 'Start'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\bthserv'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTAGService'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthAvctpSvc'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BluetoothUserService'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTHUSB'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTHPORT'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthEnum'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthLEEnum'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthMini'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BTHMODEM'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\RFCOMM'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\HidBth'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthHidEnum'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthA2dp'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthHFEnum'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthHFAud'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\BthPan'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\Microsoft_Bluetooth_AvrcpTransport'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|networkDiscovery'
            Group       = 'Network'
            Name        = 'Find other devices'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'See PCs, TVs and printers in your network.'
            Description = 'Turns off the services that look for devices in the network and show this PC to them (FDResPub, fdPHost, SSDPSRV, upnphost). Some games and apps open ports on the router with one of them (UPnP).'
            OnText      = 'Devices in your network are found.'
            OffText     = 'This PC does not look for devices and does not show itself.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\FDResPub'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\fdPHost'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\SSDPSRV'; Name = 'Start'; Value = 3 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\upnphost'; Name = 'Start'; Value = 3 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\FDResPub'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\fdPHost'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\SSDPSRV'; Name = 'Start'; Value = 4 }
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\upnphost'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|fileSharing'
            Group       = 'Network'
            Name        = 'Share folders of this PC'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Other PCs can open folders you share.'
            Description = 'Turns off the Server service (LanmanServer). You can still open folders on other PCs.'
            OnText      = 'Shared folders can be opened from other PCs.'
            OffText     = 'Nobody can open folders of this PC over the network.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanServer'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanServer'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|networkFolders'
            Group       = 'Network'
            Name        = 'Open folders of other PCs'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Network drives, a NAS and shared folders do not open anymore. Some programs for work need this too.'
            Short       = 'Network drives and shared folders.'
            Description = 'Turns off the Workstation service (LanmanWorkstation). Network drives, a NAS and shared folders cannot be opened then.'
            OnText      = 'Network drives work.'
            OffText     = 'Network drives do not work.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanWorkstation'; Name = 'Start'; Value = 2 }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\LanmanWorkstation'; Name = 'Start'; Value = 4 }
            )
        }
        @{
            Key         = 'win|netbios'
            Group       = 'Network'
            Name        = 'NetBIOS'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Very old way to find PCs by name.'
            Description = 'Uses the policy "Configure NetBIOS settings" of Microsoft. Only very old devices and programs need it. Off is a little safer in networks of other people.'
            OnText      = 'Windows decides when it is used.'
            OffText     = 'Very old devices are not found by name.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableNetbios'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableNetbios'; Value = 0 }
            )
        }
        @{
            Key         = 'win|localNames'
            Group       = 'Network'
            Name        = 'Local names without a server'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Short       = 'Finds PCs by name when the router does not know them (LLMNR).'
            Description = 'Uses the policy "Turn off multicast name resolution" of Microsoft. Off is a little safer in networks of other people. Some devices at home are only found by their IP address then.'
            OnText      = 'Devices at home are found by name.'
            OffText     = 'Only the router and DNS answer.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Value = 0 }
            )
        }
        @{
            Key         = 'win|ipSix'
            Group       = 'Network'
            Name        = 'IPv6'
            Kind        = 'Toggle'
            Default     = $true
            Windows     = $true
            OnlyWhenSet = $true
            Restart     = 'restart'
            Warning     = 'Some providers need IPv6. Then websites, Xbox party chat or some games do not connect.'
            Short       = 'The newer kind of internet addresses.'
            Description = 'Microsoft advises to keep it on. Turn it off only when your provider has problems with it.'
            OnText      = 'Windows uses IPv6 and IPv4.'
            OffText     = 'Windows uses only IPv4.'
            On          = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters'; Name = 'DisabledComponents'; Remove = $true }
            )
            Off         = @(
                @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters'; Name = 'DisabledComponents'; Value = 255 }
            )
        }
    )
}
