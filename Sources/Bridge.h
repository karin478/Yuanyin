#define L(key) NSLocalizedString((key), nil)
#import "AudioInfo.h"
#import <CoreAudio/CATapDescription.h>
#import <CoreAudio/AudioHardwareTapping.h>

typedef NS_ENUM(int, YYAccess) {
    YYAccessUnavailable = -1, YYAccessGranted = 0, YYAccessDenied = 1, YYAccessUnknown = 2
};
YYAccess CaptureAccess(void);
BOOL RequestCaptureAccess(void (^done)(void));
CATapDescription *PlaybackTap(NSString *uid, NSArray<NSNumber *> *excluded);
NSDictionary *PlaybackAggregate(NSString *deviceUID, NSString *tapUID);
BOOL ValidStream(AudioStreamBasicDescription asbd, double rate, UInt32 channels);

@interface YYBridge : NSObject
@property(nonatomic, readonly) BOOL isRunning, hasSignal, failed, cleanupPending;
@property(nonatomic, readonly) uint64_t callbacks;
@property(nonatomic, readonly) double rate;
@property(nonatomic, readonly) YYRoute *route;
- (NSString *)prepareDevice:(AudioDeviceID)device excluded:(NSArray<NSNumber *> *)excluded;
- (NSString *)startWithRoute:(YYRoute *)route;
- (void)stop;
@end
