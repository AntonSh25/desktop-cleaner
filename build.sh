#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

build_dir="$(pwd)/.build"
app_dir="$(pwd)/Desktop Cleaner.app"
contents="$app_dir/Contents"

mkdir -p -- "$contents/MacOS" "$contents/Resources"
cp Info.plist "$contents/Info.plist"
cp -R Resources/*.lproj "$contents/Resources/"
xcrun swiftc -O -target "$(uname -m)-apple-macos13.0" \
    -module-cache-path "$build_dir/module-cache" Sources/*.swift -o "$contents/MacOS/DesktopCleaner"

bash make-icon.sh "$contents/MacOS/DesktopCleaner" "$contents/Resources/AppIcon.icns" "$build_dir"
codesign --force --sign - "$app_dir"
printf '%s\n' "$app_dir"
