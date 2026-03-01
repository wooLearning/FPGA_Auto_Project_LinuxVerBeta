#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT="${1:-}"
TB_EXT="v"
if [[ $# -ge 3 && "$2" == "--tb-ext" ]]; then TB_EXT="$3"; fi
if [[ $# -ge 2 && "$2" == --tb-ext=* ]]; then TB_EXT="${2#--tb-ext=}"; fi
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [--tb-ext v|sv]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
need_cmd python3 || exit $EXIT_DEP

mapfile -t SRC_RELS < <(grep -v '^[[:space:]]*$' "$MANIFEST_SRC_LIST" || true)
SRC_FILES=()
for rel in "${SRC_RELS[@]}"; do
  [[ "$rel" =~ \.(v|sv)$ ]] && [[ -f "$TARGET_PROJECT/$rel" ]] && SRC_FILES+=("$TARGET_PROJECT/$rel")
done
(( ${#SRC_FILES[@]} > 0 )) || { err "No source files found in manifest"; exit $EXIT_FAIL; }

echo "Select source module file:"
for i in "${!SRC_FILES[@]}"; do echo "  [$((i+1))] ${SRC_FILES[$i]#$TARGET_PROJECT/}"; done
read -r -p "Select number: " n
[[ "$n" =~ ^[0-9]+$ ]] && (( n>=1 && n<=${#SRC_FILES[@]} )) || { err "Invalid selection"; exit $EXIT_USAGE; }
python3 "$TEMPLATES_ROOT/contexts/simulation/adapters/python/sim_create_tb_template.py" "$TARGET_PROJECT" "${SRC_FILES[$((n-1))]}" "$TB_EXT"
