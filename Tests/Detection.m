#import "AudioInfo.h"
#import <assert.h>

static YYClient *client(int n, NSString *bundle, BOOL input, BOOL output, NSArray *devices) {
    return [[YYClient alloc] initWithID:n pid:100+n bundle:bundle input:input output:output devices:devices];
}
static YYRoute *automatic(NSArray *list) { return CallRoute(list,101,75); }
int main(void) {
    @autoreleasepool {
        YYClient *own = client(1,@"org.yuanyin.audio",YES,YES,@[@75]);
        YYClient *media = client(2,@"org.player",NO,YES,@[@75]);
        YYClient *mic = client(3,@"org.recorder",YES,NO,@[]);
        YYClient *wx = client(4,@"com.tencent.xinWeChat",YES,YES,@[@75]);
        YYClient *helper = client(5,@"com.tencent.flue.WeChatAppEx",NO,YES,@[@75]);
        YYClient *unknown = client(6,@"org.some.new.call",YES,YES,@[@85]);
        YYClient *browser = client(7,@"org.example.browser",YES,NO,@[]);
        YYClient *audio = client(8,@"org.example.browser.helper.renderer",NO,YES,@[@75]);
        YYClient *other = client(9,@"org.example.browser2",NO,YES,@[@75]);
        assert(!automatic(@[own,media,mic]));
        assert(!automatic(@[wx,media]));
        assert(!automatic(@[own,client(10,@"",YES,NO,@[]),client(11,@"",NO,YES,@[@75])]));
        assert(automatic(@[own,client(10,@"",YES,YES,@[@75])]).device==75);
        assert(automatic(@[own,unknown,media]).device==85);
        YYRoute *route = automatic(@[own,wx,media,helper]);
        assert(route.device==75 && ([route.excluded isEqual:@[@1,@4,@5]]));
        assert([route isEqual:automatic(@[media,helper,own,wx])]);
        assert(![route isEqual:automatic(@[media,own,wx])]);
        assert(([automatic(@[own,browser,audio,other,media,mic]).excluded isEqual:@[@1,@3,@7,@8]]));
        assert(!automatic(@[own,browser,other]));
        assert(!automatic(@[own,client(12,@"org.demo",YES,YES,@[])]));
        assert(!automatic(@[own,client(12,@"org.demo",YES,YES,@[@81,@82])]));
        assert(automatic(@[own,client(12,@"org.demo",YES,YES,@[@75,@82])]).device == 75);
        assert(automatic(@[own,wx,unknown]).device == 75);
        assert(!automatic(@[own,client(10,@"org.yuanyin.audio",YES,YES,@[@75])]));
        assert(!automatic(@[own,client(11,@"org.other",YES,YES,@[@75]),client(12,@"org.yuanyin.audio",YES,YES,@[@75])]));
        YYRoute *manual = SelectedRoute(@[own,media,other],101,75,media);
        assert(manual.device==75 && ([manual.excluded isEqual:@[@1,@2]]));
        assert(!SelectedRoute(@[own,other],101,75,media));
        assert(!SelectedRoute(@[own,media],101,75,own));
        assert(!SelectedRoute(@[own,client(2,@"org.changed",NO,YES,@[@75])],101,75,media));
        assert(!SelectedRoute(@[own,client(2,@"org.player",NO,NO,@[])],101,75,media));
        assert(!SelectedRoute(@[own,media],101,75,nil));
        assert(SelectedRoute(@[own,media,wx],101,75,media).excluded.count==3);
        puts("PASS new apps, helpers, competing calls, device changes, manual selection, self exclusion");
    }
}
