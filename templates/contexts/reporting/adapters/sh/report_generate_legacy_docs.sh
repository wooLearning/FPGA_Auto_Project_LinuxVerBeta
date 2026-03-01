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
need_cmd node || exit $EXIT_DEP
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
node "$TEMPLATES_ROOT/contexts/reporting/adapters/cli/report_generate_doc_cli.js" "$TARGET_PROJECT" --manifest-json "$MANIFEST_JSON"
rc=$?
pause_if_needed "$NO_PAUSE"
exit $rc
