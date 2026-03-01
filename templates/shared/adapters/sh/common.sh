#!/usr/bin/env bash

set -o pipefail

EXIT_OK=0
EXIT_USAGE=2
EXIT_DEP=3
EXIT_FAIL=5

log() { printf '%s\n' "$*"; }
warn() { printf '[WARN] %s\n' "$*" >&2; }
err() { printf '[ERROR] %s\n' "$*" >&2; }

need_cmd() {
  local c="$1"
  if ! command -v "$c" >/dev/null 2>&1; then
    err "Required command not found: $c"
    return 1
  fi
}

abspath() {
  local p="$1"
  if command -v realpath >/dev/null 2>&1; then
    realpath "$p"
  else
    python3 - "$p" <<'PY'
import os,sys
print(os.path.abspath(sys.argv[1]))
PY
  fi
}

pause_if_needed() {
  local no_pause="${1:-0}"
  if [[ "$no_pause" != "1" ]]; then
    read -r -p "Press Enter to continue..." _
  fi
}

move_vivado_artifacts() {
  local dst="$1"; shift
  local scan
  mkdir -p "$dst"
  for scan in "$@"; do
    [[ -d "$scan" ]] || continue
    shopt -s nullglob
    local f
    for f in "$scan"/vivado.log "$scan"/vivado.jou "$scan"/vivado.pb "$scan"/vivado.str "$scan"/*.backup.log "$scan"/*.backup.jou "$scan"/*.backup.str "$scan"/vivado_*.backup.log "$scan"/vivado_*.backup.jou "$scan"/vivado_*.backup.str; do
      [[ -f "$f" ]] || continue
      mv -f "$f" "$dst/" 2>/dev/null || true
    done
    shopt -u nullglob
  done
}

manifest_bootstrap() {
  local script_dir repo_root target
  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  repo_root="$(cd -- "$script_dir/../../../.." && pwd)"
  target="$1"
  # shellcheck disable=SC1091
  source "$repo_root/templates/shared/adapters/sh/bootstrap_manifest_context.sh" "$target"
}
