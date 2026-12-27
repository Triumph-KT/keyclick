#!/bin/sh
# Sign an app with this build machine's own long-lived certificate, creating it on first use.
# A stable signature lets macOS keep the Input Monitoring permission across updates.
set -eu
app="$1"
dir="${KEYCLICK_SIGNING_DIR:-$HOME/.keyclick-signing}"
keychain="$dir/signing.keychain-db"
name="KeyClick Signing"
openssl=/usr/bin/openssl

# The password reaches `security` on stdin only, never as a process argument.
unlock() {
  printf 'unlock-keychain -p %s "%s"\n' "$(cat "$dir/password")" "$keychain" | security -i
}

if [ ! -f "$dir/ready" ]; then
  umask 077
  rm -rf "$dir"
  mkdir -p "$dir"
  "$openssl" rand -hex 24 >"$dir/password"
  "$openssl" req -x509 -newkey rsa:2048 -nodes -days 7300 -subj "/CN=$name" \
    -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" \
    -keyout "$dir/key.pem" -out "$dir/cert.pem" 2>/dev/null
  "$openssl" pkcs12 -export -inkey "$dir/key.pem" -in "$dir/cert.pem" -out "$dir/identity.p12" \
    -passout "file:$dir/password"
  password="$(cat "$dir/password")"
  {
    printf 'create-keychain -p %s "%s"\n' "$password" "$keychain"
    printf 'set-keychain-settings "%s"\n' "$keychain"
    printf 'unlock-keychain -p %s "%s"\n' "$password" "$keychain"
    printf 'import "%s" -k "%s" -P %s -T /usr/bin/codesign\n' "$dir/identity.p12" "$keychain" "$password"
    printf 'set-key-partition-list -S apple-tool:,apple: -s -k %s "%s"\n' "$password" "$keychain"
  } | security -i >/dev/null
  rm "$dir/key.pem" "$dir/identity.p12"
  touch "$dir/ready"
fi

unlock
# codesign only finds identities in keychains on the search list; put the list back afterwards.
previous="$(security list-keychains -d user | tr -d '"')"
# shellcheck disable=SC2086
trap 'security list-keychains -d user -s $previous' EXIT
# shellcheck disable=SC2086
security list-keychains -d user -s "$keychain" $previous
identity="$(security find-identity -p codesigning "$keychain" | awk -v n="$name" 'index($0, n) {print $2; exit}')"
codesign --force --sign "$identity" --keychain "$keychain" "$app"
