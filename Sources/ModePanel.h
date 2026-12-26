#import <AppKit/AppKit.h>

@interface ModePanel : NSViewController
@property (nonatomic, readonly) NSSegmentedControl *modePicker;
@property (nonatomic, readonly) NSButton *displayButton;
@property (nonatomic, readonly) NSButton *wakeButton;
@property (nonatomic, readonly) NSButton *receiverButton;
@property (nonatomic, readonly) NSButton *reminderButton;
@property (nonatomic, readonly) NSButton *enrollButton;
@property (nonatomic, readonly) NSButton *quitButton;

- (instancetype)initWithAppTitle:(NSString *)title;
- (void)updateDevice:(NSString *)text symbol:(NSString *)symbol connected:(BOOL)connected;
- (void)updateConnection:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol;
- (void)updateWake:(NSString *)state;
- (void)beginKeyboardNavigation;
- (void)endKeyboardNavigation;
@end
