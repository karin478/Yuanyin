#include "Render.h"
#include <string.h>

// This callback runs on the HAL real-time thread. No Objective-C, I/O, allocation or locks.
bool RenderAudio(YYRender *s, const AudioBufferList *in, AudioBufferList *out) {
    if (atomic_load(&s->disabled) || atomic_load(&s->failed) || !in || !out || in->mNumberBuffers != 1 || out->mNumberBuffers != 1 ||
        !in->mBuffers[0].mDataByteSize || !in->mBuffers[0].mData || !out->mBuffers[0].mData ||
        (s->channels != 1 && s->channels != 2) ||
        in->mBuffers[0].mNumberChannels != s->channels ||
        out->mBuffers[0].mNumberChannels != s->channels ||
        in->mBuffers[0].mDataByteSize != out->mBuffers[0].mDataByteSize ||
        in->mBuffers[0].mDataByteSize % (s->channels * sizeof(float))) {
        if (out) for (UInt32 i = 0; i < out->mNumberBuffers; i++) {
            if (out->mBuffers[i].mData) memset(out->mBuffers[i].mData,0,out->mBuffers[i].mDataByteSize);
        }
        atomic_store(&s->failed,true);
        return false;
    }
    const float *src = in->mBuffers[0].mData;
    float *dest = out->mBuffers[0].mData;
    const UInt32 count = in->mBuffers[0].mDataByteSize / sizeof(float);
    if (s->progress < s->fadeFrames) {
        for (UInt32 i = 0; i < count; i += s->channels) {
            if (s->progress < s->fadeFrames) s->progress++;
            float gain = 0.18f + 0.82f * ((float)s->progress / s->fadeFrames);
            for (UInt32 j = 0; j < s->channels; j++) dest[i+j] = src[i+j] * gain;
        }
    } else {
        memmove(dest,src,in->mBuffers[0].mDataByteSize);
    }
    if (!atomic_load_explicit(&s->hasSignal,memory_order_relaxed)) {
        for (UInt32 i=0; i<count; i++) {
            if (src[i] > 0.00001f || src[i] < -0.00001f) {
                atomic_store_explicit(&s->hasSignal,true,memory_order_relaxed);
                break;
            }
        }
    }
    atomic_fetch_add_explicit(&s->callbacks,1,memory_order_relaxed);
    return true;
}
