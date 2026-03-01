#!/usr/bin/env bash
# shellcheck shell=bash

if [[ -z "${BASH_SOURCE[0]}" ]]; then
  echo "[ERROR][manifest_usage] invalid invocation" >&2
  return 1 2>/dev/null || exit 1
fi

_manifest_bootstrap_main() {
  local target_project="$1"
  if [[ -z "$target_project" ]]; then
    echo "[ERROR][manifest_usage] _manifest_context: missing target project path." >&2
    return 1
  fi
  if ! command -v node >/dev/null 2>&1; then
    echo "[ERROR][node_missing] _manifest_context: Node.js is required." >&2
    return 1
  fi

  local this_dir templates_root manifest_tool
  this_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  templates_root="$(cd -- "$this_dir/../../.." && pwd)"
  manifest_tool="$templates_root/contexts/manifest/adapters/cli/manifest_resolve_cli.js"

  if [[ ! -d "$target_project" ]]; then
    echo "[ERROR][project_not_found] _manifest_context: project not found: $target_project" >&2
    return 1
  fi
  if [[ ! -f "$manifest_tool" ]]; then
    echo "[ERROR][manifest_tool_missing] _manifest_context: manifest tool not found: $manifest_tool" >&2
    return 1
  fi

  target_project="$(cd -- "$target_project" && pwd)"
  local out_dir
  out_dir="$target_project/output/manifest"
  mkdir -p "$out_dir"

  export MANIFEST_MODE=1
  export TARGET_PROJECT="$target_project"
  export MANIFEST_JSON="$out_dir/manifest_resolved.json"
  export MANIFEST_SRC_LIST="$out_dir/manifest_src_files.lst"
  export MANIFEST_TB_LIST="$out_dir/manifest_tb_files.lst"
  export MANIFEST_INC_LIST="$out_dir/manifest_inc_dirs.lst"
  export MANIFEST_XDC_LIST="$out_dir/manifest_xdc_files.lst"

  if ! node "$manifest_tool" --project "$target_project" --write "$MANIFEST_JSON" --emit-lists "$out_dir" >/dev/null; then
    echo "[ERROR][manifest_resolution_failed] _manifest_context: manifest resolution failed. Ensure $target_project/fpga_auto.yml exists and is valid." >&2
    return 1
  fi

  local req
  for req in "$MANIFEST_JSON" "$MANIFEST_SRC_LIST" "$MANIFEST_TB_LIST" "$MANIFEST_INC_LIST" "$MANIFEST_XDC_LIST"; do
    if [[ ! -f "$req" ]]; then
      echo "[ERROR][manifest_file_missing] _manifest_context: expected file not found: $req" >&2
      return 1
    fi
  done
  return 0
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  _manifest_bootstrap_main "$@"
  exit $?
else
  _manifest_bootstrap_main "$@"
fi
