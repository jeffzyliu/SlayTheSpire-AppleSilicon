"""Compare two recordings of the same scripted game: loudness, level over time and tone. They cannot match sample by sample,
because sounds start on real time and the two OpenAL versions mix differently. Usage: compare.py STOCK.wav APP.wav"""
import array, cmath, math, struct, sys


def read(path):  # from the first sound to the last: how long the program takes to start says nothing about the sound
    data = open(path, "rb").read()
    fmt = data.index(b"fmt ")
    kind, channels, rate = struct.unpack("<HHI", data[fmt + 8:fmt + 16])
    bits = struct.unpack("<H", data[fmt + 22:fmt + 24])[0]
    if kind == 0xFFFE:
        kind = struct.unpack("<H", data[fmt + 32:fmt + 34])[0]
    body = data[data.index(b"data", fmt) + 8:]
    code, scale = {(1, 16): ("h", 32768.0), (3, 32): ("f", 1.0), (1, 32): ("i", 2147483648.0)}[(kind, bits)]
    samples = array.array(code)
    samples.frombytes(body[:len(body) // (bits // 8 * channels) * (bits // 8 * channels)])
    heard = [i for i in range(0, len(samples), channels) if abs(samples[i]) > 1e-4 * scale]
    if not heard:
        sys.exit(path + " is silent, so there is nothing to compare")
    samples = samples[heard[0]:heard[-1] + channels]
    left, right = samples[::channels], samples[channels - 1::channels]
    return rate, [v / scale for v in left], [v / scale for v in right]


def fft(x):
    n = len(x)
    if n == 1:
        return x
    even, odd = fft(x[::2]), fft(x[1::2])
    turn = [cmath.exp(-2j * math.pi * k / n) * odd[k] for k in range(n // 2)]
    return [even[k] + turn[k] for k in range(n // 2)] + [even[k] - turn[k] for k in range(n // 2)]


def db(power):
    return 10 * math.log10(power + 1e-12)


def levels(x, rate):  # one per second
    return [db(sum(v * v for v in x[i:i + rate:4]) / (rate / 4)) for i in range(0, len(x) - rate, rate)]


def likeness(a, b):  # 1: the same course, 0: nothing in common; the sounds may drift apart by some seconds
    def at(shift):
        pairs = list(zip(a[max(0, shift):], b[max(0, -shift):]))
        mean = [sum(p[i] for p in pairs) / len(pairs) for i in (0, 1)]
        spread = [sum((p[i] - mean[i]) ** 2 for p in pairs) for i in (0, 1)]
        return sum((p - mean[0]) * (q - mean[1]) for p, q in pairs) / math.sqrt(spread[0] * spread[1] + 1e-9)
    return max(map(at, range(-6, 7)))


def describe(path):  # its numbers, and the courses of the loudness and of the difference between right and left
    rate, left, right = read(path)
    x = [(l + r) / 2 for l, r in zip(left, right)]
    seconds = len(x) / rate
    level = db(sum(v * v for v in x) / max(len(x), 1))
    size, edges = 4096, (0, 150, 400, 1000, 2500, 6000, 16000)
    bands = [0.0] * (len(edges) - 1)
    for start in range(0, len(x) - size, size * 6):
        spectrum = fft([x[start + i] * (0.5 - 0.5 * math.cos(2 * math.pi * i / size)) for i in range(size)])
        for k in range(1, size // 2):
            for b in range(len(bands)):
                if edges[b] <= k * rate / size < edges[b + 1]:
                    bands[b] += abs(spectrum[k]) ** 2
    total = sum(bands) or 1
    silent = sum(max(map(abs, x[i:i + rate // 2]), default=0) < 1e-4 for i in range(0, len(x), rate // 2)) / max(1, len(x) // (rate // 2))
    clipped = sum(abs(v) > 0.999 for v in x)
    course = levels(left, rate)
    numbers = {"seconds": seconds, "level dB": level, "peak": max(map(abs, x), default=0), "silent part": silent,
            "clipped samples": clipped, "tone dB": [db(b / total) for b in bands]}
    return numbers, (course, [r - l for l, r in zip(course, levels(right, rate))])


stock, stock_courses = describe(sys.argv[1])
app, app_courses = describe(sys.argv[2])
for key in stock:
    show = lambda v: " ".join("%.1f" % i for i in v) if isinstance(v, list) else "%.3g" % v
    print("%-16s stock %-40s app %s" % (key, show(stock[key]), show(app[key])))
problems = []
for what, a, b in zip(("the loudness over time", "the difference between left and right"), stock_courses, app_courses):
    print("%-38s likeness %.2f" % (what, likeness(a, b)))
    if likeness(a, b) < 0.6:
        problems.append(what + " is another")
if stock["level dB"] < -60:
    problems.append("the stock recording is silent, so there is nothing to compare")
if not 0.92 < app["seconds"] / stock["seconds"] < 1.08:
    problems.append("one recording is longer")
if abs(stock["level dB"] - app["level dB"]) > 3:
    problems.append("the loudness differs by more than 3 dB")
if abs(stock["silent part"] - app["silent part"]) > 0.1:
    problems.append("one recording has more silence")
if any(max(s, a) > -30 and abs(s - a) > 4 for s, a in zip(stock["tone dB"], app["tone dB"])):
    problems.append("the tone differs by more than 4 dB in a band")
if app["clipped samples"] > stock["clipped samples"] + 0.001 * 44100 * app["seconds"]:
    problems.append("the app distorts loud sounds")
sys.exit("DIFFERENT: " + "; ".join(problems) if problems else 0)
