#!/bin/bash
set -euo pipefail
bundle="${1:-build/Yuanyin.app}"
plist="$bundle/Contents/Info.plist"
plutil -lint "$plist"
[[ "$(plutil -extract LSUIElement raw -o - "$plist")" == true ]]
[[ "$(plutil -extract CFBundleIdentifier raw -o - "$plist")" == org.yuanyin.audio ]]
[[ "$(plutil -extract CFBundleShortVersionString raw -o - "$plist")" == "$(cat VERSION)" ]]
[[ -x "$bundle/Contents/MacOS/Yuanyin" && -s "$bundle/Contents/Resources/AppIcon.icns" ]]
[[ -n "$(plutil -extract NSAudioCaptureUsageDescription raw -o - "$plist")" ]]
if plutil -extract NSMicrophoneUsageDescription raw -o - "$plist" >/dev/null 2>&1; then exit 1; fi
plutil -lint "$bundle/Contents/Resources/zh-Hans.lproj/"*.strings
lipo "$bundle/Contents/MacOS/Yuanyin" -verify_arch arm64 x86_64
cmp LICENSE "$bundle/Contents/Resources/LICENSE"
codesign --verify --strict --deep "$bundle"
echo "PASS universal menu bar app, localizations, version and ad hoc signature"
