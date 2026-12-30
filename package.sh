#!/bin/bash
# Package the output of ./build.sh --universal. Never open or install the app.
set -euo pipefail
cd "$(dirname "$0")"
tools=build/dmg-tools/bin
if [[ ! -x "$tools/dmgbuild" ]]; then
    echo "Install the packaging tools as described in README.md." >&2
    exit 1
fi
app=build/SnapToClip.app
pin=$(cat "$HOME/Library/Application Support/SnapToClip/signing-identity.txt")
[[ "$pin" =~ ^[A-F0-9]{40}$ ]]
rule="identifier \"local.snaptoclip.app\" and certificate leaf = H\"$pin\""
verify_app() {
    cmp Resources/Info.plist "$1/Contents/Info.plist"
    cmp LICENSE "$1/Contents/Resources/LICENSE.txt"
    case "$(xcrun lipo -archs "$1/Contents/MacOS/SnapToClip")" in
        "arm64 x86_64"|"x86_64 arm64") ;;
        *) echo "Expected a universal app. Run ./build.sh --universal first." >&2; exit 1 ;;
    esac
    /usr/bin/codesign --verify --strict --deep --all-architectures -R="$rule" "$1"
}
verify_app "$app"
stage=$(mktemp -d "$PWD/build/.Package.XXXXXXXX")
mount="$stage/volume"
mkdir "$mount"
mounted=no
cleanup() {
    if [[ "$mounted" == yes ]]; then
        hdiutil detach "$mount" -quiet || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/SnapToClipModules"
xcrun swift -swift-version 6 Packaging/Installer.swift build
image="$stage/SnapToClip.dmg"
"$tools/dmgbuild" -s Packaging/layout.py SnapToClip "$image"
hdiutil verify -quiet "$image"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" -quiet "$image"
mounted=yes
[[ "$(readlink "$mount/Applications")" == /Applications ]]
[[ -s "$mount/.DS_Store" && -s "$mount/.background.tiff" ]]
cmp LICENSE "$mount/MIT License.txt"
verify_app "$mount/SnapToClip.app"
ditto "$mount/SnapToClip.app" "$stage/SnapToClip.app"
hdiutil detach "$mount" -quiet
mounted=no
verify_app "$stage/SnapToClip.app"
diff -qr "$app" "$stage/SnapToClip.app"
mv "$image" build/SnapToClip.dmg
cd build
shasum -a 256 SnapToClip.dmg > SnapToClip.dmg.sha256
shasum -a 256 -c SnapToClip.dmg.sha256
echo "Verified $PWD/SnapToClip.dmg"
