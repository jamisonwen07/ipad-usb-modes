#import "OpenDisplayReceiver.h"

static NSString *deviceRequest(NSString *identifier, NSArray<NSString *> *arguments) {
    NSURL *helper = [NSBundle.mainBundle URLForAuxiliaryExecutable:@"PreviewInput"];
    if (!helper || !identifier.length || identifier.length > 42) return nil;
    NSTask *task = [NSTask new];
    task.executableURL = helper;
    task.arguments = arguments;
    NSPipe *input = [NSPipe pipe], *output = [NSPipe pipe];
    task.standardInput = input;
    task.standardOutput = output;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    NSData *line = [[identifier stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    if (![input.fileHandleForWriting writeData:line error:NULL]) return nil;
    [input.fileHandleForWriting closeFile];
    if (![task launchAndReturnError:NULL]) return nil;
    NSData *data = [output.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];
    if (task.terminationStatus != 0) return nil;
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

BOOL EnablePairedWiFi(NSString *identifier) {
    return [deviceRequest(identifier, @[@"--enable-wifi"]) isEqual:@"enabled\n"];
}

NSNumber *OpenDisplayReceiverPasscodeRequired(NSString *identifier, BOOL wireless) {
    NSString *state = deviceRequest(identifier, wireless ? @[@"--lock", @"--wifi"] : @[@"--lock"]);
    if ([state isEqual:@"locked\n"]) return @YES;
    if ([state isEqual:@"unlocked\n"]) return @NO;
    return nil;
}
