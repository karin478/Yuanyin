#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdbool.h>
#include <stdatomic.h>
#include <stdint.h>

typedef struct {
    UInt32 channels, fadeFrames, progress;
    _Atomic uint64_t callbacks;
    _Atomic bool failed, hasSignal, disabled;
} YYRender;

bool RenderAudio(YYRender *state, const AudioBufferList *input, AudioBufferList *output);
