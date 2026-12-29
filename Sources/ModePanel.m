#import "Localization.h"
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

static NSString *helpText(NSString *title, NSString *detail) {
    return detail.length ? [NSString stringWithFormat:@"%@\n%@", title, detail] : title;
}

static NSButton *iconButton(NSString *title, NSString *symbol, NSString *help) {
    NSButton *button = [NSButton buttonWithTitle:title target:nil action:NULL];
    button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    button.imagePosition = NSImageOnly;
    button.bordered = NO;
    button.contentTintColor = NSColor.labelColor;
    button.toolTip = helpText(title, help);
    [button setAccessibilityLabel:title];
    [button setAccessibilityHelp:help];
    [button.widthAnchor constraintEqualToConstant:28].active = YES;
    [button.heightAnchor constraintEqualToConstant:28].active = YES;
    return button;
}

static NSString *actionTitle(PanelAction action) {
    switch (action) {
        case PanelActionNone: return @"";
        case PanelActionEnroll: return L(@"action.enroll");
        case PanelActionPermissions: return L(@"action.permissions");
        case PanelActionRetry: return L(@"action.retry");
        case PanelActionCheckLink: return L(@"action.checkLink");
        case PanelActionRelink: return L(@"control.relink");
        case PanelActionChooseSource: return L(@"action.source");
        case PanelActionDevice: return L(@"action.usb");
    }
}

@interface ModePanel ()
@property (nonatomic) NSSegmentedControl *modePicker;
@property (nonatomic) NSButton *displayButton;
@property (nonatomic) NSButton *detailsButton;
@property (nonatomic) NSButton *contextButton;
@property (nonatomic) NSMenuItem *stopPreviewItem;
@property (nonatomic) NSMenuItem *soloPreviewItem;
@property (nonatomic) NSSegmentedControl *agentPicker;
@property (nonatomic) NSSwitch *agentSwitch;
@property (nonatomic) NSButton *agentHelpButton;
@property (nonatomic) NSBox *agentDivider;
@property (nonatomic) NSView *agentRow;
@property (nonatomic) NSTextField *agentTitle;
@property (nonatomic) NSTextField *agentStatus;
@property (nonatomic) NSTextField *agentHint;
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

- (void)loadView {
    NSView *root = [[NSView alloc] init];
    self.view = root;
    self.title = L(@"app.name");
    self.modePicker = [NSSegmentedControl segmentedControlWithLabels:@[L(@"mode.extend"), L(@"mode.control")]
                                                       trackingMode:NSSegmentSwitchTrackingSelectOne
                                                             target:nil action:NULL];
    self.modePicker.segmentStyle = NSSegmentStyleRounded;
    self.modePicker.controlSize = NSControlSizeLarge;
    self.modePicker.selectedSegmentBezelColor = NSColor.controlAccentColor;
    self.modePicker.segmentDistribution = NSSegmentDistributionFillEqually;
    [self.modePicker setAccessibilityLabel:L(@"panel.mode")];
    [self.modePicker setToolTip:L(@"panel.extendHint") forSegment:0];
    [self.modePicker setToolTip:L(@"panel.controlHint") forSegment:1];
    [self.modePicker setImage:[NSImage imageWithSystemSymbolName:@"display" accessibilityDescription:nil] forSegment:0];
    [self.modePicker setImage:[NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:nil] forSegment:1];

    // Keep the compact width where possible and leave room for both equally sized segments.
    CGFloat longest = 0;
    for (NSString *title in @[L(@"mode.extend"), L(@"mode.mirror"), L(@"mode.control")]) {
        longest = MAX(longest, [title sizeWithAttributes:@{NSFontAttributeName: self.modePicker.font}].width);
    }
    CGFloat width = MAX(344, 32 + 2 * (ceil(longest) + 57));
    NSView *header = [self makeHeader];
    NSView *connection = [self makeConnectionRow];
    NSStackView *agentCopy = [self makeAgentControls];
    for (NSInteger i = 0; i < self.agentPicker.segmentCount; i++) {
        CGFloat textWidth = [[self.agentPicker labelForSegment:i] sizeWithAttributes:@{NSFontAttributeName: self.agentPicker.font}].width;
        width = MAX(width, 32 + 2 * (ceil(textWidth) + 47));
    }
    CGFloat copyWidth = width - 32 - 8 - ceil(self.agentSwitch.intrinsicContentSize.width);
    // The status label detaches when idle. Reserve its column even on first open.
    [agentCopy.widthAnchor constraintEqualToConstant:copyWidth].active = YES;
    self.agentStatus.preferredMaxLayoutWidth = copyWidth;
    self.agentHint.preferredMaxLayoutWidth = width - 32;
    NSStackView *body = stack(@[header, self.modePicker, connection, self.agentDivider,
                               self.agentRow, self.agentPicker, self.agentHint],
                              NSUserInterfaceLayoutOrientationVertical, 8);
    [self updatePreview:@"" visible:NO enabled:NO window:NO agent:NO status:@""];
    [body setCustomSpacing:12 afterView:header];
    [body setCustomSpacing:6 afterView:self.agentPicker];
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [root.widthAnchor constraintEqualToConstant:width],
        [body.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-16],
        [body.topAnchor constraintEqualToAnchor:root.topAnchor constant:15],
        [body.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-12],
        [header.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [self.modePicker.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [connection.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [connection.heightAnchor constraintGreaterThanOrEqualToConstant:28],
        [self.agentDivider.widthAnchor constraintEqualToConstant:width - 32],
        [self.agentPicker.widthAnchor constraintEqualToConstant:width - 32],
        [self.agentRow.widthAnchor constraintEqualToConstant:width - 32],
        [self.agentHint.widthAnchor constraintEqualToConstant:width - 32],
    ]];
    self.keyOrder = @[self.modePicker, self.contextButton, self.agentSwitch, self.agentHelpButton, self.agentPicker,
                      self.displayButton, self.detailsButton, self.moreButton];
    for (NSUInteger i = 0; i < self.keyOrder.count; ++i) {
        self.keyOrder[i].nextKeyView = self.keyOrder[(i + 1) % self.keyOrder.count];
    }
}

- (NSStackView *)makeAgentControls {
    self.agentDivider = [[NSBox alloc] init];
    self.agentDivider.boxType = NSBoxSeparator;
    self.agentSwitch = [[NSSwitch alloc] init];
    [self.agentSwitch setAccessibilityLabel:L(@"preview.agent")];
    [self.agentSwitch setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                              forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.agentTitle = [NSTextField wrappingLabelWithString:L(@"preview.agent")];
    self.agentTitle.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    self.agentHelpButton = iconButton(L(@"preview.accessInfo"), @"info.circle", L(@"preview.agentHint"));
    [self.agentHelpButton setButtonType:NSButtonTypePushOnPushOff];
    self.agentHelpButton.alternateImage = [NSImage imageWithSystemSymbolName:@"info.circle.fill" accessibilityDescription:nil];
    self.agentHelpButton.contentTintColor = NSColor.secondaryLabelColor;
    NSStackView *heading = stack(@[self.agentTitle, self.agentHelpButton], NSUserInterfaceLayoutOrientationHorizontal, 0);
    self.agentStatus = [NSTextField wrappingLabelWithString:@""];
    self.agentStatus.font = [NSFont systemFontOfSize:12];
    self.agentStatus.textColor = NSColor.secondaryLabelColor;
    NSStackView *copy = stack(@[heading, self.agentStatus], NSUserInterfaceLayoutOrientationVertical, 0);
    self.agentRow = stack(@[copy, self.agentSwitch], NSUserInterfaceLayoutOrientationHorizontal, 8);
    self.agentPicker = [NSSegmentedControl segmentedControlWithLabels:@[L(@"preview.foreground"), L(@"preview.background")]
                                                        trackingMode:NSSegmentSwitchTrackingSelectOne target:nil action:NULL];
    self.agentPicker.segmentStyle = NSSegmentStyleRounded;
    self.agentPicker.segmentDistribution = NSSegmentDistributionFillEqually;
    self.agentPicker.selectedSegmentBezelColor = NSColor.controlAccentColor;
    [self.agentPicker setAccessibilityLabel:L(@"preview.presentation")];
    [self.agentPicker setImage:[NSImage imageWithSystemSymbolName:@"macwindow" accessibilityDescription:nil] forSegment:0];
    [self.agentPicker setImage:[NSImage imageWithSystemSymbolName:@"square.on.square" accessibilityDescription:nil] forSegment:1];
    [self.agentPicker setToolTip:L(@"preview.hint") forSegment:0];
    [self.agentPicker setToolTip:L(@"preview.backgroundHint") forSegment:1];
    self.agentHint = [NSTextField wrappingLabelWithString:@""];
    self.agentHint.font = [NSFont systemFontOfSize:11];
    self.agentHint.textColor = NSColor.secondaryLabelColor;
    return copy;
}

- (NSView *)makeHeader {
    NSImageView *appIcon = symbolView(35);
    appIcon.image = NSApp.applicationIconImage;
    self.deviceIcon = symbolView(13);
    self.deviceLabel = label(L(@"panel.reading"), 12, NSFontWeightRegular, NSColor.secondaryLabelColor);
    NSStackView *device = stack(@[self.deviceIcon, self.deviceLabel], NSUserInterfaceLayoutOrientationHorizontal, 4);
    NSTextField *title = label(self.title, 15, NSFontWeightSemibold, NSColor.labelColor);
    NSStackView *heading = stack(@[title, device], NSUserInterfaceLayoutOrientationVertical, 3);

    self.moreButton = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
    self.moreButton.bordered = NO;
    self.moreButton.imagePosition = NSImageOnly;
    self.moreButton.toolTip = L(@"panel.more");
    [self.moreButton setAccessibilityLabel:L(@"panel.more")];
    ((NSPopUpButtonCell *)self.moreButton.cell).arrowPosition = NSPopUpNoArrow;
    [self.moreButton.widthAnchor constraintEqualToConstant:30].active = YES;
    [self.moreButton.heightAnchor constraintEqualToConstant:28].active = YES;
    self.moreButton.autoenablesItems = NO;
    [self.moreButton addItemWithTitle:@""];
    self.moreButton.itemArray.firstObject.image = [NSImage imageWithSystemSymbolName:@"ellipsis.circle" accessibilityDescription:nil];
    self.soloPreviewItem = [self.moreButton.menu addItemWithTitle:L(@"preview.solo") action:NULL keyEquivalent:@""];
    self.soloPreviewItem.image = [NSImage imageWithSystemSymbolName:@"macwindow" accessibilityDescription:nil];
    self.stopPreviewItem = [self.moreButton.menu addItemWithTitle:L(@"preview.stopAll") action:NULL keyEquivalent:@""];
    self.stopPreviewItem.image = [NSImage imageWithSystemSymbolName:@"stop.circle" accessibilityDescription:nil];
    self.enrollItem = [self.moreButton.menu addItemWithTitle:L(@"action.enroll") action:NULL keyEquivalent:@""];
    self.enrollItem.image = [NSImage imageWithSystemSymbolName:@"ipad" accessibilityDescription:nil];
    [self.moreButton.menu addItem:NSMenuItem.separatorItem];
    self.quitItem = [self.moreButton.menu addItemWithTitle:[NSString stringWithFormat:L(@"panel.quit"), self.title]
                                                      action:NULL keyEquivalent:@"q"];
    self.quitItem.image = [NSImage imageWithSystemSymbolName:@"power" accessibilityDescription:nil];
    self.displayButton = iconButton(L(@"panel.settings"), @"gearshape", L(@"panel.settingsHint"));
    self.detailsButton = iconButton(L(@"page.details"), @"waveform.path.ecg", L(@"panel.detailsHint"));
    NSStackView *tools = stack(@[self.displayButton, self.detailsButton, self.moreButton],
                               NSUserInterfaceLayoutOrientationHorizontal, 2);
    title.toolTip = self.title;
    title.lineBreakMode = self.deviceLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    return stack(@[appIcon, heading, spacer(), tools], NSUserInterfaceLayoutOrientationHorizontal, 8);
}

- (NSView *)makeConnectionRow {
    self.connectionIcon = symbolView(20);
    self.connectionTitle = [NSTextField wrappingLabelWithString:L(@"panel.checking")];
    self.connectionTitle.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    self.connectionDetail = [NSTextField wrappingLabelWithString:@""];
    self.connectionDetail.font = [NSFont systemFontOfSize:12];
    self.connectionDetail.textColor = NSColor.secondaryLabelColor;
    NSStackView *copy = stack(@[self.connectionTitle, self.connectionDetail], NSUserInterfaceLayoutOrientationVertical, 3);
    // Center the text block at its natural height when a detail line disappears.
    [copy setHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationVertical];
    self.contextButton = [NSButton buttonWithTitle:@"" target:nil action:NULL];
    self.contextButton.controlSize = NSControlSizeRegular;
    self.contextButton.hidden = YES;
    [self.contextButton.widthAnchor constraintGreaterThanOrEqualToConstant:28].active = YES;
    [self.contextButton.heightAnchor constraintGreaterThanOrEqualToConstant:28].active = YES;
    [self.contextButton setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                               forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView *row = stack(@[self.connectionIcon, copy, spacer(), self.contextButton], NSUserInterfaceLayoutOrientationHorizontal, 8);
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
    self.deviceLabel.toolTip = text;
    setSymbol(self.deviceIcon, symbol, connected ? NSColor.controlAccentColor : NSColor.secondaryLabelColor);
}

- (void)updateConnection:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol action:(PanelAction)action compact:(BOOL)compact {
    BOOL hideDetail = compact || !detail.length;
    if ([self.connectionTitle.stringValue isEqualToString:title] && action == self.currentAction &&
        [self.connectionDetail.stringValue isEqualToString:detail] && self.connectionDetail.hidden == hideDetail &&
        self.connectionIcon.image) return;
    self.currentAction = action;
    self.contextButton.hidden = action == PanelActionNone;
    self.contextButton.title = actionTitle(action);
    BOOL linkIcon = compact && action == PanelActionCheckLink;
    self.contextButton.image = linkIcon ? [NSImage imageWithSystemSymbolName:@"link" accessibilityDescription:nil] : nil;
    self.contextButton.imagePosition = linkIcon ? NSImageOnly : NSNoImage;
    self.contextButton.bordered = !linkIcon;
    NSString *actionHelp = action == PanelActionCheckLink ? L(@"panel.linkHint") :
        action == PanelActionRelink ? L(@"control.choose") : detail;
    self.contextButton.toolTip = helpText(self.contextButton.title, actionHelp);
    [self.contextButton setAccessibilityLabel:self.contextButton.title];
    [self.contextButton setAccessibilityHelp:actionHelp];
    self.connectionIcon.toolTip = self.connectionTitle.toolTip = helpText(title, detail);
    [self.connectionTitle setAccessibilityHelp:detail];
    self.connectionTitle.stringValue = title;
    self.connectionDetail.stringValue = detail;
    self.connectionDetail.hidden = hideDetail;
    setSymbol(self.connectionIcon, symbol, NSColor.controlAccentColor);
}

- (void)updatePreview:(NSString *)label visible:(BOOL)visible enabled:(BOOL)enabled
               window:(BOOL)window agent:(BOOL)agent status:(NSString *)status {
    self.agentDivider.hidden = !visible;
    self.agentRow.hidden = !visible;
    self.agentSwitch.enabled = visible && enabled;
    self.agentSwitch.state = agent ? NSControlStateValueOn : NSControlStateValueOff;
    self.agentPicker.hidden = !visible || !agent;
    BOOL canSelect = visible && enabled && agent;
    if (self.agentPicker.enabled != canSelect) self.agentPicker.enabled = canSelect;
    // Setting the current selection again also moves AppKit's keyboard focus.
    NSInteger selected = agent ? (window ? 0 : 1) : -1;
    if (self.agentPicker.selectedSegment != selected) self.agentPicker.selectedSegment = selected;

    self.soloPreviewItem.hidden = !visible;
    self.soloPreviewItem.enabled = visible && enabled;
    NSString *solo = agent ? L(@"preview.switchSolo") : window ? L(@"preview.closeSolo") : L(@"preview.solo");
    if (![self.soloPreviewItem.title isEqual:solo]) self.soloPreviewItem.title = solo;
    self.stopPreviewItem.hidden = !visible || !agent;
    self.stopPreviewItem.enabled = visible && enabled && agent;

    // Keep errors and in-progress states visible. Hide only redundant idle
    // text and move frame dimensions to the disclosure and help tags.
    BOOL idle = !agent && !window && !status.length && [label isEqual:L(@"preview.off")];
    NSString *summary = status.length ? status : label;
    if (!agent && window && !status.length) {
        summary = [NSString stringWithFormat:@"%@ · %@", L(@"preview.soloStatus"), label];
    }
    if (![self.agentStatus.stringValue isEqual:summary]) self.agentStatus.stringValue = summary;
    self.agentStatus.hidden = idle || !summary.length;
    NSString *hint = !agent ? L(@"preview.agentHint") : window ? L(@"preview.hint") : L(@"preview.backgroundHint");
    NSString *help = (idle || (agent && status.length)) ? helpText(label, hint) : hint;
    if (![self.agentHint.stringValue isEqual:help]) {
        self.agentHint.stringValue = help;
        self.agentTitle.toolTip = self.agentSwitch.toolTip = self.agentHelpButton.toolTip = help;
        [self.agentSwitch setAccessibilityHelp:help];
        [self.agentHelpButton setAccessibilityHelp:help];
    }
    if (!visible) self.agentHelpButton.state = NSControlStateValueOff;
    self.agentHint.hidden = !visible || self.agentHelpButton.state != NSControlStateValueOn;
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
        if (control.enabled && !control.isHiddenOrHasHiddenAncestor && [window makeFirstResponder:control]) return YES;
    }
    return NO;
}

@end
