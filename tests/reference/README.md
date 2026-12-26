# Intel reference

- `stock-2.3.4.sha256`: every file of the stock Steam app, version 2.3.4 (12-18-2022), without saves and preferences.
  Check an app with `(cd APP && shasum -a 256 -c PATH/stock-2.3.4.sha256)`.
- `SEED.jsonl`: game states that `tests/run-game.sh` recorded from the stock Intel app under Rosetta.
  Compare a run with `tests/compare-runs.sh`. To record one again:
  `tests/run-game.sh SlayTheSpire-stock.app x64 SEED COMBATS && tests/compare-runs.sh --strip work/runs/x64/out/trace.jsonl`.

| Reference | Combats |
|---|---|
| `ARM64.jsonl` | 3 |
| `SPIRE.jsonl` | 2 |
