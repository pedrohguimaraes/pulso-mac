SWIFTC = xcrun swiftc
FLAGS = -swift-version 5 -target $(shell uname -m)-apple-macosx13.0 -import-objc-header Sources/Bridge.h
CORE = Sources/Metrics.swift Sources/Processes.swift
UI = $(CORE) Sources/Dashboard.swift Sources/Status.swift
APP = .build/Pulso.app
DEST = $(HOME)/Applications/Pulso.app
.PHONY: all test preview install
all: $(APP)/Contents/MacOS/Pulso

.build:
	mkdir -p .build

.build/check: $(CORE) Sources/Bridge.h Tests/Check.swift | .build
	$(SWIFTC) $(FLAGS) $(CORE) Tests/Check.swift -o $@

test: .build/check
	./.build/check

.build/preview: $(UI) Tests/Preview.swift Sources/Bridge.h | .build
	$(SWIFTC) $(FLAGS) $(UI) Tests/Preview.swift -o $@

preview: .build/preview
	./.build/preview

.build/Pulso.icns: Tools/Icon.swift | .build
	xcrun swift Tools/Icon.swift
	iconutil -c icns .build/Pulso.iconset -o $@

$(APP)/Contents/MacOS/Pulso: $(UI) Sources/Pulso.swift Sources/Bridge.h Info.plist .build/Pulso.icns Makefile | .build
	mkdir -p $(APP)/Contents/{MacOS,Resources}
	cp Info.plist $(APP)/Contents/
	cp .build/Pulso.icns $(APP)/Contents/Resources/
	$(SWIFTC) $(FLAGS) -O -whole-module-optimization $(UI) Sources/Pulso.swift -o $@
	codesign --force --sign - --identifier br.com.pedroguimaraes.Pulso $(APP)
	codesign --verify --strict $(APP)

install: all
	@mkdir -p "$(HOME)/Applications"
	@if test -e "$(DEST)" && test "$$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$(DEST)/Contents/Info.plist")" != "br.com.pedroguimaraes.Pulso"; then echo 'Já existe outro app nesse caminho.'; exit 1; fi
	ditto "$(APP)" "$(DEST)"
	codesign --verify --strict "$(DEST)"

.PHONY: integration
integration: | .build
	$(SWIFTC) $(FLAGS) -D INTEGRATION $(UI) Sources/Pulso.swift Tests/Integration.swift -o .build/integration
	./.build/integration

.PHONY: package
package: .build/Pulso.icns
	bash Tools/package.sh
