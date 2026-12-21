#import "AudioInfo.h"

static BOOL readProperty(AudioObjectID obj, AudioObjectPropertySelector key, void *value, UInt32 size) {
    AudioObjectPropertyAddress address = {key, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    UInt32 bytes = size;
    return obj && AudioObjectGetPropertyData(obj, &address, 0, NULL, &bytes, value) == noErr && bytes == size;
}

AudioDeviceID DefaultOutput(void) {
    AudioDeviceID result = 0;
    return readProperty(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice,
                        &result, sizeof(result)) ? result : 0;
}

NSString *AudioString(AudioObjectID obj, AudioObjectPropertySelector key) {
    CFStringRef result = NULL;
    if (!readProperty(obj, key, &result, sizeof(result))) return nil;
    return CFBridgingRelease(result);
}

@implementation YYClient
- (instancetype)initWithID:(AudioObjectID)number pid:(pid_t)pid bundle:(NSString *)bundle
                     input:(BOOL)input output:(BOOL)output devices:(NSArray *)devices {
    if ((self = [super init])) {
        _number = number;
        _pid = pid;
        _bundle = [bundle copy] ?: @"";
        _input = input;
        _output = output;
        _devices = [devices copy];
    }
    return self;
}
@end
double DeviceRate(AudioDeviceID device) {
    Float64 result = 0;
    return readProperty(device, kAudioDevicePropertyNominalSampleRate,
                        &result, sizeof(result)) ? result : 0;
}

static UInt32 readInt(AudioObjectID object, AudioObjectPropertySelector key) {
    UInt32 value = 0;
    return readProperty(object, key, &value, sizeof(value)) ? value : 0;
}

static NSArray<NSNumber *> *readIDs(AudioObjectID obj, AudioObjectPropertySelector key,
                                  AudioObjectPropertyScope scope) {
    AudioObjectPropertyAddress address = { key, scope, kAudioObjectPropertyElementMain };
    UInt32 bytes = 0;
    if (AudioObjectGetPropertyDataSize(obj,&address,0,NULL,&bytes) != noErr || !bytes) return @[];
    NSMutableData *buf = [NSMutableData dataWithLength:bytes];
    if (AudioObjectGetPropertyData(obj,&address,0,NULL,&bytes,buf.mutableBytes) != noErr) return @[];
    const AudioObjectID *ids = buf.bytes;
    NSMutableArray *result = [NSMutableArray array];
    for (UInt32 i=0; i<bytes/sizeof(*ids); i++) [result addObject:@(ids[i])];
    return result;
}

NSArray<YYClient *> *AudioClients(void) {
    NSMutableArray *result = [NSMutableArray array];
    for (NSNumber *n in readIDs(kAudioObjectSystemObject, kAudioHardwarePropertyProcessObjectList,
                                kAudioObjectPropertyScopeGlobal)) {
        AudioObjectID obj = n.unsignedIntValue;
        pid_t pid = readInt(obj,kAudioProcessPropertyPID);
        NSString *bundle = AudioString(obj,kAudioProcessPropertyBundleID);
        if (pid <= 0) continue;
        BOOL input = readInt(obj,kAudioProcessPropertyIsRunningInput);
        BOOL output = readInt(obj,kAudioProcessPropertyIsRunningOutput);
        NSArray *devices = output ? readIDs(obj,kAudioProcessPropertyDevices,kAudioObjectPropertyScopeOutput) : @[];
        [result addObject:[[YYClient alloc] initWithID:obj pid:pid bundle:bundle
                                                input:input output:output devices:devices]];
    }
    return result;
}

@implementation YYRoute
- (instancetype)initWithDevice:(AudioDeviceID)device excluded:(NSArray *)excluded choice:(YYClient *)choice {
    if ((self = [super init])) {
        _device = device;
        _excluded = [excluded copy];
        _choice = choice;
    }
    return self;
}
- (BOOL)isEqual:(id)object {
    YYRoute *r = object;
    return [object isKindOfClass:YYRoute.class] && _device == r.device && [_excluded isEqual:r.excluded]
        && _choice.pid == r.choice.pid && _choice.number == r.choice.number;
}
- (NSUInteger)hash { return _device ^ _excluded.hash; }
@end

// Helpers often own one half of a call. Match exact app families, never arbitrary prefixes.
// A missing bundle ID must not group unrelated anonymous clients together.
static NSString *family(YYClient *c) {
    NSString *s = c.bundle.lowercaseString;
    if (!s.length) return [NSString stringWithFormat:@"pid-%d",c.pid];
    if ([s isEqual:@"com.tencent.xinwechat"] || [s hasPrefix:@"com.tencent.xinwechat."] ||
        [s isEqual:@"com.tencent.flue.wechatappex"] || [s hasPrefix:@"com.tencent.flue.helper"])
        return @"com.tencent.xinwechat";
    if ([s isEqual:@"com.apple.avconferenced"] || [s isEqual:@"com.apple.facetime"])
        return @"com.apple.facetime";
    NSRange suffix = [s rangeOfString:@".helper"];
    if (suffix.location != NSNotFound && suffix.location > 0 &&
        (NSMaxRange(suffix)==s.length || [s characterAtIndex:NSMaxRange(suffix)]=='.'))
        return [s substringToIndex:suffix.location];
    return s;
}

static BOOL sameClient(YYClient *a, YYClient *b) {
    return a && b && a.pid==b.pid && a.number==b.number && [a.bundle isEqual:b.bundle];
}

static YYRoute *resolve(NSArray<YYClient *> *clients, pid_t ownPID, AudioDeviceID preferred, YYClient *choice) {
    if (choice && choice.pid == ownPID) return nil;
    BOOL foundSelf = NO;
    NSMutableSet *protected = [NSMutableSet set];
    NSMutableSet *devices = [NSMutableSet set];
    NSMutableArray *excluded = [NSMutableArray array];
    if (choice) [protected addObject:family(choice)];
    for (YYClient *c in clients) {
        if (c.pid == ownPID) { foundSelf = c.number != 0; continue; }
        if ([c.bundle.lowercaseString isEqual:@"org.yuanyin.audio"]) return nil;
        if (c.input) [protected addObject:family(c)];
    }
    if (!foundSelf || !protected.count) return nil;
    for (YYClient *c in clients) {
        if (c.pid == ownPID) { [excluded addObject:@(c.number)]; continue; }
        if (![protected containsObject:family(c)]) continue;
        [excluded addObject:@(c.number)];
        if (!c.output || (choice && !sameClient(c,choice))) continue;
        [devices addObjectsFromArray:c.devices];
    }
    [devices removeObject:@0];
    AudioDeviceID device = [devices containsObject:@(preferred)] ? preferred :
        (devices.count == 1 ? [devices.anyObject unsignedIntValue] : 0);
    if (!device || excluded.count < 2) return nil;
    return [[YYRoute alloc] initWithDevice:device excluded:[excluded sortedArrayUsingSelector:@selector(compare:)]
                                  choice:choice];
}

YYRoute *CallRoute(NSArray<YYClient *> *clients, pid_t ownPID, AudioDeviceID preferred) {
    return resolve(clients,ownPID,preferred,nil);
}
YYRoute *SelectedRoute(NSArray<YYClient *> *clients, pid_t ownPID, AudioDeviceID preferred, YYClient *choice) {
    return choice ? resolve(clients,ownPID,preferred,choice) : nil;
}
BOOL RouteStillValid(YYRoute *route, NSArray<YYClient *> *clients, pid_t ownPID, AudioDeviceID preferred) {
    return route && [route isEqual:resolve(clients,ownPID,preferred,route.choice)];
}
NSArray<NSNumber *> *DeviceStreams(AudioDeviceID device, AudioObjectPropertyScope scope) {
    return readIDs(device,kAudioDevicePropertyStreams,scope);
}
AudioStreamBasicDescription StreamFormat(AudioObjectID stream) {
    AudioStreamBasicDescription format = {0};
    readProperty(stream,kAudioStreamPropertyVirtualFormat,&format,sizeof(format));
    return format;
}
