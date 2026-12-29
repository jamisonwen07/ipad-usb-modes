#import "Localization.h"
#import <AppKit/AppKit.h>
#import "DisplayReminder.h"
#import "ModePanel.h"
#import "OpenDisplayReceiver.h"
#import "USBWake.h"
#import <dlfcn.h>
#import <os/log.h>
#import <unistd.h>

static NSString *const deviceIDKey = @"USBDeviceIdentifier";
static NSString *const wakeKey = @"VerifiedUSBWakeTarget";
static NSString *const modeKey = @"USBConnectionMode";
static NSString *const suppressDisplayPromptKey = @"SuppressOpenDisplayPrompt";
static NSString *const autoReceiverDeviceKey = @"AutoOpenDisplayReceiverDevice";
static NSString *const wirelessDeviceKey = @"WiFiAutoConnectDevice";

static BOOL wirelessAllowed(NSString *identifier) {
    return identifier.length && [[NSUserDefaults.standardUserDefaults stringForKey:wirelessDeviceKey] isEqual:identifier];
}

static NSString *const displayMode = @"display";
static NSString *const controlMode = @"control";
static CFStringRef const preferencesDomain = CFSTR("com.apple.universalcontrol");
static CFStringRef const disableKey = CFSTR("Disable");

static NSString *modeDescription(BOOL wantsDisplay) {
    return wantsDisplay ? L(@"mode.extend") : L(@"mode.control");
}

static NSImage *modeIcon(BOOL wantsDisplay, BOOL attention, BOOL preview, BOOL agent) {
    NSString *symbol = wantsDisplay ? @"display" : @"cursorarrow";
    if (preview) symbol = agent ? @"hand.tap.fill" : @"ipad";
    NSImage *base = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    base.template = YES;
    if (!attention) return base;
    // Keep the selected mode visible under a monochrome, high contrast badge.
    NSImage *badge = [NSImage imageWithSystemSymbolName:@"exclamationmark.circle.fill" accessibilityDescription:nil];
    NSImage *icon = [NSImage imageWithSize:NSMakeSize(18, 18) flipped:NO drawingHandler:^BOOL(NSRect bounds) {
        [base drawInRect:NSMakeRect(0, 1, 16, 15)];
        NSRect mark = NSMakeRect(NSMaxX(bounds) - 9, NSMaxY(bounds) - 9, 9, 9);
        [NSGraphicsContext saveGraphicsState];
        [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(mark, -1, -1)] addClip];
        NSRectFillUsingOperation(bounds, NSCompositingOperationClear);
        [NSGraphicsContext restoreGraphicsState];
        [badge drawInRect:mark];
        return YES;
    }];
    icon.template = YES;
    return icon;
}

typedef int (*DeviceCall)(const void *);

static struct {
    CFArrayRef (*list)(void);
    CFStringRef (*identifier)(const void *);
    DeviceCall interfaceType;
    DeviceCall connect;
    DeviceCall isPaired;
    DeviceCall validatePairing;
    DeviceCall startSession;
    DeviceCall stopSession;
    DeviceCall disconnect;
    CFTypeRef (*copyValue)(const void *, CFStringRef, CFStringRef, unsigned long);
} mobile;

static BOOL loadMobileDevice(void) {
    void *framework = dlopen("/System/Library/PrivateFrameworks/MobileDevice.framework/MobileDevice", RTLD_NOW);
    if (!framework) return NO;
    mobile.list = dlsym(framework, "AMDCreateDeviceList");
    mobile.identifier = dlsym(framework, "AMDeviceCopyDeviceIdentifier");
    mobile.interfaceType = dlsym(framework, "AMDeviceGetInterfaceType");
    mobile.connect = dlsym(framework, "AMDeviceConnect");
    mobile.isPaired = dlsym(framework, "AMDeviceIsPaired");
    mobile.validatePairing = dlsym(framework, "AMDeviceValidatePairing");
    mobile.startSession = dlsym(framework, "AMDeviceStartSession");
    mobile.stopSession = dlsym(framework, "AMDeviceStopSession");
    mobile.disconnect = dlsym(framework, "AMDeviceDisconnect");
    mobile.copyValue = dlsym(framework, "AMDeviceCopyValue");
    return mobile.list && mobile.identifier && mobile.interfaceType && mobile.connect && mobile.isPaired &&
        mobile.validatePairing && mobile.startSession && mobile.stopSession && mobile.disconnect && mobile.copyValue;
}

static NSString *normalizedIdentifier(NSString *identifier) {
    return [[identifier stringByReplacingOccurrencesOfString:@"-" withString:@""] lowercaseString];
}

typedef struct {
    BOOL isIPad;
    BOOL lockStateKnown;
    BOOL unlocked;
} DeviceState;

static DeviceState readState(const void *device, NSString **name) {
    DeviceState state = {0};
    if (mobile.connect(device) != 0) return state;
    if (mobile.isPaired(device) && mobile.validatePairing(device) == 0 && mobile.startSession(device) == 0) {
        NSString *deviceClass = CFBridgingRelease(mobile.copyValue(device, NULL, CFSTR("DeviceClass"), 0));
        CFTypeRef protected = mobile.copyValue(device, NULL, CFSTR("PasswordProtected"), 0);
        state.isIPad = [deviceClass isEqualToString:@"iPad"];
        state.lockStateKnown = protected && CFGetTypeID(protected) == CFBooleanGetTypeID();
        state.unlocked = state.lockStateKnown && !CFBooleanGetValue((CFBooleanRef)protected);
        if (name && state.isIPad && state.unlocked) {
            id value = CFBridgingRelease(mobile.copyValue(device, NULL, CFSTR("DeviceName"), 0));
            if ([value isKindOfClass:NSString.class] && [value length]) *name = value;
        }
        if (protected) CFRelease(protected);
        mobile.stopSession(device);
    }
    mobile.disconnect(device);
    return state;
}

static NSArray<NSString *> *connectedIPads(void) {
    NSMutableArray<NSString *> *matches = [NSMutableArray array];
    CFArrayRef devices = mobile.list();
    if (!devices) return matches;
    for (CFIndex index = 0; index < CFArrayGetCount(devices); index++) {
        const void *device = CFArrayGetValueAtIndex(devices, index);
        if (mobile.interfaceType(device) != 1) continue;
        NSString *identifier = normalizedIdentifier(CFBridgingRelease(mobile.identifier(device)));
        if (identifier.length && USBDeviceLocation(identifier) && readState(device, NULL).isIPad) {
            [matches addObject:identifier];
        }
    }
    CFRelease(devices);
    return matches;
}

static DeviceState usbIPadState(NSString *target, NSString **previewName) {
    DeviceState state = {0};
    CFArrayRef devices = mobile.list();
    if (!devices) return state;
    NSUInteger wiredCount = 0;
    for (CFIndex index = 0; index < CFArrayGetCount(devices); index++) {
        const void *device = CFArrayGetValueAtIndex(devices, index);
        if (mobile.interfaceType(device) != 1) continue;
        wiredCount++;
        NSString *identifier = normalizedIdentifier(CFBridgingRelease(mobile.identifier(device)));
        if (![identifier isEqualToString:target]) continue;
        state = readState(device, previewName);
        if (!previewName) break;
    }
    if (previewName && wiredCount != 1) *previewName = nil;
    CFRelease(devices);
    return state;
}

static id controlPreference(void) {
    CFPreferencesSynchronize(preferencesDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost);
    return CFBridgingRelease(CFPreferencesCopyValue(disableKey, preferencesDomain,
                                                   kCFPreferencesCurrentUser, kCFPreferencesCurrentHost));
}

static BOOL writeControlPreference(id value) {
    CFPreferencesSetValue(disableKey, (__bridge CFPropertyListRef)value, preferencesDomain,
                          kCFPreferencesCurrentUser, kCFPreferencesCurrentHost);
    return CFPreferencesSynchronize(preferencesDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost);
}

typedef NS_ENUM(NSInteger, GateState) {
    Checking,
    USBMissing,
    Locked,
    Unavailable,
    Eligible,
};

static BOOL onExpectedUSBPort(NSString *identifier, NSNumber *port, BOOL preview) {
    NSNumber *location = USBDeviceLocation(identifier);
    return preview ? [location isEqual:port] : location != nil;
}

static GateState checkDevice(NSString *identifier, NSString **previewName, NSNumber *port, BOOL starting) {
    // CoreMediaIO and receiver launch can briefly occupy MobileDevice.
    // Retry unknown state on this serial queue, never on the main thread.
    // Never retry a confirmed lock, missing device or changed USB port.
    for (NSUInteger attempt = 0; ; attempt++) {
        if (previewName) *previewName = nil;
        if (!onExpectedUSBPort(identifier, port, previewName != NULL)) return USBMissing;
        DeviceState state = usbIPadState(identifier, previewName);
        if (!onExpectedUSBPort(identifier, port, previewName != NULL)) return USBMissing;
        if (state.isIPad && state.lockStateKnown) return state.unlocked ? Eligible : Locked;
        if (attempt >= (previewName && starting ? 5 : 2)) return Unavailable;
        usleep(attempt == 2 ? 450000 : 120000);
    }
}

static GateState gateState(NSString *identifier) { return checkDevice(identifier, NULL, nil, NO); }

static const char *describeState(GateState state, BOOL wireless) {
    if (wireless && state == Eligible) return "Wi-Fi iPad is unlocked";
    if (wireless && state == Locked) return "Wi-Fi iPad is locked";
    switch (state) {
        case Checking: return "checking the attached iPad";
        case USBMissing: return "target iPad is not on USB";
        case Locked: return "USB iPad is locked";
        case Unavailable: return "USB iPad lock state is unavailable";
        case Eligible: return "USB iPad is unlocked";
    }
}

@interface IPadUSBMode : NSObject <NSApplicationDelegate, NSPopoverDelegate>
@property NSString *identifier;
@property NSString *mode;
@property NSStatusItem *statusItem;
@property NSPopover *popover;
@property ModePanel *modePanel;
@property (nonatomic, copy) NSString *deviceStatus;
@property DisplayReminder *displayPrompt;
@property NSDictionary *verifiedTarget;
@property BOOL wakeNeedsRevalidation;
@property id originalControlPreference;
@property NSNumber *writtenControlPreference;
@property BOOL managingControl;
@property USBDisplaySender *displaySender;
@property USBPreview *preview;
@property NSNumber *previewPort;
@property USBControlLink *link;
@property BOOL controlReady;
@property BOOL preservingLink;
@property BOOL terminateAfterPreview;
@property ODAutomation *automation;
@property BOOL fellBack;
@property NSTimeInterval ignoreWakeDetachUntil;
@property ODSettingsController *displaySettings;
@property BOOL canReadDevice;
@property BOOL confirmingWake;
@property dispatch_queue_t probeQueue;
@property GateState gate;
@property BOOL checking;
@property BOOL wireless;
@property BOOL savingWireless;
@property NSTimeInterval handoffUntil;
@property BOOL wakeRequested;
@property BOOL waking;
@property NSString *wakeStatus;
@property NSString *lastStatus;
@property NSString *statusKey;
@property NSString *detailKey;
@property NSString *statusSymbol;
@property PanelAction statusAction;
@property USBReceiverLauncher *receiverTask;
@property NSUInteger receiverGeneration;
@property BOOL receiverLaunchRequested;
@property BOOL receiverLaunching;
@property NSTimeInterval receiverConnectionDeadline;
@property NSString *receiverError;
@end

@implementation IPadUSBMode

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    // Measure the GUI app's own access before starting the sender. Never request access at launch.
    NSBundle *bundle = NSBundle.mainBundle;
    os_log(OS_LOG_DEFAULT, "startup version=%{public}@ build=%{public}@ screenRecording=%{public}s",
           [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],
           [bundle objectForInfoDictionaryKey:@"CFBundleVersion"],
           CGPreflightScreenCaptureAccess() ? "allowed" : "not-authorized");
    self.probeQueue = dispatch_queue_create("io.github.ipad-usb-modes.device-state", DISPATCH_QUEUE_SERIAL);
    self.gate = Checking;
    self.verifiedTarget = [NSUserDefaults.standardUserDefaults dictionaryForKey:wakeKey];

    self.automation = [[ODAutomation alloc] init];
    self.displaySender = [[USBDisplaySender alloc] init];
    __weak IPadUSBMode *weakSelf = self;
    self.preview = [[USBPreview alloc] init];
    self.displaySender.options.preview = self.preview;
    self.link = [[USBControlLink alloc] init];
    self.preview.verify = ^(void (^reply)(NSString *)) {
        [weakSelf verifyPreview:reply];
    };
    self.preview.resolveInput = ^(void (^reply)(NSString *)) {
        [weakSelf resolvePreviewInput:reply];
    };
    self.preview.recheckTransport = ^{ [weakSelf probe]; };
    self.preview.changed = ^{
        IPadUSBMode *app = weakSelf;
        if (!app.preview.active) app.previewPort = nil;
        else if (!app.wireless && !app.previewPort) app.previewPort = USBDeviceLocation(app.identifier);
        if (app.terminateAfterPreview) {
            if (!app.preview.stopping) [NSApp replyToApplicationShouldTerminate:YES];
        } else if (app.controlReady) {
            [app renderStatus];
        } else {
            [app applyMode];
        }
    };
    self.link.changed = ^{
        if (weakSelf.controlReady) [weakSelf showControlStatus];
    };
    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    for (NSString *event in @[NSWorkspaceWillSleepNotification, NSWorkspaceScreensDidSleepNotification,
                              NSWorkspaceSessionDidResignActiveNotification]) {
        [workspace addObserver:self selector:@selector(suspendPreview:) name:event object:nil];
    }
    self.displaySender.shortcut.onSwitch = ^{
        IPadUSBMode *controller = weakSelf;
        if (!controller.modePanel.modePicker.enabled || NSApp.modalWindow) return;
        [controller selectMode:[controller.mode isEqualToString:displayMode] ? controlMode : displayMode];
    };
    [self.displaySender.shortcut start];
    self.displaySender.onChange = ^{ [weakSelf probe]; };
    self.displaySender.onRetry = ^{
        IPadUSBMode *controller = weakSelf;
        [controller.automation resetRecovery];
        controller.gate = Checking;
        [controller probe];
    };
    self.displaySender.options.enroll = ^{ [weakSelf enroll:nil]; };
    self.displaySender.options.configureWake = ^{ [weakSelf configureWake:nil]; };
    self.displaySender.options.changeWireless = ^(BOOL enabled) { [weakSelf changeWireless:enabled]; };
    self.displaySender.options.changeAutoOpen = ^(BOOL enabled) { [weakSelf setReceiverAutoOpen:enabled]; };
    self.displaySender.options.changeReminders = ^(BOOL enabled) { [weakSelf setDisplayReminderSuppressed:!enabled]; };
    [self setupPanel];
    ODLanguage.shared.onChange = ^{ [weakSelf refreshLanguage]; };
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screensChanged:)
        name:NSApplicationDidChangeScreenParametersNotification object:nil];

    [self applyMode];
    [self probe];
    NSTimer *timer = [NSTimer timerWithTimeInterval:2 repeats:YES block:^(__unused NSTimer *timer) {
        [self probe];
    }];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
    if (!self.identifier.length && self.canReadDevice) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSAlert *alert = [self alertWithMessage:[NSString stringWithFormat:L(@"setup.title"), L(@"app.name")]
                                            detail:L(@"setup.hint")];
            [alert addButtonWithTitle:L(@"setup.enroll")];
            [alert addButtonWithTitle:L(@"setup.later")];
            if ([alert runModal] == NSAlertFirstButtonReturn) [self enroll:nil];
        });
    }
}

- (void)screensChanged:(NSNotification *)notification {
    (void)notification;
    [self.displaySender checkMirrorSource];
}

- (void)setupPanel {
    self.statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    self.statusItem.button.target = self;
    self.statusItem.button.action = @selector(togglePanel:);
    [self buildPanel];
}

// Re-render cached state only. A language change must never start USB work,
// consume a retry or rewrite the Universal Control preference.
- (void)refreshLanguage {
    BOOL reopen = self.popover.isShown;
    [self.popover close];
    [self.modePanel endKeyboardNavigation];
    [self buildPanel];
    [self.displaySettings refreshLanguage];
    [self.displayPrompt refreshLanguage];
    [self.preview refreshLanguage];
    [self.link refreshLanguage];
    [self updatePanelForDisplayMode:[self.mode isEqualToString:displayMode]];
    if (self.automation.deferred) self.modePanel.modePicker.selectedSegment = -1;
    [self renderStatus];
    if (reopen) [self togglePanel:nil];
}

- (void)buildPanel {

    self.modePanel = [[ModePanel alloc] init];
    self.popover = [[NSPopover alloc] init];
    self.popover.contentViewController = self.modePanel;
    self.popover.behavior = NSPopoverBehaviorTransient;
    self.popover.delegate = self;
    [self.modePanel loadViewIfNeeded];
    self.statusItem.button.toolTip = self.modePanel.title;
    self.modePanel.modePicker.target = self;
    self.modePanel.modePicker.action = @selector(selectPanelMode:);
    self.modePanel.displayButton.target = self;
    self.modePanel.displayButton.action = @selector(showDisplaySettings:);
    self.modePanel.detailsButton.target = self;
    self.modePanel.detailsButton.action = @selector(showDisplaySettings:);
    self.modePanel.contextButton.target = self;
    self.modePanel.contextButton.action = @selector(runPanelAction:);
    self.modePanel.stopPreviewItem.target = self;
    self.modePanel.stopPreviewItem.action = @selector(stopPreview:);
    self.modePanel.agentPicker.target = self;
    self.modePanel.agentPicker.action = @selector(selectAgentPresentation:);
    self.modePanel.soloPreviewItem.target = self;
    self.modePanel.soloPreviewItem.action = @selector(toggleStandalonePreview:);
    self.modePanel.agentHelpButton.target = self;
    self.modePanel.agentHelpButton.action = @selector(renderStatus);
    self.modePanel.agentSwitch.target = self;
    self.modePanel.agentSwitch.action = @selector(toggleAgent:);
    self.modePanel.enrollItem.target = self;
    self.modePanel.enrollItem.action = @selector(enroll:);
    self.modePanel.quitItem.target = NSApp;
    self.modePanel.quitItem.action = @selector(terminate:);
}

- (void)togglePanel:(id)sender {
    if (self.popover.isShown) {
        [self.popover performClose:sender];
        return;
    }
    NSStatusBarButton *button = self.statusItem.button;
    [NSApp activate];
    [self.popover showRelativeToRect:button.bounds ofView:button preferredEdge:NSRectEdgeMinY];
}

- (void)popoverDidShow:(NSNotification *)notification {
    (void)notification;
    [self.modePanel beginKeyboardNavigation];
    if (self.controlReady) [self.link refresh];
}

- (void)popoverWillClose:(NSNotification *)notification {
    (void)notification;
    [self.modePanel endKeyboardNavigation];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    (void)app;
    (void)visible;
    if (!self.popover.isShown) [self togglePanel:nil];
    return NO;
}

- (void)selectPanelMode:(NSSegmentedControl *)sender {
    [self selectMode:sender.selectedSegment == 0 ? displayMode : controlMode];
}

- (void)setWakeTarget:(NSDictionary *)target {
    self.verifiedTarget = target;
    if (target) [NSUserDefaults.standardUserDefaults setObject:target forKey:wakeKey];
    else [NSUserDefaults.standardUserDefaults removeObjectForKey:wakeKey];
}

- (void)enroll:(id)sender {
    (void)sender;
    if (!self.canReadDevice || self.waking || self.confirmingWake) return;
    NSArray<NSString *> *candidates = connectedIPads();
    if (candidates.count != 1) {
        [self.popover performClose:nil];
        [self showMessage:L(@"setup.connect")
                   detail:L(@"setup.onlyOne")];
        return;
    }
    if (![self.identifier isEqual:candidates.firstObject]) {
        [self.preview stop];
        [self.link reset];
        [self cancelReceiverLaunch];
        [self.displaySender reset];
        self.automation = [[ODAutomation alloc] init];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:wirelessDeviceKey];
        self.wireless = NO;
        self.handoffUntil = 0;
        self.fellBack = NO;
        [self setWakeTarget:nil];
        self.wakeNeedsRevalidation = NO;
        self.wakeStatus = nil;
    }
    self.identifier = candidates.firstObject;
    [NSUserDefaults.standardUserDefaults setObject:self.identifier forKey:deviceIDKey];
    self.gate = Checking;
    [self probe];
}

- (NSAlert *)alertWithMessage:(NSString *)message detail:(NSString *)detail {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = message;
    alert.informativeText = detail;
    [NSApp activate];
    return alert;
}

- (void)showMessage:(NSString *)message detail:(NSString *)detail {
    NSAlert *alert = [self alertWithMessage:message detail:detail];
    [alert addButtonWithTitle:L(@"action.ok")];
    [alert runModal];
}

- (void)dismissDisplayPrompt:(id)sender {
    (void)sender;
    [self.displayPrompt orderOut:nil];
}

- (void)setDisplayReminderSuppressed:(BOOL)suppressed {
    [NSUserDefaults.standardUserDefaults setBool:suppressed forKey:suppressDisplayPromptKey];
    if (suppressed) [self dismissDisplayPrompt:nil];
    [self updatePanelForDisplayMode:[self.mode isEqualToString:displayMode]];
}

- (void)saveDisplayPromptPreference:(NSButton *)sender {
    [self setDisplayReminderSuppressed:sender.state == NSControlStateValueOn];
}

- (BOOL)receiverAutoOpenEnabled {
    return [self.identifier isEqualToString:
            [NSUserDefaults.standardUserDefaults stringForKey:autoReceiverDeviceKey]];
}

- (void)setReceiverAutoOpen:(BOOL)enabled {
    if (!self.canReadDevice || !self.identifier.length || self.waking || self.confirmingWake) return;
    [self cancelReceiverLaunch];
    NSUserDefaults *preferences = NSUserDefaults.standardUserDefaults;
    if (enabled) {
        [preferences setObject:self.identifier forKey:autoReceiverDeviceKey];
        [self dismissDisplayPrompt:nil];
    } else {
        [preferences removeObjectForKey:autoReceiverDeviceKey];
    }
    [self updatePanelForDisplayMode:[self.mode isEqualToString:displayMode]];
    self.gate = Checking;
    [self probe];
}

- (void)showDisplayPrompt {
    if ([NSUserDefaults.standardUserDefaults boolForKey:suppressDisplayPromptKey]) return;

    [self.popover performClose:nil];
    if (!self.displayPrompt) {
        self.displayPrompt = [[DisplayReminder alloc] init];
        self.displayPrompt.suppressionButton.target = self;
        self.displayPrompt.suppressionButton.action = @selector(saveDisplayPromptPreference:);
    }
    self.displayPrompt.suppressionButton.state = NSControlStateValueOff;
    [NSApp activate];
    [self.displayPrompt center];
    [self.displayPrompt makeKeyAndOrderFront:nil];
}

- (void)configureWake:(id)sender {
    (void)sender;
    if (self.waking || self.confirmingWake || !self.identifier.length) return;
    if (self.verifiedTarget) {
        [self setWakeTarget:nil];
        self.wakeNeedsRevalidation = NO;
        self.wakeStatus = nil;
        [self applyMode];
        return;
    }

    [self.popover performClose:nil];
    self.confirmingWake = YES;
    self.waking = YES;
    self.wakeStatus = nil;
    NSString *identifier = self.identifier;
    dispatch_async(self.probeQueue, ^{
        NSDictionary *target = USBWakeTarget(identifier);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.waking = NO;
            if (target && [self confirmWakeTest:target]) {
                [self cycleTarget:target testing:YES];
                return;
            }
            self.confirmingWake = NO;
            if (!target) {
                [self showMessage:L(@"wake.noPort")
                           detail:L(@"wake.checkHub")];
            }
            [self probe];
        });
    });
    [self applyMode];
}

- (BOOL)confirmWakeTest:(NSDictionary *)target {
    NSArray *routes = target[@"routes"];
    NSString *port = [NSString stringWithFormat:L(@"wake.port"), routes[0], routes[1], target[@"port"]];
    NSString *detail = [NSString stringWithFormat:L(@"wake.instructions"), port];
    NSAlert *alert = [self alertWithMessage:L(@"wake.testTitle") detail:detail];
    [alert addButtonWithTitle:L(@"wake.test")];
    [alert addButtonWithTitle:L(@"action.cancel")];
    return [alert runModal] == NSAlertFirstButtonReturn;
}

- (void)cycleTarget:(NSDictionary *)target testing:(BOOL)testing {
    self.waking = YES;
    NSString *identifier = self.identifier;
    dispatch_async(self.probeQueue, ^{
        BOOL restored = USBWakeCycle(identifier, target, ^BOOL{
            return gateState(identifier) == Locked &&
                [target[@"location"] isEqual:USBDeviceLocation(identifier)];
        });
        dispatch_async(dispatch_get_main_queue(), ^{
            self.waking = NO;
            self.ignoreWakeDetachUntil = NSProcessInfo.processInfo.systemUptime + 8;
            if (restored) {
                os_log(OS_LOG_DEFAULT, "USB wake cycle verified: %{public}@", USBWakeTargetDescription(target));
                self.wakeStatus = LKey(@"wake.powerRestored");
                if (testing) {
                    NSAlert *alert = [self alertWithMessage:L(@"wake.lit")
                                                    detail:L(@"wake.confirm")];
                    [alert addButtonWithTitle:L(@"wake.yes")];
                    [alert addButtonWithTitle:L(@"wake.no")];
                    if ([alert runModal] == NSAlertFirstButtonReturn) {
                        [self setWakeTarget:target];
                        self.wakeNeedsRevalidation = NO;
                    }
                }
            } else {
                [self setWakeTarget:nil];
                self.wakeNeedsRevalidation = YES;
                self.wakeStatus = LKey(@"wake.manual");
                if (testing) {
                    [self showMessage:L(@"wake.failed")
                               detail:L(@"wake.failedHint")];
                }
            }
            self.confirmingWake = NO;
            [self probe];
        });
    });
    [self applyMode];
}

- (void)selectMode:(NSString *)mode {
    if (self.waking || self.confirmingWake) return;
    [self cancelReceiverLaunch];
    self.handoffUntil = 0;
    BOOL wasDeferred = self.automation.deferred;
    [self.automation manualSelection];
    self.fellBack = NO;
    BOOL wantsDisplay = [mode isEqualToString:displayMode];
    if (wantsDisplay && [self receiverAutoOpenEnabled]) {
        self.receiverLaunchRequested = YES;
        self.gate = Checking;
        [self dismissDisplayPrompt:nil];
    }
    self.wakeRequested = self.verifiedTarget != nil;
    self.wakeStatus = nil;
    if (wasDeferred || ![self.mode isEqualToString:mode]) {
        [NSUserDefaults.standardUserDefaults setObject:mode forKey:modeKey];
        self.mode = mode;
        self.gate = Checking;
        [self applyMode];
        if (wantsDisplay && !self.receiverLaunchRequested) [self showDisplayPrompt];
        else [self dismissDisplayPrompt:nil];
    }
    [self probe];
}

- (BOOL)routePresent {
    NSNumber *port = USBDeviceLocation(self.identifier);
    return self.wireless ? wirelessAllowed(self.identifier) && !port : port != nil;
}

- (void)changeWireless:(BOOL)enabled {
    NSString *identifier = self.identifier;
    if (!identifier.length || self.savingWireless || enabled == wirelessAllowed(identifier)) return;
    if (!enabled) {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:wirelessDeviceKey];
        if (self.wireless || self.handoffUntil) {
            [self cancelReceiverLaunch];
            [self.displaySender stop];
            [self.preview stop];
            self.handoffUntil = 0;
            self.wireless = NO;
            self.gate = Checking;
        }
        [self applyMode];
        [self probe];
        return;
    }

    NSAlert *alert = [self alertWithMessage:L(@"wifi.confirm") detail:L(@"wifi.privacy")];
    [alert addButtonWithTitle:L(@"wifi.allow")];
    [alert addButtonWithTitle:L(@"action.cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn || ![identifier isEqual:self.identifier]) return;
    self.savingWireless = YES;
    [self.displaySender.options updateWireless:NO saving:YES];
    dispatch_async(self.probeQueue, ^{
        BOOL success = gateState(identifier) == Eligible && EnablePairedWiFi(identifier);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.savingWireless = NO;
            if ([identifier isEqual:self.identifier]) {
                if (success) [NSUserDefaults.standardUserDefaults setObject:identifier forKey:wirelessDeviceKey];
                else [self showMessage:L(@"wifi.failed") detail:L(@"setup.connect")];
            }
            [self.displaySender.options updateWireless:wirelessAllowed(self.identifier) saving:NO];
            [self probe];
        });
    });
}

- (void)observeAttachment:(BOOL)connected {
    if (!connected && NSProcessInfo.processInfo.systemUptime < self.ignoreWakeDetachUntil) return;
    NSString *action = [self.automation observeUSB:connected];
    if (!connected) {
        self.fellBack = NO;
        [self cancelReceiverLaunch];
        return;
    }
    if (!action) return;
    if (self.automation.deferred) {
        [self cancelReceiverLaunch];
        [self dismissDisplayPrompt:nil];
        return;
    }
    if ([action isEqualToString:displayMode] || [action isEqualToString:controlMode]) {
        self.mode = action;
        [NSUserDefaults.standardUserDefaults setObject:action forKey:modeKey];
        [self cancelReceiverLaunch];
        if ([action isEqualToString:displayMode] && [self receiverAutoOpenEnabled] && !self.displaySender.isPaused) {
            self.receiverLaunchRequested = YES;
        }
    }
}

- (void)probe {
    if (self.checking) return;
    if (!self.canReadDevice || !self.identifier.length || self.waking || self.confirmingWake) {
        [self applyMode];
        return;
    }
    self.checking = YES;
    NSString *identifier = self.identifier;
    NSString *mode = self.mode;
    BOOL allowed = wirelessAllowed(identifier);
    BOOL wasWireless = self.wireless;
    BOOL canSwitch = allowed && NSProcessInfo.processInfo.systemUptime >= self.ignoreWakeDetachUntil;
    BOOL verifySource = self.preview.active;
    BOOL starting = verifySource && !self.preview.ready;
    NSNumber *port = self.previewPort;
    BOOL verifyReceiver = [mode isEqualToString:displayMode] && [self receiverAutoOpenEnabled];
    dispatch_async(self.probeQueue, ^{
        NSString *previewName = nil;
        NSNumber *location = USBDeviceLocation(identifier);
        NSNumber *expected = wasWireless ? location : port;
        GateState state = checkDevice(identifier, verifySource ? &previewName : NULL, expected, starting || wasWireless);
        BOOL wireless = NO;
        if (canSwitch && !location) {
            NSNumber *locked = OpenDisplayReceiverPasscodeRequired(identifier, YES);
            if (locked) {
                state = locked.boolValue ? Locked : Eligible;
                wireless = YES;
                previewName = identifier;
            }
        } else if (state == Unavailable && verifyReceiver) {
            NSNumber *locked = OpenDisplayReceiverPasscodeRequired(identifier, NO);
            if (locked) state = locked.boolValue ? Locked : Eligible;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.checking = NO;
            if (![self.identifier isEqual:identifier] || ![self.mode isEqualToString:mode] ||
                verifySource != self.preview.active || (verifySource && port != self.previewPort) ||
                allowed != wirelessAllowed(identifier) || self.waking || self.confirmingWake ||
                ![(location ?: @0) isEqual:(USBDeviceLocation(identifier) ?: @0)] ||
                (verifyReceiver && ![self receiverAutoOpenEnabled])) {
                [self probe];
                return;
            }
            // The USB and Network records need not overlap. Hold one logical
            // attachment through the gap, but never bridge a confirmed lock.
            NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
            BOOL gap = (!location && !wireless) || (location && state == Unavailable && (wasWireless || self.handoffUntil));
            if (canSwitch && gap && (self.gate == Eligible || self.handoffUntil)) {
                if (!self.handoffUntil) self.handoffUntil = now + 8;
                if (now < self.handoffUntil) {
                    self.gate = Checking;
                    [self.displaySender suspendForHandoff];
                    [self.preview useWireless:wasWireless ready:NO];
                    [self applyMode];
                    return;
                }
            }
            self.handoffUntil = 0;
            self.gate = state;
            if (wireless != wasWireless) {
                BOOL launch = self.receiverLaunching || self.receiverLaunchRequested;
                [self cancelReceiverLaunch];
                self.receiverLaunchRequested = launch && [self receiverAutoOpenEnabled];
                self.wireless = wireless;
                self.previewPort = verifySource ? location : nil;
            } else if (verifySource && state == Eligible) {
                [self.preview validate:[self previewSourceForName:previewName]];
            }
            [self observeAttachment:location != nil || wireless];
            if (state == Eligible) self.wakeStatus = nil;
            NSDictionary *target = self.verifiedTarget;
            if (target && location && ![target[@"location"] isEqual:location]) {
                [self setWakeTarget:nil];
                self.wakeNeedsRevalidation = YES;
                self.wakeStatus = LKey(@"wake.changed");
                os_log(OS_LOG_DEFAULT, "USB wake disabled after a different physical port was detected");
                target = nil;
            }
            BOOL shouldWake = self.wakeRequested && location && target && self.gate == Locked;
            self.wakeRequested = NO;
            if (shouldWake) [self cycleTarget:target testing:NO];
            else [self applyMode];
        });
    });
}

- (BOOL)applyControl:(BOOL)enabled {
    id previous = controlPreference();
    if (!self.managingControl) {
        self.originalControlPreference = previous;
        self.managingControl = YES;
    }
    BOOL disabled = [previous isEqual:@YES];
    if (disabled == !enabled) return YES;
    NSNumber *updated = @(!enabled);
    if (!writeControlPreference(updated)) return NO;
    self.writtenControlPreference = updated;
    return YES;
}

- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    (void)sender;
    if (self.waking || self.confirmingWake) return NSTerminateCancel;
    [self.preview stop];
    self.terminateAfterPreview = self.preview.stopping;
    return self.terminateAfterPreview ? NSTerminateLater : NSTerminateNow;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self cancelReceiverLaunch];
    [self.displaySender.shortcut stop];
    self.displaySender.onChange = nil;
    self.displaySender.onRetry = nil;
    [self.displaySender stop];
    [self releaseControlPreference];
}

- (void)releaseControlPreference {
    if (self.writtenControlPreference && [controlPreference() isEqual:self.writtenControlPreference]) {
        if (!writeControlPreference(self.originalControlPreference)) return;
    }
    self.managingControl = NO;
    self.writtenControlPreference = nil;
}

- (void)showStatus:(NSString *)message detail:(NSString *)detail symbol:(NSString *)symbol {
    [self showStatus:message detail:detail symbol:symbol action:PanelActionNone];
}

// A nil key delegates to the live sender, whose text can include stream dimensions.
- (void)showStatus:(NSString *)message detail:(NSString *)detail symbol:(NSString *)symbol action:(PanelAction)action {
    self.statusKey = message;
    self.detailKey = detail;
    self.statusSymbol = symbol;
    self.statusAction = action;
    [self renderStatus];
}

- (void)renderStatus {
    NSString *message = self.statusKey ? L(self.statusKey) : self.displaySender.statusTitle;
    NSString *detail = self.detailKey ? L(self.detailKey) : self.displaySender.statusDetail;
    NSString *symbol = self.statusSymbol;
    PanelAction action = self.statusAction;
    BOOL wantsDisplay = [self.mode isEqualToString:displayMode];
    BOOL attention = [symbol isEqualToString:@"exclamationmark.circle"] || action == PanelActionEnroll ||
        action == PanelActionDevice || self.displaySender.isRecovering;
    NSString *mode = wantsDisplay && self.displaySender.isMirroring ? L(@"mode.mirror") : modeDescription(wantsDisplay);
    NSString *description = attention ? [NSString stringWithFormat:L(@"panel.attention"), mode] : mode;
    NSString *agent = self.preview.agentStatus;
    if (self.preview.active) {
        description = [NSString stringWithFormat:@"%@ · %@", mode, self.preview.label];
        if (self.preview.wantsAgent) {
            NSString *presentation = self.preview.wantsWindow ? L(@"preview.foreground") : L(@"preview.background");
            agent = [NSString stringWithFormat:@"%@ · %@", agent.length ? agent : L(@"preview.starting"), presentation];
            description = [description stringByAppendingFormat:@" · Agent %@", agent];
        } else {
            description = [description stringByAppendingFormat:@" · %@", L(@"preview.soloStatus")];
        }
    }
    NSStatusBarButton *button = self.statusItem.button;
    if (![button.image.accessibilityDescription isEqualToString:description]) {
        button.image = modeIcon(wantsDisplay, attention, self.preview.active, self.preview.agentEnabled);
        button.image.accessibilityDescription = description;
        [button setAccessibilityLabel:[NSString stringWithFormat:L(@"app.status"), self.modePanel.title, description]];
    }
    BOOL control = !wantsDisplay && !self.automation.deferred;
    ControlConnection link = self.controlReady && self.gate == Eligible ? self.link.state : ControlConnectionUnknown;
    [self.displaySender panelStatus:message detail:detail device:self.deviceStatus ?: L(@"device.reading")
                              link:link preview:control ? self.preview.label : nil agent:agent.length ? agent : nil];
    BOOL compact = [self.detailKey isEqual:LKey(@"control.verify")] || [self.detailKey isEqual:LKey(@"control.choose")] ||
                   (!self.statusKey && !self.detailKey && self.displaySender.isStreaming);
    [self.modePanel updateConnection:message detail:detail symbol:symbol action:action compact:compact];
    [self.modePanel updatePreview:self.preview.label visible:self.controlReady enabled:!self.preview.stopping
                          window:self.preview.wantsWindow agent:self.preview.wantsAgent status:self.preview.agentStatus];
    NSSize size = self.modePanel.view.fittingSize;
    if (!NSEqualSizes(self.popover.contentSize, size)) self.popover.contentSize = size;
    self.statusItem.button.toolTip = [NSString stringWithFormat:L(@"app.status"), self.modePanel.title, self.preview.active ? description : message];
    if (![message isEqualToString:self.lastStatus]) {
        os_log(OS_LOG_DEFAULT, "mode=%{public}@, device=%{public}s, status=%{public}@", self.mode,
               describeState(self.gate, self.wireless), message);
        self.lastStatus = message;
    }
}

- (void)showDevice:(NSString *)status symbol:(NSString *)symbol connected:(BOOL)connected {
    self.deviceStatus = status;
    [self.modePanel updateDevice:status symbol:symbol connected:connected];
}

- (void)updatePanelForDisplayMode:(BOOL)wantsDisplay {
    BOOL busy = self.waking || self.confirmingWake;
    BOOL registered = self.identifier.length > 0;
    [self.displaySender.options updateWireless:wirelessAllowed(self.identifier) saving:self.savingWireless];
    NSString *label = wantsDisplay && self.displaySender.isMirroring ? L(@"mode.mirror") : L(@"mode.extend");
    if (![[self.modePanel.modePicker labelForSegment:0] isEqualToString:label]) {
        [self.modePanel.modePicker setLabel:label forSegment:0];
    }
    self.modePanel.modePicker.selectedSegment = wantsDisplay ? 0 : 1;
    self.modePanel.modePicker.enabled = self.canReadDevice && registered && !busy;
    self.modePanel.enrollItem.enabled = self.canReadDevice && !busy;
    self.modePanel.quitItem.enabled = !busy;
    NSString *wakeStatus = busy ? L(@"wake.verifying") : self.verifiedTarget ? L(@"wake.enabled") :
        self.wakeNeedsRevalidation ? L(@"wake.verifyAgain") : L(@"wake.off");
    [self.displaySender.options updateWithRegistered:registered canEnroll:self.canReadDevice && !busy
                                               wake:self.verifiedTarget != nil status:wakeStatus
                                           autoOpen:[self receiverAutoOpenEnabled]
                                          reminders:![NSUserDefaults.standardUserDefaults boolForKey:suppressDisplayPromptKey]];

    if (!self.canReadDevice) {
        [self showDevice:L(@"device.unreadable") symbol:@"exclamationmark.circle" connected:NO];
    } else if (!registered) {
        [self showDevice:L(@"device.unregistered") symbol:@"ipad" connected:NO];
    } else {
        switch (self.gate) {
            case Checking:
                [self showDevice:L(@"device.reading") symbol:@"hourglass" connected:NO];
                break;
            case USBMissing:
                [self showDevice:L(@"device.missing") symbol:@"cable.connector" connected:NO];
                break;
            case Locked:
                [self showDevice:self.wireless ? L(@"wifi.locked") : L(@"device.locked") symbol:@"lock" connected:NO];
                break;
            case Unavailable:
                [self showDevice:L(@"device.unknown") symbol:@"exclamationmark.circle" connected:NO];
                break;
            case Eligible:
                [self showDevice:self.wireless ? L(@"wifi.unlocked") : L(@"device.unlocked") symbol:self.wireless ? @"wifi" : @"cable.connector" connected:YES];
                break;
        }
    }
}

- (void)runPanelAction:(id)sender {
    switch (self.modePanel.currentAction) {
        case PanelActionNone: return;
        case PanelActionEnroll:
            [self enroll:sender];
            return;
        case PanelActionPermissions:
        case PanelActionChooseSource:
        case PanelActionDevice:
            [self showDisplaySettings:sender];
            return;
        case PanelActionRelink:
        case PanelActionCheckLink: {
            [self.popover performClose:sender];
            NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.Displays-Settings.extension"];
            if (![NSWorkspace.sharedWorkspace openURL:url]) {
                [self showMessage:L(@"control.open") detail:L(@"control.choose")];
            } else if (self.controlReady && self.link.state != ControlConnectionConnected) {
                [self.link guideRelink];
            }
            return;
        }
        case PanelActionRetry:
            if (![self.mode isEqual:displayMode] || self.gate != Eligible || self.waking || self.confirmingWake) return;
            [self cancelReceiverLaunch];
            self.receiverLaunchRequested = [self receiverAutoOpenEnabled];
            [self.displaySender retry];
            return;
    }
}

- (void)showDisplaySettings:(id)sender {
    USBDeviceOptions *options = self.displaySender.options;
    if (sender == self.modePanel.detailsButton) [options showConnection];
    else if (sender == self.modePanel.contextButton && self.modePanel.currentAction == PanelActionPermissions) [options showPermissions];
    else if (sender == self.modePanel.contextButton && self.modePanel.currentAction == PanelActionDevice) [options showDevice];
    else if (sender == self.modePanel.displayButton) [options showGeneral];
    else [options showDisplays];
    [self.popover performClose:sender];
    if (!self.displaySettings) {
        self.displaySettings = [[ODSettingsController alloc] initWithSender:self.displaySender];
    }
    [NSApp activate];
    [self.displaySettings showWindow:nil];
}

- (void)cancelReceiverLaunch {
    self.receiverGeneration++;
    self.receiverLaunchRequested = NO;
    self.receiverLaunching = NO;
    self.receiverError = nil;
    self.receiverConnectionDeadline = 0;
    [self.receiverTask cancel];
    self.receiverTask = nil;
}

- (void)receiverLaunchFailed:(NSString *)detail {
    self.receiverLaunchRequested = NO;
    self.receiverLaunching = NO;
    self.receiverConnectionDeadline = 0;
    self.receiverError = detail;
    [self showDisplayPrompt];
}

- (void)launchReceiver {
    self.receiverLaunchRequested = NO;
    NSString *identifier = self.identifier;
    if (self.gate != Eligible || ![self routePresent] || ![self receiverAutoOpenEnabled]) {
        [self receiverLaunchFailed:LKey(@"receiver.pair")];
        return;
    }
    self.receiverLaunching = YES;
    NSUInteger generation = ++self.receiverGeneration;
    self.receiverTask = [USBReceiverLauncher new];
    __weak IPadUSBMode *weakSelf = self;
    [self.receiverTask launch:identifier wireless:self.wireless completion:^(BOOL success) {
        IPadUSBMode *controller = weakSelf;
        if (!controller || controller.receiverGeneration != generation) return;
        controller.receiverTask = nil;
        controller.receiverLaunching = NO;
        if (success) {
            controller.receiverConnectionDeadline = NSProcessInfo.processInfo.systemUptime + 20;
        } else {
            [controller receiverLaunchFailed:LKey(@"receiver.install")];
        }
        [controller applyMode];
    }];
}

- (void)suspendPreview:(NSNotification *)notification {
    (void)notification;
    [self.preview stop];
    [self.link reset];
    if (self.controlReady) [self showControlStatus];
}

- (void)stopPreview:(id)sender {
    (void)sender;
    [self.preview stop];
}

- (void)toggleAgent:(NSSwitch *)sender {
    if (self.controlReady) [self.preview setAgentAccess:sender.state == NSControlStateValueOn];
}

- (void)selectAgentPresentation:(NSSegmentedControl *)sender {
    if (self.controlReady && sender.selectedSegment >= 0) [self.preview setAgentForeground:sender.selectedSegment == 0];
}

- (void)toggleStandalonePreview:(id)sender {
    (void)sender;
    if (self.controlReady) [self.preview toggleStandalonePreview];
}

- (void)resolvePreviewInput:(void (^)(NSString *))reply {
    NSString *identifier = self.identifier;
    if (!self.controlReady || !self.preview.ready || self.gate != Eligible || ![self routePresent]) {
        reply(nil);
        return;
    }
    [self verifyPreview:^(NSString *name) {
        reply(name && [self.identifier isEqual:identifier] ? identifier : nil);
    }];
}

// USB probes only return a name for a single, trusted, unlocked device on
// the expected port. The frame service then binds to its pairing identity.
- (NSString *)previewSourceForName:(NSString *)name {
    if (!name.length) return nil;
    return self.preview.usesDeviceFrames ? self.identifier : name;
}

- (void)verifyPreview:(void (^)(NSString *))reply {
    if (!self.controlReady || !self.preview.active || self.gate != Eligible) { reply(nil); return; }
    NSString *identifier = self.identifier;
    if (self.wireless) {
        // The network helper authenticates the device and checks lock state
        // on both sides of each frame, and again before input.
        reply([self routePresent] && ![controlPreference() boolValue] ? identifier : nil);
        return;
    }
    NSNumber *port = self.previewPort;
    BOOL starting = !self.preview.ready;
    dispatch_async(self.probeQueue, ^{
        NSString *name = nil;
        GateState state = checkDevice(identifier, &name, port, starting);
        dispatch_async(dispatch_get_main_queue(), ^{
            BOOL valid = self.controlReady && !self.wireless && self.gate == Eligible && self.preview.active && [self.identifier isEqual:identifier] &&
                         state == Eligible && [port isEqual:self.previewPort] &&
                         [port isEqual:USBDeviceLocation(identifier)] && ![controlPreference() boolValue];
            reply(valid ? [self previewSourceForName:name] : nil);
        });
    });
}

- (void)showControlStatus {
    NSString *title = LKey(@"control.enabled");
    NSString *detail = LKey(@"control.managed");
    NSString *symbol = @"cursorarrow";
    PanelAction action = PanelActionRelink;
    if (self.link.state == ControlConnectionConnected) {
        title = LKey(@"control.linked");
        detail = LKey(@"control.verify");
        symbol = @"checkmark.circle.fill";
        action = PanelActionCheckLink;
    } else if (self.link.state == ControlConnectionDisconnected) {
        title = LKey(@"control.unlinked");
        detail = LKey(@"control.choose");
        symbol = @"exclamationmark.circle";
    }
    [self showStatus:title detail:self.fellBack ? LKey(@"control.fallback") : detail symbol:symbol action:action];
}

- (void)applyMode {
    if (self.terminateAfterPreview) return;
    BOOL wantsDisplay = [self.mode isEqualToString:displayMode];
    if (self.handoffUntil && self.gate == Checking) {
        [self updatePanelForDisplayMode:wantsDisplay];
        [self showStatus:LKey(@"wifi.switching") detail:@"" symbol:@"hourglass"];
        return;
    }
    BOOL eligible = self.canReadDevice && self.identifier.length && !self.waking && !self.confirmingWake &&
                    self.gate == Eligible && [self routePresent];
    BOOL temporarilyUnknown = !wantsDisplay && !self.automation.deferred && !self.waking && !self.confirmingWake &&
                               self.gate == Unavailable && self.identifier.length && USBDeviceLocation(self.identifier);
    BOOL keepLink = [self.link holdExistingLink:self.controlReady temporarilyUnknown:temporarilyUnknown];
    if (wantsDisplay || !eligible || self.automation.deferred) {
        [self.preview stop];
        if (!keepLink && (self.controlReady || self.preservingLink)) [self.link reset];
        self.controlReady = NO;
    }
    self.preservingLink = keepLink;
    [self updatePanelForDisplayMode:wantsDisplay];
    if (self.preview.stopping && wantsDisplay) {
        [self showStatus:LKey(@"preview.stopping") detail:@"" symbol:@"hourglass"];
        return;
    }
    if (!self.canReadDevice || !self.identifier.length) [self.displaySender stop];
    if (!self.canReadDevice) {
        [self showStatus:LKey(@"status.unreadable") detail:LKey(@"status.unsupported") symbol:@"exclamationmark.circle"];
        return;
    }
    if (!self.identifier.length) {
        [self showStatus:LKey(@"status.enroll") detail:LKey(@"status.enrollHint") symbol:@"ipad" action:PanelActionEnroll];
        return;
    }
    if (self.automation.deferred) {
        [self.displaySender stop];
        [self releaseControlPreference];
        self.modePanel.modePicker.selectedSegment = -1;
        [self showStatus:LKey(@"status.choose") detail:LKey(@"status.manual") symbol:@"hand.tap"];
        return;
    }
    if (!eligible && self.receiverLaunching && self.gate != Checking) [self cancelReceiverLaunch];
    // Stop our own capture before allowing Universal Control to reconnect.
    if (!wantsDisplay || (!eligible && self.gate != Checking)) [self.automation resetRecovery];
    if (!wantsDisplay) [self.displaySender reset];
    else if (!eligible && self.gate != Checking) [self.displaySender stop];
    BOOL preferenceApplied = keepLink || (self.gate == Checking && !self.managingControl) ||
                             [self applyControl:eligible && !wantsDisplay];
    if (!preferenceApplied) {
        self.controlReady = NO;
        [self.preview stop];
        [self.link reset];
        [self.displaySender stop];
        [self showStatus:LKey(@"control.failed") detail:LKey(@"control.check") symbol:@"exclamationmark.circle" action:PanelActionCheckLink];
    } else if (self.confirmingWake) {
        [self showStatus:LKey(@"wake.checking") detail:LKey(@"wake.stay") symbol:@"hourglass"];
    } else if (self.waking) {
        [self showStatus:LKey(@"wake.waking") detail:LKey(@"wake.unlock") symbol:@"hourglass"];
    } else if (!eligible) {
        if (self.gate == Checking) {
            [self showStatus:LKey(@"panel.checking") detail:@"" symbol:@"hourglass"];
        } else if (!self.wireless && !USBDeviceLocation(self.identifier)) {
            [self showStatus:LKey(@"status.connect") detail:wirelessAllowed(self.identifier) ? LKey(@"wifi.wait") : LKey(@"status.cable") symbol:@"cable.connector"];
        } else if (self.wakeStatus) {
            [self showStatus:self.wakeStatus detail:@"" symbol:@"ipad" action:self.wakeNeedsRevalidation ? PanelActionDevice : PanelActionNone];
        } else if (self.gate == Unavailable) {
            [self showStatus:LKey(@"status.unknown") detail:LKey(@"status.trust") symbol:@"exclamationmark.circle"];
        } else {
            [self showStatus:LKey(@"status.unlock") detail:LKey(@"status.unlockHint") symbol:@"lock"];
        }
    } else if (!wantsDisplay) {
        BOOL initial = !self.controlReady;
        self.controlReady = YES;
        [self.preview useWireless:self.wireless ready:YES];
        [self showControlStatus];
        if (initial || self.popover.isShown || self.link.guiding || self.displaySettings.window.isVisible) {
            [self.link refresh];
        }
    } else {
        [self.displaySender useWireless:self.wireless];
        [self.displaySender ensureDevice:self.identifier];
        switch ([self.automation evaluate:self.displaySender]) {
            case RecoveryActionRetry:
                [self cancelReceiverLaunch];
                self.receiverLaunchRequested = [self receiverAutoOpenEnabled];
                [self.displaySender automaticRetry];
                [self.displaySender ensureDevice:self.identifier];
                break;
            case RecoveryActionControl:
                [self cancelReceiverLaunch];
                [self dismissDisplayPrompt:nil];
                self.fellBack = YES;
                self.mode = controlMode;
                [NSUserDefaults.standardUserDefaults setObject:controlMode forKey:modeKey];
                [self applyMode];
                return;
            case RecoveryActionStopped:
                [self cancelReceiverLaunch];
                [self.displaySender endRetries];
                break;
            case RecoveryActionNone: break;
        }
        [self showDisplayStatus];
    }
}

- (void)showDisplayStatus {
    USBDisplaySender *sender = self.displaySender;
    if (sender.isStreaming || sender.needsAttention || sender.isMirroring) {
        [self dismissDisplayPrompt:nil];
        if (sender.isStreaming && (self.receiverLaunchRequested || self.receiverLaunching ||
                                   self.receiverConnectionDeadline || self.receiverError)) {
            [self cancelReceiverLaunch];
        }
    }
    if (!sender.isWaiting) {
        PanelAction action = PanelActionNone;
        if (sender.needsCapturePermission) action = PanelActionPermissions;
        else if (sender.needsMirrorSource) action = PanelActionChooseSource;
        else if (sender.needsAttention || sender.isRecovering) action = PanelActionRetry;
        NSString *symbol = sender.needsAttention ? @"exclamationmark.circle" :
            sender.isStreaming ? @"checkmark.circle.fill" : @"hourglass";
        [self showStatus:nil detail:nil symbol:symbol action:action];
        return;
    }
    if (self.receiverLaunchRequested) [self launchReceiver];
    if (self.receiverConnectionDeadline && NSProcessInfo.processInfo.systemUptime >= self.receiverConnectionDeadline) {
        [self receiverLaunchFailed:LKey(@"receiver.check")];
    }
    if (self.receiverLaunching) {
        [self showStatus:LKey(@"receiver.launching") detail:@"" symbol:@"hourglass"];
    } else if (self.receiverConnectionDeadline) {
        [self showStatus:LKey(@"receiver.waiting") detail:LKey(@"status.keepUnlocked") symbol:@"hourglass"];
    } else {
        [self showStatus:nil detail:self.receiverError
                  symbol:self.receiverError ? @"exclamationmark.circle" : @"display" action:PanelActionRetry];
    }
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc >= 2 && strcmp(argv[1], "--agent") == 0) return [PreviewAgentCLI run];
        BOOL canReadDevice = loadMobileDevice();
        NSUserDefaults *configuration = NSUserDefaults.standardUserDefaults;
        NSString *identifier = [configuration stringForKey:deviceIDKey];
        if (argc == 2 && strcmp(argv[1], "--status") == 0) {
            printf("mode=%s\n", ([configuration stringForKey:modeKey] ?: controlMode).UTF8String);
            BOOL wired = identifier.length && USBDeviceLocation(identifier);
            BOOL allowed = wirelessAllowed(identifier);
            NSNumber *locked = !wired && allowed && canReadDevice ? OpenDisplayReceiverPasscodeRequired(identifier, YES) : nil;
            printf("transport=%s wifiAuto=%s\n", wired ? "usb" : locked ? "wifi" : "none", allowed ? "on" : "off");
            if (locked) puts(describeState(locked.boolValue ? Locked : Eligible, YES));
            else puts(identifier.length && canReadDevice ? describeState(gateState(identifier), NO) : "iPad lock state unavailable");
            puts([configuration dictionaryForKey:wakeKey] ? "USB wake enabled" : "USB wake disabled");
            return 0;
        }
        if (argc == 2 && strcmp(argv[1], "--usb-wake-check") == 0) {
            NSDictionary *target = canReadDevice && identifier.length ? USBWakeTarget(identifier) : nil;
            puts(target ? USBWakeTargetDescription(target).UTF8String : "No matching iPad port");
            return target ? 0 : 1;
        }
        if (argc != 1) return 2;

        NSApplication *application = NSApplication.sharedApplication;
        [application setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) IPadUSBMode *controller = [[IPadUSBMode alloc] init];
        controller.identifier = identifier;
        controller.canReadDevice = canReadDevice;
        controller.mode = [configuration stringForKey:modeKey] ?: controlMode;
        application.delegate = controller;
        [application run];
        return 0;
    }
}
