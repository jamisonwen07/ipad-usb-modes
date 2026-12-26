#import <AppKit/AppKit.h>

@interface DisplayReminder : NSPanel
@property (nonatomic, readonly) NSButton *suppressionButton;
- (void)refreshLanguage;
@end
