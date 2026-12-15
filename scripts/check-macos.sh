#!/bin/bash
# Run from a clean checkout or locally. Optional argument is a release tag.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."

version=$(plutil -extract CFBundleShortVersionString raw Sources/ClickBridgeApp/Info.plist)
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || (( $# > 1 )) || [[ ${1-v$version} != "v$version" ]]; then
    echo "Expected no arguments or a release tag matching the app version (v$version)." >&2
    exit 1
fi

swift build
swift test
python3 scripts/test-openbikecontrol.py "$(swift build --show-bin-path)/clickbridge-diagnostic"

mkdir -p artifacts
work=$(mktemp -d "$PWD/artifacts/check.XXXXXX")
scripts/build-macos.sh --zip --output-dir "$work/build"
cd "$work"
ditto -x -k build/ClickBridge.zip extracted
app=extracted/ClickBridge.app
codesign --verify --strict --verbose=2 "$app"
diff -qr build/ClickBridge.app "$app"
plist="$app/Contents/Info.plist"
test "$(plutil -extract CFBundleShortVersionString raw "$plist")" = "$version"
binary="$app/Contents/MacOS/$(plutil -extract CFBundleExecutable raw "$plist")"
test -x "$binary"
arch=$(lipo -archs "$binary")
test "$arch" = "$(uname -m)"
test -s "$app/Contents/Resources/$(plutil -extract CFBundleIconFile raw "$plist")"
test -s "$app/Contents/Resources/LICENSE"
test -s "$app/Contents/Resources/THIRD_PARTY_NOTICES.md"

mkdir release
cd release
zip="ClickBridge-$version-macOS-$arch.zip"
cp ../build/ClickBridge.zip "$zip"
shasum -a 256 "$zip" > "$zip.sha256"
shasum -a 256 -c "$zip.sha256"
echo "Verified assets in $PWD"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "release_dir=$PWD" >> "$GITHUB_OUTPUT"
fi
