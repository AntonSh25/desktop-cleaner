#!/bin/bash
set -euo pipefail

install_desktop_cleaner() (
    local version=1.6.0
    local revision=c30d31755e176a6472a1f9cabe33b53b03597501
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
    local source="$stage/source"
    mkdir "$source"
    if [[ "${1:-}" == --local ]]; then
        shift
        local checkout
        checkout=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
        cp -R "$checkout"/{Sources,Resources,Info.plist,build.sh,make-icon.sh} "$source/"
    else
        echo "Downloading Desktop Cleaner ${version}..."
        curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 "$source_url" -o "$stage/source.tar.gz"
        tar -xzf "$stage/source.tar.gz" --strip-components 1 -C "$source"
    fi
    if [[ "$(plutil -extract CFBundleShortVersionString raw "$source/Info.plist")" != "$version" ]]; then
        echo 'Unexpected application version.' >&2
        exit 1
    fi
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
