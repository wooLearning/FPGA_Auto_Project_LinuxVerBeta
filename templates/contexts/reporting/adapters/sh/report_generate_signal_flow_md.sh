#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"
TARGET_PROJECT="${1:-}"
SIGNAL_INPUT="${2:-}"
TOP_MODULE="${3:-}"
TRACE_DEPTH="${4:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [signal_selection] [top_module] [trace_depth]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd node || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
TOOL_SCRIPT="$TEMPLATES_ROOT/contexts/reporting/adapters/cli/report_generate_signal_flow_cli.js"

if [[ -z "$TOP_MODULE" ]]; then
  default_top="$(awk -F/ 'NF{n=$NF; sub(/\.[^.]+$/, "", n); print n; exit}' "$MANIFEST_SRC_LIST")"
  [[ -z "$default_top" ]] && default_top="TOP"
  read -r -p "Top module [default: $default_top]: " TOP_MODULE
  [[ -z "$TOP_MODULE" ]] && TOP_MODULE="$default_top"
fi

list_file="$(mktemp)"
node "$TOOL_SCRIPT" --project "$TARGET_PROJECT" --manifest-json "$MANIFEST_JSON" --top "$TOP_MODULE" --list-signals --list-signals-raw > "$list_file"
mapfile -t rows < "$list_file"; rm -f "$list_file"
(( ${#rows[@]} > 0 )) || { err "No signals found in module: $TOP_MODULE"; exit $EXIT_FAIL; }

echo "Signals in $TOP_MODULE:"
idx=1
names=()
for r in "${rows[@]}"; do
  name="${r%%|*}"; kind="${r#*|}"
  names+=("$name")
  echo "  [$idx] $name ($kind)"
  idx=$((idx+1))
done

if [[ -z "$SIGNAL_INPUT" ]]; then
  read -r -p "Signal selection (ALL or 1,2 or names): " SIGNAL_INPUT
fi
[[ -n "$SIGNAL_INPUT" ]] || { err "Signal selection cannot be empty"; exit $EXIT_USAGE; }
if [[ -z "$TRACE_DEPTH" ]]; then read -r -p "Trace depth [default: 4, or MAX]: " TRACE_DEPTH; fi
[[ -z "$TRACE_DEPTH" ]] && TRACE_DEPTH=4

selected=()
if [[ "${SIGNAL_INPUT^^}" == "ALL" ]]; then
  selected=("${names[@]}")
else
  IFS=', ' read -r -a toks <<< "$SIGNAL_INPUT"
  for t in "${toks[@]}"; do
    [[ -z "$t" ]] && continue
    if [[ "$t" =~ ^[0-9]+$ ]]; then
      (( t>=1 && t<=${#names[@]} )) && selected+=("${names[$((t-1))]}") || true
    else
      selected+=("$t")
    fi
  done
fi
(( ${#selected[@]} > 0 )) || { err "No valid signal selected"; exit $EXIT_USAGE; }

ok=0; fail=0
for s in "${selected[@]}"; do
  if node "$TOOL_SCRIPT" --project "$TARGET_PROJECT" --manifest-json "$MANIFEST_JSON" --top "$TOP_MODULE" --signal "$s" --depth "$TRACE_DEPTH"; then
    ok=$((ok+1))
  else
    fail=$((fail+1))
  fi
done
echo "[DONE] Signal flow markdown generation finished. Success=$ok Fail=$fail"
(( fail == 0 )) || exit $EXIT_FAIL
