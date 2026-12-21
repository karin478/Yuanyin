#!/bin/bash
set -euo pipefail
base=build/AppIcon.iconset
mkdir -p "$base"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    px=$((size*scale))
    suffix=""
    if [[ $scale == 2 ]]; then suffix="@2x"; fi
    sips -z "$px" "$px" Resources/AppIcon.png --out "$base/icon_${size}x${size}$suffix.png" >/dev/null
  done
done
iconutil -c icns "$base" -o build/AppIcon.icns
