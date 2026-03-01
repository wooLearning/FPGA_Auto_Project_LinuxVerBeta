#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
REPO_ROOT="$(cd -- "$TEMPLATES_ROOT/.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

NO_PAUSE=0
TARGET_PROJECT=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-pause) NO_PAUSE=1 ;;
    *) [[ -z "$TARGET_PROJECT" ]] && TARGET_PROJECT="$1" || warn "Ignoring arg: $1" ;;
  esac
  shift
done
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [--no-pause]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
[[ -d "$TARGET_PROJECT" ]] || { err "Target project not found: $TARGET_PROJECT"; exit $EXIT_FAIL; }
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
need_cmd python3 || exit $EXIT_DEP
PY_SCRIPT="$REPO_ROOT/templates/vcd2sgv/vcd2svg_interactive.py"
[[ -f "$PY_SCRIPT" ]] || { err "Interactive SVG tool not found: $PY_SCRIPT"; exit $EXIT_FAIL; }
python3 "$PY_SCRIPT" "$TARGET_PROJECT"
rc=$?
pause_if_needed "$NO_PAUSE"
exit $rc
