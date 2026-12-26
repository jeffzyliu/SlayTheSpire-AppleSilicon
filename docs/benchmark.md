# Benchmark: arm64 against Intel

`./sts bench 4` on 26 December 2026: Apple M4 Pro, macOS 27.0, on mains power, 1280 × 720 window, 3 scripted combats. Each value is the median
of four runs, with the lowest and highest in brackets. All native libraries of the arm64 app are built by this project.

- At a 60 fps cap, the arm64 app needs 45% less processor energy and 28% less processor time. It needs 19% less memory and half the energy to start.
- Its slowest 1% of frames are better: 56 fps against 41 at the cap, and 130 against 58 without one. Without a cap it draws 63% more frames per second.
- `intel-zulu` is the stock app on the Java version of the arm64 app. It is about as slow as the stock app, so the gain comes from Rosetta's
  absence and not from the newer Java.

The screen was locked and the display asleep during all runs, for all three setups. The numbers can differ from real play, so compare only
the columns.

What it does not show: the energy of the graphics chip and the screen, long sessions, mods, larger windows. The harness adds its own frame
pacing, so compare the columns, not single values with the real game.

A first benchmark, one day earlier, used prebuilt LWJGL and OpenAL libraries, on a busier Mac with the display on. At the cap, the arm64 app needed 41% less energy
and 35% less processor time than Intel. Its own processor time was 21.5% (21.1-22.8) of a core, against 23.2% (22.8-24.3) now. Whether the
libraries or the conditions cause this is not known.

```
60fps (arm64 x4, intel x4, intel-zulu x4)
                                                 arm64                     intel                intel-zulu
run, seconds                          54.9 (54.8-54.9)          55.2 (55.2-55.2)          55.2 (55.2-55.2)
CPU, % of one core                    23.2 (22.8-24.3)          32.3 (31.1-32.6)          32.3 (31.4-32.4)
CPU power, watts                         0.4 (0.4-0.5)             0.8 (0.8-0.8)             0.8 (0.7-0.8)
CPU energy, joules                    24.2 (22.7-26.0)          44.2 (44.1-46.4)          44.7 (40.6-46.9)
startup CPU, seconds                     4.7 (4.7-4.8)             8.2 (8.0-8.8)             8.3 (8.1-8.3)
startup energy, joules                18.1 (17.9-18.5)          35.3 (34.7-38.3)          35.4 (34.5-36.7)
memory at end, MB               1731.1 (1726.1-1748.5)    2134.7 (2098.4-2148.0)    2124.4 (2116.8-2142.9)
peak memory, MB                 1748.4 (1739.9-1759.9)    2135.2 (2098.4-2148.4)    2124.9 (2116.8-2142.9)
combat fps, average                   60.0 (60.0-60.0)          59.9 (59.9-60.0)          59.9 (59.9-60.0)
combat fps, 1% low                    55.6 (52.6-55.9)          41.2 (40.4-43.6)          41.4 (40.2-42.5)
frame ms, median                      16.9 (16.8-16.9)          16.9 (16.8-16.9)          16.9 (16.9-16.9)
frame ms, 99th percentile             17.4 (17.4-17.9)          17.6 (17.5-17.6)          17.6 (17.5-17.6)
frame ms, worst                       28.9 (25.3-31.3)          61.4 (53.5-67.6)          57.8 (56.1-61.4)
frames over 20 ms                        1.5 (1.0-3.0)           11.0 (9.0-12.0)          11.5 (11.0-16.0)
frames over 33.3 ms                      0.0 (0.0-0.0)             4.0 (3.0-5.0)             4.0 (2.0-4.0)

uncapped (arm64 x4, intel x4, intel-zulu x4)
                                                 arm64                     intel                intel-zulu
run, seconds                             4.1 (4.0-4.2)             6.9 (6.8-7.0)             7.0 (7.0-7.1)
CPU, % of one core                 155.6 (154.8-167.1)       154.6 (154.2-157.1)       155.3 (151.0-162.3)
CPU power, watts                         8.2 (8.1-8.7)             8.5 (8.1-8.5)             8.4 (8.2-9.1)
CPU energy, joules                    33.5 (32.9-36.1)          57.7 (57.3-59.0)          59.0 (57.1-63.7)
startup CPU, seconds                     3.9 (3.7-4.1)             7.1 (7.1-7.1)             7.1 (7.1-7.2)
startup energy, joules                18.0 (17.5-18.7)          35.4 (35.2-36.2)          35.9 (34.9-36.2)
memory at end, MB               1770.9 (1731.8-1778.5)    2121.6 (2113.1-2134.3)    2124.6 (2110.5-2176.3)
peak memory, MB                 1777.9 (1736.4-1781.9)    2124.2 (2113.1-2140.4)    2130.8 (2116.7-2178.8)
combat fps, average                846.0 (838.3-862.9)       519.1 (507.2-524.0)       509.0 (502.4-509.7)
combat fps, 1% low                 130.4 (127.9-131.7)          57.9 (52.4-60.3)          58.0 (57.4-59.5)
frame ms, median                         1.0 (1.0-1.0)             1.5 (1.5-1.5)             1.5 (1.5-1.5)
frame ms, 99th percentile                5.4 (5.3-5.4)             8.7 (8.2-9.1)             9.0 (8.1-9.1)
frame ms, worst                       23.6 (20.5-27.7)          56.4 (56.0-62.5)          55.4 (48.1-59.5)
frames over 20 ms                        1.5 (1.0-2.0)            5.5 (5.0-10.0)             6.5 (5.0-7.0)
frames over 33.3 ms                      0.0 (0.0-0.0)             4.0 (2.0-4.0)             2.0 (1.0-3.0)
```
