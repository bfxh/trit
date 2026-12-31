| Threads | f32 GMAC/s | Mask GMAC/s | Mask ×f32 | tryte GMAC/s | tryte ×f32 | Auto-pick GMAC/s | Auto ×f32 | Load |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 4.89 | 21.2 | **4.3x** | 17.2 | 3.5x | 17.2 | 3.5x | 25%/12% |
| 2 | 7.02 | 40.3 | **5.7x** | 34.2 | 4.9x | 34.2 | 4.9x | 15%/18% |
| 4 | 7.90 | 71.6 | **9.1x** | 57.7 | 7.3x | 58.2 | 7.4x | 19%/17% |
| 8 | 8.14 | 114.7 | **14.1x** | 106.3 | 13.1x | 105.1 | 12.9x | 16%/5% |
| 10 | 8.35 | 138.2 | **16.6x** | 129.4 | 15.5x | 142.9 | 17.1x | 33%/16% |
| 12 | 8.04 | 158.0 | **19.6x** | 135.4 | 16.8x | 157.3 | 19.6x | 13%/35% |
| 14 | 8.07 | 186.9 | **23.2x** | 161.5 | 20.0x | 197.5 | 24.5x | 20%/17% |
| 16 | 8.36 | 175.9 | **21.1x** | 159.7 | 19.1x | 209.4 | 25.1x | 50%/23% |
| 18 | 8.32 | 168.5 | **20.2x** | 176.6 | 21.2x | 223.3 | 26.8x | 27%/19% |
| 20 | 8.23 | 185.9 | **22.6x** | 170.9 | 20.8x | 239.4 | 29.1x | 9%/25% |

This machine has 24 logical cores; the table is 131072×1024 streaming (memory wall), 5 rounds × median of 3 per cell; peak at 14 threads (mask 186.9 GMAC/s, 23.2× f32).

> Absolute GMAC/s is noticeably load-dependent (±30% measured on this machine); across machines/time windows compare only the "×f32" columns; the multiple depends on cores, cache, and memory bandwidth, not a code constant.