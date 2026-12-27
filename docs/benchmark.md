# Benchmark

[Documentation](README.md) › Benchmark

Raspberry X OS against Normal Windows 11 in Fortnite, on the same PC and on the same day (25 December 2026).

| Fortnite | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **1% Low** | 246.1 | 225.9 | 8.9% more |
| **0.2% Low** | 178.9 | 162.9 | 9.8% more |
| **Average FPS** | 451.4 | 427.8 | 5.5% more |

The 1% Low is the most important number here. The Lows are the slowest moments of the game, and higher Lows mean fewer drops. You feel that more than a higher average. CapFrameX calls them 1% and 0.2% percentile.

> [!NOTE]
> This is one game on one PC. Your numbers will be different, and we do not promise more FPS.

![CapFrameX: average FPS, 1% and 0.2% percentile. RX OS has 451.4, 246.1 and 178.9. Normal Windows has 427.8, 225.9 and 162.9.](images/benchmark-fps.webp)

Top: RX OS. Bottom: Normal Windows.

## Each game

| 1% Low | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **Game 1** | 236.2 | 234.7 | 0.6% more |
| **Game 2** | 261.9 | 236.5 | 10.7% more |
| **Game 3** | 242.1 | 212.5 | 13.9% more |

| Average FPS | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **Game 1** | 445.4 | 448.9 | 0.8% less |
| **Game 2** | 466.4 | 434.5 | 7.3% more |
| **Game 3** | 442.3 | 400.1 | 10.5% more |

In the first game both systems were almost the same. RX OS was faster in the other two.

You can check everything yourself: [download the 6 recordings](https://github.com/mih7ael/raspberry-x-os/raw/main/benchmark/fortnite-captures.zip) and open them in [CapFrameX](https://www.capframex.com). We only changed the name of the PC in them and fixed a typo in the resolution of one file.

## The PC

| Part | Details |
| --- | --- |
| **Processor** | AMD Ryzen 7 5700X3D |
| **Graphics card** | NVIDIA GeForce RTX 4060, driver 621.47 |
| **Memory** | 32 GB DDR4-3200 |
| **Drive** | 1 TB NVMe SSD |
| **Mainboard** | Gigabyte A520M S2H, Resizable BAR off |
| **Windows** | Windows 11 Pro, build 26300.10251 |

Both systems were installed next to each other on the same SSD.

## How we tested

1. Normal Windows was a fresh install from Microsoft with all updates. We did not turn anything off.
2. Both systems had the same graphics driver and the same NVIDIA settings. Game Mode and GPU scheduling were on in both.
3. Fortnite ran in Battle Royale at 1080p, in Performance Mode with low settings.
4. On each system we first played one game without recording, so Fortnite could load all shaders.
5. Then we played 3 games on each system. CapFrameX 1.9.3.3 started to record when we landed and stopped after 180 seconds. We landed at the same 3 places on both systems and walked around in that area.
6. CapFrameX put the 3 recordings of each system together. That makes 540 seconds for each one: 243,758 frames on RX OS and 231,043 frames on Normal Windows.

On Normal Windows, the Epic Games Launcher stayed open while we played, because that is its default.

## Where we landed

The same 3 places on RX OS and on Normal Windows.

![The Fortnite map with the three landing spots: game 1 at the river in the middle, game 2 at Weeping Waters, game 3 at Hungry Heights](images/benchmark-map.webp)

| Game | Place |
| --- | --- |
| **Game 1** | At the river in the middle of the map, south-east of Peely's Point |
| **Game 2** | Weeping Waters |
| **Game 3** | Hungry Heights |

Real games are never exactly the same, because other players do different things. Small differences can come from that. Map: Fortnite.GG. Fortnite and its map belong to Epic Games.

## How smooth it was

In this test RX OS was more stable: its FPS dropped less, and the time from one frame to the next was more even.

![CapFrameX: the time of every frame over 540 seconds](images/benchmark-frametimes.webp)

Green: RX OS. Red: Normal Windows. Lower is better, and a peak is a short stutter. The highest peak of the whole test, 43 ms, was on RX OS. On Normal Windows the highest was 24 ms.

![CapFrameX: how often each frame time happened](images/benchmark-distribution.webp)

Green: RX OS. Red: Normal Windows. The more to the left, the faster the frames.

![CapFrameX: the time difference between one frame and the next](images/benchmark-smoothness.webp)

Top: RX OS. Bottom: Normal Windows. This shows how even the frames are. On RX OS about 98.9% of the frames were less than 2 ms apart from the one before, on Normal Windows about 98.4%.

## Memory and processor

| Nothing open | RX OS | Normal Windows |
| --- | --- | --- |
| **Memory in use** | about 1.4 GB | 4.2 GB |
| **Processor** | 0% | 1–4%, it changes all the time |

The numbers come from Task Manager. On Normal Windows we waited 10 minutes after the start. The number of RX OS was read after the start too, but we did not write down the exact minute.

![Task Manager on Normal Windows: 4.2 GB memory in use, processor at 1%](images/benchmark-ram.webp)

![Task Manager on Normal Windows shortly after it was opened: processor at 4%, 144 processes, running for 10 minutes and 40 seconds](images/benchmark-cpu.webp)

Both pictures are from Normal Windows. The processor goes up and down all the time: the first one shows 1%, the second one 4%. A part of that comes from Task Manager itself, because it needs the processor for a moment when it opens.
