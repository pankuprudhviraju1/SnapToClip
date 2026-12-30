#!/bin/bash
# Run once on a new Mac, never as part of a normal build.
set -euo pipefail
umask 077
keychain="$HOME/Library/Keychains/login.keychain-db"
label="SnapToClip Local Code Signing"
directory="$HOME/Library/Application Support/SnapToClip"
pin="$directory/signing-identity.txt"

if [[ ! -f "$keychain" || -e "$pin" ]]; then
    echo "Login Keychain unavailable or signing already configured. No changes made." >&2
    exit 1
fi
if /usr/bin/security find-certificate -c "$label" "$keychain" >/dev/null 2>&1; then
    echo "SnapToClip already has a certificate. Restore its original fingerprint instead." >&2
    exit 1
elif [[ $? -ne 44 ]]; then  # errSecItemNotFound
    echo "Cannot check the login Keychain. No changes made." >&2
    exit 1
fi

mkdir -p "$directory"
temp=$(mktemp -d "${TMPDIR:-/tmp}/SnapToClipSigning.XXXXXXXX")
trap 'rm -f "$temp/identity.pem" "$temp/cert.pem"; rmdir "$temp"' EXIT
/usr/bin/openssl genrsa -out "$temp/identity.pem" 3072
/usr/bin/openssl req -new -x509 -sha256 -days 3650 -subj "/CN=$label" \
    -key "$temp/identity.pem" -out "$temp/cert.pem" \
    -addext "basicConstraints=critical,CA:FALSE" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning"
cat "$temp/cert.pem" >> "$temp/identity.pem"
/usr/bin/security import "$temp/identity.pem" -k "$keychain" -f pemseq -x -T /usr/bin/codesign
rm -f "$temp/identity.pem"

# codesign accepts a certificate's SHA-1 fingerprint as its exact identity selector.
fingerprint=$(/usr/bin/openssl x509 -in "$temp/cert.pem" -noout -sha1 -fingerprint | cut -d= -f2 | tr -d :)
[[ "$fingerprint" =~ ^[A-F0-9]{40}$ ]]
/usr/bin/security find-identity -p codesigning "$keychain" | grep -F "$fingerprint"
set -C
printf '%s\n' "$fingerprint" > "$pin"
echo "Saved the public certificate fingerprint to $pin"
