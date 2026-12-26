#import "ModePanel.h"

static NSTextField *label(NSString *text, CGFloat size, NSFontWeight weight, NSColor *color) {
    NSTextField *field = [NSTextField labelWithString:text];
    field.font = [NSFont systemFontOfSize:size weight:weight];
    field.textColor = color;
    return field;
}

static NSStackView *stack(NSArray<NSView *> *views, NSUserInterfaceLayoutOrientation orientation, CGFloat spacing) {
    NSStackView *view = [NSStackView stackViewWithViews:views];
    view.orientation = orientation;
    view.alignment = orientation == NSUserInterfaceLayoutOrientationVertical ? NSLayoutAttributeLeading : NSLayoutAttributeCenterY;
    view.spacing = spacing;
    return view;
}

static NSImageView *symbolView(CGFloat size) {
    NSImageView *view = [[NSImageView alloc] init];
    view.imageScaling = NSImageScaleProportionallyDown;
    [view setAccessibilityElement:NO];
    [NSLayoutConstraint activateConstraints:@[[view.widthAnchor constraintEqualToConstant:size],
                                               [view.heightAnchor constraintEqualToConstant:size]]];
    return view;
}

static void setSymbol(NSImageView *view, NSString *symbol, NSColor *tint) {
    NSImage *image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    image.template = YES;
    view.image = image;
    view.contentTintColor = tint;
}

static NSView *spacer(void) {
    NSView *view = [[NSView alloc] init];
    [view setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    return view;
}

@interface ModePanel ()
@property (nonatomic, copy) NSString *appTitle;
@property (nonatomic) NSSegmentedControl *modePicker;
@property (nonatomic) NSButton *displayButton;
@property (nonatomic) NSButton *wakeButton;
@property (nonatomic) NSButton *receiverButton;
@property (nonatomic) NSButton *reminderButton;
@property (nonatomic) NSButton *enrollButton;
@property (nonatomic) NSButton *quitButton;
@property (nonatomic) NSImageView *deviceIcon;
@property (nonatomic) NSTextField *deviceLabel;
@property (nonatomic) NSImageView *connectionIcon;
@property (nonatomic) NSTextField *connectionTitle;
@property (nonatomic) NSTextField *connectionDetail;
@property (nonatomic) NSTextField *wakeLabel;
@property (nonatomic) id tabMonitor;
@end

@implementation ModePanel

- (instancetype)initWithAppTitle:(NSString *)title {
    self = [super initWithNibName:nil bundle:nil];
    if (self) _appTitle = [title copy];
    return self;
}

- (void)loadView {
    NSView *root = [[NSView alloc] init];
    self.view = root;
    self.modePicker = [NSSegmentedControl segmentedControlWithLabels:@[@"延伸螢幕", @"通用控制"]
                                                       trackingMode:NSSegmentSwitchTrackingSelectOne
                                                             target:nil action:NULL];
    self.modePicker.segmentStyle = NSSegmentStyleRounded;
    self.modePicker.controlSize = NSControlSizeLarge;
    [self.modePicker setAccessibilityLabel:@"iPad 使用模式"];
    [self.modePicker setToolTip:@"透過 OpenDisplay 將 iPad 當成延伸螢幕" forSegment:0];
    [self.modePicker setToolTip:@"用 Mac 的鍵盤與滑鼠操作 iPad" forSegment:1];
    [self.modePicker setWidth:0 forSegment:0];
    [self.modePicker setWidth:0 forSegment:1];

    self.displayButton = [NSButton buttonWithTitle:@"OpenDisplay 設定…" target:nil action:NULL];
    self.displayButton.toolTip = @"調整顯示方式、畫質、桌面大小和系統權限";
    self.wakeButton = [NSButton buttonWithTitle:@"測試並啟用…" target:nil action:NULL];
    self.wakeButton.toolTip = @"指定的 USB 埠需通過亮屏測試後才能啟用";
    self.receiverButton = [NSButton checkboxWithTitle:@"自動開啟 iPad 上的 OpenDisplay" target:nil action:NULL];
    self.receiverButton.toolTip = @"需要 Xcode，以及已透過 USB 配對並啟用開發者模式的 iPad";
    self.reminderButton = [NSButton checkboxWithTitle:@"切換延伸螢幕時顯示提示" target:nil action:NULL];
    self.enrollButton = [NSButton buttonWithTitle:@"登錄 iPad…" target:nil action:NULL];
    self.quitButton = [NSButton buttonWithTitle:@"結束" target:nil action:NULL];
    [self.quitButton setAccessibilityLabel:[@"結束 " stringByAppendingString:self.appTitle]];
    self.quitButton.keyEquivalent = @"q";
    self.quitButton.keyEquivalentModifierMask = NSEventModifierFlagCommand;

    self.wakeLabel = label(@"尚未驗證", 11, NSFontWeightRegular, NSColor.secondaryLabelColor);
    NSTextField *wakeTitle = label(@"USB 自動亮屏", 13, NSFontWeightSemibold, NSColor.labelColor);
    NSStackView *wakeText = stack(@[wakeTitle, self.wakeLabel], NSUserInterfaceLayoutOrientationVertical, 4);
    NSStackView *wakeRow = stack(@[wakeText, spacer(), self.wakeButton], NSUserInterfaceLayoutOrientationHorizontal, 8);
    NSStackView *footer = stack(@[self.enrollButton, spacer(), self.quitButton], NSUserInterfaceLayoutOrientationHorizontal, 8);
    NSBox *divider = [[NSBox alloc] init];
    divider.boxType = NSBoxSeparator;

    NSView *header = [self makeHeader];
    NSView *connection = [self makeConnectionCard];
    NSStackView *body = stack(@[header, self.modePicker, connection, self.displayButton, wakeRow, self.receiverButton,
                                self.reminderButton, divider, footer],
                              NSUserInterfaceLayoutOrientationVertical, 12);
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [root.widthAnchor constraintEqualToConstant:344],
        [body.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-16],
        [body.topAnchor constraintEqualToAnchor:root.topAnchor constant:16],
        [body.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-16],
        [self.modePicker.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [connection.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [self.displayButton.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [wakeRow.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [divider.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [footer.widthAnchor constraintEqualToAnchor:body.widthAnchor],
    ]];

    self.modePicker.nextKeyView = self.displayButton;
    self.displayButton.nextKeyView = self.wakeButton;
    self.wakeButton.nextKeyView = self.receiverButton;
    self.receiverButton.nextKeyView = self.reminderButton;
    self.reminderButton.nextKeyView = self.enrollButton;
    self.enrollButton.nextKeyView = self.quitButton;
    self.quitButton.nextKeyView = self.modePicker;
}

- (NSView *)makeHeader {
    NSImageView *appIcon = symbolView(32);
    appIcon.image = NSApp.applicationIconImage;
    self.deviceIcon = symbolView(12);
    self.deviceLabel = label(@"正在讀取 iPad 狀態", 11, NSFontWeightRegular, NSColor.secondaryLabelColor);
    NSStackView *device = stack(@[self.deviceIcon, self.deviceLabel], NSUserInterfaceLayoutOrientationHorizontal, 4);
    NSTextField *title = label(self.appTitle, 15, NSFontWeightSemibold, NSColor.labelColor);
    NSStackView *heading = stack(@[title, device], NSUserInterfaceLayoutOrientationVertical, 4);
    return stack(@[appIcon, heading], NSUserInterfaceLayoutOrientationHorizontal, 8);
}

- (NSView *)makeConnectionCard {
    NSBox *card = [[NSBox alloc] init];
    card.boxType = NSBoxCustom;
    card.cornerRadius = 8;
    card.borderColor = NSColor.separatorColor;
    card.fillColor = NSColor.controlBackgroundColor;

    self.connectionIcon = symbolView(20);
    self.connectionTitle = [NSTextField wrappingLabelWithString:@"正在檢查 iPad"];
    self.connectionTitle.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    self.connectionTitle.preferredMaxLayoutWidth = 248;
    self.connectionDetail = [NSTextField wrappingLabelWithString:@""];
    self.connectionDetail.font = [NSFont systemFontOfSize:12];
    self.connectionDetail.textColor = NSColor.secondaryLabelColor;
    self.connectionDetail.preferredMaxLayoutWidth = 248;

    NSStackView *copy = stack(@[self.connectionTitle, self.connectionDetail], NSUserInterfaceLayoutOrientationVertical, 4);
    NSStackView *row = stack(@[self.connectionIcon, copy], NSUserInterfaceLayoutOrientationHorizontal, 8);
    row.alignment = NSLayoutAttributeTop;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    NSView *content = card.contentView;
    [content addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [self.connectionTitle.widthAnchor constraintLessThanOrEqualToAnchor:copy.widthAnchor],
        [self.connectionDetail.widthAnchor constraintLessThanOrEqualToAnchor:copy.widthAnchor],
        [row.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:12],
        [row.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-12],
        [row.topAnchor constraintEqualToAnchor:content.topAnchor constant:12],
        [row.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-12],
    ]];
    return card;
}

- (void)updateDevice:(NSString *)text symbol:(NSString *)symbol connected:(BOOL)connected {
    if ([self.deviceLabel.stringValue isEqualToString:text] && self.deviceIcon.image) return;
    self.deviceLabel.stringValue = text;
    setSymbol(self.deviceIcon, symbol, connected ? NSColor.systemGreenColor : NSColor.secondaryLabelColor);
}

- (void)updateConnection:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol {
    if ([self.connectionTitle.stringValue isEqualToString:title] &&
        [self.connectionDetail.stringValue isEqualToString:detail] && self.connectionIcon.image) return;
    self.connectionTitle.stringValue = title;
    self.connectionDetail.stringValue = detail;
    self.connectionDetail.hidden = detail.length == 0;
    setSymbol(self.connectionIcon, symbol, NSColor.secondaryLabelColor);
}

- (void)updateWake:(NSString *)state {
    self.wakeLabel.stringValue = state;
}

- (void)beginKeyboardNavigation {
    [self endKeyboardNavigation];
    NSWindow *window = self.view.window;
    [window makeKeyWindow];
    [window makeFirstResponder:self.modePicker.enabled ? self.modePicker : self.enrollButton];
    __weak ModePanel *weakPanel = self;
    self.tabMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) {
        return [weakPanel moveFocusWithTab:event] ? nil : event;
    }];
}

- (void)endKeyboardNavigation {
    if (!self.tabMonitor) return;
    [NSEvent removeMonitor:self.tabMonitor];
    self.tabMonitor = nil;
}

- (BOOL)moveFocusWithTab:(NSEvent *)event {
    NSWindow *window = self.view.window;
    NSEventModifierFlags otherModifiers = NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption;
    if (!window || (event.window && event.window != window) ||
        event.keyCode != 48 || (event.modifierFlags & otherModifiers)) return NO;

    BOOL backwards = (event.modifierFlags & NSEventModifierFlagShift) != 0;
    NSArray<NSControl *> *controls = @[self.modePicker, self.displayButton, self.wakeButton, self.receiverButton,
                                       self.reminderButton, self.enrollButton, self.quitButton];
    NSInteger count = (NSInteger)controls.count;
    NSResponder *responder = window.firstResponder;
    NSUInteger current = [responder isKindOfClass:NSControl.class]
        ? [controls indexOfObjectIdenticalTo:(NSControl *)responder] : NSNotFound;
    NSInteger start = current == NSNotFound ? (backwards ? 0 : count - 1) : (NSInteger)current;
    for (NSInteger step = 1; step <= count; step++) {
        NSInteger index = (count + start + (backwards ? -step : step)) % count;
        NSControl *control = controls[(NSUInteger)index];
        if (control.enabled && !control.isHidden && [window makeFirstResponder:control]) return YES;
    }
    return NO;
}

@end
