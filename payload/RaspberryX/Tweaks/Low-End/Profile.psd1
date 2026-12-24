@{
    Key                            = 'Low'
    DisplayName                    = 'LOW-END'
    IntendedFor                    = 'Under 8 GB RAM, fewer than four logical processors, or HDD/eMMC/USB boot storage.'
    PowerPlan                      = 'Raspberry X Low'
    UseUltimatePerformance         = $false
    UseUltimatePerformanceOnLaptop = $false
    DisableSysMainWhenSlowStorage  = $true
    # Hardware GPU scheduling stays off on low-end PCs.
    Registry                       = @(
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Value = 1; When = 'RealGpu'; Note = 'Hardware GPU scheduling off (low-end profile)' }
    )
}
