#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT=""
TB_FILTER=""
FORCE_ALL=0
NO_PAUSE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-pause) NO_PAUSE=1 ;;
    --all) FORCE_ALL=1 ;;
    --tb)
      shift
      [[ $# -gt 0 ]] || { err "--tb requires value"; exit $EXIT_USAGE; }
      TB_FILTER="$1"
      ;;
    --tb=*) TB_FILTER="${1#--tb=}" ;;
    *)
      if [[ -z "$TARGET_PROJECT" ]]; then TARGET_PROJECT="$1"
      elif [[ -z "$TB_FILTER" ]]; then TB_FILTER="$1"
      else warn "Ignoring extra argument: $1"; fi
      ;;
  esac
  shift
done

[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [tb_name_or_file] [--tb name] [--all] [--no-pause]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
[[ -d "$TARGET_PROJECT" ]] || { err "Target project not found: $TARGET_PROJECT"; exit $EXIT_FAIL; }
need_cmd iverilog || exit $EXIT_DEP
need_cmd vvp || exit $EXIT_DEP
need_cmd python3 || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

OUT_DIR="$TARGET_PROJECT/output/iverilog"
VCD_DIR="$TARGET_PROJECT/vcd"
mkdir -p "$OUT_DIR" "$VCD_DIR"

mapfile -t TB_RELS < <(grep -v '^[[:space:]]*$' "$MANIFEST_TB_LIST" || true)
mapfile -t SRC_RELS < <(grep -v '^[[:space:]]*$' "$MANIFEST_SRC_LIST" || true)
mapfile -t INC_RELS < <(grep -v '^[[:space:]]*$' "$MANIFEST_INC_LIST" || true)

TB_FILES=()
for rel in "${TB_RELS[@]}"; do
  p="$TARGET_PROJECT/$rel"
  [[ -f "$p" ]] && TB_FILES+=("$p")
done
(( ${#TB_FILES[@]} > 0 )) || { err "Manifest resolved no testbench files"; exit $EXIT_FAIL; }

SELECTED=()
if [[ -n "$TB_FILTER" ]]; then
  for f in "${TB_FILES[@]}"; do
    b="$(basename "$f")"; s="${b%.*}"
    if [[ "$TB_FILTER" == "$f" || "$TB_FILTER" == "$b" || "$TB_FILTER" == "$s" || "$TB_FILTER" == "${f#$TARGET_PROJECT/}" ]]; then
      SELECTED+=("$f")
      break
    fi
  done
  (( ${#SELECTED[@]} > 0 )) || { err "TB file not found for: $TB_FILTER"; exit $EXIT_FAIL; }
elif [[ "$FORCE_ALL" == "1" ]]; then
  SELECTED=("${TB_FILES[@]}")
else
  echo "Select TBs to run:"
  for i in "${!TB_FILES[@]}"; do
    echo "  [$((i+1))] ${TB_FILES[$i]#$TARGET_PROJECT/}"
  done
  read -r -p "Select TB numbers (e.g. 1 2) or A/Q: " pick
  case "${pick^^}" in
    A) SELECTED=("${TB_FILES[@]}") ;;
    Q) exit 1 ;;
    *)
      pick="${pick//,/ }"
      for t in $pick; do
        [[ "$t" =~ ^[0-9]+$ ]] || continue
        (( t>=1 && t<=${#TB_FILES[@]} )) || continue
        SELECTED+=("${TB_FILES[$((t-1))]}")
      done
      ;;
  esac
fi
(( ${#SELECTED[@]} > 0 )) || { err "No testbench selected"; exit $EXIT_FAIL; }

run_count=0; pass_count=0; fail_count=0
for tb in "${SELECTED[@]}"; do
  stem="$(basename "${tb%.*}")"
  top="$(python3 "$TEMPLATES_ROOT/contexts/simulation/adapters/python/sim_pick_tb_top.py" "$tb" 2>/dev/null || true)"
  [[ -n "$top" ]] || top="$stem"
  vvp_out="$OUT_DIR/${stem}.out"
  filelist="$OUT_DIR/${stem}_files.f"
  {
    for s in "${SRC_RELS[@]}"; do [[ -n "$s" ]] && echo "$s"; done
    for t in "${TB_RELS[@]}"; do [[ -n "$t" ]] && echo "$t"; done
  } > "$filelist"

  args=(-g2012 -o "$vvp_out" -s "$top" -f "$filelist")
  for inc in "${INC_RELS[@]}"; do
    [[ -n "$inc" ]] || continue
    args+=(-I "$TARGET_PROJECT/$inc")
  done
  echo "[RUN] $stem (top=$top)"
  (cd "$TARGET_PROJECT" && iverilog "${args[@]}") || { echo "[FAIL] Compile failed: $stem"; run_count=$((run_count+1)); fail_count=$((fail_count+1)); continue; }
  (cd "$VCD_DIR" && vvp "$vvp_out") || { echo "[FAIL] Simulation failed: $stem"; run_count=$((run_count+1)); fail_count=$((fail_count+1)); continue; }
  run_count=$((run_count+1)); pass_count=$((pass_count+1)); echo "[PASS] $stem"
done

echo "[DONE] selected=${#SELECTED[@]} total=$run_count pass=$pass_count fail=$fail_count"
if (( fail_count > 0 )); then pause_if_needed "$NO_PAUSE"; exit $EXIT_FAIL; fi
pause_if_needed "$NO_PAUSE"
