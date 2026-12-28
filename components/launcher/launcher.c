// Replacement for the x86_64 Rust launcher. Reads launcher_opts.toml next to the
// executable (program, args, working_dir), chdirs, and execs the JRE.
// shortcut: toml parsing is `key = "str"` / `key = ["a", "b"]` (array may span lines) only, in double quotes; no escapes, no `]` inside a string, no `#` comments inside arrays. Upgrade to a real toml parser if the file grows.
#include <limits.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static char *program = "jre/bin/java";
static char *workdir = "../Resources";
static char *default_args[] = {"-Dsun.java2d.dpiaware=true", "-jar", "desktop-1.0.jar"};
static char **args = default_args;
static int nargs = 3;

// Copies the next "quoted" string out of *p, advancing *p past it; NULL if none.
static char *next_str(char **p) {
    char *s = strchr(*p, '"');
    if (!s) return NULL;
    char *e = strchr(s + 1, '"');
    if (!e) return NULL;
    *e = 0;
    *p = e + 1;
    return strdup(s + 1);
}

static void parse(char *p) {
    while (*p) {
        char *eol = p + strcspn(p, "\r\n");
        char *next = *eol ? eol + 1 : eol;
        *eol = 0;
        char *key = p + strspn(p, " \t");
        char *eq = strchr(key, '=');
        if (eq) {
            *eq = 0;
            key[strcspn(key, " \t")] = 0;
            char *val = eq + 1;
            if (!strcmp(key, "program")) program = next_str(&val);
            else if (!strcmp(key, "working_dir")) workdir = next_str(&val);
            else if (!strcmp(key, "args")) {
                // The array may continue on later lines: scan up to the closing ']'.
                char *end = strchr(val, '[');
                end = strchr(end ? end : val, ']');
                if (!end) { // multi-line: rejoin the buffer up to the next ']'
                    *eol = '\n';
                    end = strchr(val, ']');
                    if (end) next = end + 1;
                }
                if (end) *end = 0;
                args = NULL;
                nargs = 0;
                char *s;
                while ((s = next_str(&val))) {
                    args = realloc(args, (nargs + 1) * sizeof *args);
                    if (!args) { perror("realloc"); exit(1); }
                    args[nargs++] = s;
                }
            }
        }
        p = next;
    }
}

int main(int argc, char **argv) {
    char exe[PATH_MAX], real[PATH_MAX];
    uint32_t sz = sizeof exe;
    if (_NSGetExecutablePath(exe, &sz) || !realpath(exe, real)) return 1;
    *strrchr(real, '/') = 0; // Contents/MacOS
    if (chdir(real)) { fprintf(stderr, "Parent directory doesn't exist somehow...\n"); return 1; }

    FILE *f = fopen("launcher_opts.toml", "r");
    if (f) {
        fseek(f, 0, SEEK_END);
        long len = ftell(f);
        rewind(f);
        char *buf = calloc(len + 1, 1);
        if (!buf || fread(buf, 1, len, f) != (size_t)len) { fprintf(stderr, "cannot read launcher_opts.toml\n"); return 1; }
        fclose(f);
        parse(buf);
    }
    if (!program || !workdir) { fprintf(stderr, "bad launcher_opts.toml\n"); return 1; }
    if (chdir(workdir)) { fprintf(stderr, "The directory %s does not exist! Cannot launch.\n", workdir); return 1; }

    char **cmd = calloc(1 + nargs + argc + 1, sizeof *cmd);
    if (!cmd) { perror("calloc"); return 1; }
    int n = 0;
    cmd[n++] = program;
    for (int i = 0; i < nargs; i++) cmd[n++] = args[i];
    for (int i = 1; i < argc; i++) cmd[n++] = argv[i]; // pass-through, like cmd_params
    execv(program, cmd);
    perror(program);
    return 1;
}
