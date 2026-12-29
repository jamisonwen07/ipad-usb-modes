#import <AppKit/AppKit.h>

typedef NS_ENUM(NSInteger, PanelAction) {
    PanelActionNone, PanelActionEnroll, PanelActionPermissions, PanelActionRetry,
    PanelActionCheckLink, PanelActionChooseSource, PanelActionDevice, PanelActionRelink
};

@interface ModePanel : NSViewController
@property (nonatomic, readonly) NSSegmentedControl *modePicker;
@property (nonatomic, readonly) NSButton *displayButton;
@property (nonatomic, readonly) NSButton *detailsButton;
@property (nonatomic, readonly) NSButton *contextButton;
@property (nonatomic, readonly) NSMenuItem *stopPreviewItem;
@property (nonatomic, readonly) NSMenuItem *soloPreviewItem;
@property (nonatomic, readonly) NSSegmentedControl *agentPicker;
@property (nonatomic, readonly) NSSwitch *agentSwitch;
@property (nonatomic, readonly) NSButton *agentHelpButton;
@property (nonatomic, readonly) NSPopUpButton *moreButton;
@property (nonatomic, readonly) NSMenuItem *enrollItem;
@property (nonatomic, readonly) NSMenuItem *quitItem;
@property (nonatomic, readonly) PanelAction currentAction;

- (void)updateDevice:(NSString *)text symbol:(NSString *)symbol connected:(BOOL)connected;
- (void)updateConnection:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol action:(PanelAction)action compact:(BOOL)compact;
- (void)updatePreview:(NSString *)label visible:(BOOL)visible enabled:(BOOL)enabled
               window:(BOOL)window agent:(BOOL)agent status:(NSString *)status;
- (void)beginKeyboardNavigation;
- (void)endKeyboardNavigation;
@end
