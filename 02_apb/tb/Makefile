# Makefile for the APB register slave UVM testbench (run from 02_apb/tb)
#
#   make compile                                 compile only, prints the first errors
#   make sim     TESTNAME=<test> [SEED=n]        quick batch run in the terminal
#   make result  TESTNAME=<test> [SEED=n] [BUG=<define>]
#                                                full result set -> out/runs/<test>_s<seed>[_<bug>]/
#   make gui     TESTNAME=<test> [SEED=n] [BUG=<define>] [WAVE=<file.do>]
#                                                Questa GUI, own library and WLF per run
#   make regress [TESTS="..."] [SEEDS="..."]     all tests x seeds, merged coverage -> out/regress/
#   make bugs    [BUGS="..."]                    bug injection report -> out/bugs/bug_report.txt
#   make sva_proof                               each SVA rule must fail on its own violation -> doc/lab/sva_proof.log
#   make clean

TESTNAME ?= apb_sanity_test
SEED     ?= 1
BUG      ?=
WAVE     ?=
VLOG_OPTS = -sv -timescale 1ns/1ps

all: sim

compile:
	@rm -rf work && vlib work > /dev/null
	@{ vlog -work work $(VLOG_OPTS) ../rtl/apb_if.sv apb_pkg.sv && \
	   vlog -work work $(VLOG_OPTS) $(if $(BUG),+define+$(BUG)) ../rtl/apb_slave_reg.sv && \
	   vlog -work work $(VLOG_OPTS) apb_sva.sv tb_top.sv ; } > compile.log 2>&1 \
	 && echo "COMPILE OK (compile.log)" \
	 || { echo "COMPILE FAILED (compile.log)"; grep -A1 -m3 "\*\* Error" compile.log; exit 1; }

sim: compile
	vsim -c -lib work tb_top -voptargs=+acc -sv_seed $(SEED) +UVM_TESTNAME=$(TESTNAME) \
	     -do "run -all; quit -f"

result:
	TESTNAME=$(TESTNAME) SEED=$(SEED) BUG=$(BUG) bash ../scripts/run_one.sh

gui:
	TESTNAME=$(TESTNAME) SEED=$(SEED) BUG=$(BUG) WAVE=$(WAVE) bash ../scripts/gui.sh

regress:
	bash ../scripts/regress.sh

sva_proof:
	bash ../scripts/sva_proof.sh

bugs:
	bash ../scripts/bugs.sh

clean:
	rm -rf work work_run work_reg work_gui_* work_BUG_* out covhtmlreport \
	       compile.log transcript vsim.wlf apb_dump.vcd modelsim.ini

.PHONY: all compile sim result gui regress bugs sva_proof clean
