// Play a low tone on the left and a high one on the right, and look at what reaches the speaker. Nothing is audible: it runs with
// silenced_speaker.c, which measures the sound and takes it away. Usage: speaker OPENAL.dylib
#include <OpenAL/al.h>
#include <OpenAL/alc.h>
#include <dlfcn.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

enum { RATE = 44100, LEFT = 440, RIGHT = 880 };
#define FUNCTION(name) __typeof__(&name) name##_ = (__typeof__(&name))dlsym(library, #name)

int main(int count, char **arguments) {
    struct { double rate, seconds; int rises[2]; float peak[2]; } *measured = dlsym(RTLD_DEFAULT, "measured");
    void *library = count == 2 ? dlopen(arguments[1], RTLD_NOW) : NULL;
    if (!measured || !library) return fprintf(stderr, "cannot load the library, or silenced_speaker.c is missing: %s\n", dlerror()), 2;
    FUNCTION(alcOpenDevice); FUNCTION(alcCreateContext); FUNCTION(alcMakeContextCurrent);
    FUNCTION(alGenBuffers); FUNCTION(alBufferData); FUNCTION(alGenSources); FUNCTION(alSourcei); FUNCTION(alSourcePlay);

    ALCdevice *device = alcOpenDevice_(NULL);
    if (!device || !alcMakeContextCurrent_(alcCreateContext_(device, NULL))) return fputs("this Mac has no sound output\n", stderr), 2;
    static short samples[RATE * 2];
    for (int i = 0; i < RATE; i++) {
        samples[2 * i] = 16000 * sin(2 * M_PI * LEFT * i / RATE);
        samples[2 * i + 1] = 16000 * sin(2 * M_PI * RIGHT * i / RATE);
    }
    ALuint buffer, source;
    alGenBuffers_(1, &buffer);
    alBufferData_(buffer, AL_FORMAT_STEREO16, samples, sizeof samples, RATE);
    alGenSources_(1, &source);
    alSourcei_(source, AL_BUFFER, buffer);
    alSourcePlay_(source);
    sleep(2);

    printf("at the speaker: %.2f seconds, left %d Hz with peak %.2f, right %d Hz with peak %.2f\n", measured->seconds,
           measured->rises[0], measured->peak[0], measured->rises[1], measured->peak[1]);
    return !(fabs(measured->seconds - 1) < 0.05 && abs(measured->rises[0] - LEFT) < 10 && abs(measured->rises[1] - RIGHT) < 20
             && measured->peak[0] > 0.3 && measured->peak[1] > 0.3);
}
