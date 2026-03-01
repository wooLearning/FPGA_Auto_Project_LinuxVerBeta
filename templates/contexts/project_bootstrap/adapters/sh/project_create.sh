#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
REPO_ROOT="$(cd -- "$TEMPLATES_ROOT/.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

NO_PAUSE=0
PROJECT_NAME=""
HDL_EXT="v"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-pause) NO_PAUSE=1 ;;
    --hdl-ext)
      shift
      [[ $# -gt 0 ]] || { err "--hdl-ext requires value"; exit $EXIT_USAGE; }
      HDL_EXT="$1"
      ;;
    --hdl-ext=*) HDL_EXT="${1#--hdl-ext=}" ;;
    *) [[ -z "$PROJECT_NAME" ]] && PROJECT_NAME="$1" || warn "Ignoring extra arg: $1" ;;
  esac
  shift
done

[[ -n "$PROJECT_NAME" ]] || read -r -p "Enter project name: " PROJECT_NAME
[[ -n "$PROJECT_NAME" ]] || { err "Project name is required"; exit $EXIT_USAGE; }

PROJECT_ROOT="$REPO_ROOT/Project"
TARGET_PROJECT="$PROJECT_ROOT/$PROJECT_NAME"
MANIFEST_TEMPLATE="$TEMPLATES_ROOT/manifest/fpga_auto.template.yml"
mkdir -p "$PROJECT_ROOT"
[[ ! -e "$TARGET_PROJECT" ]] || { err "$TARGET_PROJECT already exists"; exit $EXIT_FAIL; }

mkdir -p "$TARGET_PROJECT"/{constrs,ip,md,output/docs,output/Diagram/Simple,output/Diagram/Detailed,output/Diagram/JSON,output/FINALReport,output/fsm/svg,output/fsm/drawio,log,report_assets,src,skills,tb}
[[ -d "$TEMPLATES_ROOT/contexts/reporting/presentation" ]] && cp -R "$TEMPLATES_ROOT/contexts/reporting/presentation" "$TARGET_PROJECT/Presentation"

[[ -f "$MANIFEST_TEMPLATE" ]] || { err "Manifest template missing: $MANIFEST_TEMPLATE"; exit $EXIT_FAIL; }
python3 - "$MANIFEST_TEMPLATE" "$TARGET_PROJECT/fpga_auto.yml" "$PROJECT_NAME" <<'PY'
import sys
from pathlib import Path
src = Path(sys.argv[1]).read_text(encoding='utf-8')
out = src.replace('__PROJECT_NAME__', sys.argv[3])
Path(sys.argv[2]).write_text(out, encoding='utf-8')
PY

echo "[$PROJECT_NAME] project created: $TARGET_PROJECT"
if [[ -x "$REPO_ROOT/SyncProjectsToSourceProject.sh" ]]; then
  "$REPO_ROOT/SyncProjectsToSourceProject.sh" || warn "Sync script reported errors"
fi
pause_if_needed "$NO_PAUSE"
