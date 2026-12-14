#!/usr/bin/env bash
# =============================================================================
# regress.sh: run every test with several seeds, collect and merge coverage.
#
# Usage (from 02_apb/tb):   make regress  [TESTS="..."] [SEEDS="1 2 3 4 5"]
#
# Pass rules: see fail_reasons() in common.sh.
#
# Outputs (in tb/out/regress/):
#   <test>_s<seed>.log / .ucdb   per-run log and coverage database
#   merged.ucdb                  all runs merged
#   summary.txt                  PASS/FAIL table + coverage summary
#   coverage_cvg.txt, coverage_assert.txt, coverage_code.txt
# HTML coverage report: tb/covhtmlreport/index.html
# =============================================================================
set -u
cd "$(dirname "$0")/../tb"
source ../scripts/common.sh

TESTS="${TESTS:-apb_sanity_test apb_sweep_test apb_rand_test apb_err_test apb_boundary_test apb_reset_test apb_addr_walk_test}"
SEEDS="${SEEDS:-1 2 3 4 5}"
LIB=work_reg
OUT=out/regress

rm -rf "$OUT" && mkdir -p "$OUT"
echo "== Compile (coverage on DUT) =="
compile_into "$LIB" "" "$OUT/compile.log" cover || exit 1

pass=0; fail=0
printf "\n%-24s %-6s %s\n" "TEST" "SEED" "RESULT" | tee "$OUT/summary.txt"
printf "%-24s %-6s %s\n"   "----" "----" "------" | tee -a "$OUT/summary.txt"
for t in $TESTS; do
  for s in $SEEDS; do
    tag="${t}_s${s}"
    vsim -c -lib "$LIB" tb_top -coverage -sv_seed "$s" +UVM_TESTNAME="$t" \
         -do "coverage save -onexit $OUT/$tag.ucdb; run -all; quit -f" \
         > "$OUT/$tag.log" 2>&1
    rm -f apb_dump.vcd
    r=$(fail_reasons "$OUT/$tag.log")
    if [ -z "$r" ]; then res=PASS; pass=$((pass+1)); else res="FAIL($r)"; fail=$((fail+1)); fi
    printf "%-24s %-6s %s\n" "$t" "$s" "$res" | tee -a "$OUT/summary.txt"
  done
done
printf "\nTotal: %d runs, %d PASS, %d FAIL\n" $((pass+fail)) $pass $fail | tee -a "$OUT/summary.txt"

echo -e "\n== Merge coverage =="
vcover merge "$OUT/merged.ucdb" "$OUT"/*_s*.ucdb > "$OUT/merge.log" 2>&1
{
  echo -e "\n== Coverage summary (merged) =="
  vcover report -summary "$OUT/merged.ucdb"
} | tee -a "$OUT/summary.txt"
vcover report -details -cvg "$OUT/merged.ucdb"               > "$OUT/coverage_cvg.txt"    2>&1
vcover report -details -assert -directive "$OUT/merged.ucdb" > "$OUT/coverage_assert.txt" 2>&1
vcover report -details -code bcefst "$OUT/merged.ucdb"       > "$OUT/coverage_code.txt"   2>&1
rm -rf covhtmlreport
vcover report -html -output covhtmlreport -details -assert -directive -cvg -code bcefst \
       "$OUT/merged.ucdb" > "$OUT/html.log" 2>&1

rm -rf "$LIB"
[ $fail -eq 0 ]
