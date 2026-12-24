#!/usr/bin/env bash
# release-signature-tests.sh: cc_release_checksum with real gpg and jq. Releases
# are signed here with a throwaway key whose fingerprint replaces Anthropic's in
# the function under test; only the download is faked.
set -u
here="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)"
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); printf 'PASS  %s\n' "$1"; }
no(){ FAIL=$((FAIL+1)); printf 'FAIL  %s\n' "$1"; }

ROOT="$(mktemp -d)"
trap 'gpgconf --homedir "$ROOT/signer" --kill all >/dev/null 2>&1; rm -rf "$ROOT"' EXIT
PREFIX="$ROOT/prefix"; mkdir -p "$PREFIX/tmp" "$ROOT/signer" "$ROOT/server"
chmod 700 "$ROOT/signer"
sign(){ gpg --homedir "$ROOT/signer" --batch --quiet --pinentry-mode loopback --passphrase '' "$@"; }
sign --quick-generate-key 'release <release@example.test>' rsa2048 sign never 2>/dev/null
fpr="$(sign --with-colons --list-keys | awk -F: '$1=="fpr" { print $10; exit }')"
[ -n "$fpr" ] || { echo 'could not create the test key' >&2; exit 1; }
sign --armor --export > "$ROOT/server/claude-code.asc"

eval "$(awk '/^cc_release_checksum\(\) \{$/ { p=1 } p { print } p && /^}$/ { exit }' "$here/native/runtime-functions.sh" |
  sed "s/31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE/$fpr/")"

# curl -fsSL --max-time N URL -o FILE: serve the file of the same name.
curl(){
  local url='' out=''
  while [ $# -gt 0 ]; do
    case "$1" in -o) out=$2; shift 2 ;; http*) url=$1; shift ;; *) shift ;; esac
  done
  cp "$ROOT/server/${url##*/}" "$out" 2>/dev/null
}

publish(){ # VERSION_IN_MANIFEST
  printf '{"version":"%s","platforms":{"linux-arm64":{"checksum":"abc123"}}}\n' "$1" > "$ROOT/server/manifest.json"
  rm -f "$ROOT/server/manifest.json.sig"
  sign --detach-sign --output "$ROOT/server/manifest.json.sig" "$ROOT/server/manifest.json"
}
check(){ # NAME EXPECTED_STATUS EXPECTED_OUTPUT VERSION
  local out rc=0
  out="$(cc_release_checksum https://example.invalid/r "$4")" || rc=$?
  if [ "$rc" = "$2" ] && [ "$out" = "$3" ]; then ok "$1"; else no "$1 (status $rc, output '$out')"; fi
}

publish 2.1.300
check 'a signed manifest gives its checksum' 0 abc123 2.1.300
check 'an older signed manifest cannot stand in for a release' 1 '' 2.1.301
sed -i 's/abc123/evil99/' "$ROOT/server/manifest.json"
check 'a manifest changed after signing is refused' 1 '' 2.1.300
publish 2.1.300; rm "$ROOT/server/manifest.json.sig"
check 'a signed release without its signature is not accepted' 2 '' 2.1.300
publish 2.1.50; rm "$ROOT/server/manifest.json.sig"
check 'a release older than signing needs no signature' 0 abc123 2.1.50
publish 2.1.300
( cd "$ROOT" && mkdir other && chmod 700 other &&
  gpg --homedir "$ROOT/other" --batch --quiet --pinentry-mode loopback --passphrase '' \
    --quick-generate-key 'other <other@example.test>' rsa2048 sign never 2>/dev/null &&
  rm server/manifest.json.sig &&
  gpg --homedir "$ROOT/other" --batch --quiet --pinentry-mode loopback --passphrase '' \
    --detach-sign --output server/manifest.json.sig server/manifest.json &&
  gpg --homedir "$ROOT/other" --batch --armor --export > server/claude-code.asc )
gpgconf --homedir "$ROOT/other" --kill all >/dev/null 2>&1
check 'a signature from another key is refused' 1 '' 2.1.300

printf '\nPassed: %d\nFailed: %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
