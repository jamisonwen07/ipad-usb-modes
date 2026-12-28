APP := build/iPad USB 模式切換.app
INSTALLED_APP ?= $(HOME)/Applications/iPad USB 模式切換.app
SOURCES := Sources/main.m Sources/USBWake.m Sources/ModePanel.m Sources/DisplayReminder.m Sources/OpenDisplayReceiver.m
HEADERS := $(wildcard Sources/*.h)
VENDOR := Vendor/OpenDisplay
BRIDGE := $(VENDOR)/Mac/CGVirtualDisplayPrivate.h
SWIFT := $(wildcard Sources/*.swift $(VENDOR)/Mac/*.swift $(VENDOR)/Shared/*.swift)
APP_ICON := Resources/AppIcon.icns
ARCH ?= $(shell uname -m)
OBJ := build/$(ARCH)
TARGET := $(ARCH)-apple-macosx14.0
CFLAGS := -fobjc-arc -target $(TARGET) -Wall -Wextra -Werror
SWIFTFLAGS := -swift-version 5 -target $(TARGET) -module-cache-path build/ModuleCache -parse-as-library -import-objc-header $(BRIDGE)
OBJECTS := $(patsubst Sources/%.m,$(OBJ)/%.o,$(SOURCES))
LICENSES := LICENSE LICENSE-MIT ThirdPartyNotices.txt
BIN := $(OBJ)/iPadUSBModes

.PHONY: all universal binary package test check-opendisplay pin-signing check-signing verify-update test-signing preview-input
all: binary
	$(MAKE) package EXECUTABLE=$(BIN)

binary: $(BIN)

$(OBJ)/Sender.o: $(SWIFT) $(BRIDGE) Makefile
	mkdir -p $(OBJ)
	xcrun swiftc $(SWIFTFLAGS) -O -whole-module-optimization -module-name IPadSender -emit-module-path $(OBJ)/IPadSender.swiftmodule -emit-objc-header-path $(OBJ)/IPadSender-Swift.h -emit-object $(SWIFT) -o $@

$(OBJ)/%.o: Sources/%.m $(HEADERS) $(OBJ)/Sender.o Makefile
	xcrun clang $(CFLAGS) -I$(OBJ) -c $< -o $@

$(BIN): $(OBJECTS) $(OBJ)/Sender.o
	xcrun swiftc -target $(TARGET) -module-cache-path build/ModuleCache -framework AppKit -framework IOKit $^ -o $@

universal:
	$(MAKE) binary ARCH=arm64
	$(MAKE) binary ARCH=x86_64
	xcrun lipo -create build/arm64/iPadUSBModes build/x86_64/iPadUSBModes -output build/iPadUSBModes-universal
	$(MAKE) package EXECUTABLE=build/iPadUSBModes-universal

pin-signing:
	@./Scripts/signing.sh pin "$(IDENTITY)"

check-signing:
	@./Scripts/signing.sh check

package: check-signing Info.plist $(APP_ICON) $(LICENSES) preview-input
	@./Scripts/package.sh "$(EXECUTABLE)" "$(INSTALLED_APP)"

verify-update:
	@./Scripts/signing.sh compare "$(INSTALLED_APP)" "$(APP)"

test-signing: check-signing
	@./Tests/SigningTests.sh "$(INSTALLED_APP)" "$(APP)"

$(OBJ)/usb-wake-tests: Tests/USBWakeTests.m Sources/USBWake.m Sources/USBWake.h Makefile
	mkdir -p $(OBJ)
	xcrun clang $(CFLAGS) -framework Foundation -framework IOKit $< -o $@

$(OBJ)/sender-tests: Tests/SenderTests.swift $(SWIFT) $(BRIDGE) Makefile
	mkdir -p $(OBJ)
	xcrun swiftc $(SWIFTFLAGS) -D DEBUG -whole-module-optimization $(SWIFT) $< -o $@

test: $(OBJ)/usb-wake-tests $(OBJ)/sender-tests
	$(OBJ)/usb-wake-tests
	$(OBJ)/sender-tests

check-opendisplay:
	./Scripts/check-opendisplay.sh

.PHONY: test-video
test-video: $(OBJ)/sender-tests
	$(OBJ)/sender-tests --video
	python3 Tests/Loopback.py $(OBJ)/sender-tests

.PHONY: test-ui
$(OBJ)/panel-tests: Tests/PanelTests.m $(OBJ)/ModePanel.o $(OBJ)/Sender.o
	xcrun clang $(CFLAGS) -I$(OBJ) -c $< -o $(OBJ)/PanelTests.o
	xcrun swiftc -target $(TARGET) -module-cache-path build/ModuleCache -framework AppKit $(OBJ)/PanelTests.o $(OBJ)/ModePanel.o $(OBJ)/Sender.o -o $@

test-ui: $(OBJ)/panel-tests
	@for lang in $(basename $(notdir $(wildcard Resources/*.lproj))); do $(OBJ)/panel-tests -AppLanguage $$lang || exit 1; done

.PHONY: check-localizations test-resources
check-localizations:
	python3 Scripts/check-localizations.py

# Command-line test targets use their executable directory as the main bundle.
test-resources: check-localizations
	mkdir -p "$(OBJ)"
	cp -R Resources/*.lproj "$(OBJ)/"

package: check-localizations
test test-video test-ui: test-resources

# The optional arm64 helper is isolated from the Universal app. Older Xcode
# installations still build and run the view-only preview.
DEV_FRAMEWORKS := /Library/Developer/PrivateFrameworks
INPUT := build/preview-input
INPUT_FLAGS := -target arm64-apple-macosx14.0 -module-cache-path build/ModuleCache
ifneq ($(wildcard $(DEV_FRAMEWORKS)/CoreDevice.framework/Frameworks/UniversalHID.framework/UniversalHID),)
preview-input: $(INPUT)/PreviewInput

$(INPUT)/PreviewInput: $(wildcard InputBridge/*.swift) Sources/PreviewGeometry.swift Makefile
	mkdir -p $(INPUT)
	xcrun swiftc $(INPUT_FLAGS) -enable-library-evolution -emit-module -module-name UniversalHID InputBridge/UniversalHID.swift -o $(INPUT)/UniversalHID.swiftmodule
	xcrun swiftc $(INPUT_FLAGS) -I $(INPUT) -enable-library-evolution -emit-module -module-name CoreDevice InputBridge/CoreDevice.swift -o $(INPUT)/CoreDevice.swiftmodule
	xcrun swiftc $(INPUT_FLAGS) -parse-as-library -I $(INPUT) -F$(DEV_FRAMEWORKS) -F$(DEV_FRAMEWORKS)/CoreDevice.framework/Frameworks \
		-framework CoreDevice -framework CoreDeviceUtilities -framework UniversalHID InputBridge/PreviewInput.swift Sources/PreviewGeometry.swift -o $@
else
preview-input:
	@echo 'Compatible CoreDevice not found. Building with view-only preview.'
endif
