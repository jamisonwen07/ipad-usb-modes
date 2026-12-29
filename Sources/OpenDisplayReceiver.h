#import <Foundation/Foundation.h>

// Fallback on the serial probe queue when MobileDevice temporarily cannot read the lock state.
NSNumber *OpenDisplayReceiverPasscodeRequired(NSString *identifier, BOOL wireless);
BOOL EnablePairedWiFi(NSString *identifier);
