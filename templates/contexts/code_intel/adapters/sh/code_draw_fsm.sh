#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory>"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd node || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

FSM_TOOL="$TEMPLATES_ROOT/contexts/code_intel/adapters/cli/code_generate_fsm_cli.js"
DRAWIO_TOOL="$TEMPLATES_ROOT/contexts/code_intel/adapters/cli/code_convert_svg_to_drawio_cli.js"

mapfile -t SRC_RELS < <(grep -E '\.(v|sv)$' "$MANIFEST_SRC_LIST" || true)
(( ${#SRC_RELS[@]} > 0 )) || { err "No source files in manifest"; exit $EXIT_FAIL; }

echo "FSM module selection:"
for i in "${!SRC_RELS[@]}"; do
  b="$(basename "${SRC_RELS[$i]}")"; echo "  [$((i+1))] ${b%.*}"
done
read -r -p "Select module number(s) or ALL: " sel
if [[ -z "$sel" ]]; then sel="1"; fi

mods=()
if [[ "${sel^^}" == "ALL" ]]; then
  for r in "${SRC_RELS[@]}"; do mods+=("$(basename "${r%.*}")"); done
else
  sel="${sel//,/ }"
  for t in $sel; do
    if [[ "$t" =~ ^[0-9]+$ ]] && (( t>=1 && t<=${#SRC_RELS[@]} )); then
      mods+=("$(basename "${SRC_RELS[$((t-1))]%.*}")")
    fi
  done
fi
(( ${#mods[@]} > 0 )) || { err "No valid module selected"; exit $EXIT_USAGE; }

mkdir -p "$TARGET_PROJECT/output/fsm/svg" "$TARGET_PROJECT/output/fsm/drawio"

for m in "${mods[@]}"; do
  src=""
  for r in "${SRC_RELS[@]}"; do
    [[ "$(basename "${r%.*}")" == "$m" ]] && src="$TARGET_PROJECT/$r" && break
  done
  [[ -n "$src" ]] || continue
  svg="$TARGET_PROJECT/output/fsm/svg/${m}_fsm.svg"
  drawio="$TARGET_PROJECT/output/fsm/drawio/${m}_fsm.drawio"
  node "$FSM_TOOL" --verilog "$src" --out "$svg" --module "$m" --engine auto --direction both || continue
  if [[ -f "$DRAWIO_TOOL" ]]; then node "$DRAWIO_TOOL" "$svg" "$drawio" || true; fi
  echo "[OK] $m"
done
