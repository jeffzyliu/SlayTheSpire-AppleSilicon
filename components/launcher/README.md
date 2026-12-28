# Launcher

The stock launcher is a closed-source Rust program for x86_64. macOS would treat the whole app as an Intel app because of it.

`launcher.c` reads `program`, `args` and `working_dir` from `launcher_opts.toml` next to it, changes to that directory and runs Java, as the
stock one does. Its first lines say which forms of the file it does not read. `tests/test-launcher.sh` checks it with a made-up app.

Three differences: it passes its own arguments on, which the stock one ignores when the file is there; it ends with the exit code of Java, not
always with 0; and it writes no `launcher.log`.
