APP := Lichen/Build/Lichen.app
EXT := $(APP)/Contents/PlugIns/LichenExtension.appex
PLISTS := $(APP)/Contents/Info.plist $(EXT)/Contents/Info.plist
INSTALL_DIR ?= /Applications
override DEST := $(INSTALL_DIR)/Lichen.app
MIN_OS := 14.0
IDENTITY ?= -

CLANG := xcrun --sdk macosx clang -arch arm64 -mmacosx-version-min=$(MIN_OS) -O2 -Wall -Wextra -fobjc-arc \
  -framework AppKit -framework Foundation
RENDERER := Lichen/Extension.m -framework ScreenSaver -framework CoreGraphics -framework QuartzCore
SIGN := codesign --force --options runtime --sign "$(IDENTITY)"

.SILENT:
.PHONY: app install test test-window clean
app: Lichen/thumbnail.bmp
	mkdir -p $(APP)/Contents/{MacOS,Resources} $(EXT)/Contents/{MacOS,Resources}
	plutil -extract App xml1 -o $(APP)/Contents/Info.plist Lichen/Info.plist
	plutil -extract Extension xml1 -o $(EXT)/Contents/Info.plist Lichen/Info.plist
	plutil -extract Entitlements xml1 -o Lichen/Build/Extension.entitlements Lichen/Info.plist
	plutil -insert CFBundleShortVersionString -string 1.1.0 $(PLISTS)
	plutil -insert CFBundleVersion -string 2 $(PLISTS)
	plutil -insert LSMinimumSystemVersion -string $(MIN_OS) $(PLISTS)

	sips -s format icns -z 512 512 $< --out $(APP)/Contents/Resources/Lichen.icns >/dev/null
	sips -s format png -z 65 107 -s dpiWidth 72 -s dpiHeight 72 $< --out $(EXT)/Contents/Resources/thumbnail.png >/dev/null
	sips -s format png -z 130 214 -s dpiWidth 144 -s dpiHeight 144 $< --out $(EXT)/Contents/Resources/thumbnail@2x.png >/dev/null
	$(CLANG) Lichen/App.m -o $(APP)/Contents/MacOS/Lichen
	$(CLANG) -fapplication-extension -Wl,-e,_NSExtensionMain $(RENDERER) -o $(EXT)/Contents/MacOS/LichenExtension
	$(SIGN) --entitlements Lichen/Build/Extension.entitlements $(EXT)
	$(SIGN) $(APP)
	codesign --verify --deep --strict $(APP)
	echo "Verified $(APP)"

install: app
	mkdir -p "$(INSTALL_DIR)"
	test ! -L "$(DEST)" || { echo "Refusing to install over a symlink at $(DEST)" >&2; exit 1; }
	test ! -e "$(DEST)" || codesign --verify -R='identifier "com.janbridley.lichen"' "$(DEST)"
	/usr/bin/rsync -aI --delay-updates --delete-after $(APP)/ "$(DEST)"
	codesign --verify --deep --strict "$(DEST)"
	echo "Installed $(DEST)"

test-window: TEST_ARGS := --window
test test-window: app
	$(CLANG) -ILichen Tests/Test.m Tests/Extension.m $(RENDERER) -o Lichen/Build/test
	Lichen/Build/test $(TEST_ARGS)

clean:
	rm -rf Lichen/Build/Lichen.app Lichen/Build/Extension.entitlements Lichen/Build/test
