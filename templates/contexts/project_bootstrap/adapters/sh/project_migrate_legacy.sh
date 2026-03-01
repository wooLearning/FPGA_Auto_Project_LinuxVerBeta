#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

NO_PAUSE=0
INFER_GLOBS=0
for a in "$@"; do
  [[ "$a" == "--no-pause" ]] && NO_PAUSE=1
  [[ "$a" == "--infer-globs" ]] && INFER_GLOBS=1
done
need_cmd node || exit $EXIT_DEP
REPO_ROOT="$(cd -- "$TEMPLATES_ROOT/.." && pwd)"
TOOL="$TEMPLATES_ROOT/contexts/project_bootstrap/adapters/cli/project_migrate_legacy_cli.js"

args=(--repo "$REPO_ROOT")
[[ "$INFER_GLOBS" == "1" ]] && args+=(--infer-globs)
node "$TOOL" "${args[@]}"
rc=$?
pause_if_needed "$NO_PAUSE"
exit $rc
