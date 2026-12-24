#!/usr/bin/env bash
# Regenerates the app icon and the README header in Resources/ from script/make_icon.swift.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/t150-icon.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
swiftc -O -module-cache-path "$WORK/cache" "$ROOT/script/make_icon.swift" -o "$WORK/make_icon"
"$WORK/make_icon" "$WORK"
iconutil -c icns "$WORK/AppIcon.iconset" -o "$WORK/AppIcon.icns"
mkdir -p "$ROOT/Resources"
cp "$WORK/AppIcon.icns" "$WORK/AppIcon.png" "$WORK/header-light.svg" "$WORK/header-dark.svg" "$ROOT/Resources/"
echo "Wrote AppIcon.icns, AppIcon.png, header-light.svg and header-dark.svg to Resources/"
