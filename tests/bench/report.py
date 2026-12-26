"""Summarise the benchmark runs in RUNS_DIR/bench-MODE-SETUP-ROUND: the median of the rounds, and their range."""
import re
import statistics
import sys
from pathlib import Path

SETUPS = ["arm64", "intel", "intel-zulu"]


def usage(path):
    return {k: float(v) for k, v in (line.split() for line in path.read_text().splitlines())}


def measure(out):
    a, b = usage(out / "usage-start.txt"), usage(out / "usage-end.txt")
    wall = (b["wall_ns"] - a["wall_ns"]) / 1e9
    rows = [line.split(",") for line in (out / "frames.csv").read_text().splitlines()]
    combat = sorted(int(ns) / 1e6 for ns, where in rows if where == "combat")
    slowest = combat[-max(1, len(combat) // 100):]
    return {
        "run, seconds": wall,
        "CPU, % of one core": 100 * (b["cpu_ns"] - a["cpu_ns"]) / 1e9 / wall,
        "CPU power, watts": (b["energy_nj"] - a["energy_nj"]) / 1e9 / wall,
        "CPU energy, joules": (b["energy_nj"] - a["energy_nj"]) / 1e9,
        "startup CPU, seconds": a["cpu_ns"] / 1e9,
        "startup energy, joules": a["energy_nj"] / 1e9,
        "memory at end, MB": b["footprint_bytes"] / 1e6,
        "peak memory, MB": b["peak_footprint_bytes"] / 1e6,
        "combat fps, average": 1000 * len(combat) / sum(combat),
        "combat fps, 1% low": 1000 * len(slowest) / sum(slowest),
        "frame ms, median": statistics.median(combat),
        "frame ms, 99th percentile": combat[int(len(combat) * 0.99)],
        "frame ms, worst": combat[-1],
        "frames over 20 ms": sum(ms > 20 for ms in combat),
        "frames over 33.3 ms": sum(ms > 1000 / 30 for ms in combat),
    }


def main():
    runs = {}
    for d in Path(sys.argv[1]).glob("bench-*"):
        m = re.fullmatch(r"bench-(60fps|uncapped)-(.+)-(\d+)", d.name)
        if m:
            runs.setdefault(m[1], {}).setdefault(m[2], []).append(measure(d / "out"))
    for mode, setups in sorted(runs.items()):
        print(f"\n{mode} ({', '.join(f'{s} x{len(setups[s])}' for s in SETUPS if s in setups)})")
        print(f"{'':28}" + "".join(f"{s:>26}" for s in SETUPS))
        for metric in next(iter(setups.values()))[0]:
            cells = []
            for s in SETUPS:
                v = [r[metric] for r in setups.get(s, [])]
                cells.append(f"{statistics.median(v):.1f} ({min(v):.1f}-{max(v):.1f})" if v else "-")
            print(f"{metric:28}" + "".join(f"{c:>26}" for c in cells))


main()
