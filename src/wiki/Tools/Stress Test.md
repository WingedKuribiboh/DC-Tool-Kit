# Stress Test

All in `Tools\Stress Test\`.

| Tool | What it does |
|---|---|
| **FurMark (GUI)** | GPU stress test with a window to pick settings. Use this one normally. |
| **FurMark** | FurMark without the settings window. |
| **Prime95** | CPU and RAM stress test. Use *Small FFTs* for CPU heat, *Blend* to include RAM. |

## How to use
- Run for **15-30 minutes** while watching temperatures (FurMark shows the GPU temperature).
- Crashes, freezes, artifacts on screen, or errors in Prime95 point to a hardware, cooling or power supply problem.
- For RAM, also run **Memtest86+** from the boot menu (see [[ISOs]]).

> [!warning]
> Stop the test straight away if temperatures go above about 90-95 °C or the machine smells hot. Do not leave a stress test running unattended.

Back to [[Tools]].
