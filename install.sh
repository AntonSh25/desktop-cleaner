#!/bin/bash
set -euo pipefail

# xcrun can itself open the installer on an unconfigured Mac. Probe the
# selected developer directory first, so we only request the dialog once.
tools_ready() {
    local sdk
    xcode-select -p >/dev/null 2>&1 || return 1
    sdk=$(xcrun --no-cache --sdk macosx --show-sdk-path 2>/dev/null) || return 1
    [[ -d "$sdk/System/Library/Frameworks/AppKit.framework" ]] || return 1
    xcrun --no-cache swiftc --version >/dev/null 2>&1
}

ensure_tools() {
    if tools_ready; then return 0; fi
    local timeout="${DESKTOP_CLEANER_TOOLS_TIMEOUT:-3600}"
    if [[ ! "$timeout" =~ ^[1-9][0-9]{0,4}$ ]]; then
        echo "Invalid Command Line Tools timeout." >&2
        return 1
    fi
    echo "Apple Command Line Tools are needed to build Desktop Cleaner."
    echo "Choose Install in the macOS dialog and review Apple's license."
    echo "Keep Terminal open. If you cancel the dialog, press Control-C here."
    if ! xcode-select --install; then
        echo "Could not request the tools. Check Software Update and the active Xcode installation." >&2
        return 1
    fi
    # --install returns after requesting the dialog, before the tools are usable.
    local deadline=$((SECONDS + timeout))
    local next_message=$((SECONDS + 60))
    echo "Waiting for Command Line Tools. Installation will resume automatically."
    until tools_ready; do
        if (( SECONDS >= deadline )); then
            echo "Timed out waiting for Apple's tools. Finish installation and run the command again." >&2
            return 1
        fi
        if (( SECONDS >= next_message )); then
            echo "Still waiting for Apple's installer… Control-C cancels this wait."
            next_message=$((SECONDS + 60))
        fi
        sleep 5
    done
    echo "Command Line Tools are ready."
}

install_desktop_cleaner() (
    local version=1.7.1
    local revision="refs/tags/v$version"
    local source_url="https://codeload.github.com/AntonSh25/desktop-cleaner/tar.gz/$revision"
    local directory="${DESKTOP_CLEANER_INSTALL_DIR:-$HOME/Applications}"
    local target="$directory/Desktop Cleaner.app"
    if [[ "$(uname -s)" != Darwin ]]; then
        echo 'Desktop Cleaner requires macOS.' >&2
        exit 1
    fi
    echo "[1/3] Checking the Swift compiler and macOS SDK…"
    ensure_tools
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
    echo "[2/3] Building Desktop Cleaner $version on this Mac…"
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
    echo "[3/3] Installed: $target"
    if [[ "${1:-}" != --no-open ]]; then
        open "$target"
    fi
)

# Keep the entry point last so a partial download cannot start installation.
install_desktop_cleaner "$@"
