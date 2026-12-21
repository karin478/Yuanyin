CC := xcrun clang
FLAGS := -mmacosx-version-min=14.2 -Wall -Wextra -Werror -O2 -ISources
OBJC := $(FLAGS) -fobjc-arc -framework Foundation -framework CoreAudio
HEADERS := $(wildcard Sources/*.h)
CORE := Sources/Graph.m Sources/AudioInfo.m Sources/Render.c Sources/Bridge.m
TESTS := build/CleanupTests build/Detection build/RenderTests build/GuardTests build/BridgeTests build/ControllerTests
APP := build/Yuanyin.app
BIN := $(APP)/Contents/MacOS/Yuanyin
.PHONY: all test app verify package check-hardware
all: verify
build:
	mkdir -p build
test: $(TESTS)
	@for t in $(TESTS); do ./$$t || exit 1; done
	bash Tests/ReleaseTests.sh
	ruby Tests/WorkflowTests.rb
build/RenderTests build/GuardTests: build/%: Tests/%.c Sources/Render.c $(HEADERS) | build
	$(CC) $(FLAGS) -fsanitize=undefined,bounds -fsanitize-trap=all $(filter %.c,$^) -o $@
build/Detection: Tests/Detection.m Sources/AudioInfo.m $(HEADERS) | build
	$(CC) $(OBJC) $(filter %.m,$^) -o $@
build/CleanupTests build/BridgeTests build/Prepare build/ControllerTests: build/%: Tests/%.m $(CORE) Sources/Controller.m $(HEADERS) | build
	$(CC) $(OBJC) $(filter %.m %.c,$^) -o $@
check-hardware: build/Prepare
	./build/Prepare
app: $(BIN)
build/AppIcon.icns: Resources/AppIcon.png scripts/icon.sh | build
	bash scripts/icon.sh
$(BIN): Sources/App.m Sources/Controller.m $(CORE) $(HEADERS) Resources/Info.plist $(wildcard Resources/*.lproj/*.strings) build/AppIcon.icns VERSION LICENSE Makefile
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	bash scripts/check-tag.sh "v$$(cat VERSION)"
	plutil -replace CFBundleShortVersionString -string "$$(cat VERSION)" $(APP)/Contents/Info.plist
	plutil -replace CFBundleVersion -string "$$(cat VERSION)" $(APP)/Contents/Info.plist
	cp build/AppIcon.icns LICENSE $(APP)/Contents/Resources/
	cp -R Resources/*.lproj $(APP)/Contents/Resources/
	$(CC) $(OBJC) -arch arm64 -arch x86_64 -framework AppKit -framework ServiceManagement $(filter %.m %.c,$^) -o $@
	codesign --sign - --force --timestamp=none --options runtime $(APP)
verify: test app
	bash Tests/BundleTests.sh
package: verify
	bash scripts/package.sh
