#!/bin/sh
# Lint, test and package a universal (Apple silicon + Intel) KeyClick.app into dist/KeyClick.zip.
set -eu
cd "$(dirname "$0")"
xcrun swift-format lint --strict --recursive Package.swift Sources Tests Icon
swift test
swift build -c release --arch arm64 --arch x86_64 -Xswiftc -warnings-as-errors
bin="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/KeyClick"
app=dist/KeyClick.app
rm -rf dist
mkdir -p "$app/Contents/MacOS"
cp "$bin" "$app/Contents/MacOS/KeyClick"
cp Resources/Info.plist "$app/Contents/Info.plist"
mkdir -p "$app/Contents/Resources" dist/AppIcon.iconset
swift Icon/make-icon.swift dist/AppIcon.iconset
iconutil -c icns -o "$app/Contents/Resources/AppIcon.icns" dist/AppIcon.iconset
rm -rf dist/AppIcon.iconset
./sign.sh "$app"
codesign --verify --strict "$app"
lipo -archs "$app/Contents/MacOS/KeyClick"
ditto -c -k --keepParent "$app" dist/KeyClick.zip
