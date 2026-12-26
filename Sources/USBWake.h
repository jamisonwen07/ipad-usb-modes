#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

NSNumber * _Nullable USBDeviceLocation(NSString *identifier);
NSDictionary * _Nullable USBWakeTarget(NSString *identifier);
BOOL USBWakeCycle(NSString *identifier, NSDictionary *target, BOOL (^stillLocked)(void));
NSString *USBWakeTargetDescription(NSDictionary *target);

NS_ASSUME_NONNULL_END
