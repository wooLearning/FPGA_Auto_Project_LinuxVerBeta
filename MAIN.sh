#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
PROJECT_ROOT="$ROOT_DIR/Project"

declare -a PROJ_PATHS

discover_projects() {
  PROJ_PATHS=()
  if [[ -d "$PROJECT_ROOT" ]]; then
    while IFS= read -r -d '' d; do
      if [[ -d "$d/src" && -f "$d/fpga_auto.yml" ]]; then
        PROJ_PATHS+=("$d")
      fi
    done < <(find "$PROJECT_ROOT" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)
  fi
}

run_setup_new_project() {
  "$ROOT_DIR/templates/contexts/project_bootstrap/adapters/sh/project_create.sh"
}

run_target() {
  local target_project="$1"
  local rel="$2"
  local script="$ROOT_DIR/templates/$rel"
  if [[ ! -x "$script" ]]; then
    echo "[ERROR] Script not found or not executable: $script"
    return 5
  fi
  "$script" "$target_project"
}

menu_project() {
  local target="$1"
  while true; do
    [[ -t 1 ]] && clear
    echo "Project: $target"
    echo "1. Draw Schematic"
    echo "2. Browse HDL Hierarchy"
    echo "3. Draw FSM"
    echo "4. Generate Presentation"
    echo "5. Run Vivado Simulation"
    echo "6. Auto Sim + Report"
    echo "7. Run Iverilog VCD (Select TB)"
    echo "8. Generate SVG from VCD"
    echo "9. Generate WaveDrom from VCD"
    echo "10. Report Generator"
    echo "11. Legacy Docs Generator"
    echo "12. Launch Vivado IPI GUI"
    echo "13. Run Vivado Build Flow"
    echo "14. Finalize Block Design"
    echo "15. Retarget IP to Part"
    echo "16. Program FPGA Device"
    echo "17. Auto Build + Program"
    echo "B. Back   Q. Quit"
    read -r -p "Select: " sel
    case "${sel^^}" in
      1) run_target "$target" "contexts/code_intel/adapters/sh/code_draw_schematic.sh" ;;
      2) run_target "$target" "contexts/code_intel/adapters/sh/code_browse_hierarchy.sh" ;;
      3) run_target "$target" "contexts/code_intel/adapters/sh/code_draw_fsm.sh" ;;
      4) run_target "$target" "contexts/reporting/adapters/sh/report_generate_presentation.sh" ;;
      5) run_target "$target" "contexts/simulation/adapters/sh/sim_run_vivado.sh" ;;
      6) run_target "$target" "contexts/simulation/adapters/sh/sim_run_auto_report.sh" ;;
      7) run_target "$target" "contexts/simulation/adapters/sh/sim_run_iverilog_vcd.sh" ;;
      8) run_target "$target" "contexts/simulation/adapters/sh/sim_convert_vcd_svg.sh" ;;
      9) run_target "$target" "contexts/simulation/adapters/sh/sim_convert_vcd_wavedrom.sh" ;;
      10) run_target "$target" "contexts/reporting/adapters/sh/report_generate_legacy_html.sh" ;;
      11) run_target "$target" "contexts/reporting/adapters/sh/report_generate_legacy_docs.sh" ;;
      12) run_target "$target" "contexts/vivado/adapters/sh/vivado_launch_ipi_gui.sh" ;;
      13) run_target "$target" "contexts/vivado/adapters/sh/vivado_run_build_flow.sh" ;;
      14) run_target "$target" "contexts/vivado/adapters/sh/vivado_finalize_block_design.sh" ;;
      15) run_target "$target" "contexts/vivado/adapters/sh/vivado_retarget_ip_part.sh" ;;
      16) run_target "$target" "contexts/vivado/adapters/sh/vivado_program_fpga.sh" ;;
      17) run_target "$target" "contexts/vivado/adapters/sh/vivado_run_build_and_program.sh" ;;
      B) return 0 ;;
      Q) exit 0 ;;
      *) echo "Invalid selection" ;;
    esac
    read -r -p "Press Enter to continue..." _
  done
}

while true; do
  [[ -t 1 ]] && clear
  discover_projects
  echo "FPGA Automation MASTER Menu (Linux)"
  if [[ ${#PROJ_PATHS[@]} -eq 0 ]]; then
    echo "[No Projects Found]"
    echo "S. Setup New Project"
    echo "Q. Quit"
    read -r -p "Select: " choice
    case "${choice^^}" in
      S|"") run_setup_new_project ;;
      Q) exit 0 ;;
    esac
    continue
  fi

  echo "Available Projects:"
  idx=1
  for p in "${PROJ_PATHS[@]}"; do
    echo "[$idx] ${p#$ROOT_DIR/}"
    idx=$((idx+1))
  done
  echo "S. Setup New Project"
  echo "Q. Quit"

  read -r -p "Select project number or option: " sel
  case "${sel^^}" in
    S) run_setup_new_project ;;
    Q) exit 0 ;;
    *)
      if [[ "$sel" =~ ^[0-9]+$ ]] && (( sel >=1 && sel <= ${#PROJ_PATHS[@]} )); then
        menu_project "${PROJ_PATHS[$((sel-1))]}"
      fi
      ;;
  esac
done
