@{
    Key                            = 'High'
    DisplayName                    = 'HIGH-END'
    IntendedFor                    = '16 GB+ RAM, eight or more logical processors, and SSD/NVMe/virtual boot storage.'
    PowerPlan                      = 'Raspberry X Ultimate'
    UseUltimatePerformance         = $true
    UseUltimatePerformanceOnLaptop = $false
    DisableSysMainWhenSlowStorage  = $false
    # Hardware GPU scheduling on real GPUs only (skipped in virtual machines).
    Registry                       = @(
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Value = 2; When = 'RealGpu'; Note = 'Hardware GPU scheduling on (high-end profile)' }
    )
}
