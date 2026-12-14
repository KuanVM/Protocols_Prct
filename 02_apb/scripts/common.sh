#!/usr/bin/env bash
# =============================================================================
# common.sh: shared compile and pass/fail rules for the APB scripts.
# Sourced by run_one.sh, gui.sh, regress.sh and bugs.sh (run from 02_apb/tb).
# =============================================================================

# Only tb_top.sv has a `timescale; this applies 1ns/1ps to every other file,
# otherwise vsim stops with vsim-3009 [TSCALE].
VLOG_OPTS="-sv -timescale 1ns/1ps"

# compile_into <lib> <bug_define_or_empty> <log> [cover]
#   cover = "cover" adds code coverage on the DUT
compile_into() {
  local lib=$1 bug=$2 log=$3 cov=""
  [ "${4:-}" = "cover" ] && cov="+cover=bcesft"
  rm -rf "$lib" && vlib "$lib" > /dev/null
  {
    vlog -work "$lib" $VLOG_OPTS ../rtl/apb_if.sv apb_pkg.sv                   &&
    vlog -work "$lib" $VLOG_OPTS $cov ${bug:++define+$bug} ../rtl/apb_slave_reg.sv &&
    vlog -work "$lib" $VLOG_OPTS apb_sva.sv tb_top.sv
  } > "$log" 2>&1
  local rc=$?
  if [ $rc -ne 0 ]; then
    echo "COMPILE FAILED: $log"
    grep -A1 -m3 "\*\* Error" "$log"
  fi
  return $rc
}

# fail_reasons <log> : prints nothing if the run passed, else the reasons.
# A run PASSES only if ALL of these hold:
#   - UVM_ERROR = 0 and UVM_FATAL = 0
#   - no Questa "** Error" line (SVA $error is not counted by UVM)
#   - the scoreboard printed "SCOREBOARD CHECK PASSED"
#   - the scoreboard verified at least one read (a PASS with 0 reads checked nothing)
fail_reasons() {
  local f=$1 r=""
  grep -qE "UVM_ERROR :\s+0$" "$f"        || r+="uvm_error "
  grep -qE "UVM_FATAL :\s+0$" "$f"        || r+="uvm_fatal "
  grep -qE "^# \*\* Error" "$f"           && r+="sva/sim_error "
  grep -q  "SCOREBOARD CHECK PASSED" "$f" || r+="scoreboard "
  grep -qE "Total Reads Verified\s*:\s*0$" "$f" && r+="no_reads "
  echo "${r% }"
}

# sva_failures <log> : "<assertion>: <count>" for every failing assertion
sva_failures() {
  grep -oE "Scope: [^ ]*sva_inst\.[A-Za-z0-9_]+" "$1" | sed 's/.*sva_inst\.//' | sort | uniq -c \
    | awk '{print $2": "$1}'
}
