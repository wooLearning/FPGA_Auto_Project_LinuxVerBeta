#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"
TARGET_PROJECT="${1:-}"
HDL_EXT="v"
if [[ $# -ge 3 && "$2" == "--hdl-ext" ]]; then HDL_EXT="$3"; fi
if [[ $# -ge 2 && "$2" == --hdl-ext=* ]]; then HDL_EXT="${2#--hdl-ext=}"; fi
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [--hdl-ext v|sv]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
need_cmd python3 || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
python3 "$TEMPLATES_ROOT/contexts/code_intel/adapters/python/code_generate_module.py" "$TARGET_PROJECT" "$HDL_EXT"
rc=$?
manifest_bootstrap "$TARGET_PROJECT" >/dev/null 2>&1 || true
exit $rc
