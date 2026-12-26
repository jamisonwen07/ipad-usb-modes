#import "../Sources/USBWake.m"

static void check(BOOL passed, NSString *message) {
    if (!passed) {
        fprintf(stderr, "%s\n", message.UTF8String);
        exit(1);
    }
}

static NSDictionary *usb(int vendor, int product, unsigned location, NSString *serial) {
    return @{@"vendor":@(vendor), @"product":@(product), @"location":@(location), @"serial":serial};
}

int main(void) {
    @autoreleasepool {
        NSString *report = @"Current status for hub 7-1 [05ac:800b Example Hub TEST-HUB, USB 2.10, 2 ports, ppps]\n"
                           "  Port 1: 0503 power highspeed enable connect [05ac:12ab Apple Inc. iPad test-ipad]\n"
                           "  Port 2: 0100 power\n"
                           "Current status for hub 7-2 [05ac:800c Example Hub TEST-HUB, USB 3.20, 2 ports, ppps]\n"
                           "  Port 1: 02a0 power 5gbps Rx.Detect\n"
                           "  Port 2: 0203 power 5gbps U0 enable connect [1234:5678 SSD]\n";
        NSArray *devices = @[usb(0x05ac, 0x800b, 0x07100000, @"TEST-HUB"),
                             usb(0x05ac, 0x800c, 0x07200000, @"TEST-HUB"),
                             usb(0x05ac, 0x12ab, 0x07110000, @"test-ipad")];
        NSString *identifier = @"testipad";
        NSDictionary *target = findTarget(identifier, parseHubs(report, @"Current", YES), devices);
        check([target[@"port"] isEqual:@"1"], @"Expected to select only port 1 on the matched pair.");
        check([target[@"routes"] isEqual:@[@"7-1", @"7-2"]], @"Expected the two related controllers.");
        NSString *blocked = [report stringByReplacingOccurrencesOfString:@"02a0 power 5gbps Rx.Detect"
                                                             withString:@"0203 power 5gbps U0 enable connect"];
        check(!findTarget(identifier, parseHubs(blocked, @"Current", YES), devices), @"An occupied companion port must block the test.");
        NSArray *ambiguous = [devices arrayByAddingObject:usb(0x05ac, 0x800c, 0x07300000, @"TEST-HUB")];
        check(!findTarget(identifier, parseHubs(report, @"Current", YES), ambiguous), @"Repeated hub serials must block the test.");
        NSString *other = [report stringByReplacingOccurrencesOfString:@"test-ipad" withString:@"other-ipad"];
        check(!findTarget(identifier, parseHubs(other, @"Current", YES), devices), @"An unregistered device must not be eligible.");
        NSString *extra = [report stringByAppendingString:@"Current status for hub invalid\n"];
        check(!parseHubs(extra, @"Current", YES), @"An unparsed hub in the scoped report must block the test.");
        check(!findTarget(identifier, parseHubs(report, @"Current", YES), @[devices[0], devices[2]]), @"A missing companion must block the test.");

        NSString *movedReport = @"Current status for hub 7-1 [05ac:800b Example Hub TEST-HUB, USB 2.10, 2 ports, ppps]\n"
                                "  Port 1: 0100 power\n"
                                "  Port 2: 0503 power highspeed enable connect [05ac:12ab Apple Inc. iPad test-ipad]\n"
                                "Current status for hub 7-2 [05ac:800c Example Hub TEST-HUB, USB 3.20, 2 ports, ppps]\n"
                                "  Port 1: 02a0 power 5gbps Rx.Detect\n"
                                "  Port 2: 02a0 power 5gbps Rx.Detect\n";
        NSArray *movedDevices = @[devices[0], devices[1], usb(0x05ac, 0x12ab, 0x07120000, @"test-ipad")];
        NSDictionary *moved = findTarget(identifier, parseHubs(movedReport, @"Current", YES), movedDevices);
        check([moved[@"port"] isEqual:@"2"] && ![moved isEqual:target], @"Changing ports must invalidate the saved target.");
        puts("USB topology checks passed.");
    }
}
