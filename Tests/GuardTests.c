// Test the exact callback code against inaccessible pages on both sides, including
// a read-only input and an output ending immediately before a guard page.
#include "Render.h"
#include <assert.h>
#include <sys/mman.h>
#include <unistd.h>
#include <stdio.h>
#include <string.h>

static char *guarded(size_t page) {
    char *p = mmap(NULL,page*3,PROT_NONE,MAP_ANON|MAP_PRIVATE,-1,0);
    assert(p != MAP_FAILED && mprotect(p+page,page,PROT_READ|PROT_WRITE) == 0);
    return p+page;
}
int main(void) {
    const size_t page = (size_t)getpagesize();
    char *src = guarded(page), *dst = guarded(page);
    unsigned checked = 0;
    for (unsigned ch=1;ch<=2;ch++) {
        for (unsigned n=1;n<=1024;n++) {
            size_t bytes = n*ch*sizeof(float);
            if (bytes>page) break;
            for (unsigned end=0;end<=1;end++) {
                size_t offset = end ? page-bytes : 0;
                float *a = (float *)(src+offset), *b = (float *)(dst+offset);
                for (unsigned i=0;i<n*ch;i++) a[i]=(float)(i%13-6.0f)/7;
                assert(!mprotect(src,page,PROT_READ));
                AudioBufferList input = {1,{{ch,(UInt32)bytes,a}}};
                AudioBufferList output = {1,{{ch,(UInt32)bytes,b}}};
                YYRender s = {.channels=ch,.fadeFrames=n};
                assert(RenderAudio(&s,&input,&output));
                assert(RenderAudio(&s,&input,&output) && !memcmp(a,b,bytes));
                input.mBuffers[0].mDataByteSize--;
                assert(!RenderAudio(&s,&input,&output));
                for (unsigned i=0;i<n*ch;i++) assert(b[i]==0.0f);
                assert(!mprotect(src,page,PROT_READ|PROT_WRITE));
                checked++;
            }
        }
    }
    assert(!munmap(src-page,page*3) && !munmap(dst-page,page*3));
    printf("PASS %u guarded input/output layouts\n",checked);
}
