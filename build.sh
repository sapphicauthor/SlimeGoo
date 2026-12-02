#!/bin/zsh
# Builds SlimeGoo.app with only the Command Line Tools (no Xcode needed).
#   ./build.sh           build into ./build
#   ./build.sh install   build, copy to /Applications, and launch
#   ./build.sh dmg       build, then make dist/SlimeGoo.dmg (drag-to-Applications installer)
#   ./build.sh icon      redraw Resources/AppIcon.icns from the slime shape
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${1:-}" == "icon" ]]; then
    mkdir -p build Resources
    swiftc -swift-version 6 tools/make-icon/main.swift Sources/SlimeIcon.swift -o build/make-icon
    build/make-icon build
    iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
    echo "Wrote Resources/AppIcon.icns"
    exit 0
fi

APP=build/SlimeGoo.app
BIN="$APP/Contents/MacOS/SlimeGoo"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

# One app that runs on both Apple silicon and Intel Macs.
for arch in arm64 x86_64; do
    swiftc -Osize -swift-version 6 -target $arch-apple-macos14.0 Sources/*.swift -o build/SlimeGoo-$arch
done
lipo -create build/SlimeGoo-arm64 build/SlimeGoo-x86_64 -output "$BIN"
rm build/SlimeGoo-arm64 build/SlimeGoo-x86_64
strip -x "$BIN"

xattr -cr "$APP"
codesign --force --sign - "$APP"
echo "Built $APP ($(du -sh "$APP" | cut -f1))"

case "${1:-}" in
install)
    pkill -x SlimeGoo || true
    rm -rf /Applications/SlimeGoo.app
    cp -R "$APP" /Applications/
    open /Applications/SlimeGoo.app
    echo "Installed and launched /Applications/SlimeGoo.app"
    ;;
dmg)
    mkdir -p dist
    STAGE=build/dmg
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -quiet -volname SlimeGoo -srcfolder "$STAGE" -fs HFS+ -format ULMO -ov dist/SlimeGoo.dmg
    rm -rf "$STAGE"
    echo "Made dist/SlimeGoo.dmg ($(du -sh dist/SlimeGoo.dmg | cut -f1))"
    ;;
esac
