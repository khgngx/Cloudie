#!/usr/bin/env bash
# Builds Resources/AppIcon.icns from Brand/AppIcon-1024.png (render it with: swift run PreviewRender <dir>).
set -euo pipefail
cd "$(dirname "$0")/.."
SRC="Brand/AppIcon-1024.png"
SET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$SET"
for size in 16 32 128 256 512; do
  sips -z $size $size "$SRC" --out "$SET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size*2)) $((size*2)) "$SRC" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/AppIcon.icns
echo "Wrote Resources/AppIcon.icns"
