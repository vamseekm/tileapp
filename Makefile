.DEFAULT_GOAL := run

PROJECT := helloapp.xcodeproj
SCHEME := helloapp
APP_NAME := helloapp
BUNDLE_ID := sf.com.helloapp
CONFIG ?= Debug
DERIVED_DATA ?= .build/DerivedData
APP_PATH := $(DERIVED_DATA)/Build/Products/$(CONFIG)/$(APP_NAME).app

CODE_SIGN_STYLE ?= Manual
DEVELOPMENT_TEAM ?=

ifeq ($(CODE_SIGN_STYLE),Manual)
CODE_SIGN_IDENTITY ?= -
SIGN_FLAGS := CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)"
else
SIGN_FLAGS := CODE_SIGN_STYLE="$(CODE_SIGN_STYLE)" $(if $(DEVELOPMENT_TEAM),DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)") $(if $(CODE_SIGN_IDENTITY),CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)")
endif

.PHONY: run build stop clean help

run: build
	open -n "$(APP_PATH)"

build:
	xcodebuild \
		-project "$(PROJECT)" \
		-scheme "$(SCHEME)" \
		-configuration "$(CONFIG)" \
		-derivedDataPath "$(DERIVED_DATA)" \
		$(SIGN_FLAGS) \
		build

stop:
	@if pgrep -x "$(APP_NAME)" >/dev/null 2>&1; then \
		osascript -e 'tell application id "$(BUNDLE_ID)" to quit' >/dev/null 2>&1 || pkill -x "$(APP_NAME)" || true; \
	fi

clean:
	rm -rf "$(DERIVED_DATA)"

help:
	@printf "Usage: make [target] [VAR=value]\n\n"
	@printf "Targets:\n"
	@printf "  run    Build and launch TileApp (default)\n"
	@printf "  build  Build %s.app into %s\n" "$(APP_NAME)" "$(DERIVED_DATA)"
	@printf "  stop   Stop any running instance of TileApp\n"
	@printf "  clean  Remove %s\n" "$(DERIVED_DATA)"
	@printf "  help   Show this help message\n\n"
	@printf "Options:\n"
	@printf "  CONFIG=Debug|Release        Build configuration (default: Debug)\n"
	@printf "  DERIVED_DATA=<path>         Build output path (default: .build/DerivedData)\n"
	@printf "  CODE_SIGN_STYLE=Automatic   Use Xcode automatic signing (default: Manual)\n"
	@printf "  DEVELOPMENT_TEAM=<team-id>  Apple Developer Team ID for signed builds\n"
