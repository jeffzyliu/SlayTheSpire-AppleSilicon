# Launcher

The stock launcher is a closed-source Rust program for x86_64. macOS would treat the whole app as an Intel app because of it.

`launcher.c` does the same: it reads `program`, `args` and `working_dir` from `launcher_opts.toml` next to it, changes to that directory and
runs Java, passing on its own arguments. It does not write a `launcher.log`.
