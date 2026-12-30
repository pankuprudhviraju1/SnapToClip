#!/bin/bash
# Simulate an update without launching the app or changing any permissions.
set -euo pipefail
cd "$(dirname "$0")/.."
first=build/SnapToClip.app
work=$(mktemp -d build/.UpdateTest.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
second="$work/build/SnapToClip.app"
cp -R build.sh LICENSE Resources Sources "$work/"
version=$(plutil -extract CFBundleVersion raw Resources/Info.plist)
plutil -replace CFBundleVersion -string "$version.1" "$work/Resources/Info.plist"

if HOME="$work/empty-home" "$work/build.sh" >"$work/log" 2>&1; then
    echo "Build succeeded without a signing identity" >&2
    exit 1
fi
grep -q 'identity is unavailable' "$work/log"
[[ ! -e "$second" ]]
"$work/build.sh"

requirement() {
    /usr/bin/codesign -d -r- "$1" 2>/dev/null | sed -n 's/^designated => //p'
}
code_hash() {
    /usr/bin/codesign -d -vvv "$1" 2>&1 | sed -n 's/^CDHash=//p'
}
old_hash=$(code_hash "$first")
new_hash=$(code_hash "$second")
[[ -n "$old_hash" && -n "$new_hash" && "$old_hash" != "$new_hash" ]]
rule=$(requirement "$first")
[[ -n "$rule" && "$rule" == "$(requirement "$second")" ]]
for app in "$first" "$second"; do
    cmp LICENSE "$app/Contents/Resources/LICENSE.txt"
    /usr/bin/codesign --verify --deep --strict -R="$rule" "$app"
done

# Even a valid ad hoc signature with the same bundle ID must fail this rule.
/usr/bin/codesign --force --sign - "$second"
/usr/bin/codesign --verify --deep --strict "$second"
if /usr/bin/codesign --verify -R="$rule" "$second" 2>/dev/null; then
    echo "Unexpectedly accepted a different signer" >&2
    exit 1
fi
echo "Passed missing key, changed build ($version to $version.1), shared identity and wrong signer checks."
