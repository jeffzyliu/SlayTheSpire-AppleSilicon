// Loaded into a program with DYLD_INSERT_LIBRARIES: measures what the program gives to the speaker, and gives silence to the speaker.
#include <AudioToolbox/AudioToolbox.h>
#include <string.h>

static AURenderCallbackStruct program;
static AudioStreamBasicDescription format;
struct measured { int sides; double seconds; int rises[2]; float peak[2]; } measured; // of the time with sound; speaker.c reads it

static OSStatus render(void *data, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *time, UInt32 bus, UInt32 frames, AudioBufferList *buffers) {
    static float last[2];
    OSStatus status = program.inputProc(program.inputProcRefCon, flags, time, bus, frames, buffers);
    float *samples = buffers->mBuffers[0].mData;
    int channels = buffers->mBuffers[0].mNumberChannels;
    for (UInt32 i = 0; i < frames && channels >= 2; i++) {
        if (samples[i * channels] != 0) measured.seconds += 1 / format.mSampleRate;
        for (int side = 0; side < 2; side++) {
            float value = samples[i * channels + side];
            if (last[side] <= 0 && value > 0) measured.rises[side]++;
            if (value > measured.peak[side]) measured.peak[side] = value;
            last[side] = value;
        }
    }
    for (UInt32 i = 0; i < buffers->mNumberBuffers; i++) memset(buffers->mBuffers[i].mData, 0, buffers->mBuffers[i].mDataByteSize);
    return status;
}

static OSStatus set_property(AudioUnit unit, AudioUnitPropertyID id, AudioUnitScope scope, AudioUnitElement element, const void *data, UInt32 size) {
    if (id == kAudioUnitProperty_StreamFormat && scope == kAudioUnitScope_Input) {
        format = *(const AudioStreamBasicDescription *)data;
        measured.sides = format.mFormatFlags & kAudioFormatFlagIsFloat ? format.mChannelsPerFrame : 0;
    }
    if (id != kAudioUnitProperty_SetRenderCallback) return AudioUnitSetProperty(unit, id, scope, element, data, size);
    program = *(const AURenderCallbackStruct *)data;
    AURenderCallbackStruct mine = {render, NULL};
    return AudioUnitSetProperty(unit, id, scope, element, &mine, sizeof mine);
}
__attribute__((used, section("__DATA,__interpose"))) static const struct { const void *mine, *original; } interpose = {set_property, AudioUnitSetProperty};
