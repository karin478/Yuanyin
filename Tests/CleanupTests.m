#import "Graph.h"
#import <assert.h>

static int error, calls;
static OSStatus stopIO(AudioDeviceID dev, AudioDeviceIOProcID proc) {
    assert(dev==12 && proc);
    calls++;
    return error==1 ? -1 : noErr;
}
static OSStatus unregisterIO(AudioDeviceID dev, AudioDeviceIOProcID proc) {
    assert(dev==12 && proc);
    return error==1 || error==2 ? -1 : noErr;
}
static OSStatus dropAudio(AudioObjectID id) {
    if (id==12) return error==3 ? -1 : noErr;
    assert(id==13);
    return error==4 ? -1 : noErr;
}
static OSStatus releaseDuck(AudioDeviceID dev,Float32 level,const AudioTimeStamp *t,Float32 ramp) {
    assert(dev==14 && level==1 && !t && ramp==0);
    return error==5 ? -1 : noErr;
}
int main(void) {
    YYCleanup ops = {stopIO,unregisterIO,dropAudio,dropAudio};
    for(int i=1;i<=5;i++) {
        YYGraph graph = {.aggregate=12,.tap=13,.held=14,.proc=(AudioDeviceIOProcID)(uintptr_t)1,
                         .started=YES,.duck=releaseDuck,.render=calloc(1,sizeof(YYRender))};
        error=i;
        calls=0;
        assert(!YYReleaseGraph(&graph,&ops));
        assert(calls==1);
        if (i<=2) assert(graph.proc && graph.render && graph.render->disabled);
        if (i==3) assert(graph.aggregate==12);
        if (i==4) assert(graph.tap==13);
        if (i==5) assert(graph.held==14);
        error=0;
        assert(YYReleaseGraph(&graph,&ops));
        assert(!graph.proc && !graph.render && !graph.aggregate && !graph.held && !graph.tap);
        assert(YYReleaseGraph(&graph,&ops));
    }
    puts("PASS interrupted teardown, safe callback lifetime and retry");
}
