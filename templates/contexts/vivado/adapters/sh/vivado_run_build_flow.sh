#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT="${1:-}"
AUTO_PROGRAM=0
NO_PAUSE=0
for a in "${@:2}"; do
  [[ "$a" == "--auto-program" ]] && AUTO_PROGRAM=1
  [[ "$a" == "--no-pause" ]] && NO_PAUSE=1
done
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [--auto-program] [--no-pause]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd vivado || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

LOG_DIR="$TARGET_PROJECT/log"
mkdir -p "$LOG_DIR"
rm -rf "$TARGET_PROJECT/output" && mkdir -p "$TARGET_PROJECT/output"
# output cleanup removes manifest artifacts; rebuild manifest context.
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"

vivado -mode batch -source "$TEMPLATES_ROOT/contexts/vivado/adapters/tcl/vivado_run_build_flow.tcl" -log "$LOG_DIR/vivado_full_build.log" -journal "$LOG_DIR/vivado_full_build.jou" -notrace -tclargs "$TARGET_PROJECT" "$MANIFEST_SRC_LIST" "$MANIFEST_XDC_LIST" "$MANIFEST_INC_LIST"
build_rc=$?
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"
(( build_rc == 0 )) || { err "Build failed. Check $LOG_DIR/vivado_full_build.log"; pause_if_needed "$NO_PAUSE"; exit $build_rc; }

vivado -mode batch -source "$TEMPLATES_ROOT/contexts/code_intel/adapters/tcl/code_export_hierarchy_mermaid.tcl" -log "$LOG_DIR/rtl_hier.log" -journal "$LOG_DIR/rtl_hier.jou" -notrace -tclargs "$TARGET_PROJECT" "$MANIFEST_SRC_LIST" || warn "RTL hierarchy extraction failed"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"

vivado -mode batch -source "$TEMPLATES_ROOT/contexts/reporting/adapters/tcl/report_generate_html.tcl" -log "$LOG_DIR/report_gen.log" -journal "$LOG_DIR/report_gen.jou" -notrace -tclargs "$TARGET_PROJECT" "$MANIFEST_SRC_LIST" || warn "Report generation returned error"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"

if [[ "$AUTO_PROGRAM" == "1" ]]; then
  "$SCRIPT_DIR/vivado_program_fpga.sh" "$TARGET_PROJECT" --no-pause || warn "Auto program failed"
else
  read -r -p "Run vivado_program_fpga.sh now? [y/N]: " ans
  if [[ "${ans,,}" == "y" ]]; then
    "$SCRIPT_DIR/vivado_program_fpga.sh" "$TARGET_PROJECT" --no-pause || warn "Program failed"
  fi
fi
pause_if_needed "$NO_PAUSE"
