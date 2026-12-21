#import "Graph.h"

// Never free callback storage until HAL confirms unregistration. Failed operations
// keep their handles for retry. A callback surviving a failed stop only emits silence.
BOOL YYReleaseGraph(YYGraph *g, const YYCleanup *ops) {
    if (g->render) atomic_store(&g->render->disabled,true);
    if (g->proc) {
        if (g->started && ops->stop(g->aggregate,g->proc)==noErr) g->started=NO;
        if (ops->unregisterIO(g->aggregate,g->proc)==noErr) {
            g->proc=NULL;
            g->started=NO;
        }
    }
    if (g->held && g->duck(g->held,1.0f,NULL,0)==noErr) g->held=0;
    if (g->proc) return NO;
    free(g->render);
    g->render=NULL;
    if (g->aggregate && ops->destroyDevice(g->aggregate)==noErr) g->aggregate=0;
    if (!g->aggregate && g->tap && ops->destroyTap(g->tap)==noErr) g->tap=0;
    return !g->held && !g->aggregate && !g->tap;
}
