#!/usr/bin/env bash
# Run on the OLD machine. Fills secrets/ops.sops.yaml so a NEW machine can restore it.
#
#   1. File credentials (secrets/ops-files.conf): each file is base64-encoded and written
#      into the sops file with `sops set --value-stdin`. Contents never touch argv, a
#      shell variable, the terminal or a log.
#   2. fy secrets: `fy secret` has no export by design, so this opens `sops edit` and you
#      type each value once, replacing TODO. Leave TODO on any you do not have.
#
# Nothing here prints a secret value. Never decrypts to disk.
#
# Usage: scripts/secrets-capture.sh [--dry-run] [--files-only | --fy-only]
#   --dry-run     list names and what would happen; no key needed, nothing written
#   --files-only  skip the sops edit step
#   --fy-only     skip the file step
# Env: OPS_SOPS_FILE (default <repo>/secrets/ops.sops.yaml), OPS_FILES_CONF,
#      SOPS_AGE_KEY_FILE (default ~/.config/sops/age/keys.txt)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPS="${OPS_SOPS_FILE:-$ROOT/secrets/ops.sops.yaml}"
CONF="${OPS_FILES_CONF:-$ROOT/secrets/ops-files.conf}"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"

dry=0 do_files=1 do_fy=1
for a in "$@"; do
  case "$a" in
    --dry-run) dry=1 ;;
    --files-only) do_fy=0 ;;
    --fy-only) do_files=0 ;;
    -h | --help)
      sed -n "2,15p" "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "unknown option: $a" >&2
      exit 2
      ;;
  esac
done

[ -f "$OPS" ] || {
  echo "missing $OPS" >&2
  exit 1
}
[ -f "$CONF" ] || {
  echo "missing $CONF" >&2
  exit 1
}
if [ "$dry" -eq 0 ] && [ ! -f "$SOPS_AGE_KEY_FILE" ]; then
  echo "no age key at $SOPS_AGE_KEY_FILE (put it back from your password manager first)" >&2
  exit 1
fi

# Names live in the clear in a sops file (only values are encrypted), so this needs no key.
fy_names() { yq -r '.fy // {} | keys | .[]' "$OPS"; }

captured=0 missing=0
if [ "$do_files" -eq 1 ]; then
  echo "== file credentials =="
  while IFS='|' read -r id path _mode _desc; do
    id="${id//[[:space:]]/}"
    case "$id" in '' | '#'*) continue ;; esac
    path="${path#"${path%%[![:space:]]*}"}"
    path="${path%"${path##*[![:space:]]}"}"
    path="${path/#\~/$HOME}"
    if [ ! -s "$path" ]; then
      echo "  [missing]  $id  ($path)"
      missing=$((missing + 1))
      continue
    fi
    if [ "$dry" -eq 1 ]; then
      echo "  [would capture]  $id  ($path, $(wc -c <"$path") bytes)"
      continue
    fi
    # base64 keeps binary files and newlines intact; the JSON quotes make it a sops string.
    { printf '"'; base64 -w0 "$path"; printf '"'; } |
      sops set --value-stdin "$OPS" "[\"files\"][\"$id\"]"
    echo "  [captured]  $id  ($(wc -c <"$path") bytes)"
    captured=$((captured + 1))
  done <"$CONF"
  echo "files: $captured captured, $missing missing"
fi

if [ "$do_fy" -eq 1 ]; then
  echo "== fy secrets (type each value once; there is no export) =="
  fy_names | sed 's/^/  /'
  if [ "$dry" -eq 1 ]; then
    echo "  (dry run: would open: sops edit $OPS)"
  else
    echo "Opening sops edit. Replace TODO with the value for each name, save, quit."
    sops edit "$OPS"
  fi
fi

if [ "$dry" -eq 1 ]; then
  echo "dry run: nothing written."
else
  echo "done. Next: git add secrets/ops.sops.yaml && git commit && git push"
fi
