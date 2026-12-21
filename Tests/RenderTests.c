#include "Render.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    float in[8] = {0.5f, -0.5f, 1.f, -1.f, 0.1f, -0.8f, 0.0f, 0.25f};
    float out[8] = {};
    AudioBufferList input = {1, {{2, sizeof(in), in}}};
    AudioBufferList output = {1, {{2, sizeof(out), out}}};
    YYRender state = {.channels = 2, .fadeFrames = 4};
    assert(RenderAudio(&state,&input,&output));
    assert(out[0] > 0 && out[0] < in[0]);
    assert(out[0] == -out[1] && out[2] == -out[3]);
    for (int i=0;i<8;i++) assert(fabsf(out[i]) <= fabsf(in[i]));
    assert(RenderAudio(&state,&input,&output));
    assert(!memcmp(in,out,sizeof(out)));
    assert(state.callbacks == 2 && state.hasSignal && !state.failed);
    input.mBuffers[0].mDataByteSize = 4;
    assert(!RenderAudio(&state,&input,&output) && state.failed);
    for (int i=0;i<8;i++) assert(out[i] == 0);
    input.mBuffers[0].mDataByteSize = sizeof(in);
    assert(!RenderAudio(&state,&input,&output) && state.callbacks == 2);
    YYRender noFrames = {.channels = 2};
    input.mBuffers[0].mDataByteSize = output.mBuffers[0].mDataByteSize = 0;
    assert(!RenderAudio(&noFrames,&input,&output) && noFrames.callbacks == 0);
    input.mBuffers[0].mDataByteSize = output.mBuffers[0].mDataByteSize = sizeof(in);
    state.failed=false;
    input.mBuffers[0].mNumberChannels = 1;

    assert(!RenderAudio(&state,&input,&output));
    input.mBuffers[0].mNumberChannels = 2;
    state.failed=false;
    input.mNumberBuffers = 2;
    assert(!RenderAudio(&state,&input,&output)); // never relay an unexpected microphone
    input.mNumberBuffers = 1;
    state.failed=false;
    input.mBuffers[0].mData = NULL;
    assert(!RenderAudio(&state,&input,&output));
    YYRender mono = {.channels = 1};
    AudioBufferList single = {1, {{1, sizeof(in), in}}};
    output.mBuffers[0].mNumberChannels = 1;
    assert(RenderAudio(&mono,&single,&output));
    assert(!memcmp(in,out,sizeof(out)));
    assert(!RenderAudio(&mono,NULL,NULL));
    mono.failed=false;
    mono.disabled = true;
    assert(!RenderAudio(&mono,&single,&output));
    for (int i=0;i<8;i++) assert(out[i]==0);
    puts("PASS unity gain, smooth start, stereo, mono, malformed buffer fail-safe");
}
