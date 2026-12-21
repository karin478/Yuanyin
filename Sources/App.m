#import <AppKit/AppKit.h>
#import <ServiceManagement/ServiceManagement.h>
#import <unistd.h>
#import "Controller.h"

@interface AppDelegate : NSObject <NSApplicationDelegate,NSMenuDelegate>
@end

@implementation AppDelegate {
    NSStatusItem *_item;
    NSMenuItem *_headline, *_device, *_toggle, *_permission, *_retry, *_login;
    YYController *_controller;
    YYBridge *_bridge;
    NSTimer *_timer;
    BOOL _enabled, _requestPending, _sleeping;
    YYAccess _access;
    NSString *_summary;
    NSMenuItem *_picker;
    YYClient *_choice;
    BOOL _manual;
}

- (NSMenuItem *)add:(NSString *)title action:(SEL)action key:(NSString *)key {
    NSMenuItem *row = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:key];
    row.target = self;
    row.enabled = action != NULL;
    [_item.menu addItem:row];
    return row;
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    (void)note;
    _bridge = [YYBridge new];
    _controller = [[YYController alloc] initWithBridge:_bridge];
    _enabled = ![NSUserDefaults.standardUserDefaults boolForKey:@"paused"];
    _manual = [NSUserDefaults.standardUserDefaults boolForKey:@"manual"];
    _item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    _item.menu = [[NSMenu alloc] initWithTitle:L(@"Yuanyin")];
    _item.menu.autoenablesItems = NO;
    _item.menu.delegate = self;
    _headline = [self add:L(@"Yuanyin") action:NULL key:@""];
    _device = [self add:L(@"Checking the output") action:NULL key:@""];
    [_item.menu addItem:NSMenuItem.separatorItem];
    _toggle = [self add:L(@"Keep volume during calls") action:@selector(toggle:) key:@""];
    _picker = [self add:L(@"Call app") action:NULL key:@""];
    _picker.submenu = [[NSMenu alloc] initWithTitle:@""];
    _picker.submenu.autoenablesItems = NO;
    _permission = [self add:L(@"Allow system audio recording…") action:@selector(authorize:) key:@""];
    _retry = [self add:L(@"Reconnect") action:@selector(retry:) key:@"r"];
    _login = [self add:L(@"Open at Login") action:@selector(login:) key:@""];
    [_item.menu addItem:NSMenuItem.separatorItem];
    [self add:L(@"Help & Privacy…") action:@selector(help:) key:@""];
    [self add:L(@"Quit Yuanyin") action:@selector(quit:) key:@"q"];
    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(sleep:) name:NSWorkspaceWillSleepNotification object:nil];
    [workspace addObserver:self selector:@selector(wake:) name:NSWorkspaceDidWakeNotification object:nil];
    [self refresh];
    _timer = [NSTimer timerWithTimeInterval:0.85 target:self selector:@selector(timer:) userInfo:nil repeats:YES];
    _timer.tolerance = 0.15;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
    if (_enabled && _access == YYAccessUnknown) [self authorize:nil];
}

- (void)refresh {
    if (_sleeping) return;
    _access = CaptureAccess();
    AudioDeviceID preferred = DefaultOutput();
    BOOL conflict = NO;
    for (NSRunningApplication *other in [NSWorkspace sharedWorkspace].runningApplications) {
        if (other.processIdentifier == getpid()) continue;
        if ([other.bundleIdentifier isEqual:@"org.yuanyin.audio"] ||
            [other.executableURL.lastPathComponent isEqual:@"WeChatUnduck"]) {
            conflict = YES;
            break;
        }
    }
    BOOL ready = _enabled && !conflict && _access == YYAccessGranted;
    NSArray *clients = ready ? AudioClients() : @[];
    YYRoute *route = _manual ? SelectedRoute(clients,getpid(),preferred,_choice) :
                               CallRoute(clients,getpid(),preferred);
    if (!route) _choice = nil;
    BOOL inCall = route != nil;
    AudioDeviceID device = route ? route.device : preferred;
    double rate = DeviceRate(device);
    [_controller tickAt:NSProcessInfo.processInfo.systemUptime enabled:_enabled access:_access
                 inCall:inCall route:route rate:rate];
    NSString *headline = _controller.status;
    if (_enabled && conflict) headline = L(@"Quit the other copy of Yuanyin first");
    else if (ready && _manual && !_choice) headline = L(@"Manual · choose a call app");
    NSString *speaker = AudioString(device,kAudioObjectPropertyName) ?: L(@"No output connected");
    NSString *symbol = @"waveform";
    switch (_controller.phase) {
        case YYStandby: break;
        case YYPlaying: symbol = @"waveform.circle.fill"; break;
        case YYStarting: symbol = @"waveform.circle"; break;
        case YYPaused: symbol = @"pause.circle"; break;
        case YYPermission: symbol = @"lock.circle"; break;
        case YYProblem: symbol = @"exclamationmark.triangle"; break;
    }
    if (_bridge.cleanupPending) {
        headline = L(@"Audio cleanup failed · quit and reopen");
        symbol = @"exclamationmark.triangle";
    }
    if (_enabled && conflict) symbol = @"exclamationmark.triangle";
    _picker.enabled = ready;
    _picker.title = _manual ? [NSString stringWithFormat:@"%@ · %@", L(@"Call app"), L(@"Manual selection")] : L(@"Call app");
    NSString *key = [NSString stringWithFormat:@"%@|%u|%.0f|%d|%d|%d",headline,device,rate,
                      _access,_bridge.hasSignal,_requestPending];
    if ([_summary isEqual:key]) return;
    _summary = key;
    _headline.title = [L(@"Yuanyin · ") stringByAppendingString:headline];
    NSString *suffix = @"";
    if (_controller.phase == YYPlaying)
        suffix = _bridge.hasSignal ? L(@"  ·  Signal detected") : L(@"  ·  Waiting for audio");
    _device.title = [speaker stringByAppendingString:suffix];
    _toggle.state = _enabled ? NSControlStateValueOn : NSControlStateValueOff;
    _permission.hidden = _access == YYAccessGranted;
    _permission.enabled = !_requestPending;
    _permission.title = _requestPending ? L(@"Waiting for permission…") :
                         _access == YYAccessUnknown ? L(@"Allow system audio recording…") : L(@"Open audio privacy settings…");
    _retry.hidden = _controller.phase != YYProblem;
    NSImage *img = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:_headline.title];
    _item.button.image = img;
    _item.button.title = img ? @"" : L(@"Yuanyin");
    _item.button.toolTip = [NSString stringWithFormat:@"%@\n%@",_headline.title,_device.title];
}
- (void)menuWillOpen:(NSMenu *)menu {
    (void)menu;
    SMAppServiceStatus status = SMAppService.mainAppService.status;
    _login.state = status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _login.title = status == SMAppServiceStatusRequiresApproval ? L(@"Approve login item in System Settings…") : L(@"Open at Login");
    [self refresh];
    [self rebuildPicker];
}

- (void)rebuildPicker {
    NSMenu *menu = _picker.submenu;
    [menu removeAllItems];
    if (!_picker.enabled) return;
    NSMenuItem *automatic = [menu addItemWithTitle:L(@"Automatic") action:@selector(choose:) keyEquivalent:@""];
    automatic.target = self;
    automatic.state = !_manual ? NSControlStateValueOn : NSControlStateValueOff;
    NSMenuItem *manual = [menu addItemWithTitle:L(@"Manual only") action:@selector(choose:) keyEquivalent:@""];
    manual.target = self;
    manual.tag = 1;
    manual.state = _manual && !_choice ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:NSMenuItem.separatorItem];
    BOOL any = NO;
    for (YYClient *c in AudioClients()) {
        if (c.pid == getpid() || !c.output || !c.devices.count) continue;
        NSString *name = [NSRunningApplication runningApplicationWithProcessIdentifier:c.pid].localizedName;
        if (!name.length) name = c.bundle;
        NSString *text = [NSString stringWithFormat:@"%@  ·  %d",name.length ? name : @"Audio", c.pid];
        NSMenuItem *entry = [menu addItemWithTitle:text action:@selector(choose:) keyEquivalent:@""];
        entry.target = self;
        entry.representedObject = c;
        entry.state = _choice.number == c.number ? NSControlStateValueOn : NSControlStateValueOff;
        any = YES;
    }
    if (!any) [menu addItemWithTitle:L(@"No active playback apps") action:NULL keyEquivalent:@""].enabled = NO;
}
- (void)choose:(NSMenuItem *)item {
    _choice = item.representedObject;
    _manual = item.tag == 1 || _choice != nil;
    [NSUserDefaults.standardUserDefaults setBool:_manual forKey:@"manual"];
    [_controller reset];
    [self refresh];
}
- (void)timer:(NSTimer *)timer { (void)timer; [self refresh]; }
- (void)sleep:(NSNotification *)note {
    (void)note;
    _sleeping = YES;
    _choice = nil;
    [_controller reset];
}
- (void)wake:(NSNotification *)note {
    (void)note;
    _sleeping = NO;
    [self refresh];
}
- (void)retry:(id)sender {
    (void)sender;
    [_controller reset];
    [self refresh];
}
- (void)toggle:(id)sender {
    (void)sender;
    _enabled = !_enabled;
    [NSUserDefaults.standardUserDefaults setBool:!_enabled forKey:@"paused"];
    [self refresh];
    if (_enabled && _access == YYAccessUnknown) [self authorize:nil];
}
- (void)authorize:(id)sender {
    if (_requestPending) return;
    if (CaptureAccess() == YYAccessUnknown) {
        _requestPending = RequestCaptureAccess(^{
            self->_requestPending = NO;
            [self refresh];
        });
        [self refresh];
        if (_requestPending) return;
    }
    if (sender && CaptureAccess() != YYAccessGranted) {
        NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];
        [NSWorkspace.sharedWorkspace openURL:url];
    }
}
- (void)alert:(NSString *)title detail:(NSString *)detail {
    NSAlert *a = [NSAlert new];
    a.messageText = title;
    a.informativeText = detail;
    [a addButtonWithTitle:L(@"OK")];
    [NSApp activate];
    [a runModal];
}
- (void)login:(id)sender {
    (void)sender;
    SMAppService *s = SMAppService.mainAppService;
    if (s.status == SMAppServiceStatusRequiresApproval) { [SMAppService openSystemSettingsLoginItems]; return; }
    NSError *error = nil;
    BOOL ok = s.status == SMAppServiceStatusEnabled ? [s unregisterAndReturnError:&error] :
                                                    [s registerAndReturnError:&error];
    if (!ok) [self alert:L(@"Could not change login setting") detail:error.localizedDescription ?: L(@"Check Login Items in System Settings.")];
    else if (s.status == SMAppServiceStatusRequiresApproval) [SMAppService openSystemSettingsLoginItems];
}
- (void)help:(id)sender {
    (void)sender;
    [self alert:L(@"Yuanyin") detail:L(@"Automatic mode detects simultaneous audio input and output. Recording and streaming apps may trigger it too. For manual control, choose the active call process under Call app. Select it again after its output stops or switch back to Automatic.\n\nYuanyin relays other audio locally on the same output and excludes detected call processes. Detection may miss some call audio. It does not open the microphone, save audio or upload sound. Pause or quit if you hear echoes, silence or device conflicts.")];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    (void)sender; (void)flag;
    [_item.button performClick:nil];
    return YES;
}
- (void)quit:(id)sender { (void)sender; [NSApp terminate:nil]; }
- (void)applicationWillTerminate:(NSNotification *)note {
    (void)note;
    [_timer invalidate];
    [_controller reset];
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) AppDelegate *delegate = [AppDelegate new];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
