#!/bin/bash
# Requires an unlocked macOS GUI session. Only the synthetic screenshot goes to Trash.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(mktemp -d /private/tmp/DesktopCleaner.XXXXXXXX)
label="local.desktopcleaner.probe.$(uuidgen)"
app="$root/Launch Probe.app"
exe="$app/Contents/MacOS/DesktopCleaner"
mkdir -p "$app/Contents/MacOS" .build
cp Info.plist "$app/Contents/"
plutil -replace CFBundleIdentifier -string "$label" "$app/Contents/Info.plist"
xcrun swiftc -D WINDOW_TESTS -module-cache-path .build/module-cache Sources/*.swift Tests/LaunchProbe.swift -o "$exe"
codesign --force -s - "$app"
cleanup() {
    touch "$root/finished"
    if [[ -n "${holder:-}" ]]; then wait "$holder" || true; fi
    "$exe" --remove && rm -rf -- "$root"
}
trap cleanup EXIT
"$exe" --install
if [[ "${1:-}" == --login ]]; then
    domain=gui/$(id -u)
    service="$domain/$label"
    plist="$root/$label.plist"
    wait_for_exit() {
      for n in {1..45}; do
        status=$(launchctl print "$service")
        if grep -q 'state = not running' <<< "$status" && grep -q 'last exit code = 0' <<< "$status"; then return; fi
        sleep 1
      done
      echo "$status" | head -35
      exit 1
    }
    wait_for_exit
    launchctl bootout "$service"
    # Simulate login after a missed event without changing the Mac clock.
    date_stamp=$(date -v-1d +%Y%m%d)2359
    plutil -replace StartCalendarInterval.Hour -integer 0 "$plist"
    plutil -replace StartCalendarInterval.Minute -integer 0 "$plist"
    touch -t "$date_stamp" "$plist"
    launchctl bootstrap "$domain" "$plist"
    wait_for_exit
    "$exe" --verify
    echo "Caught up on simulated late login"
    launchctl bootout "$service"
    printf new > "$root/Fixture/Screenshot 2026-12-21.png"
    launchctl bootstrap "$domain" "$plist"
    wait_for_exit
    test -f "$root/Fixture/Screenshot 2026-12-21.png"
    echo "Second login left new screenshot intact"
    exit 0
fi
if [[ "${1:-}" == --window ]]; then
    "$exe" --hold &
    holder=$!
fi
service="gui/$(id -u)/$label"
for n in {1..110}; do
    status=$(launchctl print "$service")
    if grep -q 'runs = 2' <<< "$status" && grep -q 'state = not running' <<< "$status"; then
        echo "$status" | grep -E 'runs =|last exit code'
        grep -q 'last exit code = 0' <<< "$status"
        "$exe" --verify
        if [[ -n "${holder:-}" ]]; then
            touch "$root/finished"
            wait "$holder"
            holder=
        fi
        exit 0
    fi
    sleep 1
done
echo "Calendar launch failed" >&2
exit 1
