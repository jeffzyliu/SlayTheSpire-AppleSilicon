// Ask an OpenAL library for its headphone filter (HRTF), which must not be there: OpenAL Soft turns it on by itself when macOS reports
// headphones, and the Intel game has none. Nothing is audible.
// Usage: no_headphone_filter OPENAL.dylib
#include <OpenAL/alc.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>

enum { HRTF = 0x1992, HRTF_STATUS = 0x1993 }; // of the extension ALC_SOFT_HRTF

int main(int count, char **arguments) {
    setenv("ALSOFT_DRIVERS", "null", 1);
    void *library = count == 2 ? dlopen(arguments[1], RTLD_NOW) : NULL;
    if (!library) return fprintf(stderr, "cannot load the library: %s\n", dlerror()), 2;
    ALCdevice *(*open)(const char *) = dlsym(library, "alcOpenDevice");
    ALCcontext *(*create)(ALCdevice *, const ALCint *) = dlsym(library, "alcCreateContext");
    void (*get)(ALCdevice *, ALCenum, ALCsizei, ALCint *) = dlsym(library, "alcGetIntegerv");

    ALCdevice *device = open(NULL);
    if (!device || !create(device, (ALCint[]){HRTF, ALC_TRUE, 0})) return fputs("cannot open the silent output\n", stderr), 2;
    ALCint on = -1, status = -1;
    get(device, HRTF, 1, &on);
    get(device, HRTF_STATUS, 1, &status);
    printf("headphone filter %s (status %d)\n", on == ALC_FALSE ? "off" : "ON", status);
    return on != ALC_FALSE;
}
