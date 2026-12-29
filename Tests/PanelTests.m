#import <AppKit/AppKit.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import "IPadSender-Swift.h"
#import "../Sources/ModePanel.h"
#import "../Sources/Localization.h"

@interface ModePanel (ConnectionLayoutTests)
@property (nonatomic, readonly) NSImageView *connectionIcon;
@property (nonatomic, readonly) NSTextField *connectionTitle;
@property (nonatomic, readonly) NSTextField *connectionDetail;
@end

static void snapshot(NSView *view, NSString *name) {
    [view layoutSubtreeIfNeeded];
    NSString *code = [NSUserDefaults.standardUserDefaults stringForKey:@"AppLanguage"];
    if (code && ![code isEqual:@"zh-Hant"]) {
        name = [NSString stringWithFormat:@"%@-%@.png", name.stringByDeletingPathExtension, code];
    }
    NSBitmapImageRep *rep = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:rep];
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(NULL, rep.pixelsWide, rep.pixelsHigh, 8, 0, space,
                                                 (CGBitmapInfo)kCGImageAlphaNoneSkipLast);
    CGColorSpaceRelease(space);
    NSCAssert(context && rep.CGImage, @"Cannot create bitmap context");
    CGRect rect = CGRectMake(0, 0, rep.pixelsWide, rep.pixelsHigh);
    CGContextSetRGBFillColor(context, 0.96, 0.96, 0.96, 1);
    CGContextFillRect(context, rect);
    CGContextDrawImage(context, rect, rep.CGImage);
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    NSBitmapImageRep *output = [[NSBitmapImageRep alloc] initWithCGImage:image];
    CGImageRelease(image);
    NSData *data = [output representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    NSCAssert(data.length > 10000 && [data writeToFile:name atomically:YES], @"Cannot write panel snapshot");
}

static void checkConnectionAlignment(ModePanel *panel) {
    [panel.view layoutSubtreeIfNeeded];
    NSRect icon = [panel.connectionIcon convertRect:panel.connectionIcon.bounds toView:panel.view];
    NSRect text = [panel.connectionTitle convertRect:panel.connectionTitle.bounds toView:panel.view];
    if (!panel.connectionDetail.hidden) {
        NSRect detail = [panel.connectionDetail convertRect:panel.connectionDetail.bounds toView:panel.view];
        text = NSUnionRect(text, detail);
    }
    NSCAssert(fabs(NSMidY(icon) - NSMidY(text)) <= 1, @"Connection symbol and text must share a vertical center");
}

static void checkAgentAlignment(ModePanel *panel) {
    [panel.view layoutSubtreeIfNeeded];
    NSSwitch *toggle = panel.agentSwitch;
    NSRect rect = [toggle alignmentRectForFrame:toggle.frame];
    rect = [panel.view convertRect:rect fromView:toggle.superview];
    NSRect picker = [panel.view convertRect:panel.modePicker.bounds fromView:panel.modePicker];
    NSCAssert(fabs(NSMaxX(rect) - NSMaxX(picker)) <= 3 &&
              NSWidth(rect) <= ceil(toggle.intrinsicContentSize.width) + 1,
              @"The Agent switch should stay at the trailing edge, including when the status is hidden");
}

// Only render these views. Do not run the app delegate, probe USB or change any settings.
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
        NSApp.applicationIconImage = [[NSImage alloc] initWithContentsOfFile:@"Resources/AppIcon.icns"];
        ModePanel *panel = [[ModePanel alloc] init];
        [panel loadViewIfNeeded];
        NSCAssert([panel.title isEqualToString:@"JAiPad"], @"Menu title must be consistent across languages");
        NSCAssert([[panel.modePicker labelForSegment:0] isEqual:L(@"mode.extend")] &&
                  [[panel.modePicker labelForSegment:1] isEqual:L(@"mode.control")] &&
                  [panel.displayButton.title isEqual:L(@"panel.settings")], @"Localized mode labels");
        panel.modePicker.selectedSegment = 0;
        [panel updateDevice:L(@"device.unlocked") symbol:@"cable.connector" connected:YES];
        // Exercise a live connection transition after layout, not just a preconfigured panel.
        NSWindow *host = [NSWindow windowWithContentViewController:panel];
        [panel updateConnection:L(@"status.open") detail:L(@"status.openHint")
                        symbol:@"display" action:PanelActionRetry compact:NO];
        [host setContentSize:panel.view.fittingSize];
        checkConnectionAlignment(panel);
        [panel updateConnection:L(@"status.preparing") detail:L(@"status.keepUnlocked")
                        symbol:@"hourglass" action:PanelActionNone compact:NO];
        [host setContentSize:panel.view.fittingSize];
        checkConnectionAlignment(panel);
        [panel updateConnection:L(@"status.extended") detail:[@"1152 × 1536 · HEVC · " stringByAppendingString:L(@"quality.balanced")]
                        symbol:@"checkmark.circle.fill" action:PanelActionNone compact:YES];
        NSSize size = panel.view.fittingSize;
        [host setContentSize:size];
        checkConnectionAlignment(panel);
        printf("Compact panel %.0f × %.0f pt.\n", size.width, size.height);
        NSCAssert(size.width >= 344 && size.width <= 510 && size.height >= 125 && size.height < 193, @"Panel size");
        NSCAssert(panel.modePicker.nextKeyView == panel.contextButton && panel.contextButton.hidden &&
                  panel.contextButton.nextKeyView == panel.agentSwitch &&
                  panel.agentSwitch.nextKeyView == panel.agentHelpButton && panel.agentHelpButton.nextKeyView == panel.agentPicker &&
                  panel.agentPicker.nextKeyView == panel.displayButton &&
                  panel.displayButton.nextKeyView == panel.detailsButton &&
                  panel.detailsButton.nextKeyView == panel.moreButton, @"Keyboard order");
        NSCAssert([panel.moreButton.menu.itemArray containsObject:panel.enrollItem] &&
                  [panel.moreButton.menu.itemArray containsObject:panel.soloPreviewItem] &&
                  [panel.moreButton.menu.itemArray containsObject:panel.stopPreviewItem] &&
                  [panel.quitItem.title containsString:panel.title] &&
                  ![panel.quitItem.title containsString:@"%@"] && [panel.quitItem.keyEquivalent isEqual:@"q"], @"More menu");
        for (NSButton *item in @[panel.displayButton, panel.detailsButton, panel.agentHelpButton]) {
            NSCAssert(item.image && item.imagePosition == NSImageOnly && item.toolTip.length &&
                      item.accessibilityLabel.length && item.accessibilityHelp.length, @"Named toolbar icons");
        }
        snapshot(panel.view, @"build/panel.png");
        panel.modePicker.selectedSegment = 1;
        [panel updatePreview:L(@"preview.off") visible:YES enabled:YES window:NO agent:NO status:@""];
        [panel updateConnection:L(@"control.linked") detail:L(@"control.verify")
                        symbol:@"checkmark.circle.fill" action:PanelActionCheckLink compact:YES];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert(!panel.contextButton.hidden && [panel.contextButton.title isEqual:L(@"action.checkLink")], @"Link action");
        NSCAssert(panel.agentSwitch.enabled && !panel.agentSwitch.state && panel.agentPicker.hidden &&
                  !panel.agentPicker.enabled && panel.stopPreviewItem.hidden && panel.soloPreviewItem.enabled &&
                  [panel.soloPreviewItem.title isEqual:L(@"preview.solo")], @"Start closed with a standalone option");
        NSCAssert([panel.agentSwitch.accessibilityLabel isEqual:L(@"preview.agent")] &&
                  [panel.agentPicker.accessibilityLabel isEqual:L(@"preview.presentation")], @"Accessible labels");
        CGFloat collapsed = panel.view.fittingSize.height;
        NSCAssert(panel.contextButton.image && panel.contextButton.imagePosition == NSImageOnly &&
                  [panel.contextButton.toolTip containsString:L(@"panel.linkHint")] &&
                  [panel.contextButton.accessibilityLabel isEqual:L(@"action.checkLink")], @"Link tooltip and spoken name");
        NSCAssert([panel.agentHelpButton.toolTip containsString:L(@"preview.agentHint")] &&
                  [panel.agentSwitch.accessibilityHelp containsString:L(@"preview.agentHint")], @"Explain access before enabling");
        checkAgentAlignment(panel);
        checkConnectionAlignment(panel);
        snapshot(panel.view, @"build/panel-control.png");
        [panel updateDevice:L(@"wifi.unlocked") symbol:@"wifi" connected:YES];
        [panel updatePreview:@"Wi-Fi · 1536 × 2048" visible:YES enabled:YES window:NO agent:YES status:L(@"preview.ready")];
        NSCAssert([panel.agentHelpButton.toolTip containsString:L(@"preview.backgroundHint")] &&
                  [panel.agentHelpButton.toolTip containsString:@"1536"], @"Background access and resolution in help");
        [host setContentSize:panel.view.fittingSize];
        CGFloat compactAgent = panel.view.fittingSize.height;
        checkAgentAlignment(panel);
        snapshot(panel.view, @"build/panel-agent.png");
        [panel.agentHelpButton performClick:nil];
        NSCAssert(panel.agentHelpButton.state == NSControlStateValueOn, @"Disclosure toggles on click");
        [panel updatePreview:@"Wi-Fi · 1536 × 2048" visible:YES enabled:YES window:NO agent:YES status:L(@"preview.ready")];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert(panel.view.fittingSize.height > compactAgent && panel.agentSwitch.state &&
                  panel.agentPicker.selectedSegment == 1, @"Reading help preserves Agent and presentation");
        checkAgentAlignment(panel);
        snapshot(panel.view, @"build/panel-info.png");
        [panel.agentHelpButton performClick:nil];
        NSCAssert(panel.agentHelpButton.state == NSControlStateValueOff, @"Second click collapses disclosure");
        [panel updateDevice:L(@"device.unlocked") symbol:@"cable.connector" connected:YES];
        [panel updateConnection:L(@"control.unlinked") detail:L(@"control.choose")
                        symbol:@"exclamationmark.circle" action:PanelActionRelink compact:YES];
        for (NSInteger mask = 1; mask <= 3; mask++) {
            BOOL window = (mask & 1) != 0;
            BOOL agent = (mask & 2) != 0;
            [panel updatePreview:@"USB · 1200 × 1600" visible:YES enabled:YES
                          window:window agent:agent status:agent ? L(@"preview.ready") : @""];
            NSCAssert(panel.agentPicker.hidden == !agent && panel.agentSwitch.state == agent &&
                      panel.agentPicker.enabled == agent && panel.agentPicker.selectedSegment == (agent ? (window ? 0 : 1) : -1),
                      @"Agent presentation must only be available when enabled");
            NSCAssert([panel.soloPreviewItem.title isEqual:agent ? L(@"preview.switchSolo") : L(@"preview.closeSolo")] &&
                      panel.stopPreviewItem.enabled == agent && panel.stopPreviewItem.hidden == !agent, @"More menu actions");
            [host setContentSize:panel.view.fittingSize];
            NSCAssert([panel.contextButton.title isEqual:L(@"control.relink")] &&
                      [panel.stopPreviewItem.title isEqual:L(@"preview.stopAll")], @"Relink and stop both");
            if (agent) NSCAssert(panel.view.fittingSize.height > collapsed, @"Expanded presentation choices");
            if (mask == 1) snapshot(panel.view, @"build/panel-solo.png");
            if (mask == 2) snapshot(panel.view, @"build/panel-relink.png");
            if (mask == 3) snapshot(panel.view, @"build/panel-both.png");
        }
        [panel updatePreview:L(@"preview.stopping") visible:YES enabled:NO window:NO agent:NO status:@""];
        NSCAssert(!panel.soloPreviewItem.enabled && !panel.agentSwitch.enabled && panel.agentPicker.hidden, @"No restart during stop");
        [panel updatePreview:L(@"preview.failed") visible:YES enabled:YES window:NO agent:NO status:@""];
        [host setContentSize:panel.view.fittingSize];
        snapshot(panel.view, @"build/panel-preview-error.png");
        [panel updatePreview:@"" visible:NO enabled:NO window:NO agent:NO status:@""];
        NSCAssert(!panel.agentPicker.enabled && panel.agentPicker.isHiddenOrHasHiddenAncestor &&
                  panel.soloPreviewItem.hidden && !panel.soloPreviewItem.enabled &&
                  !panel.agentSwitch.enabled && panel.agentSwitch.isHiddenOrHasHiddenAncestor, @"Hide both in display mode");
        panel.modePicker.selectedSegment = 0;
        [panel updateConnection:L(@"status.permission") detail:L(@"status.permissionHint")
                        symbol:@"exclamationmark.circle" action:PanelActionPermissions compact:NO];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert([panel.contextButton.title isEqual:L(@"action.permissions")] &&
                  panel.contextButton.imagePosition == NSNoImage && panel.contextButton.bordered &&
                  !panel.contextButton.image, @"Permission action remains visible as text");
        snapshot(panel.view, @"build/panel-permission.png");
        [panel updateConnection:L(@"status.failed") detail:L(@"status.failedHint")
                        symbol:@"exclamationmark.circle" action:PanelActionRetry compact:NO];
        [host setContentSize:panel.view.fittingSize];
        checkConnectionAlignment(panel);
        NSCAssert([panel.contextButton.title isEqual:L(@"action.retry")] && panel.view.fittingSize.width == size.width, @"Retry");
        snapshot(panel.view, @"build/panel-retry.png");
        NSDictionary *actions = @{@(PanelActionEnroll): L(@"action.enroll"), @(PanelActionChooseSource): L(@"action.source"),
                                  @(PanelActionDevice): L(@"action.usb")};
        for (NSNumber *action in actions) {
            [panel updateConnection:L(@"status.failed") detail:@"" symbol:@"exclamationmark.circle" action:action.integerValue compact:NO];
            NSCAssert(panel.currentAction == action.integerValue && !panel.contextButton.hidden &&
                      [panel.contextButton.title isEqual:actions[action]], @"Context action mismatch");
        }
        [panel updateConnection:L(@"panel.checking") detail:@"" symbol:@"hourglass" action:PanelActionNone compact:NO];
        NSCAssert(panel.contextButton.hidden, @"Hide stale action");
        USBDisplaySender *sender = [[USBDisplaySender alloc] init];
        USBPreview *preview = [[USBPreview alloc] init];
        sender.options.preview = preview;
        ODSettingsController *settings = [[ODSettingsController alloc] initWithSender:sender];
        NSView *content = settings.window.contentView;
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        NSCAssert(content.bounds.size.width >= 735 && content.bounds.size.height > 540, @"Settings size");
        snapshot(content, @"build/settings.png");
        [sender.options updateWithRegistered:YES canEnroll:YES wake:NO status:L(@"wake.off") autoOpen:NO reminders:YES];
        [sender.options updateWireless:YES saving:NO];
        [sender.options showDevice];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        snapshot(content, @"build/settings-device.png");
        NSCAssert(!preview.active && !preview.wantsAgent, @"Opening settings cannot start a capture");
        [sender panelStatus:L(@"control.linked") detail:L(@"control.verify") device:L(@"device.unlocked")
                       link:ControlConnectionConnected preview:L(@"preview.off") agent:nil];
        [sender.options showConnection];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        snapshot(content, @"build/settings-control.png");
        [sender panelStatus:L(@"control.unlinked") detail:L(@"control.choose") device:L(@"wifi.unlocked")
                       link:ControlConnectionDisconnected preview:@"Wi-Fi · 1536 × 2048"
                      agent:[NSString stringWithFormat:@"%@ · %@", L(@"preview.ready"), L(@"preview.background")]];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        snapshot(content, @"build/settings-control-agent.png");
        [sender.options showGeneral];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        NSString *settingsTitle = [NSString stringWithFormat:L(@"settings.title"), panel.title];
        NSCAssert([settings.window.title isEqual:settingsTitle],
                  @"Window title must use the same app name as the menu");
        snapshot(content, @"build/settings-general.png");
        printf("Menu and settings views rendered. Tab order verified.\n");
    }
    return 0;
}
