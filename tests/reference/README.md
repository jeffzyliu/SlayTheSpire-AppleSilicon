# Intel reference

- `stock-2.3.4.sha256`: every file of the stock Steam app, version 2.3.4 (12-18-2022), without saves and preferences.
  Check an app with `(cd APP && shasum -a 256 -c PATH/stock-2.3.4.sha256)`.
- `SEED.jsonl`: game states that `tests/run-game.sh` recorded from the stock Intel app under Rosetta.
  Compare a run with `tests/compare-runs.sh`. To record one again:
  `tests/run-game.sh SlayTheSpire-stock.app x64 SEED COMBATS && tests/compare-runs.sh --strip work/runs/x64/out/trace.jsonl`.
- `continue.jsonl`: the same with the Defect, in Japanese, and with save, quit and continue in the second fight: seed `SPIRE`, and
  `STS_CHARACTER=DEFECT STS_LANGUAGE=JPN STS_CONTINUE=1` before the command.
- `controller.jsonl`: the same with a made-up controller: seed `ARM64`, and `STS_CONTROLLERS=fake` before the command.
- `stock-2.3.4.functions`: the functions in the stock libraries, from `tests/list-stock-functions.sh`.
- `discord.txt` and `steam-tools.txt`: what `tests/test-discord.sh` and `tests/test-steam-tools.sh` record with the stock app.

| Reference | Combats |
|---|---|
| `ARM64.jsonl` | 3 |
| `continue.jsonl` | 2 |
| `controller.jsonl` | 1 |
