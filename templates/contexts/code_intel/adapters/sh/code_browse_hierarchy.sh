#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"
TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [--once] [--include-tb|--tb-only]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd node || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
BROWSE_CLI="$TEMPLATES_ROOT/contexts/code_intel/adapters/cli/code_browse_hierarchy_cli.js"
[[ -f "$BROWSE_CLI" ]] || { err "Hierarchy browser CLI not found: $BROWSE_CLI"; exit $EXIT_DEP; }

shift || true

once=0
scope_specified=0
scope_flag=""
pass_args=()
for a in "$@"; do
  case "$a" in
    --once)
      once=1
      pass_args+=("$a")
      ;;
    --include-tb)
      scope_specified=1
      scope_flag="--include-tb"
      ;;
    --tb-only)
      scope_specified=1
      scope_flag="--tb-only"
      ;;
    *)
      pass_args+=("$a")
      ;;
  esac
done

if [[ $scope_specified -eq 0 && $once -ne 1 && -t 0 ]]; then
  echo "[Hierarchy Scope]"
  echo "  [1] src only (tb hidden)"
  echo "  [2] src + tb"
  echo "  [3] tb only"
  read -r -p "Select scope (1-3, default 1): " sel
  case "${sel,,}" in
    2|all|src+tb) scope_flag="--include-tb" ;;
    3|tb|tb-only|tbonly) scope_flag="--tb-only" ;;
  esac
fi

if [[ -n "$scope_flag" ]]; then
  pass_args+=("$scope_flag")
fi

# NOTE: In some WSL setups `node` may resolve to Windows node.exe.
# Pipe through `cat` so node writes to a non-tty stream and avoids console escape-query artifacts.
node "$BROWSE_CLI" "$TARGET_PROJECT" "${pass_args[@]}" | cat
