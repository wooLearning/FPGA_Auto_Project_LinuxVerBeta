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
need_cmd node || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL

mapfile -t TB_RELS < <(grep -v '^[[:space:]]*$' "$MANIFEST_TB_LIST" || true)
(( ${#TB_RELS[@]} > 0 )) || { err "No testbench files resolved from manifest"; exit $EXIT_FAIL; }
echo "Found ${#TB_RELS[@]} testbench(es):"
for i in "${!TB_RELS[@]}"; do echo "[$((i+1))] ${TB_RELS[$i]}"; done
read -r -p "Select Testbench Number: " n
[[ "$n" =~ ^[0-9]+$ ]] && (( n>=1 && n<=${#TB_RELS[@]} )) || { err "Invalid selection"; exit $EXIT_USAGE; }
TB_FILE="$TARGET_PROJECT/${TB_RELS[$((n-1))]}"

node "$TEMPLATES_ROOT/contexts/simulation/adapters/cli/sim_parse_tb_cli.js" "$TB_FILE" "$TARGET_PROJECT" --manifest-json "$MANIFEST_JSON"
CONFIG_PATH="$TARGET_PROJECT/sim_config.json"
[[ -f "$CONFIG_PATH" ]] || { err "Config not generated: $CONFIG_PATH"; exit $EXIT_FAIL; }

node "$TEMPLATES_ROOT/contexts/simulation/adapters/cli/sim_generate_report_cli.js" "$CONFIG_PATH" --manifest-json "$MANIFEST_JSON"
