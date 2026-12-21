#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DESKTOP_CLEANER_INSTALL_DIR
DESKTOP_CLEANER_INSTALL_DIR=$(mktemp -d "$PWD/.build/Install Test.XXXXXXXX")
trap 'rm -rf -- "$DESKTOP_CLEANER_INSTALL_DIR"' EXIT
target="$DESKTOP_CLEANER_INSTALL_DIR/Desktop Cleaner.app"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
for attempt in 1 2; do
    bash install.sh --local --no-open
    codesign --verify --strict "$target"
    test "$(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist")" = "$version"
done
