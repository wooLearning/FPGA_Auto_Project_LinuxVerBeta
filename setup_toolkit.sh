#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
NO_PAUSE=0
AUTO_YES=0
CHECK_ONLY=0
VIVADO_BIN=""

usage() {
  cat <<USAGE
Usage: setup_toolkit.sh [--yes] [--no-pause] [--check-only] [--vivado-bin <abs_path>]
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --yes) AUTO_YES=1 ;;
    --no-pause) NO_PAUSE=1 ;;
    --check-only) CHECK_ONLY=1 ;;
    --vivado-bin)
      shift
      [[ $# -gt 0 ]] || { usage; exit 2; }
      VIVADO_BIN="$1"
      ;;
    *) usage; exit 2 ;;
  esac
  shift
done

log(){ echo "$*"; }
warn(){ echo "[WARN] $*"; }
err(){ echo "[ERROR] $*"; }

missing=()
for c in node npm python3 iverilog vvp; do
  command -v "$c" >/dev/null 2>&1 || missing+=("$c")
done
if ! command -v yowasp-yosys >/dev/null 2>&1 && ! command -v yosys >/dev/null 2>&1; then
  missing+=("yosys/yowasp-yosys")
fi
if ! command -v dot >/dev/null 2>&1; then
  warn "graphviz(dot) not found. Some outputs may be limited."
fi
if ! command -v vivado >/dev/null 2>&1; then
  warn "vivado not found in PATH. Vivado is optional for non-build features."
fi

if [[ -n "$VIVADO_BIN" && -d "$VIVADO_BIN" ]]; then
  warn "To enable vivado in new shells, add to PATH: export PATH=\"$VIVADO_BIN:\$PATH\""
fi

if [[ ${#missing[@]} -eq 0 ]]; then
  log "[OK] All required tools are available."
  exit 0
fi

log "[INFO] Missing tools: ${missing[*]}"

if [[ "$CHECK_ONLY" == "1" ]]; then
  exit 3
fi

if ! command -v apt-get >/dev/null 2>&1; then
  err "apt-get not found. This installer targets Ubuntu/Debian."
  exit 3
fi

if [[ "$AUTO_YES" != "1" ]]; then
  read -r -p "Install missing packages via apt-get? [y/N]: " ans
  [[ "${ans,,}" == "y" ]] || exit 3
fi

sudo apt-get update
# shellcheck disable=SC2206
pkgs=(nodejs npm python3 python3-pip iverilog graphviz yosys)
sudo apt-get install -y "${pkgs[@]}"

python3 -m pip install --user --upgrade jinja2 yowasp-yosys || true
( cd "$ROOT_DIR/templates" && npm install ) || warn "templates/npm install failed"

if [[ "$NO_PAUSE" != "1" ]]; then
  read -r -p "Setup finished. Press Enter to exit..." _
fi
