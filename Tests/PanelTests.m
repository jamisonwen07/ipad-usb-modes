#import <AppKit/AppKit.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import "IPadSender-Swift.h"
#import "../Sources/ModePanel.h"

static void snapshot(NSView *view, NSString *name) {
    [view layoutSubtreeIfNeeded];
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
        ModePanel *panel = [[ModePanel alloc] initWithAppTitle:@"iPad USB 模式切換"];
        [panel loadViewIfNeeded];
        panel.modePicker.selectedSegment = 0;
        [panel updateDevice:@"USB 已連接 · 已解鎖" symbol:@"cable.connector" connected:YES];
        [panel updateConnection:@"延伸螢幕已連接" detail:@"1152 × 1536 · HEVC · 平衡"
                        symbol:@"checkmark.circle.fill" action:PanelActionNone];
        NSWindow *host = [NSWindow windowWithContentViewController:panel];
        NSSize size = panel.view.fittingSize;
        [host setContentSize:size];
        printf("Compact panel %.0f × %.0f pt.\n", size.width, size.height);
        NSCAssert(size.width == 344 && size.height > 145 && size.height < 246, @"Panel size");
        NSCAssert(panel.modePicker.nextKeyView == panel.contextButton && panel.contextButton.hidden &&
                  panel.contextButton.nextKeyView == panel.displayButton &&
                  panel.displayButton.nextKeyView == panel.detailsButton &&
                  panel.detailsButton.nextKeyView == panel.moreButton, @"Keyboard order");
        NSCAssert([panel.moreButton.menu.itemArray containsObject:panel.enrollItem] &&
                  [panel.quitItem.keyEquivalent isEqual:@"q"], @"More menu");
        snapshot(panel.view, @"build/panel.png");
        panel.modePicker.selectedSegment = 1;
        [panel updateConnection:@"通用控制已啟用" detail:@"鍵鼠連結由 macOS 管理。"
                        symbol:@"cursorarrow" action:PanelActionCheckLink];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert(!panel.contextButton.hidden && [panel.contextButton.title isEqual:@"檢查連結"], @"Link action");
        snapshot(panel.view, @"build/panel-control.png");
        panel.modePicker.selectedSegment = 0;
        [panel updateConnection:@"需要螢幕錄製權限" detail:@"允許後才能傳送畫面。"
                        symbol:@"exclamationmark.circle" action:PanelActionPermissions];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert([panel.contextButton.title isEqual:@"前往授權"], @"Permission action");
        snapshot(panel.view, @"build/panel-permission.png");
        [panel updateConnection:@"無法傳送畫面" detail:@"請確認螢幕錄製權限，並在 iPad 開啟 OpenDisplay 後重試。"
                        symbol:@"exclamationmark.circle" action:PanelActionRetry];
        [host setContentSize:panel.view.fittingSize];
        NSCAssert([panel.contextButton.title isEqual:@"重新連線"] && panel.view.fittingSize.width == 344, @"Retry");
        snapshot(panel.view, @"build/panel-retry.png");
        NSDictionary *actions = @{@(PanelActionEnroll): @"登錄 iPad…", @(PanelActionChooseSource): @"選擇來源",
                                  @(PanelActionDevice): @"USB 設定"};
        for (NSNumber *action in actions) {
            [panel updateConnection:@"需要處理" detail:@"" symbol:@"exclamationmark.circle" action:action.integerValue];
            NSCAssert(panel.currentAction == action.integerValue && !panel.contextButton.hidden &&
                      [panel.contextButton.title isEqual:actions[action]], @"Context action mismatch");
        }
        [panel updateConnection:@"正在檢查 iPad" detail:@"" symbol:@"hourglass" action:PanelActionNone];
        NSCAssert(panel.contextButton.hidden, @"Hide stale action");
        USBDisplaySender *sender = [[USBDisplaySender alloc] init];
        ODSettingsController *settings = [[ODSettingsController alloc] initWithSender:sender];
        NSView *content = settings.window.contentView;
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        NSCAssert(content.bounds.size.width >= 735 && content.bounds.size.height > 540, @"Settings size");
        snapshot(content, @"build/settings.png");
        printf("Menu and settings views rendered. Tab order verified.\n");
    }
    return 0;
}
