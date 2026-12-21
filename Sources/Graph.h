#import <Foundation/Foundation.h>
#import "Render.h"

typedef OSStatus (*DuckFn)(AudioDeviceID, Float32, const AudioTimeStamp *, Float32);

typedef struct {
    AudioDeviceID aggregate, held;
    AudioObjectID tap;
    AudioDeviceIOProcID proc;
    BOOL started;
    DuckFn duck;
    YYRender *render;
} YYGraph;

typedef struct {
    OSStatus (*stop)(AudioDeviceID,AudioDeviceIOProcID);
    OSStatus (*unregisterIO)(AudioDeviceID,AudioDeviceIOProcID);
    OSStatus (*destroyDevice)(AudioObjectID);
    OSStatus (*destroyTap)(AudioObjectID);
} YYCleanup;

BOOL YYReleaseGraph(YYGraph *g, const YYCleanup *ops);
