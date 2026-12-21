#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>

AudioDeviceID DefaultOutput(void);
NSString *AudioString(AudioObjectID obj, AudioObjectPropertySelector key);

@interface YYClient : NSObject
@property(nonatomic, readonly) AudioObjectID number;
@property(nonatomic, readonly) pid_t pid;
@property(nonatomic, readonly, copy) NSString *bundle;
@property(nonatomic, readonly) BOOL input, output;
@property(nonatomic, readonly, copy) NSArray<NSNumber *> *devices;
- (instancetype)initWithID:(AudioObjectID)number pid:(pid_t)pid bundle:(NSString *)bundle
                     input:(BOOL)input output:(BOOL)output devices:(NSArray *)devices;
@end

double DeviceRate(AudioDeviceID device);
NSArray<YYClient *> *AudioClients(void);

@interface YYRoute : NSObject
@property(nonatomic, readonly) AudioDeviceID device;
@property(nonatomic, readonly, copy) NSArray<NSNumber *> *excluded;
@property(nonatomic, readonly, strong) YYClient *choice;
@end
YYRoute *CallRoute(NSArray<YYClient *> *clients, pid_t ownPID, AudioDeviceID preferred);

NSArray<NSNumber *> *DeviceStreams(AudioDeviceID device, AudioObjectPropertyScope scope);
AudioStreamBasicDescription StreamFormat(AudioObjectID stream);

YYRoute *SelectedRoute(NSArray<YYClient *> *clients, pid_t ownPID,
                       AudioDeviceID preferred, YYClient *choice);
BOOL RouteStillValid(YYRoute *route, NSArray<YYClient *> *clients, pid_t ownPID, AudioDeviceID preferred);
