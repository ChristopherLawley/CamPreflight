#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-run}"
case "$mode" in run|--build-only) ;; *) echo "Usage: $0 [--build-only]" >&2; exit 64 ;; esac
scratch="${PREFLIGHT_SCRATCH:-$PWD/.build}"
destination="${PREFLIGHT_DIST:-$PWD/dist}"
app="$destination/CamPreflight.app"
if pgrep -x CamPreflight >/dev/null; then
    echo "Quit CamPreflight from its menu before rebuilding." >&2
    exit 1
fi
swift build --scratch-path "$scratch" -c release --product CamPreflight
bin="$(swift build --scratch-path "$scratch" -c release --show-bin-path)"
mkdir -p "$destination"
stage="$(mktemp -d "$destination/alpha.XXXXXX")/CamPreflight.app"
resources="$stage/Contents/Resources"
mkdir -p "$stage/Contents/MacOS" "$resources"
install -m 755 "$bin/CamPreflight" "$stage/Contents/MacOS/CamPreflight"
cp Resources/Info.plist "$stage/Contents/"
plutil -lint "$stage/Contents/Info.plist" Resources/Local.entitlements
# Compile the layered icon and the fallback for earlier macOS versions before signing.
icon="$(plutil -extract CFBundleIconName raw Resources/Info.plist)"
minimum="$(plutil -extract LSMinimumSystemVersion raw Resources/Info.plist)"
xcrun actool "Resources/$icon.icon" --compile "$resources" \
    --platform macosx --target-device mac --minimum-deployment-target "$minimum" \
    --app-icon "$icon" --output-partial-info-plist "$scratch/icon-info.plist" --warnings --errors
test -s "$resources/Assets.car"
test -s "$resources/$icon.icns"
codesign --force --sign - --timestamp=none --entitlements Resources/Local.entitlements "$stage"
codesign --verify --deep --strict --verbose=2 "$stage"
codesign -d --entitlements - "$stage"
if [[ -e "$app" ]]; then
    backup="$(mktemp -d "$destination/previous.XXXXXX")"
    mv "$app" "$backup/"
    echo "Previous build kept at $backup"
fi
mv "$stage" "$app"
rmdir "$(dirname "$stage")"
echo "$app"
if [[ "$mode" == run ]]; then
    open -n "$app"
fi
