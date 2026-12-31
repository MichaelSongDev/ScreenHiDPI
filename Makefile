APP := build/ScreenHiDPI.app
BIN := $(APP)/Contents/MacOS/ScreenHiDPI
FLAGS := -fobjc-arc -Wall -Wextra -Werror -O2 -mmacosx-version-min=13.0
LIBS := -framework AppKit -framework ServiceManagement

.PHONY: all list run test
all: $(BIN)

$(BIN): Sources/main.m Sources/Modes.h Sources/Info.plist Makefile
	mkdir -p $(dir $@)
	cp Sources/Info.plist $(APP)/Contents/
	xcrun clang $(FLAGS) Sources/main.m $(LIBS) -o $@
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
