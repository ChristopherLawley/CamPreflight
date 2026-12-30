#!/bin/bash
# Verify a clean source checkout without launching the app.
set -euo pipefail
cd "$(dirname "$0")/.."
revision="$(git rev-parse HEAD)"
if [[ -n "${1:-}" && "$1" != "$revision" ]]; then echo "Revision changed" >&2; exit 1; fi
if [[ -n "$(git status --porcelain)" ]]; then echo "Verify a clean checkout" >&2; exit 1; fi
echo "CamPreflight macOS $revision"
swift --version
./script/check-privacy.sh
scratch="$(mktemp -d "${TMPDIR:-/tmp}/CamPreflight.XXXXXXXX")"
export PREFLIGHT_SCRATCH="$scratch/build"
export PREFLIGHT_DIST="$scratch/dist"
export CLANG_MODULE_CACHE_PATH="$scratch/modules"
echo "Disposable scratch $scratch"
test_status=0
swift test --scratch-path "$PREFLIGHT_SCRATCH" || test_status=$?
./script/build_and_run.sh --build-only
bundle="$PREFLIGHT_DIST/CamPreflight.app"
cmp Resources/Info.plist "$bundle/Contents/Info.plist"
for key in CFBundleIconName CFBundleIconFile; do
    test "$(plutil -extract "$key" raw "$bundle/Contents/Info.plist")" = \
         "$(plutil -extract "$key" raw "$PREFLIGHT_SCRATCH/icon-info.plist")"
done
codesign --verify --strict --deep "$bundle"
codesign --display --entitlements - --xml "$bundle" > "$scratch/actual.plist"
plutil -convert xml1 -o "$scratch/expected.plist" Resources/Local.entitlements
plutil -convert xml1 "$scratch/actual.plist"
cmp "$scratch/expected.plist" "$scratch/actual.plist"
if grep -qi microphone "$bundle/Contents/Info.plist"; then exit 1; fi
shasum -a 256 "$bundle/Contents/MacOS/CamPreflight"
du -sh "$scratch" "$bundle"
test "$revision" = "$(git rev-parse HEAD)"
test -z "$(git status --porcelain)"
if [[ $test_status -ne 0 ]]; then exit "$test_status"; fi
echo "Passed local fixture and packaging checks at $revision"
# Only this invocation's private, reproducible outputs, after checks succeeded.
case "$scratch" in */CamPreflight.????????) /bin/rm -rf -- "$scratch" ;; esac
