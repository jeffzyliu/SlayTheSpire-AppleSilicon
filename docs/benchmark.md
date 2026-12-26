# Benchmark: arm64 against Intel

`./sts bench 4` on 25 December 2026: Apple M4 Pro, macOS 27.0, on mains power, 1280 × 720 window, 3 scripted combats. Each value is the median
of four runs, with the lowest and highest in brackets. The arm64 app still had the prebuilt LWJGL and OpenAL.

- At a 60 fps cap, the arm64 app needs 41% less processor energy and 35% less processor time. It needs 19% less memory and half the energy to start.
- Its slowest 1% of frames are better: 46 fps against 36 at the cap, and 113 against 53 without one.
- `intel-zulu` is the stock app on the Java version of the arm64 app. It is about as slow as the stock app, so the gain comes from Rosetta's
  absence and not from the newer Java.

What it does not show: the energy of the graphics chip and the screen, long sessions, mods, larger windows. The average frame rate without a cap
varies a lot between runs. The harness adds its own frame pacing, so compare the columns, not single values with the real game.

```
60fps (arm64 x4, intel x4, intel-zulu x4)
                                                 arm64                     intel                intel-zulu
run, seconds                          54.9 (54.8-54.9)          55.3 (55.2-55.3)          55.3 (55.2-55.3)
CPU, % of one core                    21.5 (21.1-22.8)          33.2 (32.0-36.1)          32.7 (31.9-34.4)
CPU power, watts                         0.5 (0.5-0.5)             0.9 (0.9-1.0)             0.9 (0.8-0.9)
CPU energy, joules                    29.3 (28.4-29.6)          49.3 (47.7-52.6)          48.3 (44.3-49.0)
startup CPU, seconds                     4.7 (4.7-5.0)             8.7 (8.0-9.3)             9.2 (8.9-9.8)
startup energy, joules                17.4 (16.8-18.4)          34.0 (33.1-34.8)          34.5 (27.6-34.6)
memory at end, MB               1707.7 (1681.3-1738.0)    2126.7 (2107.2-2138.2)    2153.2 (2137.2-2160.3)
peak memory, MB                 1722.5 (1697.2-1754.1)    2126.7 (2110.0-2138.2)    2155.0 (2137.2-2160.3)
combat fps, average                   60.0 (59.9-60.0)          59.9 (59.9-59.9)          59.9 (59.9-60.0)
combat fps, 1% low                    45.9 (42.3-46.9)          35.5 (34.2-36.1)          35.6 (33.9-37.3)
frame ms, median                      16.8 (16.7-16.8)          16.8 (16.7-16.9)          16.8 (16.7-16.8)
frame ms, 99th percentile             20.9 (20.0-21.7)          22.7 (22.6-23.0)          21.4 (18.8-23.0)
frame ms, worst                       29.6 (23.0-32.0)          63.4 (58.5-66.8)          69.9 (51.4-73.2)
frames over 20 ms                    72.5 (31.0-112.0)        120.5 (91.0-138.0)         86.0 (26.0-168.0)
frames over 33.3 ms                      0.0 (0.0-0.0)             4.5 (4.0-6.0)             6.0 (4.0-7.0)

uncapped (arm64 x4, intel x4, intel-zulu x4)
                                                 arm64                     intel                intel-zulu
run, seconds                             6.0 (4.4-6.9)           10.2 (7.3-13.2)           12.3 (7.7-13.1)
CPU, % of one core                 120.6 (103.7-148.0)       127.7 (102.5-158.9)       109.4 (104.6-146.2)
CPU power, watts                         5.3 (4.5-7.2)             5.6 (4.2-7.9)             4.8 (4.5-7.2)
CPU energy, joules                    31.1 (30.5-31.9)          56.6 (54.3-58.6)          57.8 (55.4-61.4)
startup CPU, seconds                     4.1 (4.0-4.1)             7.7 (7.2-7.8)             7.9 (7.3-8.2)
startup energy, joules                16.9 (16.8-17.1)          33.4 (32.4-34.1)          34.5 (34.0-34.9)
memory at end, MB               1735.5 (1719.0-1781.9)    2135.5 (2125.6-2146.9)    2144.8 (2133.3-2164.0)
peak memory, MB                 1743.5 (1727.5-1782.1)    2142.0 (2130.1-2150.5)    2148.6 (2134.0-2167.9)
combat fps, average                584.7 (490.0-777.1)       349.2 (258.1-481.8)       278.3 (260.8-459.8)
combat fps, 1% low                 113.4 (107.1-124.0)          52.9 (51.5-57.5)          50.1 (47.4-56.6)
frame ms, median                         1.4 (1.1-1.6)             2.5 (1.6-3.9)             3.5 (1.7-3.7)
frame ms, 99th percentile                6.3 (5.7-7.3)           10.6 (9.4-11.2)           11.3 (9.8-12.5)
frame ms, worst                       23.5 (20.9-26.5)          58.0 (55.5-63.7)          59.4 (50.6-67.7)
frames over 20 ms                        2.0 (1.0-2.0)            8.0 (6.0-10.0)            7.5 (7.0-11.0)
frames over 33.3 ms                      0.0 (0.0-0.0)             3.0 (2.0-3.0)             3.5 (1.0-6.0)
```
