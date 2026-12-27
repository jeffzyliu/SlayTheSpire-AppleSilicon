# Benchmark: arm64 against Intel

`./sts bench 4` on 26 December 2026: Apple M4 Pro, macOS 27.0, on mains power, display awake, 1280 × 720 window, 3 scripted combats. Each value
is the median of four runs, with the lowest and highest in brackets. All native libraries of the arm64 app are built by this project.

- At a 60 fps cap, the arm64 app needs 49% less processor energy and 18% less processor time. It needs 18% less memory and 46% less energy to start.
- Its slowest 1% of frames are better: 50 fps against 39 at the cap, and 118 against 56 without one.
- `intel-zulu` is the stock app on the Java version of the arm64 app. It is about as slow as the stock app, so the gain comes from Rosetta's
  absence and not from the newer Java.

What it does not show: the energy of the graphics chip and the screen, long sessions, mods, larger windows. The harness adds its own frame
pacing, so compare the columns, not single values with the real game. Do not compare processor time between benchmarks: macOS moves the game
between fast and slow cores, so the same work can take more time and less energy. The average frame rate without a cap varies a lot.

HiDPI mode, 3840 x 2160 against 1920 x 1080, borderless, three runs each: no measurable difference in processor energy or in frame times at the
60 fps cap, 9% more memory (1.92 against 1.76 GB), and 10% fewer frames without a cap (333 against 371 fps). The graphics chip needs about 0.9 watts
more at the cap, 3.3 against 2.4 for the whole Mac, in two runs each.

Two earlier benchmarks gave the same picture: 41% less energy at the cap with prebuilt LWJGL and OpenAL libraries, and 45% less with the display
asleep.

```
60fps (arm64 x4, intel x4, intel-zulu x4)
                                                 arm64                     intel                intel-zulu
run, seconds                          54.9 (54.8-54.9)          55.2 (55.2-55.2)          55.2 (55.2-55.2)
CPU, % of one core                    33.5 (31.0-34.7)          41.1 (37.6-41.5)          40.1 (38.5-41.6)
CPU power, watts                         0.4 (0.3-0.4)             0.7 (0.7-0.8)             0.8 (0.7-0.8)
CPU energy, joules                    20.8 (19.0-23.0)          41.1 (39.3-44.7)          43.0 (39.3-46.0)
startup CPU, seconds                     5.3 (4.6-5.5)             8.9 (8.5-9.0)             8.7 (8.6-8.8)
startup energy, joules                18.7 (17.9-19.1)          34.6 (34.0-35.6)          34.8 (34.0-35.4)
memory at end, MB               1743.5 (1733.2-1769.8)    2136.9 (2121.5-2145.8)    2166.5 (2130.5-2183.2)
peak memory, MB                 1755.0 (1740.6-1778.6)    2136.9 (2121.5-2145.8)    2166.5 (2130.5-2183.2)
combat fps, average                   60.0 (60.0-60.0)          59.9 (59.9-59.9)          59.9 (59.9-59.9)
combat fps, 1% low                    50.1 (48.7-52.7)          38.9 (37.9-39.5)          38.0 (36.8-39.1)
frame ms, median                      16.9 (16.7-16.9)          16.8 (16.8-16.9)          16.8 (16.8-16.9)
frame ms, 99th percentile             17.6 (17.5-18.3)          18.0 (17.8-18.1)          18.3 (17.9-18.6)
frame ms, worst                       35.3 (25.9-45.6)          69.2 (64.5-75.9)          69.6 (58.1-78.1)
frames over 20 ms                        5.5 (5.0-7.0)          14.0 (11.0-16.0)          18.0 (16.0-21.0)
frames over 33.3 ms                      0.5 (0.0-1.0)             6.0 (4.0-6.0)             5.5 (3.0-6.0)

uncapped (arm64 x4, intel x4, intel-zulu x4)
                                                 arm64                     intel                intel-zulu
run, seconds                             6.9 (5.4-7.2)            9.5 (8.8-11.8)            9.7 (9.1-11.6)
CPU, % of one core                   99.1 (95.3-123.9)       126.4 (100.1-135.1)        116.0 (98.1-127.7)
CPU power, watts                         4.8 (4.7-6.3)             6.7 (5.0-7.1)             6.1 (4.9-6.8)
CPU energy, joules                    33.3 (32.8-33.8)          61.2 (58.7-67.3)          58.7 (56.4-61.9)
startup CPU, seconds                     4.0 (3.9-4.0)             7.2 (7.1-7.3)             7.3 (7.3-7.4)
startup energy, joules                18.1 (17.3-18.5)          35.5 (35.0-35.9)          36.1 (35.7-36.9)
memory at end, MB               1762.6 (1727.7-1798.5)    2131.8 (2109.5-2141.4)    2145.3 (2124.1-2179.9)
peak memory, MB                 1766.9 (1745.6-1806.8)    2133.0 (2113.7-2143.7)    2150.5 (2132.3-2181.7)
combat fps, average                495.3 (469.5-634.8)       364.2 (290.7-397.1)       358.6 (293.9-385.6)
combat fps, 1% low                 117.9 (115.6-123.6)          56.1 (54.0-57.9)          56.3 (51.8-58.7)
frame ms, median                         1.4 (1.2-1.5)             2.3 (2.1-3.3)             2.5 (2.1-3.3)
frame ms, 99th percentile                6.6 (6.0-6.7)            9.3 (9.1-10.3)            8.6 (8.2-10.1)
frame ms, worst                       19.7 (19.1-23.9)          58.6 (54.4-62.7)          54.0 (51.3-66.0)
frames over 20 ms                        0.0 (0.0-1.0)             6.5 (6.0-7.0)             6.5 (6.0-8.0)
frames over 33.3 ms                      0.0 (0.0-0.0)             2.5 (2.0-4.0)             3.5 (2.0-4.0)
```

## Where the gain comes from: arm64, and LWJGL patch 09

26 December 2026, evening, macOS 27.0.1, same Mac and script, 1280 x 720 window, four rounds, medians. `Intel` is the stock app, `arm64` this app
with LWJGL patches 01 to 08, `+ 09` the same with patch 09, which updates the OpenGL context only after the window changed.

| | Intel | arm64 | + 09 |
|---|---|---|---|
| **60 fps cap:** slowest 1% of frames, fps | 37 | 45 | 52 |
| processor energy, joules | 48.1 | 27.1 | 23.6 |
| frames over 20 ms, of 2988 | 24.5 | 34 | 4.5 |
| **120 fps cap:** slowest 1% of frames, fps | 50 | 74 | 90 |
| processor energy, joules | 57.7 | 32.9 | 31.4 |
| frames over 10 ms | 87 | 85 | 11 |
| worst frame, ms | 57 | 22 | 22 |
| **240 fps cap:** slowest 1% of frames, fps | 53 | 105 | 117 |
| processor energy, joules | 60.9 | 38.8 | 37.4 |
| average fps | 227 | 237 | 238 |
| **no cap:** average fps | 272 | 419 | 476 |
| slowest 1% of frames, fps | 52 | 111 | 120 |
| **all:** start, processor seconds | 7.5 to 9.1 | 4.1 to 5.3 | 4.0 to 5.1 |
| memory, GB | 2.1 | 1.7 | 1.7 |

- arm64 alone saves the energy (36 to 44%), the memory and the time to start, and removes the longest stops: without Rosetta the worst frame at
  120 fps takes 22 ms and not 57.
- Patch 09 makes the frames even. It saves no energy that this can show: the ranges of the runs overlap.
- Part of what patch 09 gains is a cost of our own patch 02, which moved the update to the main thread because current macOS demands it. At a
  60 fps cap, arm64 without patch 09 had as many late frames as Intel.
- The number of late frames without patch 09 changes from day to day (3 to 69 of 2988 at 60 fps), probably with the load of the window server.
- The scripted game does the same 2988 frames of combat at every cap, so at 120 fps it runs at double speed. Compare columns, not caps.
