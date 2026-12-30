#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
    "") architectures=("$(uname -m)") ;;
    --universal) architectures=(arm64 x86_64) ;;
    *) echo "Usage: ./build.sh [--universal]" >&2; exit 2 ;;
esac
bundle_id=local.snaptoclip.app
keychain="$HOME/Library/Keychains/login.keychain-db"
pin="$HOME/Library/Application Support/SnapToClip/signing-identity.txt"
identity=$(cat "$pin" 2>/dev/null || true)
if [[ ! "$identity" =~ ^[A-F0-9]{40}$ ]] ||
    ! /usr/bin/security find-identity -p codesigning "$keychain" | grep -F "$identity" >/dev/null; then
    echo "SnapToClip's original signing identity is unavailable. Check the login Keychain and $pin." >&2
    echo "For first-time setup only, see README.md. No app was built." >&2
    exit 1
fi
plutil -lint Resources/Info.plist
if [[ "$(plutil -extract CFBundleIdentifier raw Resources/Info.plist)" != "$bundle_id" ]]; then
    echo "Refusing to change SnapToClip's bundle identifier." >&2
    exit 1
fi

# Publish only after the complete bundle passes the identity checks.
mkdir -p build
stage=$(mktemp -d build/.SnapToClip.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/SnapToClip.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$stage/AppIcon.iconset"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/SnapToClipModules"
cp Resources/Info.plist "$app/Contents/"
# Keep the repository notice with the installed app and seal it in the signature.
[[ -s LICENSE ]] || { echo "Missing or empty LICENSE" >&2; exit 1; }
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
minimum=$(plutil -extract LSMinimumSystemVersion raw Resources/Info.plist)
executable="$app/Contents/MacOS/SnapToClip"
for architecture in "${architectures[@]}"; do
    mkdir "$stage/$architecture"
    xcrun swiftc -swift-version 6 -target "$architecture-apple-macosx$minimum" -O \
        -file-prefix-map "$PWD=." Sources/*.swift -o "$stage/$architecture/SnapToClip"
done
if [[ "${#architectures[@]}" -eq 2 ]]; then
    xcrun lipo -create "$stage/arm64/SnapToClip" "$stage/x86_64/SnapToClip" -output "$executable"
else
    mv "$stage/${architectures[0]}/SnapToClip" "$executable"
fi
xcrun swift -swift-version 6 Resources/Icons.swift "$stage"
iconutil -c icns "$stage/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

/usr/bin/codesign --force --sign "$identity" --keychain "$keychain" --options runtime --timestamp=none "$app"
requirement="identifier \"$bundle_id\" and certificate leaf = H\"$(tr 'A-F' 'a-f' <<< "$identity")\""
/usr/bin/codesign --verify --all-architectures --deep --strict -R="$requirement" "$app"
if [[ "$(/usr/bin/codesign -d -r- "$app" 2>/dev/null)" != "designated => $requirement" ]]; then
    echo "SnapToClip's designated requirement changed. Stopping before publishing." >&2
    exit 1
fi

output=build/SnapToClip.app
if [[ -e "$output" ]]; then mv "$output" "$stage/previous.app"; fi
if ! mv "$app" "$output"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$output"; fi
    exit 1
fi
echo "Built $PWD/$output"
