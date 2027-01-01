#import "Modes.h"
#import <ServiceManagement/ServiceManagement.h>

typedef CGDirectDisplayID Display;
static NSString *T(NSString *en, NSString *zh) {
    return [NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"] ? zh : en;
}

static NSString *identity(Display d) {
    if (!d || !eligible(CGDisplayIsBuiltin(d), CGDisplayIsOnline(d),
                        CGDisplayIsActive(d), CGDisplayIsInMirrorSet(d))) return nil;
    CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(d);
    if (!uuid) return nil;
    NSString *key = displayKey(CFBridgingRelease(CFUUIDCreateString(NULL,uuid)),
                               (int)CGDisplayRotation(d));
    CFRelease(uuid);
    return key;
}

static NSArray<NSNumber *> *displays(void) {
    Display ids[64];
    uint32_t count = 0;
    NSMutableArray *result = [NSMutableArray array];
    if (CGGetOnlineDisplayList(64,ids,&count) != kCGErrorSuccess) return @[];
    for (uint32_t i = 0; i < count; i++) {
        if (identity(ids[i])) [result addObject:@(ids[i])];
    }
    return result;
}

static NSString *nameFor(Display d) {
    for (NSScreen *s in NSScreen.screens) {
        if ([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue] == d)
            return [NSString stringWithFormat:@"%@  ·  #%u",s.localizedName,d];
    }
    return [NSString stringWithFormat:@"Display #%u",d];
}

static NSArray *modes(Display d) {
    NSDictionary *options = @{(id)kCGDisplayShowDuplicateLowResolutionModes:@YES};
    return CFBridgingRelease(CGDisplayCopyAllDisplayModes(d,(__bridge CFDictionaryRef)options));
}

static NSDictionary<NSString *,id> *doubleModes(Display d) {
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    for (id obj in modes(d)) {
        CGDisplayModeRef m = (__bridge CGDisplayModeRef)obj;
        Mode info = describe(m);
        if (!isDouble(info) || !CGDisplayModeIsUsableForDesktopGUI(m)) continue;
        if (!result[modeKey(info)]) result[modeKey(info)] = obj;
    }
    return result;
}

static NSArray<NSString *> *orderedKeys(NSDictionary *map) {
    return [map.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [b compare:a options:NSNumericSearch];
    }];
}

static BOOL matches(Display d, NSString *key) {
    CGDisplayModeRef current = CGDisplayCopyDisplayMode(d);
    if (!current) return NO;
    BOOL result = [modeKey(describe(current)) isEqual:key];
    CGDisplayModeRelease(current);
    return result;
}

// The source mode is retained by the caller during a preview. Do not use it on a reused ID.
static BOOL apply(Display d, NSString *key, CGDisplayModeRef mode) {
    if (!mode || ![identity(d) isEqual:key]) return NO;
    Mode info = describe(mode);
    if (matches(d,modeKey(info))) return YES;
    CGRect old = CGDisplayBounds(d);
    CGPoint origin = old.origin;
    if (!CGDisplayIsMain(d)) {
        if (CGRectGetMaxX(old) == 0) origin.x = -(CGFloat)info.width;
        if (CGRectGetMaxY(old) == 0) origin.y = -(CGFloat)info.height;
    }
    CGDisplayConfigRef config = NULL;
    if (CGBeginDisplayConfiguration(&config)) return NO;
    CGError error = CGConfigureDisplayWithDisplayMode(config,d,mode,NULL);
    if (!error && !CGPointEqualToPoint(origin,old.origin))
        error = CGConfigureDisplayOrigin(config,d,origin.x,origin.y);
    if (error || ![identity(d) isEqual:key]) {
        CGCancelDisplayConfiguration(config);
        return NO;
    }
    return CGCompleteDisplayConfiguration(config,kCGConfigureForSession) == kCGErrorSuccess;
}

static void listDisplays(void) {
    if (!displays().count) puts("No active, non-mirrored external displays.");
    for (NSNumber *n in displays()) {
        Display d = n.unsignedIntValue;
        CGDisplayModeRef current = CGDisplayCopyDisplayMode(d);
        if (!current) continue;
        printf("%s   vendor %x   product %x\n",nameFor(d).UTF8String,
               CGDisplayVendorNumber(d), CGDisplayModelNumber(d));
        printf("  Current: %s\n",label(describe(current)).UTF8String);
        CGDisplayModeRelease(current);
        NSDictionary *available = doubleModes(d);
        if (!available.count) puts("  No 2x modes. See the ScreenHiDPI guide.");
        for (NSString *k in orderedKeys(available))
            printf("  %s\n",label(describe((__bridge CGDisplayModeRef)available[k])).UTF8String);
    }
}

static void alert(NSString *message) {
    NSAlert *a = [NSAlert new];
    a.messageText = message;
    [NSApp activateIgnoringOtherApps:YES];
    [a runModal];
}

static BOOL confirmMode(NSString *title) {
    NSAlert *a = [NSAlert new];
    a.messageText = title;
    a.informativeText = T(@"Reverting in 15 seconds unless confirmed.",
                          @"请在 15 秒内确认，否则将尝试恢复原模式。");
    [a addButtonWithTitle:T(@"Keep & remember", @"保留并记住")];
    [a addButtonWithTitle:T(@"Revert", @"恢复")];
    NSTimer *timer = [NSTimer timerWithTimeInterval:15 repeats:NO block:^(NSTimer *unused) {
        (void)unused;
        if (NSApp.modalWindow == a.window) [NSApp abortModal];
    }];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSModalPanelRunLoopMode];
    [NSApp activateIgnoringOtherApps:YES];
    NSModalResponse answer = [a runModal];
    [timer invalidate];
    return answer == NSAlertFirstButtonReturn;
}

@interface Controller : NSObject<NSApplicationDelegate, NSMenuDelegate>
@property(strong) NSStatusItem *item;
@property BOOL busy;
@property(strong) NSMutableDictionary<NSString *,NSDate *> *lastAttempt;
@end

@implementation Controller

- (void)restore {
    if (self.busy) return;
    self.busy = YES;
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    for (NSNumber *n in displays()) {
        Display d = n.unsignedIntValue;
        NSString *key = identity(d);
        if (!key) continue;
        NSString *saved = [prefs stringForKey:key];
        if (!saved || matches(d,saved)) continue;
        id obj = doubleModes(d)[saved];
        // Avoid a notification loop if a driver reports success but substitutes a mode.
        NSDate *last = self.lastAttempt[key];
        if (obj && (!last || last.timeIntervalSinceNow < -5)) {
            self.lastAttempt[key] = [NSDate date];
            apply(d,key,(__bridge CGDisplayModeRef)obj);
        }
    }
    self.busy = NO;
}

- (void)queueRestore:(NSNotification *)note {
    (void)note;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(restore) object:nil];
    [self performSelector:@selector(restore) withObject:nil afterDelay:1];
}

- (void)choose:(NSMenuItem *)item {
    if (self.busy) return;
    NSArray *args = item.representedObject;
    Display d = [args[0] unsignedIntValue];
    NSString *key = args[1], *requested = args[2];
    if (![identity(d) isEqual:key]) return;
    id candidate = doubleModes(d)[requested];
    if (!candidate) return;
    CGDisplayModeRef old = CGDisplayCopyDisplayMode(d);
    if (!old) return;
    self.busy = YES;
    BOOL already = matches(d,requested);
    BOOL changed = apply(d,key,(__bridge CGDisplayModeRef)candidate);
    BOOL keep = changed && (already || confirmMode(item.title));
    if (keep && [identity(d) isEqual:key] && matches(d,requested)) {
        [NSUserDefaults.standardUserDefaults setObject:requested forKey:key];
    } else if ([identity(d) isEqual:key]) {
        BOOL restored = apply(d,key,old);
        if (!restored || !changed || keep)
            alert(T(@"Check the display mode in System Settings.",@"请在系统设置中核对显示模式。"));
    }
    CGDisplayModeRelease(old);
    self.busy = NO;
}

- (void)forget:(NSMenuItem *)item {
    [NSUserDefaults.standardUserDefaults removeObjectForKey:item.representedObject];
}

- (void)login:(NSMenuItem *)item {
    (void)item;
    SMAppService *service = SMAppService.mainAppService;
    if (service.status == SMAppServiceStatusRequiresApproval) {
        [SMAppService openSystemSettingsLoginItems];
        return;
    }
    NSError *error = nil;
    if (service.status == SMAppServiceStatusEnabled) [service unregisterAndReturnError:&error];
    else [service registerAndReturnError:&error];
    if (error) alert(error.localizedDescription);
    else if (service.status == SMAppServiceStatusRequiresApproval)
        [SMAppService openSystemSettingsLoginItems];
}

- (void)openGuide:(NSMenuItem *)item {
    (void)item;
    NSString *link = T(@"https://github.com/MichaelSongDev/ScreenHiDPI/blob/main/README.en.md",
                       @"https://github.com/MichaelSongDev/ScreenHiDPI#readme");
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:link]];
}

- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];
    NSArray *ids = displays();
    if (!ids.count)
        [menu addItemWithTitle:T(@"No external extended display", @"未检测到扩展外接屏") action:nil keyEquivalent:@""];
    for (NSNumber *n in ids) {
        Display d = n.unsignedIntValue;
        NSString *key = identity(d);
        if (!key) continue;
        NSMenuItem *row = [menu addItemWithTitle:nameFor(d) action:nil keyEquivalent:@""];
        NSMenu *sub = [NSMenu new];
        row.submenu = sub;
        NSDictionary *available = doubleModes(d);
        NSString *saved = [NSUserDefaults.standardUserDefaults stringForKey:key];
        CGDisplayModeRef current = CGDisplayCopyDisplayMode(d);
        if (!current) continue;
        Mode now = describe(current);
        CGDisplayModeRelease(current);
        [sub addItemWithTitle:[T(@"Current  ",@"当前  ") stringByAppendingString:label(now)] action:nil keyEquivalent:@""];
        [sub addItem:NSMenuItem.separatorItem];
        if (!available.count)
            [sub addItemWithTitle:T(@"No 2× modes · See the guide", @"未提供 2× 模式 · 请查看使用说明") action:nil keyEquivalent:@""];
        for (NSString *k in orderedKeys(available)) {
            NSString *text = label(describe((__bridge CGDisplayModeRef)available[k]));
            if ([saved isEqual:k]) text = [text stringByAppendingString:T(@"  (saved)",@"  (已记住)")];
            NSMenuItem *choice = [sub addItemWithTitle:text action:@selector(choose:) keyEquivalent:@""];
            choice.target = self;
            choice.representedObject = @[n,key,k];
            if ([modeKey(now) isEqual:k]) choice.state = NSControlStateValueOn;
        }
        if (saved) {
            [sub addItem:NSMenuItem.separatorItem];
            NSMenuItem *forget = [sub addItemWithTitle:T(@"Stop restoring this mode", @"停止自动恢复此模式")
                                               action:@selector(forget:) keyEquivalent:@""];
            forget.target = self;
            forget.representedObject = key;
        }
    }
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *login = [menu addItemWithTitle:T(@"Launch at login", @"登录时启动")
                                        action:@selector(login:) keyEquivalent:@""];
    login.target = self;
    login.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    NSMenuItem *guide = [menu addItemWithTitle:T(@"ScreenHiDPI guide on GitHub", @"使用说明与自定义分辨率（GitHub）")
                                        action:@selector(openGuide:) keyEquivalent:@""];
    guide.target = self;
    [menu addItemWithTitle:T(@"Quit ScreenHiDPI", @"退出 ScreenHiDPI") action:@selector(terminate:) keyEquivalent:@"q"];
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    self.lastAttempt = [NSMutableDictionary dictionary];
    self.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    self.item.button.title = @"2×";
    self.item.button.toolTip = @"ScreenHiDPI";
    NSMenu *menu = [NSMenu new];
    menu.delegate = self;
    self.item.menu = menu;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(queueRestore:)
        name:NSApplicationDidChangeScreenParametersNotification object:nil];
    for (NSString *name in @[NSWorkspaceDidWakeNotification,NSWorkspaceScreensDidWakeNotification,
                             NSWorkspaceSessionDidBecomeActiveNotification])
        [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self
            selector:@selector(queueRestore:) name:name object:nil];
    [self queueRestore:note];
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        if (argc == 2 && !strcmp(argv[1],"--list")) { listDisplays(); return 0; }
        if (argc == 2 && !strcmp(argv[1],"--check-menu")) {
            Controller *check = [Controller new];
            NSMenu *menu = [NSMenu new];
            [check menuNeedsUpdate:menu];
            [menu update];
            for (NSMenuItem *entry in menu.itemArray) {
                if (entry.submenu) printf("%s: %ld menu entries\n", entry.title.UTF8String,
                                          (long)entry.submenu.numberOfItems);
            }
            return menu.numberOfItems >= 4 ? 0 : 1;
        }
        if (argc != 1) { fprintf(stderr,"Usage: ScreenHiDPI [--list | --check-menu]\n"); return 2; }
        static Controller *controller;
        controller = [Controller new];
        NSApp.delegate = controller;
        [NSApp run];
        return 0;
    }
}
