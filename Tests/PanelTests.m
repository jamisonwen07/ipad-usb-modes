#import <AppKit/AppKit.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import "IPadSender-Swift.h"
#import "../Sources/ModePanel.h"
#import "../Sources/Localization.h"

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

// Only render these views. Do not run the app delegate, probe USB or change any settings.
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
        NSApp.applicationIconImage = [[NSImage alloc] initWithContentsOfFile:@"Resources/AppIcon.icns"];
        ModePanel *panel = [[ModePanel alloc] initWithAppTitle:L(@"app.name")];
        [panel loadViewIfNeeded];
        NSCAssert([[panel.modePicker labelForSegment:0] isEqual:L(@"mode.extend")] &&
                  [[panel.modePicker labelForSegment:1] isEqual:L(@"mode.control")] &&
                  [panel.displayButton.title isEqual:L(@"panel.settings")], @"Localized mode labels");
        panel.modePicker.selectedSegment = 0;
        [panel updateDevice:L(@"device.unlocked") symbol:@"cable.connector" connected:YES];
        [panel updateConnection:L(@"status.extended") detail:[@"1152 × 1536 · HEVC · " stringByAppendingString:L(@"quality.balanced")]
                        symbol:@"checkmark.circle.fill" action:PanelActionNone];
        NSWindow *host = [NSWindow windowWithContentViewController:panel];
        NSSize size = panel.view.fittingSize;
        [host setContentSize:size];
        printf("Compact panel %.0f × %.0f pt.\n", size.width, size.height);
        NSCAssert(size.width >= 344 && size.width <= 510 && size.height > 145 && size.height < 246, @"Panel size");
        NSCAssert(panel.modePicker.nextKeyView == panel.contextButton && panel.contextButton.hidden &&
                  panel.contextButton.nextKeyView == panel.agentSwitch &&
                  panel.agentSwitch.nextKeyView == panel.agentPicker && panel.agentPicker.nextKeyView == panel.displayButton &&
                  panel.displayButton.nextKeyView == panel.detailsButton &&
                  panel.detailsButton.nextKeyView == panel.moreButton, @"Keyboard order");
        NSCAssert([panel.moreButton.menu.itemArray containsObject:panel.enrollItem] &&
                  [panel.moreButton.menu.itemArray containsObject:panel.soloPreviewItem] &&
                  [panel.moreButton.menu.itemArray containsObject:panel.stopPreviewItem] &&
                  [panel.quitItem.keyEquivalent isEqual:@"q"], @"More menu");
        snapshot(panel.view, @"build/panel.png");
        panel.modePicker.selectedSegment = 1;
        [panel updatePreview:L(@"preview.off") visible:YES enabled:YES window:NO agent:NO status:@""];
        [panel updateConnection:L(@"control.linked") detail:L(@"control.verify")
                        symbol:@"checkmark.circle.fill" action:PanelActionCheckLink];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert(!panel.contextButton.hidden && [panel.contextButton.title isEqual:L(@"action.checkLink")], @"Link action");
        NSCAssert(panel.agentSwitch.enabled && !panel.agentSwitch.state && panel.agentPicker.hidden &&
                  !panel.agentPicker.enabled && panel.stopPreviewItem.hidden && panel.soloPreviewItem.enabled &&
                  [panel.soloPreviewItem.title isEqual:L(@"preview.solo")], @"Start closed with a standalone option");
        NSCAssert([panel.agentSwitch.accessibilityLabel isEqual:L(@"preview.agent")] &&
                  [panel.agentPicker.accessibilityLabel isEqual:L(@"preview.presentation")], @"Accessible labels");
        CGFloat collapsed = panel.view.fittingSize.height;
        snapshot(panel.view, @"build/panel-control.png");
        [panel updateConnection:L(@"control.unlinked") detail:L(@"control.choose")
                        symbol:@"exclamationmark.circle" action:PanelActionRelink];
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
                        symbol:@"exclamationmark.circle" action:PanelActionPermissions];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert([panel.contextButton.title isEqual:L(@"action.permissions")], @"Permission action");
        snapshot(panel.view, @"build/panel-permission.png");
        [panel updateConnection:L(@"status.failed") detail:L(@"status.failedHint")
                        symbol:@"exclamationmark.circle" action:PanelActionRetry];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert([panel.contextButton.title isEqual:L(@"action.retry")] && panel.view.fittingSize.width == size.width, @"Retry");
        snapshot(panel.view, @"build/panel-retry.png");
        NSDictionary *actions = @{@(PanelActionEnroll): L(@"action.enroll"), @(PanelActionChooseSource): L(@"action.source"),
                                  @(PanelActionDevice): L(@"action.usb")};
        for (NSNumber *action in actions) {
            [panel updateConnection:L(@"status.failed") detail:@"" symbol:@"exclamationmark.circle" action:action.integerValue];
            NSCAssert(panel.currentAction == action.integerValue && !panel.contextButton.hidden &&
                      [panel.contextButton.title isEqual:actions[action]], @"Context action mismatch");
        }
        [panel updateConnection:L(@"panel.checking") detail:@"" symbol:@"hourglass" action:PanelActionNone];
        NSCAssert(panel.contextButton.hidden, @"Hide stale action");
        USBDisplaySender *sender = [[USBDisplaySender alloc] init];
        ODSettingsController *settings = [[ODSettingsController alloc] initWithSender:sender];
        NSView *content = settings.window.contentView;
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        NSCAssert(content.bounds.size.width >= 735 && content.bounds.size.height > 540, @"Settings size");
        snapshot(content, @"build/settings.png");
        [sender.options showGeneral];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        NSCAssert([settings.window.title isEqual:L(@"settings.title")], @"Window title");
        snapshot(content, @"build/settings-general.png");
        printf("Menu and settings views rendered. Tab order verified.\n");
    }
    return 0;
}
