#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory>"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
[[ -d "$TARGET_PROJECT" ]] || { err "Target project not found: $TARGET_PROJECT"; exit $EXIT_FAIL; }
need_cmd vivado || exit $EXIT_DEP
need_cmd python3 || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

mapfile -t TB_RELS < <(grep -v '^[[:space:]]*$' "$MANIFEST_TB_LIST" || true)
(( ${#TB_RELS[@]} > 0 )) || { err "No TB files from manifest"; exit $EXIT_FAIL; }

echo "Select TB for Vivado simulation:"
for i in "${!TB_RELS[@]}"; do echo "  [$((i+1))] ${TB_RELS[$i]}"; done
read -r -p "TB number: " n
[[ "$n" =~ ^[0-9]+$ ]] && (( n>=1 && n<=${#TB_RELS[@]} )) || { err "Invalid selection"; exit $EXIT_USAGE; }
TB_REL="${TB_RELS[$((n-1))]}"
TB_FILE="$TARGET_PROJECT/$TB_REL"
TB_TOP="$(python3 "$TEMPLATES_ROOT/contexts/simulation/adapters/python/sim_pick_tb_top.py" "$TB_FILE" 2>/dev/null || true)"
[[ -n "$TB_TOP" ]] || TB_TOP="$(basename "${TB_FILE%.*}")"

VIVADO_ROOT="$TARGET_PROJECT/vivado_project"
LOG_DIR="$TARGET_PROJECT/log/vivado_sim"
mkdir -p "$VIVADO_ROOT" "$LOG_DIR"
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work" "$VIVADO_ROOT"

vivado -mode gui \
  -source "$TEMPLATES_ROOT/contexts/simulation/adapters/tcl/sim_run_vivado.tcl" \
  -log "$LOG_DIR/vivado_sim.log" \
  -journal "$LOG_DIR/vivado_sim.jou" \
  -notrace \
  -tclargs "$TARGET_PROJECT" "$TB_TOP" "$VIVADO_ROOT" "$MANIFEST_SRC_LIST" "$MANIFEST_TB_LIST" "$MANIFEST_INC_LIST"
rc=$?
move_vivado_artifacts "$LOG_DIR" "$PWD" "$TARGET_PROJECT" "$TARGET_PROJECT/work" "$VIVADO_ROOT"
exit $rc
