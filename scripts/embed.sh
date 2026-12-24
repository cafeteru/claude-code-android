#!/usr/bin/env bash
# embed.sh: write the shared parts into install.sh and migrate.sh.
#
# Edit the sources, then run this. Do not edit the copies.
#   native/runtime-payload.env and .b64  -> both installers
#   native/runtime-functions.sh          -> both installers
#   native/wrapper.sh.in                 -> both installers (the launcher heredoc)
#   native/claude-tap.py                 -> both installers
#   install.sh "prompts" and "resolve-download-patch" blocks -> migrate.sh
#
# Usage: bash scripts/embed.sh
set -euo pipefail
root="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)"
temp="$(mktemp -d "${TMPDIR:-/tmp}/cc-embed.XXXXXX")"
trap 'rm -rf "$temp"' EXIT
fail() { printf '[fail] %s\n' "$*" >&2; exit 1; }

# The launcher is written by an unquoted heredoc: escape the source for it, then
# turn each @NAME@ back into a value the installer expands.
sed -e 's/\\/\\\\/g' -e 's/\$/\\$/g' -e 's/`/\\`/g' "$root/native/wrapper.sh.in" > "$temp/escaped"
functions_line="$(grep -E '^\$\(declare -f ' "$root/install.sh")" || fail 'no "declare -f" line in install.sh'
while IFS= read -r line || [ -n "$line" ]; do
  for name in CCA_VERSION VERSIONS_DIR PREFIX GLIBC_LD LIBC_PATH PATCHELF NATIVE_LAUNCHER NATIVE_SHIM NATIVE_REDIRECT TERMUX_EXEC RUNTIME_ID NATIVE_LAUNCHER_SHA256 NATIVE_SHIM_SHA256 NATIVE_REDIRECT_SHA256; do
    line="${line//@$name@/\$$name}"
  done
  line="${line//@FUNCTIONS@/$functions_line}"
  printf '%s\n' "$line"
done < "$temp/escaped" > "$temp/wrapper"

# replace FILE BEGIN_REGEX END_REGEX CONTENT_FILE KEEP_BEGIN
# Replaces the lines between the two markers. The end marker is kept; the begin
# marker is kept when KEEP_BEGIN is 1, else CONTENT_FILE supplies it.
replace() {
  BEGIN_RE="$2" END_RE="$3" CONTENT="$4" KEEP="$5" awk '
    !inside && $0 ~ ENVIRON["BEGIN_RE"] {
      if (ENVIRON["KEEP"] == 1) print
      while ((getline line < ENVIRON["CONTENT"]) > 0) print line
      inside = 1; found = 1; next
    }
    inside && $0 ~ ENVIRON["END_RE"] { inside = 0 }
    !inside { print }
    END { if (!found || inside) exit 1 }
  ' "$1" > "$temp/out" || fail "markers $2 / $3 not found in $1"
  cat "$temp/out" > "$1"   # keeps the file's mode
}

for installer in "$root/install.sh" "$root/migrate.sh"; do
  while IFS='=' read -r key value; do
    grep -q "^$key=" "$installer" || fail "$installer has no $key line"
    sed "s/^$key=.*/$key=$value/" "$installer" > "$temp/out"
    cat "$temp/out" > "$installer"
  done < "$root/native/runtime-payload.env"
  replace "$installer" "^  cat <<'CC_NATIVE_BASE64'\$" '^CC_NATIVE_BASE64$' "$root/native/runtime-payload.b64" 1
  replace "$installer" '^# Shared installer and generated-wrapper functions' '^# SYNC:END native-runtime' "$root/native/runtime-functions.sh" 0
  replace "$installer" '^cat > "\$WRAPPER" <<EOF$' '^EOF$' "$temp/wrapper" 1
done

# claude-tap goes into install.sh; the prompts block below carries it on.
replace "$root/install.sh" "<<'CC_TAP'\$" '^CC_TAP$' "$root/native/claude-tap.py" 1

for block in prompts resolve-download-patch; do
  awk -v name="$block" '
    $0 ~ "^# SYNC:END " name { inside = 0 }
    inside { print }
    $0 ~ "^# SYNC:BEGIN " name { inside = 1 }
  ' "$root/install.sh" > "$temp/block"
  [ -s "$temp/block" ] || fail "install.sh has no $block block"
  replace "$root/migrate.sh" "^# SYNC:BEGIN $block" "^# SYNC:END $block" "$temp/block" 1
done
printf '[ok] install.sh and migrate.sh rebuilt from their sources\n'
