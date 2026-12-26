#import "USBWake.h"
#import <IOKit/IOKitLib.h>

static NSString *normalizedSerial(NSString *serial) {
    return [[serial stringByReplacingOccurrencesOfString:@"-" withString:@""] lowercaseString];
}

static NSArray<NSDictionary *> *registryDevices(void) {
    io_iterator_t iterator;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &iterator) != KERN_SUCCESS) {
        return @[];
    }
    NSMutableArray *devices = [NSMutableArray array];
    io_service_t entry;
    while ((entry = IOIteratorNext(iterator))) {
        NSNumber *vendor = CFBridgingRelease(IORegistryEntryCreateCFProperty(entry, CFSTR("idVendor"), NULL, 0));
        NSNumber *product = CFBridgingRelease(IORegistryEntryCreateCFProperty(entry, CFSTR("idProduct"), NULL, 0));
        NSNumber *location = CFBridgingRelease(IORegistryEntryCreateCFProperty(entry, CFSTR("locationID"), NULL, 0));
        NSString *serial = CFBridgingRelease(IORegistryEntryCreateCFProperty(entry, CFSTR("USB Serial Number"), NULL, 0));
        IOObjectRelease(entry);
        if (vendor && product && location.unsignedIntValue && serial.length) {
            [devices addObject:@{@"vendor": vendor, @"product": product, @"location": location, @"serial": serial}];
        }
    }
    IOObjectRelease(iterator);
    return devices;
}

static NSNumber *deviceLocation(NSString *identifier, NSArray<NSDictionary *> *devices) {
    if (!identifier.length) return nil;
    NSNumber *location = nil;
    for (NSDictionary *device in devices) {
        if ([device[@"vendor"] intValue] != 0x05ac || ![normalizedSerial(device[@"serial"]) isEqualToString:identifier]) continue;
        if (location) return nil;
        location = device[@"location"];
    }
    return location;
}

NSNumber *USBDeviceLocation(NSString *identifier) {
    return deviceLocation(identifier, registryDevices());
}

static NSString *runUhubctl(NSArray<NSString *> *arguments) {
    NSString *path = nil;
    for (NSString *candidate in @[@"/opt/homebrew/bin/uhubctl", @"/usr/local/bin/uhubctl", @"/opt/local/bin/uhubctl"]) {
        if ([NSFileManager.defaultManager isExecutableFileAtPath:candidate]) {
            path = candidate;
            break;
        }
    }
    if (!path) return nil;
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:path];
    task.arguments = arguments;
    task.environment = @{@"LANG": @"C", @"LC_ALL": @"C"};
    NSPipe *pipe = NSPipe.pipe;
    task.standardOutput = pipe;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    if (![task launchAndReturnError:NULL]) return nil;
    NSData *output = [pipe.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];
    if (task.terminationStatus != 0) return nil;
    return [[NSString alloc] initWithData:output encoding:NSUTF8StringEncoding];
}

static NSArray<NSString *> *captures(NSString *line, NSRegularExpression *expression) {
    NSTextCheckingResult *match = [expression firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
    if (!match) return nil;
    NSMutableArray *result = [NSMutableArray array];
    for (NSUInteger index = 1; index < match.numberOfRanges; index++) {
        [result addObject:[line substringWithRange:[match rangeAtIndex:index]]];
    }
    return result;
}

static NSNumber *registryLocation(NSString *route, NSUInteger port) {
    NSArray *parts = [[route stringByReplacingOccurrencesOfString:@"-" withString:@"."] componentsSeparatedByString:@"."];
    if (parts.count < 2 || parts.count > (port ? 6 : 7) || [parts[0] integerValue] > 255 || port > 15) return nil;
    uint32_t location = (uint32_t)[parts[0] intValue] << 24;
    for (NSUInteger index = 1; index < parts.count; index++) {
        NSInteger hop = [parts[index] integerValue];
        if (hop < 1 || hop > 15) return nil;
        location |= (uint32_t)hop << (24 - 4 * index);
    }
    if (port) location |= (uint32_t)port << (24 - 4 * parts.count);
    return @(location);
}

static NSArray<NSDictionary *> *parseHubs(NSString *report, NSString *phase, BOOL strict) {
    static NSRegularExpression *hubPattern, *portPattern;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        hubPattern = [NSRegularExpression regularExpressionWithPattern:
            @"^([0-9]+-[0-9]+(?:\\.[0-9]+)*) \\[([0-9a-f]{4}):([0-9a-f]{4}) .+, USB ([23])\\.[0-9]+, ([0-9]+) ports?, ppps\\]$"
            options:0 error:nil];
        portPattern = [NSRegularExpression regularExpressionWithPattern:@"^  Port ([1-9][0-9]*): (.+)$" options:0 error:nil];
    });
    if (!report.length) return nil;
    NSString *prefix = [phase stringByAppendingString:@" status for hub "];
    NSMutableArray *result = [NSMutableArray array];
    NSMutableDictionary *ports = nil;
    for (NSString *line in [report componentsSeparatedByString:@"\n"]) {
        if ([line hasPrefix:@"Current status for hub "] || [line hasPrefix:@"New status for hub "]) {
            ports = nil;
            if (![line hasPrefix:prefix]) continue;
            NSArray *groups = captures([line substringFromIndex:prefix.length], hubPattern);
            if (!groups) {
                if (strict) return nil;
                continue;
            }
            ports = [NSMutableDictionary dictionary];
            [result addObject:@{@"route":groups[0], @"vendor":groups[1], @"product":groups[2],
                                @"speed":groups[3], @"count":groups[4], @"ports":ports}];
        } else if (ports && [line hasPrefix:@"  Port "]) {
            NSArray *groups = captures(line, portPattern);
            if (!groups || ports[groups[0]]) return nil;
            ports[groups[0]] = groups[1];
        }
    }
    return result;
}

static BOOL powered(NSString *status) {
    NSString *flags = [[status componentsSeparatedByString:@" ["] firstObject];
    return [[flags componentsSeparatedByString:@" "] containsObject:@"power"];
}

static BOOL emptyPort(NSString *status) {
    if (!powered(status) || [status containsString:@"["]) return NO;
    NSArray *flags = [status componentsSeparatedByString:@" "];
    return ![flags containsObject:@"connect"] && ![flags containsObject:@"enable"] &&
        ([status hasSuffix:@" power"] || [status hasSuffix:@" Rx.Detect"]);
}

static BOOL attachedIPad(NSString *status, NSString *identifier) {
    if (!powered(status) || ![status containsString:@" connect [05ac:"] || ![status hasSuffix:@"]"]) return NO;
    NSString *lastWord = [[status substringToIndex:status.length - 1] componentsSeparatedByString:@" "].lastObject;
    return [normalizedSerial(lastWord) isEqualToString:identifier];
}

static NSDictionary *hubIdentity(NSDictionary *hub, NSArray<NSDictionary *> *devices) {
    NSNumber *location = registryLocation(hub[@"route"], 0);
    for (NSDictionary *device in devices) {
        if (![device[@"location"] isEqual:location]) continue;
        if (![hub[@"vendor"] isEqualToString:[NSString stringWithFormat:@"%04x", [device[@"vendor"] unsignedIntValue]]] ||
            ![hub[@"product"] isEqualToString:[NSString stringWithFormat:@"%04x", [device[@"product"] unsignedIntValue]]]) continue;
        return device;
    }
    return nil;
}

static NSDictionary *findTarget(NSString *identifier, NSArray<NSDictionary *> *hubs, NSArray<NSDictionary *> *devices) {
    NSNumber *location = deviceLocation(identifier, devices);
    if (!location) return nil;
    NSDictionary *attachedHub = nil;
    NSString *port = nil;
    for (NSDictionary *hub in hubs) {
        NSDictionary *ports = hub[@"ports"];
        for (NSString *portNumber in ports) {
            if (!attachedIPad(ports[portNumber], identifier)) continue;
            if (attachedHub || ![registryLocation(hub[@"route"], portNumber.integerValue) isEqual:location]) return nil;
            attachedHub = hub;
            port = portNumber;
        }
    }
    if (!attachedHub) return nil;
    NSDictionary *attachedHubID = hubIdentity(attachedHub, devices);
    NSString *serial = attachedHubID[@"serial"];
    if (!serial.length) return nil;
    NSUInteger serialMatches = 0;
    for (NSDictionary *device in devices) {
        if ([device[@"serial"] isEqual:serial]) serialMatches++;
    }
    if (serialMatches != 2) return nil;

    NSDictionary *companion = nil;
    for (NSDictionary *hub in hubs) {
        if ([hub[@"speed"] isEqual:attachedHub[@"speed"]] || ![hub[@"vendor"] isEqual:attachedHub[@"vendor"]] ||
            ![hub[@"count"] isEqual:attachedHub[@"count"]]) continue;
        NSDictionary *candidateID = hubIdentity(hub, devices);
        if (![candidateID[@"serial"] isEqual:serial]) continue;
        if (companion || !emptyPort(hub[@"ports"][port])) return nil;
        companion = hub;
    }
    if (!companion) return nil;

    NSDictionary *usb2 = [attachedHub[@"speed"] isEqual:@"2"] ? attachedHub : companion;
    NSDictionary *usb3 = usb2 == attachedHub ? companion : attachedHub;
    NSArray *identities = @[hubIdentity(usb2, devices), hubIdentity(usb3, devices)];
    return @{@"location":location, @"port":port, @"attachedRoute":attachedHub[@"route"],
             @"routes":@[usb2[@"route"], usb3[@"route"]], @"hubs":identities};
}

static NSArray<NSDictionary *> *scopedHubs(NSDictionary *target, NSArray<NSString *> *action, NSString *phase) {
    NSUInteger index = [target[@"routes"] indexOfObject:target[@"attachedRoute"]];
    NSDictionary *identity = target[@"hubs"][index];
    NSString *vendorProduct = [NSString stringWithFormat:@"%04x:%04x",
                               [identity[@"vendor"] unsignedIntValue], [identity[@"product"] unsignedIntValue]];
    NSArray *base = @[@"-l", target[@"attachedRoute"], @"-n", vendorProduct, @"-p", target[@"port"]];
    if (action) base = [base arrayByAddingObjectsFromArray:action];
    return parseHubs(runUhubctl(base), phase, YES);
}

static BOOL matchesTarget(NSDictionary *target, NSArray<NSDictionary *> *hubs) {
    if (hubs.count != 2) return NO;
    NSArray *devices = registryDevices();
    NSArray *routes = target[@"routes"];
    NSArray *identities = target[@"hubs"];
    for (NSDictionary *hub in hubs) {
        NSUInteger index = [routes indexOfObject:hub[@"route"]];
        if (index == NSNotFound || ![identities[index] isEqual:hubIdentity(hub, devices)] ||
            ![[hub[@"ports"] allKeys] isEqual:@[target[@"port"]]]) return NO;
    }
    return ![hubs[0][@"route"] isEqual:hubs[1][@"route"]];
}

NSDictionary *USBWakeTarget(NSString *identifier) {
    NSArray *hubs = parseHubs(runUhubctl(@[]), @"Current", NO);
    NSDictionary *target = findTarget(identifier, hubs, registryDevices());
    if (!target) return nil;
    NSArray *scoped = scopedHubs(target, nil, @"Current");
    if (!matchesTarget(target, scoped) || ![target isEqual:findTarget(identifier, scoped, registryDevices())]) return nil;
    return target;
}

NSString *USBWakeTargetDescription(NSDictionary *target) {
    NSArray *routes = target[@"routes"];
    return [NSString stringWithFormat:@"USB %@ / %@ · Port %@", routes[0], routes[1], target[@"port"]];
}

BOOL USBWakeCycle(NSString *identifier, NSDictionary *target, BOOL (^stillLocked)(void)) {
    if (![target isEqual:USBWakeTarget(identifier)] || !stillLocked()) return NO;

    // uhubctl holds both controllers open for a single off/on cycle, including the delay.
    // Its read-only query above verified exactly these two controllers and one port.
    NSArray *off = scopedHubs(target, @[@"-a", @"cycle", @"-d", @"2"], @"New");
    // The tool prints two "New" sections per hub, one per action. Query the final
    // live power state independently. Only repair a port whose hub still matches.
    NSArray *after = scopedHubs(target, nil, @"Current");
    BOOL restored = matchesTarget(target, after);
    if (!restored) return NO;
    for (NSDictionary *hub in after) {
        if (powered(hub[@"ports"][target[@"port"]])) continue;
        NSUInteger index = [target[@"routes"] indexOfObject:hub[@"route"]];
        NSDictionary *identity = target[@"hubs"][index];
        NSString *vendorProduct = [NSString stringWithFormat:@"%04x:%04x",
                                   [identity[@"vendor"] unsignedIntValue], [identity[@"product"] unsignedIntValue]];
        runUhubctl(@[@"-e", @"-l", hub[@"route"], @"-n", vendorProduct, @"-p", target[@"port"], @"-a", @"on"]);
    }
    after = scopedHubs(target, nil, @"Current");
    if (!matchesTarget(target, after)) return NO;
    NSMutableSet *poweredOff = [NSMutableSet set];
    for (NSDictionary *hub in off) {
        if ([hub[@"ports"][target[@"port"]] hasSuffix:@" off"]) [poweredOff addObject:hub[@"route"]];
    }
    for (NSDictionary *hub in after) {
        if (!powered(hub[@"ports"][target[@"port"]]) || ![poweredOff containsObject:hub[@"route"]]) return NO;
    }
    return YES;
}
