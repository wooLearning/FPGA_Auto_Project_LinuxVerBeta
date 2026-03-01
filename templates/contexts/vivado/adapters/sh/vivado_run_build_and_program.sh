#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { echo "[ERROR] Usage: $(basename "$0") <Project_Directory>" >&2; exit 2; }
"$SCRIPT_DIR/vivado_run_build_flow.sh" "$TARGET_PROJECT" --auto-program --no-pause
