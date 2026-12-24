# Profiles and power plans

[Documentation](../README.md) › Profiles and power plans

The app suggests a profile for your hardware. All three use the same [tweaks](../catalog/tweaks.md). They differ in the power plan and a few settings for weak or strong PCs.

| | Low-end | Balanced | High-end |
| --- | --- | --- | --- |
| **Suggested for** | Under 8 GB RAM, fewer than 4 threads, or Windows on a hard disk | All other PCs | 16 GB RAM, 8 threads and an SSD, or more |
| **Power plan** | Raspberry X Low | Raspberry X Balanced | Raspberry X Ultimate |
| **GPU scheduling** | Off | Off | On |
| **SysMain** | Off on slow drives | Not changed | Not changed |

You can switch GPU scheduling yourself under **System > Gaming**.

## Power plans

| Setting (plugged in / battery) | Low | Balanced | Ultimate |
| --- | --- | --- | --- |
| Lowest processor speed | 5% / 5% | 10% / 5% | 100% / 5% |
| Highest processor speed | 100% / 100% | 100% / 100% | 100% / 100% |
| Cores that stay awake | 50% / 25% | 50% / 25% | 100% / 10% |
| Screen off after | Never / 3 min | Never / 3 min | Never / 3 min |
| Sleep after | Never / 10 min | Never / 10 min | Never / 10 min |

Raspberry X Ultimate keeps the processor at full speed, so it uses more power and the PC gets warmer. You can install and change plans under **System > Power** without applying a profile.

## Apply a profile again

**Apply** on the Profiles page sets every option to the value of Raspberry X and removes the listed apps, except the Microsoft Store. It shows what will change before you confirm.
