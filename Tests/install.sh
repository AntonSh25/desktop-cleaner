#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
export DESKTOP_CLEANER_INSTALL_DIR
DESKTOP_CLEANER_INSTALL_DIR=$(mktemp -d "$PWD/.build/Install Test.XXXXXXXX")
trap 'rm -rf -- "$DESKTOP_CLEANER_INSTALL_DIR"' EXIT
target="$DESKTOP_CLEANER_INSTALL_DIR/Desktop Cleaner.app"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
# Simulate only HTTP. Exercise the shipped macOS shell, archive, build and upgrade.
export fixture="$DESKTOP_CLEANER_INSTALL_DIR/source.tar.gz"
mkdir -p "$DESKTOP_CLEANER_INSTALL_DIR/bin" "$DESKTOP_CLEANER_INSTALL_DIR/source"
cp -R Sources Resources Info.plist build.sh make-icon.sh "$DESKTOP_CLEANER_INSTALL_DIR/source/"
tar -czf "$fixture" -C "$DESKTOP_CLEANER_INSTALL_DIR" source
cat > "$DESKTOP_CLEANER_INSTALL_DIR/bin/curl" <<'CURL'
#!/bin/bash
set -eu
while [[ "$1" != -o ]]; do shift; done
cp "$fixture" "$2"
CURL
chmod +x "$DESKTOP_CLEANER_INSTALL_DIR/bin/curl"
PATH="$DESKTOP_CLEANER_INSTALL_DIR/bin:$PATH" /bin/bash install.sh --no-open
codesign --verify --strict "$target"
test "$(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist")" = "$version"
/bin/bash install.sh --local --no-open
codesign --verify --strict "$target"
test "$(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist")" = "$version"
