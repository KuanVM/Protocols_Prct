#!/usr/bin/env bash
# =============================================================================
# bugs.sh: check that the environment catches injected RTL bugs.
#
# Usage (from 02_apb/tb):   make bugs  [BUGS="BUG_REG_ALIAS ..."] [TESTS="..."] [SEEDS="1 2 3"]
#
# For each bug: recompile the DUT with +define+<BUG>, run every test with every
# seed, and record which checks fired. A bug counts as DETECTED if at least one
# run fails. A bug that no run detects is a hole in the testbench.
# A bug whose `ifdef is not in apb_slave_reg.sv yet is reported as SKIPPED, so a
# missing switch is never mistaken for an undetected bug.
#
# Outputs (in tb/out/bugs/):
#   <bug>/<test>_s<seed>.log   per-run logs
#   bug_report.txt             detection table
# =============================================================================
set -u
cd "$(dirname "$0")/../tb"
source ../scripts/common.sh

BUGS="${BUGS:-BUG_NO_ERR_UNALIGNED BUG_WRITE_ON_ERR BUG_REG_ALIAS BUG_PSLVERR_SETUP BUG_PARTIAL_DECODE}"
TESTS="${TESTS:-apb_sanity_test apb_sweep_test apb_rand_test apb_err_test apb_boundary_test apb_reset_test apb_addr_walk_test}"
SEEDS="${SEEDS:-1 2 3 4 5}"
OUT=out/bugs
rm -rf "$OUT" && mkdir -p "$OUT"
NSEEDS=$(echo $SEEDS | wc -w)

# Which checks fired: SVA assertion names + scoreboard error ids
checks_fired() {
  local f=$1
  sva_failures "$f" | cut -d: -f1
  grep -q  "\[SCB_MISMATCH\]"     "$f" && echo "SCB_MISMATCH"
  grep -q  "\[SCB_ERR_MISMATCH\]" "$f" && echo "SCB_ERR_MISMATCH"
  grep -qE "UVM_FATAL :\s+[1-9]"  "$f" && echo "UVM_FATAL"
  grep -qE "Total Reads Verified\s*:\s*0$" "$f" && echo "NO_READS"
}
# Time of the first error in ns (SVA prints "Time: N ns", UVM prints "@ N" in ps)
first_error_ns() {
  local sva uvm
  sva=$(grep -m1 -A1 "^# \*\* Error" "$1" | grep -oE "Time: [0-9]+ ns" | grep -oE "[0-9]+")
  uvm=$(grep -m1 -E "^# UVM_(ERROR|FATAL) .*@ [0-9]+" "$1" | grep -oE "@ [0-9]+" | grep -oE "[0-9]+")
  [ -n "$uvm" ] && uvm=$((uvm / 1000))
  if   [ -n "$sva" ] && [ -n "$uvm" ]; then echo $(( sva < uvm ? sva : uvm ))
  elif [ -n "$sva" ]; then echo "$sva"
  elif [ -n "$uvm" ]; then echo "$uvm"
  fi
}

REPORT="$OUT/bug_report.txt"
{
  echo "Bug injection report: apb_slave_reg ($(date +%F), seeds: $SEEDS)"
  echo "A run FAILS if UVM_ERROR/UVM_FATAL > 0, any '** Error' (SVA), no scoreboard PASS, or 0 reads verified."
  echo "FIRST_ERR = earliest error time (ns) over the failing seeds."
  echo
} > "$REPORT"

for b in $BUGS; do
  if ! grep -qE "\`ifn?def\s+$b\b" ../rtl/apb_slave_reg.sv; then
    echo "=== $b === SKIPPED (no \`ifdef $b in rtl/apb_slave_reg.sv)" | tee -a "$REPORT"
    echo | tee -a "$REPORT"; continue
  fi
  LIB=work_$b
  mkdir -p "$OUT/$b"
  compile_into "$LIB" "$b" "$OUT/$b/compile.log" || { echo "$b: COMPILE FAILED" | tee -a "$REPORT"; continue; }
  detected=0
  echo "=== $b ===" | tee -a "$REPORT"
  printf "  %-24s %-16s %-10s %s\n" "TEST" "FAILED" "FIRST_ERR" "CHECKS FIRED" | tee -a "$REPORT"
  for t in $TESTS; do
    nfail=0; first=""; checks=""
    for s in $SEEDS; do
      log="$OUT/$b/${t}_s${s}.log"
      vsim -c -lib "$LIB" tb_top -sv_seed "$s" +UVM_TESTNAME="$t" \
           -do "run -all; quit -f" > "$log" 2>&1
      rm -f apb_dump.vcd
      if [ -n "$(fail_reasons "$log")" ]; then
        nfail=$((nfail+1)); detected=1
        tt=$(first_error_ns "$log")
        [ -n "$tt" ] && { [ -z "$first" ] || [ "$tt" -lt "$first" ]; } && first=$tt
        checks+="$(checks_fired "$log")"$'\n'
      fi
    done
    printf "  %-24s %-16s %-10s %s\n" "$t" "$nfail/$NSEEDS seeds" "${first:+$first ns}" \
      "$(echo "$checks" | grep -v '^$' | sort -u | tr '\n' ' ')" | tee -a "$REPORT"
  done
  [ $detected -eq 1 ] && echo "  => DETECTED" | tee -a "$REPORT" \
                      || echo "  => NOT DETECTED (testbench hole)" | tee -a "$REPORT"
  echo | tee -a "$REPORT"
  rm -rf "$LIB"
done
