#!/usr/bin/env bash
# =============================================================================
# sva_proof.sh: show that every assertion in apb_sva.sv can fail.
#
# Usage (from 02_apb/tb):   make sva_proof
#
# The stand-alone testbench tb/apb_sva_proof_tb.sv instantiates apb_sva directly
# (no UVM, no DUT). It reads +RULE=n:
#   +RULE=0          legal bus traffic only (control: no assertion may fail)
#   +RULE=1..12      legal traffic plus ONE violation of rule Rn
#
# Verdict per rule n:
#   PROVED      a_Rn fails and no other assertion fails
#   NOISE       a_Rn fails, but so does another assertion (the case is not clean)
#   NOT PROVED  a_Rn does not fail
#   PROVED*     a_Rn fails together with assertions listed in EXPECTED_COFIRE
#               below, for a documented reason (the rule cannot be broken alone)
# The control must have no failing assertion at all.
#
# Outputs (in doc/lab/):
#   sva_proof_R<n>.log   per-case transcript
#   sva_proof.log        verdict table
# =============================================================================
set -u
cd "$(dirname "$0")/../tb"
source ../scripts/common.sh

LIB=work_sva_proof
OUT=../doc/lab
TB=apb_sva_proof_tb.sv
mkdir -p "$OUT"

# Rules that cannot be broken without also breaking another rule.
# Format: [rule]="assertions that are allowed to co-fire"
#   R6 (PENABLE implies PSEL): raising PENABLE with PSEL low always breaks R1, R2,
#   R4 or R5 as well. The proof case breaks R6 right after a SETUP cycle, so a_R1
#   co-fires.
declare -A EXPECTED_COFIRE=( [6]="a_R1" )

if [ ! -f "$TB" ]; then
  echo "tb/$TB not found. Write it first (top module: tb_sva_proof, instance: sva_inst)." | tee "$OUT/sva_proof.log"
  exit 1
fi

rm -rf "$LIB" && vlib "$LIB" > /dev/null
if ! { vlog -work "$LIB" $VLOG_OPTS apb_sva.sv "$TB"; } > "$OUT/sva_proof_compile.log" 2>&1; then
  echo "COMPILE FAILED: $OUT/sva_proof_compile.log"
  grep -A1 -m3 "\*\* Error" "$OUT/sva_proof_compile.log"
  exit 1
fi

{
  echo "SVA proof: each assertion in apb_sva.sv must fail on its own violation"
  echo "Run: $(date '+%Y-%m-%d %H:%M')  tool: $(vsim -version 2>/dev/null | head -1)"
  echo
  printf "%-8s %-12s %-30s %s\n" "CASE" "VERDICT" "FAILED ASSERTIONS" "NOTE"
  printf "%-8s %-12s %-30s %s\n" "----" "-------" "------------------" "----"
} > "$OUT/sva_proof.log"

all_ok=1
for n in 0 1 2 3 4 5 6 7 8 9 10 11 12; do
  log="$OUT/sva_proof_R$n.log"
  [ "$n" = 0 ] && name="control" || name="R$n"
  vsim -c -lib "$LIB" tb_sva_proof +RULE=$n -do "run -all; quit -f" > "$log" 2>&1
  fails=$(sva_failures "$log" | tr '\n' ' ' | sed 's/ *$//')
  [ -z "$fails" ] && fails="none"
  if [ "$n" = 0 ]; then
    if [ "$fails" = "none" ]; then verdict="PASS"; note="legal traffic, no assertion fires"
    else verdict="FAIL"; note="control fired: a legal case is wrong or an assertion is too strict"; all_ok=0; fi
  else
    if echo "$fails" | grep -q "a_R$n: "; then
      others=$(echo "$fails" | sed "s/a_R$n: [0-9]*//" | tr -s ' ')
      other_names=$(echo "$others" | grep -oE "a_R[0-9]+" | sort | tr '\n' ' ' | sed 's/ *$//')
      allowed=$(echo "${EXPECTED_COFIRE[$n]:-}" | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ *$//')
      if [ -z "$other_names" ]; then verdict="PROVED"; note="only a_R$n fails"
      elif [ -n "$allowed" ] && [ "$other_names" = "$allowed" ]; then
        verdict="PROVED*"; note="expected co-fire: $other_names (rule cannot be broken alone)"
      else verdict="NOISE"; note="other assertions also fail:$others"; all_ok=0; fi
    else
      verdict="NOT PROVED"; note="a_R$n did not fail"; all_ok=0
    fi
  fi
  printf "%-8s %-12s %-30s %s\n" "$name" "$verdict" "$fails" "$note" >> "$OUT/sva_proof.log"
done

{
  echo
  if [ "$all_ok" = 1 ]; then echo "RESULT: all 12 assertions proved, control clean. PROVED* = documented co-fire."
  else echo "RESULT: not all assertions proved. See rows above."; fi
} | tee -a "$OUT/sva_proof.log"
cat "$OUT/sva_proof.log"
[ "$all_ok" = 1 ]
