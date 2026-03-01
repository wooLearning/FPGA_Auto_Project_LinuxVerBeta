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
LOG_DIR="$TARGET_PROJECT/log"
mkdir -p "$LOG_DIR"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT"
vivado -mode gui -source "$TEMPLATES_ROOT/contexts/vivado/adapters/tcl/vivado_launch_ipi_gui.tcl" -log "$LOG_DIR/vivado_ipi_gui.log" -journal "$LOG_DIR/vivado_ipi_gui.jou" -notrace -tclargs "$TARGET_PROJECT" "$MANIFEST_SRC_LIST" "$MANIFEST_TB_LIST" "$MANIFEST_XDC_LIST"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT"
