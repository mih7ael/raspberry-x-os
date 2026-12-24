@{
    SchemaVersion = 1
    # Hidden Windows template for Ultimate Performance. Used when a .pow import fails
    # or when the export tool builds the .pow files.
    TemplateGuid  = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
    # Keep these values in sync with RaspberryX-Low.pow, RaspberryX-Balanced.pow and
    # RaspberryX-Ultimate.pow. The tweaker uses this list to rebuild a plan if
    # powercfg /import fails, and the tests check every value.
    Plans         = @(
        @{
            Key         = 'Low'
            Name        = 'Raspberry X Low'
            PlanGuid    = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e51'
            ExportFile  = 'RaspberryX-Low.pow'
            Description = 'Raspberry X Low: cool, responsive plan for low-end PCs with slow disks and few cores.'
            Settings    = @(
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '893dee8e-2bef-41e0-89c6-b55d0929964c'; Name = 'Minimum processor state'; AC = 5; DC = 5; Note = 'Low idle state; low-end CPUs stay cool and still ramp to full speed when needed.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = 'bc5038f7-23e0-4960-96da-33abaf5935ec'; Name = 'Maximum processor state'; AC = 100; DC = 100; Note = 'Never cap the CPU.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = 'be337238-0d82-4146-a960-4f3749d470c7'; Name = 'Processor performance boost mode'; AC = 1; DC = 1; Note = 'Boost enabled (1): good speed without the heat and power spikes of aggressive boost on weak cooling.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '45bcc044-d885-43e2-8605-ee0ec6e96b59'; Name = 'Processor performance boost policy'; AC = 100; DC = 50; Note = 'Full boost policy on AC; balanced on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '0cc5b647-c1df-4637-891a-dec35c318583'; Name = 'Processor performance core parking min cores'; AC = 50; DC = 25; Note = 'Keep half the cores awake on AC, a quarter on battery; avoids parking stalls on few-core CPUs.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'; Name = 'System cooling policy'; AC = 1; DC = 0; Note = 'Active cooling on AC (raise fan before slowing the CPU); passive on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'; Name = 'Processor idle disable'; AC = 0; DC = 0; Note = 'Keep idle states enabled. Forcing the CPU awake wastes power and adds heat.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; Name = 'Processor energy performance preference policy'; AC = 50; DC = 50; Note = 'Balanced firmware preference: enough speed for daily use without extra heat.' }
                @{ Sub = '0012ee47-9041-4b5d-9b77-535fba8b1442'; Id = '6738e2c4-e8a5-4a42-b16a-e040e769756e'; Name = 'Turn off hard disk after'; AC = 0; DC = 0; Note = 'Never spin down disks (seconds; 0 = never). Hard disks are often the slowest part of a low-end PC.' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'; Name = 'Sleep after'; AC = 0; DC = 600; Note = 'Never sleep while plugged in; 10 minutes on battery (seconds).' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '9d7815a6-7ee4-497e-8888-515a05f02364'; Name = 'Hibernate after'; AC = 0; DC = 0; Note = 'Never hibernate automatically.' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = 'bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d'; Name = 'Allow wake timers'; AC = 0; DC = 0; Note = 'Disable wake timers: maintenance tasks cannot wake the PC.' }
                @{ Sub = '2a737441-1930-4402-8d77-b2bebba308a3'; Id = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'; Name = 'USB selective suspend setting'; AC = 0; DC = 1; Note = 'Do not suspend USB devices while plugged in; allow suspend on battery.' }
                @{ Sub = '501a4d13-42af-4429-9fd1-a8218c268e20'; Id = 'ee12f906-d277-404b-b6da-e5fa1a576df5'; Name = 'PCI Express Link State Power Management'; AC = 0; DC = 2; Note = 'PCIe power savings off while plugged in; maximum savings on battery.' }
                @{ Sub = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'; Id = '12bbebe6-58d6-4636-95bb-3217ef867c1a'; Name = 'Wireless Adapter Settings power saving mode'; AC = 0; DC = 2; Note = 'Maximum performance on AC; medium power saving on battery.' }
                @{ Sub = '7516b95f-f776-4464-8c53-06167f40cc99'; Id = '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'; Name = 'Turn off display after'; AC = 0; DC = 180; Note = 'Display stays on while plugged in; 3 minutes on battery (seconds).' }
                @{ Sub = '7516b95f-f776-4464-8c53-06167f40cc99'; Id = 'fbd9aa66-9553-4097-ba44-ed6e9d65eab8'; Name = 'Enable adaptive brightness'; AC = 0; DC = 0; Note = 'No adaptive brightness dimming.' }
                @{ Sub = '0d7dbae2-4294-402a-ba8e-26777e8488cd'; Id = '309dce9b-bef4-4119-9921-a851fb12f0f4'; Name = 'Slide show'; AC = 1; DC = 1; Note = 'Pause desktop slideshow to avoid background decode and disk work.' }
            )
        }
        @{
            Key         = 'Balanced'
            Name        = 'Raspberry X Balanced'
            PlanGuid    = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e52'
            ExportFile  = 'RaspberryX-Balanced.pow'
            Description = 'Raspberry X Balanced: strong AC performance with battery-aware settings for mid-range PCs.'
            Settings    = @(
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '893dee8e-2bef-41e0-89c6-b55d0929964c'; Name = 'Minimum processor state'; AC = 10; DC = 5; Note = 'Low idle on AC and battery; the CPU ramps up at once under load.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = 'bc5038f7-23e0-4960-96da-33abaf5935ec'; Name = 'Maximum processor state'; AC = 100; DC = 100; Note = 'Never cap the CPU.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = 'be337238-0d82-4146-a960-4f3749d470c7'; Name = 'Processor performance boost mode'; AC = 2; DC = 2; Note = 'Aggressive boost (2): take the highest boost clock as soon as there is work.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '45bcc044-d885-43e2-8605-ee0ec6e96b59'; Name = 'Processor performance boost policy'; AC = 100; DC = 50; Note = 'Full boost policy on AC; balanced on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '0cc5b647-c1df-4637-891a-dec35c318583'; Name = 'Processor performance core parking min cores'; AC = 50; DC = 25; Note = 'Keep half the cores awake on AC, a quarter on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'; Name = 'System cooling policy'; AC = 1; DC = 0; Note = 'Active cooling on AC (raise fan before slowing the CPU); passive on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'; Name = 'Processor idle disable'; AC = 0; DC = 0; Note = 'Keep idle states enabled. Forcing the CPU awake wastes power and adds heat.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; Name = 'Processor energy performance preference policy'; AC = 0; DC = 50; Note = 'Firmware preference: performance on AC, balanced on battery.' }
                @{ Sub = '0012ee47-9041-4b5d-9b77-535fba8b1442'; Id = '6738e2c4-e8a5-4a42-b16a-e040e769756e'; Name = 'Turn off hard disk after'; AC = 0; DC = 0; Note = 'Never spin down disks (seconds; 0 = never).' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'; Name = 'Sleep after'; AC = 0; DC = 600; Note = 'Never sleep while plugged in; 10 minutes on battery (seconds).' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '9d7815a6-7ee4-497e-8888-515a05f02364'; Name = 'Hibernate after'; AC = 0; DC = 0; Note = 'Never hibernate automatically.' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = 'bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d'; Name = 'Allow wake timers'; AC = 0; DC = 0; Note = 'Disable wake timers: maintenance tasks cannot wake the PC.' }
                @{ Sub = '2a737441-1930-4402-8d77-b2bebba308a3'; Id = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'; Name = 'USB selective suspend setting'; AC = 0; DC = 1; Note = 'Do not suspend USB devices while plugged in; allow suspend on battery.' }
                @{ Sub = '501a4d13-42af-4429-9fd1-a8218c268e20'; Id = 'ee12f906-d277-404b-b6da-e5fa1a576df5'; Name = 'PCI Express Link State Power Management'; AC = 0; DC = 1; Note = 'PCIe power savings off while plugged in; moderate savings on battery.' }
                @{ Sub = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'; Id = '12bbebe6-58d6-4636-95bb-3217ef867c1a'; Name = 'Wireless Adapter Settings power saving mode'; AC = 0; DC = 2; Note = 'Maximum performance on AC; medium power saving on battery.' }
                @{ Sub = '7516b95f-f776-4464-8c53-06167f40cc99'; Id = '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'; Name = 'Turn off display after'; AC = 0; DC = 180; Note = 'Display stays on while plugged in; 3 minutes on battery (seconds).' }
                @{ Sub = '7516b95f-f776-4464-8c53-06167f40cc99'; Id = 'fbd9aa66-9553-4097-ba44-ed6e9d65eab8'; Name = 'Enable adaptive brightness'; AC = 0; DC = 0; Note = 'No adaptive brightness dimming.' }
                @{ Sub = '0d7dbae2-4294-402a-ba8e-26777e8488cd'; Id = '309dce9b-bef4-4119-9921-a851fb12f0f4'; Name = 'Slide show'; AC = 1; DC = 1; Note = 'Pause desktop slideshow to avoid background decode and disk work.' }
            )
        }
        @{
            Key         = 'High'
            Name        = 'Raspberry X Ultimate'
            PlanGuid    = 'a3f5c2e1-7b4d-4c9a-9e2f-6d1b8a4c0e53'
            ExportFile  = 'RaspberryX-Ultimate.pow'
            Description = 'Raspberry X Ultimate: Ultimate Performance base with low-latency devices on AC and battery-aware settings.'
            Settings    = @(
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '893dee8e-2bef-41e0-89c6-b55d0929964c'; Name = 'Minimum processor state'; AC = 100; DC = 5; Note = 'CPU at 100% while plugged in (Ultimate Performance style); low idle states on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = 'bc5038f7-23e0-4960-96da-33abaf5935ec'; Name = 'Maximum processor state'; AC = 100; DC = 100; Note = 'Never cap the CPU.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = 'be337238-0d82-4146-a960-4f3749d470c7'; Name = 'Processor performance boost mode'; AC = 2; DC = 2; Note = 'Aggressive boost (2): take the highest boost clock as soon as there is work.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '45bcc044-d885-43e2-8605-ee0ec6e96b59'; Name = 'Processor performance boost policy'; AC = 100; DC = 40; Note = 'Full boost policy on AC; Ultimate Performance default on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '0cc5b647-c1df-4637-891a-dec35c318583'; Name = 'Processor performance core parking min cores'; AC = 100; DC = 10; Note = '100 disables core parking on AC; Ultimate Performance default on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'; Name = 'System cooling policy'; AC = 1; DC = 0; Note = 'Active cooling on AC (raise fan before slowing the CPU); passive on battery.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'; Name = 'Processor idle disable'; AC = 0; DC = 0; Note = 'Keep idle states enabled. Forcing the CPU awake wastes power and adds heat without real speed.' }
                @{ Sub = '54533251-82be-4824-96c1-47b60b740d00'; Id = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; Name = 'Processor energy performance preference policy'; AC = 0; DC = 50; Note = 'Firmware preference: performance on AC, balanced on battery.' }
                @{ Sub = '0012ee47-9041-4b5d-9b77-535fba8b1442'; Id = '6738e2c4-e8a5-4a42-b16a-e040e769756e'; Name = 'Turn off hard disk after'; AC = 0; DC = 0; Note = 'Never spin down disks (seconds; 0 = never).' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'; Name = 'Sleep after'; AC = 0; DC = 600; Note = 'Never sleep while plugged in; 10 minutes on battery (seconds).' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '9d7815a6-7ee4-497e-8888-515a05f02364'; Name = 'Hibernate after'; AC = 0; DC = 0; Note = 'Never hibernate automatically.' }
                @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = 'bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d'; Name = 'Allow wake timers'; AC = 0; DC = 0; Note = 'Disable wake timers: maintenance tasks cannot wake the PC.' }
                @{ Sub = '2a737441-1930-4402-8d77-b2bebba308a3'; Id = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'; Name = 'USB selective suspend setting'; AC = 0; DC = 1; Note = 'Do not suspend USB devices while plugged in; allow suspend on battery.' }
                @{ Sub = '501a4d13-42af-4429-9fd1-a8218c268e20'; Id = 'ee12f906-d277-404b-b6da-e5fa1a576df5'; Name = 'PCI Express Link State Power Management'; AC = 0; DC = 2; Note = 'PCIe power savings off while plugged in (lower GPU/NVMe latency); maximum savings on battery.' }
                @{ Sub = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'; Id = '12bbebe6-58d6-4636-95bb-3217ef867c1a'; Name = 'Wireless Adapter Settings power saving mode'; AC = 0; DC = 2; Note = 'Maximum performance on AC; medium power saving on battery.' }
                @{ Sub = '7516b95f-f776-4464-8c53-06167f40cc99'; Id = '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'; Name = 'Turn off display after'; AC = 0; DC = 180; Note = 'Display stays on while plugged in; 3 minutes on battery (seconds).' }
                @{ Sub = '7516b95f-f776-4464-8c53-06167f40cc99'; Id = 'fbd9aa66-9553-4097-ba44-ed6e9d65eab8'; Name = 'Enable adaptive brightness'; AC = 0; DC = 0; Note = 'No adaptive brightness dimming.' }
                @{ Sub = '0d7dbae2-4294-402a-ba8e-26777e8488cd'; Id = '309dce9b-bef4-4119-9921-a851fb12f0f4'; Name = 'Slide show'; AC = 1; DC = 1; Note = 'Pause desktop slideshow to avoid background decode and disk work.' }
            )
        }
    )
}
