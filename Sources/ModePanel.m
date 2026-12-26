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

static NSButton *linkButton(NSString *title, NSString *symbol, NSCellImagePosition position) {
    NSButton *button = [NSButton buttonWithTitle:title target:nil action:NULL];
    button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    button.imagePosition = position;
    button.bordered = NO;
    button.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    button.contentTintColor = NSColor.labelColor;
    [button.heightAnchor constraintEqualToConstant:26].active = YES;
    return button;
}

static NSString *actionTitle(PanelAction action) {
    switch (action) {
        case PanelActionNone: return @"";
        case PanelActionEnroll: return @"登錄 iPad…";
        case PanelActionPermissions: return @"前往授權";
        case PanelActionRetry: return @"重新連線";
        case PanelActionCheckLink: return @"檢查連結";
        case PanelActionChooseSource: return @"選擇來源";
        case PanelActionDevice: return @"USB 設定";
    }
}

@interface ModePanel ()
@property (nonatomic, copy) NSString *appTitle;
@property (nonatomic) NSSegmentedControl *modePicker;
@property (nonatomic) NSButton *displayButton;
@property (nonatomic) NSButton *detailsButton;
@property (nonatomic) NSButton *contextButton;
@property (nonatomic) NSPopUpButton *moreButton;
@property (nonatomic) NSMenuItem *enrollItem;
@property (nonatomic) NSMenuItem *quitItem;
@property (nonatomic) PanelAction currentAction;
@property (nonatomic) NSImageView *deviceIcon;
@property (nonatomic) NSTextField *deviceLabel;
@property (nonatomic) NSImageView *connectionIcon;
@property (nonatomic) NSTextField *connectionTitle;
@property (nonatomic) NSTextField *connectionDetail;
@property (nonatomic, copy) NSArray<NSControl *> *keyOrder;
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
    self.modePicker.selectedSegmentBezelColor = NSColor.controlAccentColor;
    self.modePicker.segmentDistribution = NSSegmentDistributionFillEqually;
    [self.modePicker setAccessibilityLabel:@"iPad 使用模式"];
    [self.modePicker setToolTip:@"透過 OpenDisplay 將 iPad 當成延伸螢幕" forSegment:0];
    [self.modePicker setToolTip:@"用 Mac 的鍵盤與滑鼠操作 iPad" forSegment:1];
    [self.modePicker setImage:[NSImage imageWithSystemSymbolName:@"display" accessibilityDescription:nil] forSegment:0];
    [self.modePicker setImage:[NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:nil] forSegment:1];

    NSView *header = [self makeHeader];
    NSView *connection = [self makeConnectionRow];
    self.displayButton = linkButton(@"設定…", @"gearshape", NSImageLeading);
    self.displayButton.toolTip = @"調整顯示器、裝置與 USB、自動化、快捷鍵和權限";
    self.detailsButton = linkButton(@"連線資訊", @"chevron.right", NSImageTrailing);
    self.detailsButton.toolTip = @"查看即時影格率、傳輸量和連線時間";
    NSStackView *footer = stack(@[self.displayButton, spacer(), self.detailsButton], NSUserInterfaceLayoutOrientationHorizontal, 8);
    NSBox *divider = [[NSBox alloc] init];
    divider.boxType = NSBoxSeparator;

    NSStackView *body = stack(@[header, self.modePicker, connection, divider, footer],
                              NSUserInterfaceLayoutOrientationVertical, 10);
    [body setCustomSpacing:4 afterView:divider];
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [root.widthAnchor constraintEqualToConstant:344],
        [body.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-16],
        [body.topAnchor constraintEqualToAnchor:root.topAnchor constant:15],
        [body.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-8],
        [header.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [self.modePicker.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [connection.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [connection.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [divider.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [footer.widthAnchor constraintEqualToAnchor:body.widthAnchor],
    ]];
    self.keyOrder = @[self.modePicker, self.contextButton, self.displayButton, self.detailsButton, self.moreButton];
    for (NSUInteger i = 0; i < self.keyOrder.count; ++i) {
        self.keyOrder[i].nextKeyView = self.keyOrder[(i + 1) % self.keyOrder.count];
    }
}

- (NSView *)makeHeader {
    NSImageView *appIcon = symbolView(35);
    appIcon.image = NSApp.applicationIconImage;
    self.deviceIcon = symbolView(13);
    self.deviceLabel = label(@"正在讀取 iPad 狀態", 12, NSFontWeightRegular, NSColor.secondaryLabelColor);
    NSStackView *device = stack(@[self.deviceIcon, self.deviceLabel], NSUserInterfaceLayoutOrientationHorizontal, 4);
    NSTextField *title = label(self.appTitle, 15, NSFontWeightSemibold, NSColor.labelColor);
    NSStackView *heading = stack(@[title, device], NSUserInterfaceLayoutOrientationVertical, 3);

    self.moreButton = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
    self.moreButton.bordered = NO;
    self.moreButton.imagePosition = NSImageOnly;
    self.moreButton.toolTip = @"更多操作";
    [self.moreButton setAccessibilityLabel:@"更多操作"];
    ((NSPopUpButtonCell *)self.moreButton.cell).arrowPosition = NSPopUpNoArrow;
    [self.moreButton.widthAnchor constraintEqualToConstant:30].active = YES;
    [self.moreButton.heightAnchor constraintEqualToConstant:28].active = YES;
    self.moreButton.autoenablesItems = NO;
    [self.moreButton addItemWithTitle:@""];
    self.moreButton.itemArray.firstObject.image = [NSImage imageWithSystemSymbolName:@"ellipsis.circle" accessibilityDescription:nil];
    self.enrollItem = [self.moreButton.menu addItemWithTitle:@"登錄 iPad…" action:NULL keyEquivalent:@""];
    self.enrollItem.image = [NSImage imageWithSystemSymbolName:@"ipad" accessibilityDescription:nil];
    [self.moreButton.menu addItem:NSMenuItem.separatorItem];
    self.quitItem = [self.moreButton.menu addItemWithTitle:@"結束 iPad USB 模式切換" action:NULL keyEquivalent:@"q"];
    self.quitItem.image = [NSImage imageWithSystemSymbolName:@"power" accessibilityDescription:nil];
    return stack(@[appIcon, heading, spacer(), self.moreButton], NSUserInterfaceLayoutOrientationHorizontal, 8);
}

- (NSView *)makeConnectionRow {
    self.connectionIcon = symbolView(20);
    self.connectionTitle = [NSTextField wrappingLabelWithString:@"正在檢查 iPad"];
    self.connectionTitle.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    self.connectionDetail = [NSTextField wrappingLabelWithString:@""];
    self.connectionDetail.font = [NSFont systemFontOfSize:12];
    self.connectionDetail.textColor = NSColor.secondaryLabelColor;
    NSStackView *copy = stack(@[self.connectionTitle, self.connectionDetail], NSUserInterfaceLayoutOrientationVertical, 3);
    self.contextButton = [NSButton buttonWithTitle:@"" target:nil action:NULL];
    self.contextButton.controlSize = NSControlSizeRegular;
    self.contextButton.hidden = YES;
    [self.contextButton setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                               forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView *row = stack(@[self.connectionIcon, copy, self.contextButton], NSUserInterfaceLayoutOrientationHorizontal, 8);
    [copy setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    [NSLayoutConstraint activateConstraints:@[
        [self.connectionTitle.widthAnchor constraintEqualToAnchor:copy.widthAnchor],
        [self.connectionDetail.widthAnchor constraintEqualToAnchor:copy.widthAnchor],
    ]];
    return row;
}

- (void)updateDevice:(NSString *)text symbol:(NSString *)symbol connected:(BOOL)connected {
    if ([self.deviceLabel.stringValue isEqualToString:text] && self.deviceIcon.image) return;
    self.deviceLabel.stringValue = text;
    setSymbol(self.deviceIcon, symbol, connected ? NSColor.controlAccentColor : NSColor.secondaryLabelColor);
}

- (void)updateConnection:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol action:(PanelAction)action {
    if ([self.connectionTitle.stringValue isEqualToString:title] && action == self.currentAction &&
        [self.connectionDetail.stringValue isEqualToString:detail] && self.connectionIcon.image) return;
    self.currentAction = action;
    self.contextButton.hidden = action == PanelActionNone;
    self.contextButton.title = actionTitle(action);
    self.contextButton.toolTip = action == PanelActionCheckLink ? @"開啟「系統設定 → 顯示器」，檢查鍵盤和滑鼠連結" : nil;
    self.connectionTitle.stringValue = title;
    self.connectionDetail.stringValue = detail;
    self.connectionDetail.hidden = detail.length == 0;
    setSymbol(self.connectionIcon, symbol, NSColor.controlAccentColor);
}

- (void)beginKeyboardNavigation {
    [self endKeyboardNavigation];
    NSWindow *window = self.view.window;
    [window makeKeyWindow];
    [window makeFirstResponder:self.modePicker.enabled ? self.modePicker : self.moreButton];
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
    if (!window || (event.window && event.window != window)) return NO;
    if ((event.modifierFlags & (otherModifiers | NSEventModifierFlagShift)) == NSEventModifierFlagCommand &&
        [event.charactersIgnoringModifiers.lowercaseString isEqualToString:@"q"]) {
        if (self.quitItem.enabled) [NSApp sendAction:self.quitItem.action to:self.quitItem.target from:self.quitItem];
        return YES;
    }
    if (event.keyCode != 48 || (event.modifierFlags & otherModifiers)) return NO;

    BOOL backwards = (event.modifierFlags & NSEventModifierFlagShift) != 0;
    NSArray<NSControl *> *controls = self.keyOrder;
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
