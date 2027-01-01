.DELETE_ON_ERROR:
APP := build/ScreenHiDPI.app
BIN := $(APP)/Contents/MacOS/ScreenHiDPI
FLAGS := -fobjc-arc -Wall -Wextra -Werror -O2 -mmacosx-version-min=13.0
LIBS := -framework AppKit -framework ServiceManagement

VERSION := $(shell /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Sources/Info.plist)
DMG := ScreenHiDPI-$(VERSION)-universal.dmg
DMGBUILD ?= build/package-env/bin/dmgbuild

.PHONY: all list run test dmg
all: $(BIN)

build/AppIcon.icns: Packaging/Artwork.m Makefile
	mkdir -p build/AppIcon.iconset
	xcrun clang $(FLAGS) Packaging/Artwork.m -framework AppKit -o build/artwork
	build/artwork
	iconutil -c icns build/AppIcon.iconset -o $@

$(BIN): Sources/main.m Sources/Modes.h Sources/Info.plist tools/override.py build/AppIcon.icns Makefile
	mkdir -p $(dir $@) $(APP)/Contents/Resources
	cp build/AppIcon.icns tools/override.py $(APP)/Contents/Resources/
	cp Sources/Info.plist $(APP)/Contents/
	xcrun clang $(FLAGS) -arch arm64 -arch x86_64 Sources/main.m $(LIBS) -o $@
	lipo $@ -verify_arch arm64 x86_64
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

list: $(BIN)
	$(BIN) --list

run: $(BIN)
	open $(APP)

test: $(BIN)
	xcrun clang $(FLAGS) Tests/modes.m -framework AppKit -o build/modes-test
	build/modes-test
	python3 -m unittest discover -s Tests -v

dmg: test
	$(DMGBUILD) -s Packaging/dmg.py ScreenHiDPI build/$(DMG)
	hdiutil verify build/$(DMG)
	cd build && shasum -a 256 $(DMG) > $(DMG).sha256
