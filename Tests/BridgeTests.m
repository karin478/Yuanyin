#import "Bridge.h"
#import <assert.h>
int main(void) {
    @autoreleasepool {
        NSArray *excluded = @[@72,@200];
        NSString *uid = @"test-output";
        CATapDescription *tap = PlaybackTap(uid,excluded);
        assert(tap.isPrivate && tap.isExclusive && !tap.isMixdown);
        assert([tap.deviceUID isEqual:uid] && tap.stream.intValue == 0);
        assert([tap.processes isEqual:excluded] && tap.isMuted == CATapMutedWhenTapped);
        assert(!PlaybackTap(nil,excluded) && !PlaybackTap(uid,@[]));
        NSDictionary *cfg = PlaybackAggregate(uid, tap.UUID.UUIDString);
        assert([cfg[@kAudioAggregateDeviceIsPrivateKey] boolValue]);
        assert([cfg[@kAudioAggregateDeviceMainSubDeviceKey] isEqual:uid]);
        assert([cfg[@kAudioAggregateDeviceSubDeviceListKey][0][@kAudioSubDeviceInputChannelsKey] isEqual:@0]);
        assert([cfg[@kAudioAggregateDeviceTapListKey][0][@kAudioSubTapUIDKey] isEqual:tap.UUID.UUIDString]);
        AudioStreamBasicDescription fmt = {96000,kAudioFormatLinearPCM,kAudioFormatFlagsNativeFloatPacked,8,1,8,2,32,0};
        assert(ValidStream(fmt,96000,2));
        assert(!ValidStream(fmt,48000,2));
        assert(!ValidStream(fmt,96000,1));
        fmt.mFormatFlags = kAudioFormatFlagIsSignedInteger;
        assert(!ValidStream(fmt,96000,2));
        fmt.mFormatFlags = kAudioFormatFlagsNativeFloatPacked;
        fmt.mChannelsPerFrame = 6;
        assert(!ValidStream(fmt,96000,6));
        YYBridge *bridge = [YYBridge new];
        assert([bridge startWithRoute:nil] != nil && !bridge.isRunning);
        [bridge stop];
        [bridge stop];
        assert(!bridge.isRunning);
        puts("PASS private tap, device isolation, format checks & idempotent stop");
    }
}
