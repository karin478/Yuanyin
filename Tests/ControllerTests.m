#import "Controller.h"
#import <assert.h>

@interface TestBridge : YYBridge
@property int starts, stops;
@property BOOL broken, busy, invalid;
@property uint64_t count;
@property(strong) YYRoute *testRoute;
@end
@implementation TestBridge
- (BOOL)isRunning { return self.busy; }
- (BOOL)failed { return self.invalid; }
- (uint64_t)callbacks { return self.count; }
- (YYRoute *)route { return self.testRoute; }
- (double)rate { return 96000; }
- (NSString *)startWithRoute:(YYRoute *)route {
    self.starts++;
    if (self.broken) return @"test error";
    self.busy = YES;
    self.testRoute = route;
    return nil;
}
- (void)stop {
    if (self.busy) self.stops++;
    self.busy = NO;
    self.testRoute = nil;
}
@end

static YYRoute *route(unsigned output) {
    YYClient *selfClient = [[YYClient alloc] initWithID:10 pid:100 bundle:@"" input:NO output:NO devices:@[]];
    YYClient *call = [[YYClient alloc] initWithID:2 pid:2 bundle:@"org.example.Talk"
                                            input:YES output:YES devices:@[@(output)]];
    return CallRoute(@[call,selfClient],100,output);
}
int main(void) {
    @autoreleasepool {
        TestBridge *b = [TestBridge new];
        YYController *c = [[YYController alloc] initWithBridge:b];
        YYRoute *r = route(75);
        #define STEP(when, on, perm, plan) [c tickAt:when enabled:on access:perm inCall:((plan)!=nil) route:plan rate:96000]
        STEP(0,YES,YYAccessUnknown,r);
        STEP(1,YES,YYAccessDenied,r);
        STEP(2,YES,YYAccessUnavailable,r);
        STEP(3,NO,YYAccessGranted,r);
        STEP(4,YES,YYAccessGranted,nil);
        assert(!b.starts && c.phase == YYStandby);
        STEP(5,YES,YYAccessGranted,r);
        assert(b.busy && b.starts == 1 && c.phase == YYStarting);
        b.count = 100;
        STEP(6,YES,YYAccessGranted,route(75));
        assert(b.starts == 1 && c.phase == YYPlaying);
        STEP(7,YES,YYAccessGranted,route(98));
        assert(b.starts==2 && b.stops==1 && b.busy);
        STEP(8,YES,YYAccessGranted,nil);
        assert(!b.busy && b.stops==2);
        STEP(9,YES,YYAccessGranted,r);
        STEP(10,NO,YYAccessGranted,r);
        assert(!b.busy && c.phase == YYPaused);
        STEP(11,YES,YYAccessGranted,r);
        STEP(12,YES,YYAccessDenied,r);
        assert(!b.busy && c.phase == YYPermission);
        STEP(13,YES,YYAccessGranted,r);
        STEP(16,YES,YYAccessGranted,r);
        assert(!b.busy && c.phase == YYProblem);
        [c reset];
        b.broken=YES;
        int before=b.starts;
        for (int i=20; i<70; i++) STEP(i,YES,YYAccessGranted,r);
        assert(b.starts - before <= 3 && c.phase == YYProblem && !b.busy);
        b.broken=NO;
        [c reset];
        STEP(70,YES,YYAccessGranted,r);
        assert(b.busy);
        b.invalid=YES;
        STEP(71,YES,YYAccessGranted,r);
        assert(!b.busy && c.phase == YYProblem);
        puts("PASS consent, pause, route change, no callbacks, retry limit & recovery");
    }
}
