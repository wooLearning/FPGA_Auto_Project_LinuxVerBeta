#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT="${1:-}"
NO_PAUSE=0
[[ "${2:-}" == "--no-pause" ]] && NO_PAUSE=1
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [--no-pause]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd vivado || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

LOG_DIR="$TARGET_PROJECT/log"
mkdir -p "$LOG_DIR" "$TARGET_PROJECT/output"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"

vivado -mode batch -source "$TEMPLATES_ROOT/contexts/vivado/adapters/tcl/vivado_program_device.tcl" -notrace -log "$LOG_DIR/vivado_program.log" -journal "$LOG_DIR/vivado_program.jou"
rc=$?
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"
if (( rc != 0 )); then err "Programming failed. Check $LOG_DIR/vivado_program.log"; fi
pause_if_needed "$NO_PAUSE"
exit $rc
