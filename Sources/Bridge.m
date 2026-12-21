#import "Bridge.h"
#import "Graph.h"
#import <dlfcn.h>
#import <unistd.h>

// Ask the OS for the normal, user-controlled audio-only consent dialog.
// Never mute a source without an affirmative preflight: a denied tap can return zeros.
typedef int (*CheckAccessFn)(CFStringRef, CFDictionaryRef);
typedef void (*RequestAccessFn)(CFStringRef, CFDictionaryRef, void (^)(BOOL));
static CheckAccessFn checkAccess;
static RequestAccessFn requestAccess;
static void loadConsentAPI(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *lib = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_LAZY|RTLD_LOCAL);
        if (lib) {
            checkAccess = (CheckAccessFn)dlsym(lib,"TCCAccessPreflight");
            requestAccess = (RequestAccessFn)dlsym(lib,"TCCAccessRequest");
        }
    });
}
YYAccess CaptureAccess(void) {
    loadConsentAPI();
    if (!checkAccess) return YYAccessUnavailable;
    int code = checkAccess(CFSTR("kTCCServiceAudioCapture"),NULL);
    return (code >= 0 && code <= 2) ? (YYAccess)code : YYAccessUnavailable;
}
BOOL RequestCaptureAccess(void (^done)(void)) {
    loadConsentAPI();
    if (!requestAccess || CaptureAccess() != YYAccessUnknown) return NO;
    requestAccess(CFSTR("kTCCServiceAudioCapture"),NULL,^(BOOL granted) {
        (void)granted;
        dispatch_async(dispatch_get_main_queue(),done);
    });
    return YES;
}

CATapDescription *PlaybackTap(NSString *uid, NSArray<NSNumber *> *excluded) {
    if (!uid.length || !excluded.count) return nil;
    CATapDescription *tap = [[CATapDescription alloc] initExcludingProcesses:excluded andDeviceUID:uid withStream:0];
    tap.name = L(@"Yuanyin · Other audio");
    tap.UUID = NSUUID.UUID;
    tap.privateTap = YES;
    tap.muteBehavior = CATapMutedWhenTapped;
    return tap;
}

NSDictionary *PlaybackAggregate(NSString *deviceUID, NSString *tapUID) {
    return @{
        @kAudioAggregateDeviceNameKey: L(@"Yuanyin · Local playback"),
        @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceIsStackedKey: @NO,
        @kAudioAggregateDeviceMainSubDeviceKey: deviceUID,
        @kAudioAggregateDeviceSubDeviceListKey: @[@{
            @kAudioSubDeviceUIDKey: deviceUID, @kAudioSubDeviceInputChannelsKey: @0
        }],
        @kAudioAggregateDeviceTapListKey: @[@{
            @kAudioSubTapUIDKey: tapUID, @kAudioSubTapDriftCompensationKey: @YES
        }]
    };
}

BOOL ValidStream(AudioStreamBasicDescription f, double rate, UInt32 channels) {
    return (channels == 1 || channels == 2) && f.mChannelsPerFrame == channels &&
        f.mFormatID == kAudioFormatLinearPCM && rate > 0 && f.mSampleRate == rate &&
        (f.mFormatFlags & kAudioFormatFlagIsFloat) && !(f.mFormatFlags & kAudioFormatFlagIsBigEndian) &&
        f.mBytesPerFrame == channels*sizeof(float) && f.mBitsPerChannel == 32;
}

static OSStatus relay(AudioDeviceID dev, const AudioTimeStamp *now, const AudioBufferList *in,
                      const AudioTimeStamp *inputTime, AudioBufferList *out,
                      const AudioTimeStamp *outputTime, void *context) {
    (void)dev; (void)now; (void)inputTime; (void)outputTime;
    RenderAudio(context,in,out);
    return noErr;
}

@implementation YYBridge {
    YYGraph _graph;
}
- (uint64_t)callbacks { return _graph.render ? atomic_load(&_graph.render->callbacks) : 0; }
- (BOOL)failed { return _graph.render && atomic_load(&_graph.render->failed); }
- (BOOL)hasSignal { return _graph.render && atomic_load(&_graph.render->hasSignal); }

- (NSString *)fail:(NSString *)message status:(OSStatus)status {
    [self stop];
    if (_cleanupPending) return L(@"Audio cleanup failed · quit and reopen");
    return status ? [NSString stringWithFormat:@"%@ (%d)",message,(int)status] : message;
}

- (NSString *)prepareDevice:(AudioDeviceID)device excluded:(NSArray<NSNumber *> *)excluded {
    [self stop];
    if (_cleanupPending) return L(@"Audio cleanup failed · quit and reopen");
    _graph.duck = (DuckFn)dlsym(RTLD_DEFAULT,"AudioDeviceDuck");
    if (!_graph.duck) return L(@"Ducking control is unavailable");
    NSString *uid = AudioString(device,kAudioDevicePropertyDeviceUID);
    CATapDescription *desc = PlaybackTap(uid,excluded);
    if (!desc || !desc.isExclusive || !desc.isPrivate || ![desc.deviceUID isEqual:uid] ||
        ![[NSSet setWithArray:desc.processes] isEqual:[NSSet setWithArray:excluded]]) return L(@"Cannot safely exclude the call");
    NSArray<NSNumber *> *streams = DeviceStreams(device,kAudioObjectPropertyScopeOutput);
    // An aggregate may expose a real microphone on a duplex interface. Fail closed.
    AudioObjectPropertyAddress inputs = { kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput,
                                          kAudioObjectPropertyElementMain };
    UInt32 inputBytes = 0;
    if (AudioObjectGetPropertyDataSize(device,&inputs,0,NULL,&inputBytes) != noErr)
        return L(@"Cannot check the device inputs");
    if (inputBytes) return L(@"Output device includes a microphone input");
    _rate = DeviceRate(device);
    if (streams.count != 1) return L(@"Multiple output streams are unsupported");
    AudioStreamBasicDescription format = StreamFormat(streams.firstObject.unsignedIntValue);
    UInt32 channels = format.mChannelsPerFrame;
    if (!ValidStream(format,_rate,channels)) return L(@"Unsupported output format");
    OSStatus st = AudioHardwareCreateProcessTap(desc,&_graph.tap);
    if (st || !_graph.tap) return [self fail:L(@"Cannot create the audio tap") status:st];
    NSString *tapUID = AudioString(_graph.tap,kAudioTapPropertyUID);
    if (!tapUID.length) return [self fail:L(@"Cannot read the tap identifier") status:0];
    NSDictionary *cfg = PlaybackAggregate(uid,tapUID);
    st = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)cfg,&_graph.aggregate);
    if (st || !_graph.aggregate) return [self fail:L(@"Cannot connect to the output") status:st];
    // Do not start a graph with extra input streams, e.g. an attached microphone.
    BOOL ready = NO;
    for (int i=0; i<12 && !ready; i++) {
        NSArray<NSNumber *> *input = DeviceStreams(_graph.aggregate,kAudioObjectPropertyScopeInput);
        NSArray<NSNumber *> *output = DeviceStreams(_graph.aggregate,kAudioObjectPropertyScopeOutput);
        ready = input.count == 1 && output.count == 1 &&
            ValidStream(StreamFormat(input.firstObject.unsignedIntValue),_rate,channels) &&
            ValidStream(StreamFormat(output.firstObject.unsignedIntValue),_rate,channels);
        if (!ready) usleep(25000);
    }
    if (!ready) return [self fail:L(@"Incompatible input or output format") status:0];
    _graph.render = calloc(1,sizeof(*_graph.render));
    if (!_graph.render) return [self fail:L(@"Cannot allocate a render buffer") status:0];
    _graph.render->channels = channels;
    _graph.render->fadeFrames = (UInt32)(_rate * 0.55);
    return nil;
}

- (NSString *)startWithRoute:(YYRoute *)route {
    [self stop];
    if (_cleanupPending) return L(@"Audio cleanup failed · quit and reopen");
    if (!route || !route.device || route.excluded.count < 2) return L(@"No call detected");
    if (CaptureAccess() != YYAccessGranted) return L(@"Allow system audio recording");
    NSString *error = [self prepareDevice:route.device excluded:route.excluded];
    if (error) return error;
    if (!RouteStillValid(route,AudioClients(),getpid(),DefaultOutput()))
        return [self fail:L(@"The audio route changed") status:0];
    OSStatus st = AudioDeviceCreateIOProcID(_graph.aggregate,relay,_graph.render,&_graph.proc);
    if (st || !_graph.proc) return [self fail:L(@"Cannot create the audio callback") status:st];
    // A tiny request exempts only this HAL client from the other client's -15 dB.
    // A level of exactly 1 releases our request, leaving the call app's request intact.
    st = _graph.duck(route.device,0.999f,NULL,0);
    if (st) return [self fail:L(@"Cannot protect playback") status:st];
    _graph.held = route.device;
    st = AudioDeviceStart(_graph.aggregate,_graph.proc);
    if (st) return [self fail:L(@"Cannot start playback") status:st];
    _route = route;
    _graph.started = YES;
    _isRunning = YES;
    return nil;
}

- (void)stop {
    static const YYCleanup ops = {AudioDeviceStop,AudioDeviceDestroyIOProcID,
        AudioHardwareDestroyAggregateDevice,AudioHardwareDestroyProcessTap};
    _cleanupPending = !YYReleaseGraph(&_graph,&ops);
    _isRunning = NO;
    _route = nil;
    _rate = 0;
}
- (void)dealloc { [self stop]; }
@end
