#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
stage=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/root/Desktop Cleaner.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp Info.plist "$contents/"
cp -R Resources/*.lproj "$contents/Resources/"
for arch in arm64 x86_64; do
    xcrun swiftc -O -target "$arch-apple-macos13.0" -module-cache-path "$PWD/.build/module-cache" \
        Sources/*.swift -o "$stage/$arch"
done
lipo -create "$stage/arm64" "$stage/x86_64" -output "$contents/MacOS/DesktopCleaner"
bash make-icon.sh "$contents/MacOS/DesktopCleaner" "$contents/Resources/AppIcon.icns" "$stage"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
ln -s /Applications "$stage/root/Applications"
image="$stage/Desktop-Cleaner.dmg"
hdiutil create -quiet -volname "Desktop Cleaner" -fs HFS+ -format UDZO -srcfolder "$stage/root" "$image"
hdiutil verify "$image"
mount="$stage/mount"
mkdir "$mount"
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$mount" "$image"
trap 'hdiutil detach -quiet "$mount" && rm -rf -- "$stage"' EXIT
test "$(readlink "$mount/Applications")" = /Applications
mounted="$mount/Desktop Cleaner.app"
codesign --verify --strict --all-architectures "$mounted"
case "$(lipo -archs "$mounted/Contents/MacOS/DesktopCleaner")" in
    "arm64 x86_64"|"x86_64 arm64") ;;
    *) echo "Expected an Intel and Apple silicon application" >&2; exit 1 ;;
esac
mv "$image" .build/Desktop-Cleaner.dmg
(cd .build && shasum -a 256 Desktop-Cleaner.dmg > SHA256SUMS.txt)
