# Benchmark

[Documentation](README.md) › Benchmark

Raspberry X OS against Normal Windows 11 in Fortnite and Valorant, on the same PC.

| 1% Low | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **Fortnite** | 246.1 | 225.9 | 8.9% more |
| **Valorant** | 588.5 | 542.3 | 8.5% more |

The 1% Low is the most important number here. The Lows are the slowest moments of the game, and higher Lows mean fewer drops. You feel that more than a higher average. CapFrameX calls them 1% and 0.2% percentile.

> [!NOTE]
> These are two games on one PC. Your numbers will be different, and we do not promise more FPS.

## Fortnite

Tested on 25 December 2026.

| Fortnite | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **1% Low** | 246.1 | 225.9 | 8.9% more |
| **0.2% Low** | 178.9 | 162.9 | 9.8% more |
| **Average FPS** | 451.4 | 427.8 | 5.5% more |

![CapFrameX: Fortnite, average FPS, 1% and 0.2% percentile. RX OS has 451.4, 246.1 and 178.9. Normal Windows has 427.8, 225.9 and 162.9.](images/benchmark-fps.webp)

Top: RX OS. Bottom: Normal Windows.

### Each Fortnite game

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

### Fortnite settings

The same on both systems.

| Setting | Value |
| --- | --- |
| **Window Mode** | Fullscreen |
| **Resolution** | 1920 x 1080 (16:9) |
| **Vsync** | Off |
| **Frame Rate Limit** | Unlimited |
| **Rendering Mode** | Performance |
| **3D Resolution** | 100% |
| **Dynamic 3D Resolution** | Off |
| **View Distance** | Near |
| **Textures** | Low |
| **Meshes** | Low |
| **NVIDIA Reflex Low Latency** | On + Boost |

### How we tested Fortnite

1. Normal Windows was a fresh install from Microsoft with all updates. We did not turn anything off.
2. Both systems had the same graphics driver and the same NVIDIA settings. Game Mode and GPU scheduling were on in both.
3. Fortnite ran in Battle Royale with the [settings above](#fortnite-settings).
4. On each system we first played one game without recording, so Fortnite could load all shaders.
5. Then we played 3 games on each system. CapFrameX 1.9.3.3 started to record when we landed and stopped after 180 seconds. We landed at the same 3 places on both systems and walked around in that area.
6. CapFrameX put the 3 recordings of each system together. That makes 540 seconds for each one: 243,758 frames on RX OS and 231,043 frames on Normal Windows.

On Normal Windows, the Epic Games Launcher stayed open while we played, because that is its default.

### Where we landed

The same 3 places on RX OS and on Normal Windows.

![The Fortnite map with the three landing spots: game 1 at the river in the middle, game 2 at Weeping Waters, game 3 at Hungry Heights](images/benchmark-map.webp)

| Game | Place |
| --- | --- |
| **Game 1** | At the river in the middle of the map, south-east of Peely's Point |
| **Game 2** | Weeping Waters |
| **Game 3** | Hungry Heights |

Real games are never exactly the same, because other players do different things. Small differences can come from that. Map: Fortnite.GG. Fortnite and its map belong to Epic Games.

### How smooth Fortnite was

In this test RX OS was more stable: its FPS dropped less, and the time from one frame to the next was more even.

![CapFrameX: the time of every frame over 540 seconds](images/benchmark-frametimes.webp)

Green: RX OS. Red: Normal Windows. Lower is better, and a peak is a short stutter. The highest peak in Fortnite, 43 ms, was on RX OS. On Normal Windows the highest was 24 ms.

![CapFrameX: how often each frame time happened](images/benchmark-distribution.webp)

Green: RX OS. Red: Normal Windows. The more to the left, the faster the frames.

![CapFrameX: the time difference between one frame and the next](images/benchmark-smoothness.webp)

Top: RX OS. Bottom: Normal Windows. This shows how even the frames are. On RX OS about 98.9% of the frames were less than 2 ms apart from the one before, on Normal Windows about 98.4%.

## Valorant

Tested on 27 December 2026.

| Valorant | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **1% Low** | 588.5 | 542.3 | 8.5% more |
| **0.2% Low** | 526.7 | 473.2 | 11.3% more |
| **Average FPS** | 876.3 | 819.0 | 7.0% more |

![CapFrameX: Valorant, average FPS, 1% and 0.2% percentile. RX OS has 876.3, 588.5 and 526.7. Normal Windows has 819, 542.3 and 473.2.](images/benchmark-valorant-fps.webp)

Top: RX OS. Bottom: Normal Windows.

These numbers are higher than in a real match, because we walked through an empty map without any fights.

### Each Valorant run

| 1% Low | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **Run 1** | 609.9 | 517.5 | 17.9% more |
| **Run 2** | 585.7 | 564.0 | 3.8% more |
| **Run 3** | 576.6 | 556.7 | 3.6% more |

| Average FPS | RX OS | Normal Windows | Difference |
| --- | --- | --- | --- |
| **Run 1** | 891.5 | 802.2 | 11.1% more |
| **Run 2** | 872.8 | 831.5 | 5.0% more |
| **Run 3** | 864.6 | 823.2 | 5.0% more |

RX OS was faster in all three runs. The first run shows the biggest difference.

You can check this too: [download the 6 Valorant recordings](https://github.com/mih7ael/raspberry-x-os/raw/main/benchmark/valorant-captures.zip). We only changed the names of the PC in them.

### Valorant settings

The same on both systems.

| Setting | Value |
| --- | --- |
| **Display Mode** | Fullscreen |
| **Resolution** | 1920 x 1080 (16:9) |
| **FPS limits** | Off |
| **NVIDIA Reflex Low Latency** | On + Boost |
| **Multithreaded Rendering** | On |
| **Material, Texture, Detail and UI Quality** | Low |
| **VSync** | Off |
| **Anti-Aliasing** | MSAA 2x |
| **Anisotropic Filtering** | 4x |
| **Vignette, Improve Clarity, Experimental Sharpening** | Off |
| **Bloom, Distortion, Cast Shadows** | Off |

### How we tested Valorant

1. We started a custom game on the map Split, without other players.
2. We walked the [same way](#where-we-walked) on both systems, without shooting and without abilities.
3. CapFrameX 1.9.3.3 recorded 100 seconds, 3 times on each system.
4. CapFrameX put the 3 recordings of each system together. That makes 300 seconds for each one: 262,891 frames on RX OS and 245,692 frames on Normal Windows.

### Where we walked

The map is **Split**, in a custom game. The way was the same on RX OS and on Normal Windows.

![Our drawing of the Valorant map Split with the way we walked: from the attacker spawn over A, past the defender spawn, over B and back to the attacker spawn](images/benchmark-valorant-map.webp)

Start at the green dot and follow the arrows: attacker spawn, A, defender spawn, B and back. If we were back before the 100 seconds were over, we started the next round.

We drew this map ourselves, and it is simplified. Valorant and its maps belong to Riot Games.

### How smooth Valorant was

![CapFrameX: the time of every Valorant frame over 300 seconds](images/benchmark-valorant-frametimes.webp)

Green: RX OS. Red: Normal Windows. Lower is better, and a peak is a short stutter. The highest peak, 27 ms, was on RX OS. It happened once. On Normal Windows the highest was 10 ms.

![CapFrameX: how often each frame time happened in Valorant](images/benchmark-valorant-distribution.webp)

Green: RX OS. Red: Normal Windows. The more to the left, the faster the frames.

![CapFrameX: the time difference between one Valorant frame and the next](images/benchmark-valorant-smoothness.webp)

Top: RX OS. Bottom: Normal Windows. Both were very even: on RX OS 99.99% of the frames were less than 2 ms apart from the one before, on Normal Windows 99.97%.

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

## Memory and processor

| Nothing open | RX OS | Normal Windows |
| --- | --- | --- |
| **Memory in use** | about 1.4 GB | 4.2 GB |
| **Processor** | 0% | 1–4%, it changes all the time |

The numbers come from Task Manager. On Normal Windows we waited 10 minutes after the start. The number of RX OS was read after the start too, but we did not write down the exact minute.

The processor goes up and down all the time. A part of that comes from Task Manager itself, because it needs the processor for a moment when it opens.
