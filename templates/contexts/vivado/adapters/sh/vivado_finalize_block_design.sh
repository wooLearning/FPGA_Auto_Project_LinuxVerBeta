#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"
TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory>"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd vivado || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
LOG_DIR="$TARGET_PROJECT/log"; mkdir -p "$LOG_DIR"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT"
vivado -mode batch -source "$TEMPLATES_ROOT/contexts/vivado/adapters/tcl/vivado_finalize_block_design.tcl" -notrace -log "$LOG_DIR/finalize_block_design.log" -journal "$LOG_DIR/finalize_block_design.jou"
rc=$?
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT"
exit $rc
