#pragma once
#import <AppKit/AppKit.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import "IPadSender-Swift.h"

static inline NSString *L(NSString *key) { return [ODLanguage.shared text:key]; }
// Mark keys that need to be translated at render time, after a possible language change.
static inline NSString *LKey(NSString *key) { return key; }
