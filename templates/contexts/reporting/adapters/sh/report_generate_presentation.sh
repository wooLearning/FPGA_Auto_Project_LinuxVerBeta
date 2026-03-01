#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TEMPLATES_ROOT="$(cd -- "$SCRIPT_DIR/../../../.." && pwd)"
# shellcheck disable=SC1091
source "$TEMPLATES_ROOT/shared/adapters/sh/common.sh"

TARGET_PROJECT="${1:-}"
[[ -n "$TARGET_PROJECT" ]] || { err "Usage: $(basename "$0") <Project_Directory> [clean-assets] [top_tb_page_count] [auto_tb_pages]"; exit $EXIT_USAGE; }
TARGET_PROJECT="$(abspath "$TARGET_PROJECT")"
manifest_bootstrap "$TARGET_PROJECT" || exit $EXIT_FAIL
need_cmd python3 || exit $EXIT_DEP

PY_TOOL="$TEMPLATES_ROOT/contexts/reporting/adapters/python/report_generate_presentation.py"
HDL_INDEXER="$TEMPLATES_ROOT/contexts/code_intel/adapters/cli/code_index_hdl_cli.js"
TEMPLATE_DIR="$TEMPLATES_ROOT/contexts/reporting/presentation"

if command -v node >/dev/null 2>&1 && [[ -f "$HDL_INDEXER" ]]; then
  node "$HDL_INDEXER" "$TARGET_PROJECT" --write >/dev/null || warn "HDL index cache generation failed"
fi
python3 -c 'import jinja2' >/dev/null 2>&1 || { err "Jinja2 missing. Install: python3 -m pip install jinja2"; exit $EXIT_DEP; }

echo "Design Template Selection: [1] Classic [2] Minimal"
read -r -p "Select design [1/2, default 1]: " design
[[ -z "$design" ]] && design=1
if [[ "$design" == "2" ]]; then template_file="$TEMPLATE_DIR/presentation_template_2.html"; else template_file="$TEMPLATE_DIR/presentation_template_1.html"; fi

clean_input="${2:-}"
[[ -z "$clean_input" ]] && read -r -p "Clean existing Presentation/assets? [Y/N, default N]: " clean_input
clean_arg=""; [[ "${clean_input^^}" == "Y" || "${clean_input^^}" == "YES" || "$clean_input" == "--clean-assets" ]] && clean_arg="--clean-assets"

page_count="${3:-}"
[[ -z "$page_count" ]] && read -r -p "TOP testbench page count [0 or more, default 0]: " page_count
[[ -z "$page_count" ]] && page_count=0
[[ "$page_count" =~ ^[0-9]+$ ]] || page_count=0

auto_tb="${4:-}"
[[ -z "$auto_tb" ]] && read -r -p "Insert auto-matched TB pages? [Y/N, default Y]: " auto_tb
[[ -z "$auto_tb" ]] && auto_tb=Y
auto_arg=""
[[ "${auto_tb^^}" == "N" || "${auto_tb^^}" == "NO" ]] && auto_arg="--disable-auto-mapped-tb-pages"

python3 "$PY_TOOL" --project "$TARGET_PROJECT" --manifest-json "$MANIFEST_JSON" --template "$template_file" $clean_arg --top-testbench-pages "$page_count" $auto_arg
