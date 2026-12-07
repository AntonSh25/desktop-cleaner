#!/bin/bash
set -euo pipefail
build_dir="$3"
iconset="$build_dir/AppIcon.iconset"
mkdir -p "$iconset"
icon="$build_dir/AppIcon.png"
"$1" --write-icon "$icon"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$icon" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    doubled=$((size * 2))
    sips -z "$doubled" "$doubled" "$icon" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$2"
