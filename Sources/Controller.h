#import "Bridge.h"

typedef NS_ENUM(NSInteger, YYPhase) {
    YYStandby, YYPaused, YYPermission, YYStarting, YYPlaying, YYProblem
};

@interface YYController : NSObject
@property(nonatomic,readonly) YYPhase phase;
@property(nonatomic,readonly,copy) NSString *status;
- (instancetype)initWithBridge:(YYBridge *)bridge;
- (void)tickAt:(double)now enabled:(BOOL)enabled access:(YYAccess)access
        inCall:(BOOL)inCall route:(YYRoute *)route rate:(double)rate;
- (void)reset;
@end
