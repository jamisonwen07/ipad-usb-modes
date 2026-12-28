#import <Foundation/Foundation.h>

NSURL *OpenDisplayDeveloperDirectory(void);
NSNumber *OpenDisplayReceiverPasscodeRequired(NSURL *developerDirectory, NSString *identifier);
BOOL OpenDisplayReceiverCanLaunch(NSURL *developerDirectory, NSString *identifier);
NSTask *OpenDisplayReceiverLaunchTask(NSURL *developerDirectory, NSString *identifier);
NSString *PreviewDeviceUUID(NSURL *developerDirectory, NSString *identifier);
