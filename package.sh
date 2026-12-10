#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
mode=${1:---dmg}
case "$mode" in
    --pkg|--dmg|--preview-dmg) ;;
    --release-dmg)
        : "${SIGNING_IDENTITY:?Provide a Developer ID Application identity}"
        : "${NOTARY_PROFILE:?Provide a notarytool keychain profile}"
        ;;
    *) echo "Usage: bash package.sh [--dmg|--pkg|--preview-dmg|--release-dmg]" >&2; exit 2 ;;
esac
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
if [[ "$mode" == --release-dmg ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$app"
    codesign --verify --strict --all-architectures -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
if [[ "$mode" != --pkg ]]; then
    ln -s /Applications "$stage/root/Applications"
    image="$stage/Desktop-Cleaner.dmg"
    hdiutil create -quiet -volname "Desktop Cleaner" -fs HFS+ -format UDZO -srcfolder "$stage/root" "$image"
    if [[ "$mode" == --release-dmg ]]; then
        codesign --timestamp --sign "$SIGNING_IDENTITY" "$image"
        credentials=(--keychain-profile "$NOTARY_PROFILE")
        if [[ -n "${NOTARY_KEYCHAIN:-}" ]]; then credentials+=(--keychain "$NOTARY_KEYCHAIN"); fi
        xcrun notarytool submit "$image" "${credentials[@]}" --wait
        xcrun stapler staple "$image"
        xcrun stapler validate "$image"
        spctl --assess --type open --context context:primary-signature "$image"
    fi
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
        *) echo "Expected a universal application" >&2; exit 1 ;;
    esac
    if [[ "$mode" == --release-dmg ]]; then
        spctl --assess --type execute "$mounted"
    fi
    if [[ "$mode" == --preview-dmg ]]; then
        name=Desktop-Cleaner-preview.dmg
    else
        name=Desktop-Cleaner.dmg
    fi
    mv "$image" ".build/$name"
    exit 0
fi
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
