#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
name="Pulso-$version-universal"
out="$PWD/.build/$name.dmg"
work=$(mktemp -d "$PWD/.build/dist.XXXXXX")
stage="$work/image"
bundle="$stage/Pulso.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"

# Only the app, an installation note and the Applications link belong in the image.
# Do not package local test output, preferences or screenshots.
export COPYFILE_DISABLE=1
cp -X Info.plist "$bundle/Contents/"
cp -X .build/Pulso.icns "$bundle/Contents/Resources/"
cp -X Tools/Leia-me.txt "$stage/Leia-me.txt"
ln -s /Applications "$stage/Applications"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -target "$arch-apple-macosx13.0" \
        -file-prefix-map "$PWD=." -import-objc-header Sources/Bridge.h \
        -O -whole-module-optimization Sources/*.swift -o "$work/Pulso-$arch"
done
binary="$bundle/Contents/MacOS/Pulso"
xcrun lipo -create "$work/Pulso-arm64" "$work/Pulso-x86_64" -output "$binary"
xcrun lipo "$binary" -verify_arch arm64 x86_64
codesign --force --sign - --identifier br.com.pedroguimaraes.Pulso "$bundle"
codesign --verify --all-architectures --strict "$bundle"
if LC_ALL=C grep -a -F -q "$HOME/" "$binary"; then
    echo "Caminho local encontrado no binário." >&2
    exit 1
fi
hdiutil create -quiet -volname "Pulso $version" -srcfolder "$stage" -fs HFS+ -format UDZO -imagekey zlib-level=9 "$work/$name.dmg"
hdiutil verify -quiet "$work/$name.dmg"
mv "$work/$name.dmg" "$out"
shasum -a 256 "$out"
