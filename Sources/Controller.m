#import "Controller.h"

@implementation YYController {
    YYBridge *_bridge;
    YYRoute *_candidate;
    double _lastProgress, _nextTry, _rate;
    uint64_t _previous;
    unsigned _failures;
}

- (instancetype)initWithBridge:(YYBridge *)bridge {
    if ((self = [super init])) _bridge = bridge;
    return self;
}

- (void)reset {
    [_bridge stop];
    _candidate = nil;
    _nextTry = _failures = 0;
}
- (void)report:(YYPhase)phase message:(NSString *)message {
    _phase = phase;
    _status = [message copy];
}
- (void)failAt:(double)now message:(NSString *)message {
    [_bridge stop];
    _failures++;
    _nextTry = now + 2 * _failures;
    [self report:YYProblem message:message];
}

- (void)tickAt:(double)now enabled:(BOOL)enabled access:(YYAccess)access
        inCall:(BOOL)inCall route:(YYRoute *)route rate:(double)rate {
    if (_bridge.cleanupPending) {
        [_bridge stop];
        if (_bridge.cleanupPending) {
            [self report:YYProblem message:L(@"Audio cleanup failed · quit and reopen")];
            return;
        }
    }
    if (!enabled || access != YYAccessGranted || !inCall || !route || !rate) {
        if (_bridge.isRunning || _candidate) [self reset];
        if (!enabled) [self report:YYPaused message:L(@"Paused")];
        else if (access == YYAccessUnavailable) [self report:YYProblem message:L(@"Cannot check system audio access")];
        else if (access != YYAccessGranted) [self report:YYPermission message:L(@"System audio permission required")];
        else if (!inCall) [self report:YYStandby message:L(@"Waiting for a call")];
        else [self report:YYProblem message:L(@"Waiting for an output device")];
        return;
    }
    if (![route isEqual:_candidate] || _rate != rate) {
        [self reset];
        _candidate = route;
        _rate = rate;
    }
    if (!_bridge.isRunning) {
        if (now < _nextTry || _failures >= 3) return;
        NSString *error = [_bridge startWithRoute:route];
        if (error) { [self failAt:now message:error]; return; }
        _lastProgress = now;
        _previous = _bridge.callbacks;
        [self report:YYStarting message:L(@"Connecting audio")];
        return;
    }
    if (_bridge.failed || _bridge.rate != rate) {
        [self failAt:now message:L(@"Format changed · using normal playback")];
        return;
    }
    uint64_t count = _bridge.callbacks;
    if (count != _previous) {
        _previous = count;
        _lastProgress = now;
        [self report:YYPlaying message:L(@"Active · keeping other audio steady")];
    } else if (now - _lastProgress >= 2) {
        [self failAt:now message:L(@"No callbacks · using normal playback")];
    }
}
@end
