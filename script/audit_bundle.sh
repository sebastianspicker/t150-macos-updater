#!/usr/bin/env bash
# Checks a built app bundle. Offline; the engine runs only its self-test.
# Tool output is captured before it is tested, so a failing tool fails the audit.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="${1:-$ROOT/dist/T150 Firmware Updater.app}"
fail() { echo "$1" >&2; exit 1; }

plutil -lint "$APP/Contents/Info.plist"
value() { /usr/bin/plutil -extract "$1" raw "$APP/Contents/Info.plist"; }
[[ "$(value CFBundleIdentifier)" == org.t150updater.app ]] || fail 'Unexpected bundle identifier.'
[[ "$(value LSMinimumSystemVersion)" == 14.0 ]] || fail 'Unexpected minimum system version in Info.plist.'
[[ "$(value CFBundleShortVersionString)" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Unexpected version format.'
[[ -n "$(value T150SourceRevision)" ]] || fail 'The bundle does not name its source revision.'
codesign --verify --deep --strict --verbose=2 "$APP"

# An exact list instead of forbidden file types: anything unexpected fails.
EXPECTED='Contents/Info.plist
Contents/MacOS/T150Updater
Contents/Resources/AppIcon.icns
Contents/Resources/ThirdPartyNotices/README.md
Contents/Resources/ThirdPartyNotices/T150Updater-LICENSE.txt
Contents/Resources/ThirdPartyNotices/licenses/RSA-MD5.txt
Contents/Resources/ThirdPartyNotices/licenses/unshield-MIT.txt
Contents/Resources/Tools/t150-engine
Contents/Resources/Tools/unshield
Contents/_CodeSignature/CodeResources'
FOUND="$(cd "$APP" && find . ! -type d | sed 's|^\./||' | LC_ALL=C sort)"
[[ "$FOUND" == "$EXPECTED" ]] || { echo "$FOUND" >&2; fail 'The bundle does not hold exactly the expected files (list above).'; }
EMPTY="$(find "$APP" -type f -empty)"
[[ -z "$EMPTY" ]] || fail "Empty file in the bundle: $EMPTY"

for REL in MacOS/T150Updater Resources/Tools/t150-engine Resources/Tools/unshield; do
    TOOL="$APP/Contents/$REL"
    [[ -x "$TOOL" ]] || fail "Not executable: $REL"
    LIBRARIES="$(otool -L "$TOOL")"
    while IFS= read -r DEP; do
        case "$DEP" in /usr/lib/*|/System/Library/*) ;; *) fail "Non-system dependency in $REL: $DEP" ;; esac
    done < <(tail -n +2 <<<"$LIBRARIES" | awk '{print $1}')
    BUILD="$(xcrun vtool -show-build "$TOOL")"
    MIN="$(awk '/minos/{print $2}' <<<"$BUILD")"
    [[ "$MIN" == 14.0 ]] || fail "Unexpected minimum macOS in $REL: $MIN"
    ARCHS="$(lipo -archs "$TOOL")"
    [[ "$ARCHS" == "$(uname -m)" ]] || fail "Unexpected architecture in $REL: $ARCHS"
    TEXT="$(/usr/bin/strings -a "$TOOL")"
    for LOCAL in "$ROOT" "$HOME/" /Users/ /opt/homebrew/ /Volumes/; do
        [[ "$TEXT" != *"$LOCAL"* ]] || fail "Developer machine path in $REL: $LOCAL"
    done
done
"$APP/Contents/Resources/Tools/t150-engine" self-test
"$APP/Contents/Resources/Tools/unshield" -V
echo 'Bundle audit passed (offline; no wheel commands).'
