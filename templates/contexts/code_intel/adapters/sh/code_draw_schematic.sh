#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"
TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory>"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

YOSYS_CMD=""
# Prefer native Linux yosys first.
if [[ -x /usr/bin/yosys ]]; then
  YOSYS_CMD="/usr/bin/yosys"
elif command -v yosys >/dev/null 2>&1; then
  YOSYS_PATH="$(command -v yosys)"
  YOSYS_CMD="$YOSYS_PATH"
elif command -v yowasp-yosys >/dev/null 2>&1; then
  YOSYS_CMD="$(command -v yowasp-yosys)"
fi
[[ -n "$YOSYS_CMD" ]] || { err "Neither 'yosys' nor 'yowasp-yosys' found in PATH"; exit $EXIT_DEP; }
need_cmd node || exit $EXIT_DEP
NETLISTSVG_CMD="$TEMPLATES_ROOT/node_modules/netlistsvg/bin/netlistsvg.js"
[[ -f "$NETLISTSVG_CMD" ]] || { err "netlistsvg not found. Run: (cd templates && npm install)"; exit $EXIT_DEP; }
SKIN_SVG="$TEMPLATES_ROOT/contexts/code_intel/assets/diagram_skin.svg"
[[ -f "$SKIN_SVG" ]] || { err "diagram skin not found: $SKIN_SVG"; exit $EXIT_DEP; }
SVG2DRAWIO_CMD="$TEMPLATES_ROOT/contexts/code_intel/adapters/cli/code_convert_svg_to_drawio_cli.js"
[[ -f "$SVG2DRAWIO_CMD" ]] || { err "svg->drawio converter not found: $SVG2DRAWIO_CMD"; exit $EXIT_DEP; }
SVG_ANNOTATE_BW_CMD="$TEMPLATES_ROOT/contexts/code_intel/adapters/cli/code_annotate_svg_buswidth_cli.js"
[[ -f "$SVG_ANNOTATE_BW_CMD" ]] || { err "svg bus-width annotator not found: $SVG_ANNOTATE_BW_CMD"; exit $EXIT_DEP; }
SIMPLE_SVG_PY="$TEMPLATES_ROOT/contexts/code_intel/adapters/python/code_generate_simple_svg.py"
[[ -f "$SIMPLE_SVG_PY" ]] || { err "simple svg generator not found: $SIMPLE_SVG_PY"; exit $EXIT_DEP; }
need_cmd python3 || exit $EXIT_DEP

mapfile -t SRC_RELS < <(grep -E '\.(v|sv)$' "$MANIFEST_SRC_LIST" | sed 's/\r$//' || true)
(( ${#SRC_RELS[@]} > 0 )) || { err "No Verilog source files found in manifest"; exit $EXIT_FAIL; }

echo "Module selection:"
for i in "${!SRC_RELS[@]}"; do echo "  [$((i+1))] $(basename "${SRC_RELS[$i]%.*}")"; done
read -r -p "Select module number(s) or ALL [default 1]: " sel
[[ -z "$sel" ]] && sel="1"
mods=()
if [[ "${sel^^}" == "ALL" ]]; then
  for r in "${SRC_RELS[@]}"; do mods+=("$(basename "${r%.*}")"); done
else
  sel="${sel//,/ }"
  for t in $sel; do
    [[ "$t" =~ ^[0-9]+$ ]] && (( t>=1 && t<=${#SRC_RELS[@]} )) && mods+=("$(basename "${SRC_RELS[$((t-1))]%.*}")")
  done
fi
(( ${#mods[@]} > 0 )) || { err "No valid module selected"; exit $EXIT_USAGE; }

mkdir -p "$TARGET_PROJECT/output/Diagram/JSON" "$TARGET_PROJECT/output/Diagram/Simple" "$TARGET_PROJECT/output/Diagram/Detailed"

list_file="$TARGET_PROJECT/output/Diagram/JSON/all_sources.f"
: > "$list_file"
for r in "${SRC_RELS[@]}"; do
  [[ -n "$r" ]] || continue
  echo "$TARGET_PROJECT/$r" >> "$list_file"
done

for m in "${mods[@]}"; do
  json_out="$TARGET_PROJECT/output/Diagram/JSON/output_${m}.json"
  svg_detailed="$TARGET_PROJECT/output/Diagram/Detailed/${m}_detailed.svg"
  drawio_detailed="$TARGET_PROJECT/output/Diagram/Detailed/${m}_detailed.drawio"
  svg_simple="$TARGET_PROJECT/output/Diagram/Simple/${m}.svg"
  drawio_simple="$TARGET_PROJECT/output/Diagram/Simple/${m}.drawio"

  "$YOSYS_CMD" -p "read_verilog -sv $(tr '\n' ' ' < "$list_file"); hierarchy -top $m; proc; opt; write_json $json_out" >/dev/null 2>&1 || { warn "yosys failed for $m"; continue; }

  # Use custom skin for FF/gate primitive symbol mapping parity with Windows flow.
  node "$NETLISTSVG_CMD" "$json_out" --skin "$SKIN_SVG" -o "$svg_detailed" >/dev/null 2>&1 || { warn "netlistsvg failed for $m"; continue; }
  node "$SVG_ANNOTATE_BW_CMD" "$svg_detailed" >/dev/null 2>&1 || warn "svg bit-width annotation failed for $m"

  # Generate true simple-box SVG from module source.
  src_rel=""
  for r in "${SRC_RELS[@]}"; do
    [[ "$(basename "${r%.*}")" == "$m" ]] && src_rel="$r" && break
  done
  if [[ -n "$src_rel" ]]; then
    python3 "$SIMPLE_SVG_PY" "$TARGET_PROJECT/$src_rel" "$svg_simple" >/dev/null 2>&1 || warn "simple svg generation failed for $m"
    node "$SVG_ANNOTATE_BW_CMD" "$svg_simple" >/dev/null 2>&1 || warn "svg bit-width annotation failed for simple: $m"
  else
    warn "source path not found for simple svg: $m"
  fi
  node "$SVG2DRAWIO_CMD" "$svg_detailed" "$drawio_detailed" >/dev/null 2>&1 || warn "drawio conversion failed for detailed: $m"
  node "$SVG2DRAWIO_CMD" "$svg_simple" "$drawio_simple" >/dev/null 2>&1 || warn "drawio conversion failed for simple: $m"
  echo "[OK] $svg_detailed"
done
