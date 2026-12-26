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
        [panel updateDevice:@"已接 USB · iPad 已解鎖" symbol:@"checkmark.circle.fill" connected:YES];
        [panel updateConnection:@"需要螢幕錄製權限" detail:@"請在「OpenDisplay 設定」中允許本 App 錄製螢幕。"
                        symbol:@"exclamationmark.circle"];
        [panel updateWake:@"已關閉"];
        NSWindow *host = [NSWindow windowWithContentViewController:panel];
        NSSize size = panel.view.fittingSize;
        [host setContentSize:size];
        NSCAssert(size.width == 344 && size.height > 200, @"Panel size");
        NSCAssert(panel.modePicker.nextKeyView == panel.displayButton &&
                  panel.displayButton.nextKeyView == panel.wakeButton, @"Keyboard order");
        snapshot(panel.view, @"build/panel.png");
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
