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

[[ -d "$TARGET_PROJECT/output/reports" ]] || { err "output/reports not found. Run build flow first."; exit $EXIT_FAIL; }
LOG_DIR="$TARGET_PROJECT/log"; mkdir -p "$LOG_DIR"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"
vivado -mode batch -source "$TEMPLATES_ROOT/contexts/reporting/adapters/tcl/report_generate_html.tcl" -log "$LOG_DIR/report_gen_standalone.log" -journal "$LOG_DIR/report_gen_standalone.jou" -notrace -tclargs "$TARGET_PROJECT" "$MANIFEST_SRC_LIST"
rc=$?
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work"
(( rc == 0 )) && log "[SUCCESS] Report generated: $TARGET_PROJECT/output/FINALReport/Final_Build_Report.html"
pause_if_needed "$NO_PAUSE"
exit $rc
