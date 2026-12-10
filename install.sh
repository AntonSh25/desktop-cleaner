#!/bin/bash
set -euo pipefail

install_desktop_cleaner() (
    local revision=b2e2e919db2cb818e1b95f1bf78786b88244033f
    local source_url="https://codeload.github.com/AntonSh25/desktop-cleaner/tar.gz/$revision"
    local directory="${DESKTOP_CLEANER_INSTALL_DIR:-$HOME/Applications}"
    local target="$directory/Desktop Cleaner.app"
    if [[ "$(uname -s)" != Darwin ]]; then
        echo 'Desktop Cleaner requires macOS.' >&2
        exit 1
    fi
    if ! xcrun --find swiftc >/dev/null 2>&1; then
        echo 'Install the Xcode Command Line Tools with xcode-select --install, then run this installer again.' >&2
        exit 1
    fi

    mkdir -p "$directory"
    local stage
    stage=$(mktemp -d "$directory/.desktop-cleaner.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    echo 'Downloading and building Desktop Cleaner 1.5.2…'
    curl --proto '=https' -fsSL --retry 2 "$source_url" -o "$stage/source.tar.gz"
    tar -xzf "$stage/source.tar.gz" -C "$stage"
    local source="$stage/desktop-cleaner-$revision"
    bash "$source/build.sh"
    local app="$source/Desktop Cleaner.app"
    codesign --verify --strict "$app"

    # Both bundles are on the same volume. A failed replacement leaves the old app usable.
    xcrun swift -module-cache-path "$source/.build/module-cache" - "$app" "$target" <<'SWIFT'
import Darwin
import Foundation

let source = CommandLine.arguments[1]
let target = CommandLine.arguments[2]
if renameatx_np(AT_FDCWD, source, AT_FDCWD, target, UInt32(RENAME_EXCL)) != 0 {
    guard errno == EEXIST else {
        perror("Install")
        exit(1)
    }
    let url = URL(fileURLWithPath: target)
    guard (try url.resourceValues(forKeys: [.isSymbolicLinkKey])).isSymbolicLink == false,
          Bundle(url: url)?.bundleIdentifier == "local.antonsatasov.pixel-ded" else {
        fputs("Another item already occupies the installation path.\n", stderr)
        exit(1)
    }
    guard renameatx_np(AT_FDCWD, source, AT_FDCWD, target, UInt32(RENAME_SWAP)) == 0 else {
        perror("Update")
        exit(1)
    }
}
SWIFT
    echo "Installed: $target"
    if [[ "${1:-}" != --no-open ]]; then
        open "$target"
    fi
)

# Keep the entry point last so a partial download cannot start installation.
install_desktop_cleaner "$@"
