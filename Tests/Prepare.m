// Optional local hardware smoke test. Never starts an IOProc or requests capture access.
#import "Bridge.h"
#import <unistd.h>

int main(void) {
    @autoreleasepool {
        AudioDeviceID device = DefaultOutput();
        NSArray *clients = AudioClients();
        NSMutableArray *skip = [NSMutableArray array];
        for (YYClient *c in clients) if (c.pid == getpid() || c.input) [skip addObject:@(c.number)];
        YYBridge *bridge = [YYBridge new];
        NSString *error = [bridge prepareDevice:device excluded:skip];
        [bridge stop];
        if (error || !device || device != DefaultOutput()) {
            fprintf(stderr,"Hardware check failed: %s\n",error.UTF8String ?: "output changed");
            return 1;
        }
        puts("PASS private audio graph opened and closed without starting IO");
    }
}
