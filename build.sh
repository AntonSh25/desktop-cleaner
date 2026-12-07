#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

build_dir="$(pwd)/.build"
app_dir="$(pwd)/Desktop Cleaner.app"
contents="$app_dir/Contents"
iconset="$build_dir/AppIcon.iconset"

mkdir -p -- "$contents/MacOS" "$contents/Resources" "$iconset"
cp Info.plist "$contents/Info.plist"
cp -R Resources/*.lproj "$contents/Resources/"
xcrun swiftc -O -target "$(uname -m)-apple-macos13.0" \
    -module-cache-path "$build_dir/module-cache" Sources/*.swift -o "$contents/MacOS/DesktopCleaner"

icon="$build_dir/AppIcon.png"
"$contents/MacOS/DesktopCleaner" --write-icon "$icon"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$icon" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    doubled=$((size * 2))
    sips -z "$doubled" "$doubled" "$icon" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$contents/Resources/AppIcon.icns"
codesign --force --sign - "$app_dir"
printf '%s\n' "$app_dir"
