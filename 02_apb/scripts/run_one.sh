#!/usr/bin/env bash
# =============================================================================
# run_one.sh: run ONE test with ONE seed and collect a complete result set.
#
# Usage (from 02_apb/tb):
#   make result TESTNAME=apb_sanity_test SEED=3 [BUG=BUG_REG_ALIAS]
#
# Output folder: tb/out/runs/<test>_s<seed>[_<bug>]/
#   run_info.txt   test, seed, bug define, date, tool version, PASS/FAIL + reason
#   result.txt     UVM report counts, scoreboard summary, SVA failures, first errors
#   compile.log    compiler output
#   run.log        full simulator transcript
#   cov.ucdb       coverage database of this run
#   coverage.txt   coverage summary (code + covergroup + assertions)
#   apb_dump.vcd   waveform written by tb_top
# =============================================================================
set -u
cd "$(dirname "$0")/../tb"
source ../scripts/common.sh

T="${TESTNAME:-apb_sanity_test}"
S="${SEED:-1}"
B="${BUG:-}"
TAG="${T}_s${S}${B:+_$B}"
D="out/runs/$TAG"
LIB="work_run"

rm -rf "$D" && mkdir -p "$D"
compile_into "$LIB" "$B" "$D/compile.log" cover || exit 1

vsim -c -lib "$LIB" tb_top -voptargs=+acc -coverage -sv_seed "$S" +UVM_TESTNAME="$T" \
     -do "coverage save -onexit $D/cov.ucdb; run -all; quit -f" > "$D/run.log" 2>&1
[ -f apb_dump.vcd ] && mv apb_dump.vcd "$D/apb_dump.vcd"

r=$(fail_reasons "$D/run.log")
VERDICT=$([ -z "$r" ] && echo PASS || echo "FAIL ($r)")

{
  echo "test     : $T"
  echo "seed     : $S"
  echo "bug      : ${B:-none (clean RTL)}"
  echo "date     : $(date '+%F %T')"
  echo "tool     : $(vsim -version 2>/dev/null | head -1)"
  echo "verdict  : $VERDICT"
} > "$D/run_info.txt"

{
  echo "== UVM report counts =="
  grep -E "^# UVM_(INFO|WARNING|ERROR|FATAL) :" "$D/run.log"
  echo; echo "== Scoreboard summary =="
  grep -E "Total Writes|Total Reads|Data Matches|Data Mismatches|SCOREBOARD CHECK" "$D/run.log" \
    | sed 's/.*\] *//'
  echo; echo "== SVA failures (assertion: count) =="
  sva_failures "$D/run.log" | grep . || echo "none"
  echo; echo "== First 5 errors =="
  grep -m5 -A1 -E "^# \*\* Error|^# UVM_(ERROR|FATAL) .*@" "$D/run.log" || echo "none"
  echo; echo "== End of simulation =="
  grep -E "^#\s+Time: .*Instance: /tb_top" "$D/run.log" | tail -1
} > "$D/result.txt"

vcover report -summary "$D/cov.ucdb" 2>/dev/null | sed -n '/Enabled Coverage/,/Total coverage/p' > "$D/coverage.txt"
echo >> "$D/coverage.txt"
vcover report -details -cvg "$D/cov.ucdb" 2>/dev/null | grep -E "Coverpoint|Cross" | sort -u >> "$D/coverage.txt"

rm -rf "$LIB"
echo "$VERDICT  ->  $D"
cat "$D/run_info.txt"
