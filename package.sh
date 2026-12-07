#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
mkdir -p .build
stage="$(mktemp -d "$PWD/.build/package.XXXXXX")"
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
codesign --verify --strict "$app"
cat > "$stage/components.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><array><dict>
    <key>RootRelativeBundlePath</key><string>Desktop Cleaner.app</string>
    <key>BundleIsRelocatable</key><false/>
    <key>BundleOverwriteAction</key><string>upgrade</string>
</dict></array></plist>
PLIST
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
pkgbuild --root "$stage/root" --component-plist "$stage/components.plist" --ownership recommended \
    --identifier local.antonsatasov.desktop-cleaner.installer --version "$version" \
    --install-location /Applications "$stage/Desktop-Cleaner.pkg"
pkgutil --expand-full "$stage/Desktop-Cleaner.pkg" "$stage/check"
installed="$stage/check/Payload/Desktop Cleaner.app"
codesign --verify --strict "$installed"
architectures=$(lipo -archs "$installed/Contents/MacOS/DesktopCleaner")
case "$architectures" in
    "arm64 x86_64"|"x86_64 arm64") ;;
    *) echo "Unexpected payload architectures: $architectures" >&2; exit 1 ;;
esac
mv "$stage/Desktop-Cleaner.pkg" .build/Desktop-Cleaner.pkg
