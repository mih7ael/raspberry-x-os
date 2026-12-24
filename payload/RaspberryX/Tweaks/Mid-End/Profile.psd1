@{
    Key                            = 'Balanced'
    DisplayName                    = 'MID-END / BALANCED'
    IntendedFor                    = 'Most Windows PCs that do not meet the low-end or high-end rules.'
    PowerPlan                      = 'Raspberry X Balanced'
    UseUltimatePerformance         = $false
    UseUltimatePerformanceOnLaptop = $false
    DisableSysMainWhenSlowStorage  = $false
    # Hardware GPU scheduling stays off for stability on mid-range hardware.
    Registry                       = @(
        @{ Scope = 'HKLM'; Path = 'SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Value = 1; When = 'RealGpu'; Note = 'Hardware GPU scheduling off (mid-end profile)' }
    )
}
