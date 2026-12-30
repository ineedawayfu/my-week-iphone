#!/bin/bash
# Runs on a Mac with Xcode. Makes My-week.ipa, not signed: the installer on the PC signs it with the person's Apple account.
# "build.sh sim" makes build/sim/MyWeek.app for the simulator instead.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = sim ]; then SDK=iphonesimulator; T=arm64-apple-ios16.4-simulator; OUT=build/sim; else SDK=iphoneos; T=arm64-apple-ios16.4; OUT=build/Payload; fi
A=$OUT/MyWeek.app; rm -rf "$OUT"; mkdir -p "$A"
S=build/Assets.xcassets/AppIcon.appiconset; mkdir -p "$S"; cp icon.png "$S/"
echo '{"info":{"author":"xcode","version":1}}' > build/Assets.xcassets/Contents.json
echo '{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > "$S/Contents.json"
python3 page.py "$A/index.html"
xcrun -sdk $SDK swiftc -swift-version 5 -O -parse-as-library -target $T -o "$A/MyWeek" App.swift
cp Info.plist "$A/"
xcrun actool build/Assets.xcassets --compile "$A" --platform $SDK --minimum-deployment-target 16.4 --target-device iphone --target-device ipad --app-icon AppIcon --output-partial-info-plist build/icon.plist
/usr/libexec/PlistBuddy -c "Merge build/icon.plist" "$A/Info.plist"
plutil -convert binary1 "$A/Info.plist"; printf 'APPL????' > "$A/PkgInfo"
if [ "${1:-}" = sim ]; then codesign -s - "$A"; else (cd build && rm -f ../My-week.ipa && zip -qr ../My-week.ipa Payload); ls -l My-week.ipa; fi
