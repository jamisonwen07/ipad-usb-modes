#import <AppKit/AppKit.h>
#import "OpenDisplayReceiver.h"

NSURL *OpenDisplayDeveloperDirectory(void) {
    NSURL *xcode = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:@"com.apple.dt.Xcode"];
    NSURL *directory = [xcode URLByAppendingPathComponent:@"Contents/Developer" isDirectory:YES];
    NSURL *tool = [directory URLByAppendingPathComponent:@"usr/bin/devicectl" isDirectory:NO];
    return tool && [NSFileManager.defaultManager isExecutableFileAtPath:tool.path] ? directory : nil;
}

static NSTask *deviceTask(NSURL *developerDirectory, NSArray<NSString *> *arguments) {
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/xcrun" isDirectory:NO];
    task.arguments = [@[@"devicectl"] arrayByAddingObjectsFromArray:arguments];
    NSMutableDictionary<NSString *, NSString *> *environment = [NSProcessInfo.processInfo.environment mutableCopy];
    environment[@"DEVELOPER_DIR"] = developerDirectory.path;
    task.environment = environment;
    task.standardInput = NSFileHandle.fileHandleWithNullDevice;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    task.standardOutput = NSFileHandle.fileHandleWithNullDevice;
    return task;
}

static NSDictionary *deviceInfo(NSURL *developerDirectory, NSString *identifier, NSString *kind) {
    NSTask *task = deviceTask(developerDirectory, @[@"device", @"info", kind, @"--device", identifier,
                                                    @"--timeout", @"6", @"--json-output", @"-"]);
    NSPipe *output = [NSPipe pipe];
    task.standardOutput = output;
    if (![task launchAndReturnError:NULL]) return nil;
    NSData *data = [output.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];
    if (task.terminationStatus != 0 || !data.length) return nil;

    id response = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![response isKindOfClass:NSDictionary.class]) return nil;
    id result = response[@"result"];
    return [result isKindOfClass:NSDictionary.class] ? result : nil;
}

NSNumber *OpenDisplayReceiverPasscodeRequired(NSURL *developerDirectory, NSString *identifier) {
    id value = deviceInfo(developerDirectory, identifier, @"lockState")[@"passcodeRequired"];
    return value && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID() ? value : nil;
}

static BOOL pairedAndUnlocked(NSDictionary *details, NSURL *developerDirectory, NSString *identifier) {
    NSDictionary *connection = details[@"connectionProperties"];
    return [details[@"hardwareProperties"][@"deviceType"] isEqual:@"iPad"] &&
           [details[@"deviceProperties"][@"developerModeStatus"] isEqual:@"enabled"] &&
           [connection[@"pairingState"] isEqual:@"paired"] &&
           [connection[@"transportType"] isEqual:@"wired"] &&
           [OpenDisplayReceiverPasscodeRequired(developerDirectory, identifier) isEqual:@NO];
}

BOOL OpenDisplayReceiverCanLaunch(NSURL *developerDirectory, NSString *identifier) {
    return pairedAndUnlocked(deviceInfo(developerDirectory, identifier, @"details"), developerDirectory, identifier);
}

NSString *PreviewDeviceUUID(NSURL *developerDirectory, NSString *identifier) {
    NSDictionary *details = deviceInfo(developerDirectory, identifier, @"details");
    id udid = details[@"hardwareProperties"][@"udid"];
    id uuid = details[@"identifier"];
    if (![udid isKindOfClass:NSString.class] || ![uuid isKindOfClass:NSString.class] ||
        ![[[udid stringByReplacingOccurrencesOfString:@"-" withString:@""] lowercaseString] isEqual:identifier] ||
        ![details[@"deviceProperties"][@"ddiServicesAvailable"] isEqual:@YES] ||
        !pairedAndUnlocked(details, developerDirectory, identifier)) return nil;
    return [[NSUUID alloc] initWithUUIDString:uuid].UUIDString;
}

NSTask *OpenDisplayReceiverLaunchTask(NSURL *developerDirectory, NSString *identifier) {
    return deviceTask(developerDirectory, @[@"device", @"process", @"launch", @"--activate",
                                             @"--device", identifier, @"--timeout", @"12",
                                             @"com.peetzweg.opensidecar.ios"]);
}
