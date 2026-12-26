#import "DisplayReminder.h"

@interface DisplayReminder ()
@property (nonatomic) NSButton *suppressionButton;
@end

@implementation DisplayReminder

- (instancetype)init {
    self = [super initWithContentRect:NSMakeRect(0, 0, 352, 146)
                            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                              backing:NSBackingStoreBuffered
                                defer:NO];
    if (!self) return nil;

    self.title = @"延伸螢幕";
    self.releasedWhenClosed = NO;

    NSImageView *icon = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
    icon.imageScaling = NSImageScaleProportionallyDown;
    [icon setAccessibilityElement:NO];

    NSTextField *headline = [NSTextField labelWithString:@"在 iPad 上開啟 OpenDisplay"];
    headline.font = [NSFont systemFontOfSize:15 weight:NSFontWeightSemibold];
    NSTextField *detail = [NSTextField wrappingLabelWithString:@"解鎖 iPad 並保持 USB 連線。開啟 OpenDisplay 後，延伸桌面會自動連上。"];
    detail.font = [NSFont systemFontOfSize:13];
    detail.textColor = NSColor.secondaryLabelColor;
    detail.preferredMaxLayoutWidth = 272;

    NSStackView *copy = [NSStackView stackViewWithViews:@[headline, detail]];
    copy.orientation = NSUserInterfaceLayoutOrientationVertical;
    copy.alignment = NSLayoutAttributeLeading;
    copy.spacing = 4;
    NSStackView *top = [NSStackView stackViewWithViews:@[icon, copy]];
    top.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    top.alignment = NSLayoutAttributeTop;
    top.spacing = 12;
    [NSLayoutConstraint activateConstraints:@[[icon.widthAnchor constraintEqualToConstant:32],
                                               [icon.heightAnchor constraintEqualToConstant:32]]];

    self.suppressionButton = [NSButton checkboxWithTitle:@"未來不再提示" target:nil action:NULL];
    NSButton *done = [NSButton buttonWithTitle:@"知道了" target:self action:@selector(performClose:)];
    done.keyEquivalent = @"\r";
    self.defaultButtonCell = (NSButtonCell *)done.cell;
    NSView *space = [[NSView alloc] init];
    [space setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView *footer = [NSStackView stackViewWithViews:@[self.suppressionButton, space, done]];
    footer.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    footer.alignment = NSLayoutAttributeCenterY;
    footer.spacing = 8;
    NSStackView *body = [NSStackView stackViewWithViews:@[top, footer]];
    body.orientation = NSUserInterfaceLayoutOrientationVertical;
    body.alignment = NSLayoutAttributeLeading;
    body.spacing = 16;
    body.translatesAutoresizingMaskIntoConstraints = NO;

    [self.contentView addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [body.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],
        [body.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:16],
        [body.bottomAnchor constraintLessThanOrEqualToAnchor:self.contentView.bottomAnchor constant:-16],
        [top.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [footer.widthAnchor constraintEqualToAnchor:body.widthAnchor],
    ]];
    self.suppressionButton.nextKeyView = done;
    done.nextKeyView = self.suppressionButton;
    self.initialFirstResponder = done;
    return self;
}

- (void)cancelOperation:(id)sender {
    [self performClose:sender];
}

@end
