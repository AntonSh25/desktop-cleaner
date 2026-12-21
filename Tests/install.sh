#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
export DESKTOP_CLEANER_INSTALL_DIR
DESKTOP_CLEANER_INSTALL_DIR=$(mktemp -d "$PWD/.build/Install Test.XXXXXXXX")
trap 'rm -rf -- "$DESKTOP_CLEANER_INSTALL_DIR"' EXIT
target="$DESKTOP_CLEANER_INSTALL_DIR/Desktop Cleaner.app"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
export version
export fixture="$DESKTOP_CLEANER_INSTALL_DIR/source.tar.gz"
export probe="$DESKTOP_CLEANER_INSTALL_DIR/probe"
bin="$DESKTOP_CLEANER_INSTALL_DIR/bin"
mkdir -p "$bin" "$probe" "$DESKTOP_CLEANER_INSTALL_DIR/source"
cp -R Sources Resources Info.plist build.sh make-icon.sh "$DESKTOP_CLEANER_INSTALL_DIR/source/"
tar -czf "$fixture" -C "$DESKTOP_CLEANER_INSTALL_DIR" source

# Only simulate the network, the Apple installer and launching the GUI.
# Once the tools are "installed", use the actual compiler, SDK and codesign.
cat > "$bin/curl" <<'CURL'
#!/bin/bash
set -eu
case "$*" in
    *"/v$version/install.sh") cat install.sh ;;
    *"/refs/tags/v$version -o "*)
        test -f "$probe/ready"
        echo source >> "$probe/events"
        while [[ "$1" != -o ]]; do shift; done
        cp "$fixture" "$2" ;;
    *) echo "Unexpected URL" >&2; exit 1 ;;
esac
CURL
cat > "$bin/xcode-select" <<'SELECT'
#!/bin/bash
set -eu
case "$1" in
    -p) test -f "$probe/ready" || exit 1; exec /usr/bin/xcode-select -p ;;
    --install)
        echo request >> "$probe/events"
        [[ "$scenario" != refused ]] ;;
    *) exit 1 ;;
esac
SELECT
cat > "$bin/sleep" <<'WAIT'
#!/bin/bash
set -eu
echo wait >> "$probe/events"
case "$scenario" in
    delayed) touch "$probe/ready" ;;
    timeout) /bin/sleep 1 ;;
    *) exit 1 ;;
esac
WAIT
cat > "$bin/open" <<'OPEN'
#!/bin/bash
set -eu
test "$1" = "$DESKTOP_CLEANER_INSTALL_DIR/Desktop Cleaner.app"
test -x "$1/Contents/MacOS/DesktopCleaner"
echo open >> "$probe/events"
OPEN
chmod +x "$bin"/*
export PATH="$bin:$PATH"
export scenario
for scenario in refused timeout; do
    : > "$probe/events"
    if DESKTOP_CLEANER_TOOLS_TIMEOUT=1 /bin/bash install.sh > "$probe/$scenario" 2>&1; then
        echo "Expected failure in $scenario" >&2
        exit 1
    fi
    test "$(grep -c '^request$' "$probe/events")" = 1
    test ! -e "$target"
    ! grep -Eq '^source$|^open$' "$probe/events" || exit 1
done
grep -q 'Could not request' "$probe/refused"
grep -q 'Timed out' "$probe/timeout"

scenario=delayed
: > "$probe/events"
command_line=$(grep -F '(dc=$(curl ' README.md)
test "$command_line" = "$(grep -F '(dc=$(curl ' README.ru.md)"
test "$command_line" = "$(grep -F '(dc=$(curl ' docs/release.md)"
test "$command_line" = "(dc=\$(curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v$version/install.sh) && /bin/bash -c \"\$dc\")"
/bin/zsh -f -c "$command_line"
printf 'request\nwait\nsource\nopen\n' | diff - "$probe/events"
codesign --verify --strict "$target"
test "$(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist")" = "$version"
"$target/Contents/MacOS/DesktopCleaner" --write-icon "$probe/icon.png"
test -s "$probe/icon.png"

scenario=present
: > "$probe/events"
/bin/bash install.sh --local --no-open
test ! -s "$probe/events"
codesign --verify --strict "$target"
test "$(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist")" = "$version"
echo "Installer passed: refused, timeout, delayed, launch and upgrade."
