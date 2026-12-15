#!/bin/bash
set -euo pipefail

make_zip=false
output_dir=''
usage='Usage: scripts/build-macos.sh [--zip] [--output-dir DIR] [-- SwiftPM options]'
while (( $# )); do
    case "$1" in
        --zip) make_zip=true ;;
        --output-dir) output_dir=${2:?Missing output directory}; shift ;;
        -h|--help) printf '%s\n' "$usage"; exit 0 ;;
        --) shift; break ;;
        *) printf '%s\n' "$usage" >&2; exit 64 ;;
    esac
    shift
done

cd -- "$(dirname -- "$0")/.."
project_dir=$(pwd -P)
plist="$project_dir/Sources/ClickBridgeApp/Info.plist"
product=$(/usr/bin/plutil -extract CFBundleExecutable raw "$plist")
swift build "$@" -c release --product "$product"
binary_dir=$(swift build "$@" -c release --show-bin-path)

# Keep each build in its own directory to avoid replacing an app in use.
mkdir -p "$project_dir/artifacts"
if [[ -n "$output_dir" ]]; then
    mkdir "$output_dir"
else
    output_dir=$(mktemp -d "$project_dir/artifacts/build.XXXXXX")
fi
app="$output_dir/ClickBridge.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$binary_dir/$product" "$app/Contents/MacOS/$product"
install -m 644 "$plist" "$app/Contents/Info.plist"
install -m 644 LICENSE THIRD_PARTY_NOTICES.md "$app/Contents/Resources"

iconset="$output_dir/ClickBridge.iconset"
mkdir "$iconset"
swiftc -parse-as-library Sources/ClickBridgeApp/ShiftMark.swift scripts/app-icon.swift -o "$output_dir/icon-generator"
"$output_dir/icon-generator" "$iconset"
icon=$(/usr/bin/plutil -extract CFBundleIconFile raw "$plist")
/usr/bin/iconutil -c icns "$iconset" -o "$app/Contents/Resources/$icon"

/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict --verbose=2 "$app"
printf 'App: %s\n' "$app"

if "$make_zip"; then
    archive="$output_dir/ClickBridge.zip"
    /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
    printf 'ZIP: %s\n' "$archive"
fi
