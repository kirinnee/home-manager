#!/usr/bin/env bash
# Run on the NEW machine, after the age key is back at ~/.config/sops/age/keys.txt.
#
#   fy secrets   sops -d --extract <key> piped straight into `fy secret set NAME`
#   files        written with their recorded mode (umask 077 until chmod), parent dirs made
#   skipped      anything still TODO in the sops file, or already present (use --force to overwrite)
#
# Five fy secrets (the LLM provider keys) are not duplicated in ops.sops.yaml: they are read from
# the existing secrets.enc.yaml `.env` block instead. No secret value is ever printed.
#
# Usage: scripts/secrets-restore.sh [--dry-run] [--force] [--fy-only | --files-only]
#   --dry-run     list names, paths and what already exists; no key needed, nothing written
#   --force       overwrite fy secrets / files that already exist
# Env: OPS_SOPS_FILE, OPS_FILES_CONF, MAIN_SOPS_FILE (default <repo>/secrets.enc.yaml),
#      SOPS_AGE_KEY_FILE (default ~/.config/sops/age/keys.txt)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPS="${OPS_SOPS_FILE:-$ROOT/secrets/ops.sops.yaml}"
MAIN="${MAIN_SOPS_FILE:-$ROOT/secrets.enc.yaml}"
CONF="${OPS_FILES_CONF:-$ROOT/secrets/ops-files.conf}"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"

# fy secrets whose value lives in secrets.enc.yaml (.env.<NAME>) rather than ops.sops.yaml.
FY_FROM_MAIN=(GROQ_API_KEY MINIMAX_API_KEY DEEPSEEK_API_KEY ZAI_API_KEY_A ZAI_API_KEY_B)

dry=0 force=0 do_files=1 do_fy=1
for a in "$@"; do
  case "$a" in
    --dry-run) dry=1 ;;
    --force) force=1 ;;
    --fy-only) do_files=0 ;;
    --files-only) do_fy=0 ;;
    -h | --help)
      sed -n '2,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "unknown option: $a" >&2
      exit 2
      ;;
  esac
done

for f in "$OPS" "$CONF"; do
  [ -f "$f" ] || {
    echo "missing $f" >&2
    exit 1
  }
done
if [ "$dry" -eq 0 ]; then
  [ -f "$SOPS_AGE_KEY_FILE" ] || {
    echo "no age key at $SOPS_AGE_KEY_FILE. Step 1 of docs/secrets.md: restore it from your password manager." >&2
    exit 1
  }
  command -v fy >/dev/null || {
    echo "fy not found on PATH" >&2
    exit 1
  }
fi

# Names that fy already holds (names only). Empty if fy is absent (dry-run on a bare box).
existing=""
if command -v fy >/dev/null 2>&1; then
  existing="$(fy secret ls 2>/dev/null | awk '/^ +[A-Z0-9_]+ /{print $1}' || true)"
fi
fy_has() { printf '%s\n' "$existing" | grep -qx "$1"; }

# Names are plaintext in a sops file, so listing them needs no key.
fy_names() { yq -r '.fy // {} | keys | .[]' "$OPS"; }

# True when the extracted value is the TODO placeholder (or the key is absent). Prints nothing.
is_todo() { # file key-path
  sops decrypt --extract "$2" "$1" 2>/dev/null | grep -qx 'TODO' ||
    ! sops decrypt --extract "$2" "$1" >/dev/null 2>&1
}

restored=0 skipped=0
declare -a todo=() failed=()

if [ "$do_fy" -eq 1 ]; then
  echo "== fy secrets =="
  # name:file pairs: ops-owned first, then the ones read from the main sops file.
  pairs=()
  while IFS= read -r n; do [ -n "$n" ] && pairs+=("$n:$OPS"); done < <(fy_names)
  for n in "${FY_FROM_MAIN[@]}"; do pairs+=("$n:$MAIN"); done

  for pair in "${pairs[@]}"; do
    name="${pair%%:*}" file="${pair#*:}"
    if [ "$file" = "$MAIN" ]; then
      key="[\"env\"][\"$name\"]"
      src="secrets.enc.yaml"
    else
      key="[\"fy\"][\"$name\"]"
      src="ops.sops.yaml"
    fi
    if [ "$dry" -eq 1 ]; then
      state="not set"
      fy_has "$name" && state="already set"
      echo "  $name  <- $src  ($state)"
      continue
    fi
    if [ "$force" -eq 0 ] && fy_has "$name"; then
      echo "  [skip: already set]  $name"
      skipped=$((skipped + 1))
      continue
    fi
    if is_todo "$file" "$key"; then
      echo "  [skip: still TODO]   $name"
      todo+=("fy:$name")
      continue
    fi
    # Piped straight through: the value is never in a variable, argv or the terminal.
    if sops decrypt --extract "$key" "$file" | fy secret set "$name" >/dev/null; then
      echo "  [restored]           $name"
      restored=$((restored + 1))
    else
      echo "  [FAILED]             $name"
      failed+=("fy:$name")
    fi
  done
fi

if [ "$do_files" -eq 1 ]; then
  echo "== files =="
  while IFS='|' read -r id path mode _desc; do
    id="${id//[[:space:]]/}"
    case "$id" in '' | '#'*) continue ;; esac
    path="${path#"${path%%[![:space:]]*}"}"
    path="${path%"${path##*[![:space:]]}"}"
    path="${path/#\~/$HOME}"
    mode="${mode//[[:space:]]/}"
    key="[\"files\"][\"$id\"]"
    if [ "$dry" -eq 1 ]; then
      state="missing"
      [ -e "$path" ] && state="exists"
      echo "  $id  -> $path  (mode $mode, $state)"
      continue
    fi
    if [ "$force" -eq 0 ] && [ -e "$path" ]; then
      echo "  [skip: exists]       $id  ($path)"
      skipped=$((skipped + 1))
      continue
    fi
    if is_todo "$OPS" "$key"; then
      echo "  [skip: still TODO]   $id"
      todo+=("file:$id")
      continue
    fi
    mkdir -p "$(dirname "$path")"
    tmp="$(umask 077 && mktemp "$path.restore.XXXXXX")"
    if sops decrypt --extract "$key" "$OPS" | base64 -d >"$tmp"; then
      chmod "$mode" "$tmp"
      # A 0400 target blocks a later overwrite, so replace via rename.
      mv -f "$tmp" "$path"
      echo "  [restored]           $id  -> $path"
      restored=$((restored + 1))
    else
      rm -f "$tmp"
      echo "  [FAILED]             $id"
      failed+=("file:$id")
    fi
  done <"$CONF"
fi

if [ "$dry" -eq 1 ]; then
  echo "dry run: nothing written, nothing decrypted."
  exit 0
fi

echo
echo "restored: $restored   skipped: $skipped   still TODO: ${#todo[@]}   failed: ${#failed[@]}"
if [ "${#todo[@]}" -gt 0 ]; then
  echo "Still TODO (fill on the old machine with scripts/secrets-capture.sh):"
  printf '  %s\n' "${todo[@]}"
fi
if [ "${#failed[@]}" -gt 0 ]; then
  echo "Failed:"
  printf '  %s\n' "${failed[@]}"
  exit 1
fi
echo "Next: the re-login checklist in docs/secrets.md (step 3)."
