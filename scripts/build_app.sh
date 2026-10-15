#!/bin/bash
# Builds a universal, ad-hoc-signed Quench.app and Quench.zip (+ .sha256) into ./build
# Usage: scripts/build_app.sh [version]      (default: latest git tag without "v", else 0.1.0)
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"
VERSION="${VERSION:-0.1.0}"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP="build/Quench.app"

echo "==> Building Quench $VERSION ($BUILD), universal"
swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Quench"

echo "==> Assembling $APP"
rm -rf "$APP" build/Quench.zip build/Quench.zip.sha256
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
touch build/.metadata_never_index   # keep Spotlight/Launchpad from listing build copies
cp "$BIN" "$APP/Contents/MacOS/Quench"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" packaging/Info.plist > "$APP/Contents/Info.plist"
cp packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Sources/Quench/Resources/messages.json "$APP/Contents/Resources/messages.json"
printf 'APPL????' > "$APP/Contents/PkgInfo"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

echo "==> Ad-hoc signing"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "==> Zipping"
ditto -c -k --sequesterRsrc --keepParent "$APP" build/Quench.zip
(cd build && shasum -a 256 Quench.zip > Quench.zip.sha256)

echo "==> Done"
lipo -archs "$APP/Contents/MacOS/Quench"
cat build/Quench.zip.sha256
