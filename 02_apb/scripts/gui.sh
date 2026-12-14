#!/usr/bin/env bash
# =============================================================================
# gui.sh: open ONE test in the Questa GUI, with every signal logged so any
# signal can be added to the Wave window after the run.
#
# Usage (from 02_apb/tb):
#   make gui TESTNAME=apb_sanity_test SEED=1 [BUG=BUG_REG_ALIAS] [WAVE=../doc/waves/W1.do]
#
# - Compiles into its own library per run, so it never touches "work".
# - -assertdebug lets you add SVA assertions to the Wave window (pass/fail markers).
# - -onfinish stop keeps the GUI open when UVM calls $finish.
# - Each session writes its own WLF (tb/out/gui/<tag>.wlf), so several GUIs can be
#   open at once and you never look at the waveform of an older run by mistake.
# - ../scripts/hidpi.do runs first (font scaling; set UI_SCALE in the shell to change it).
# - If WAVE is given, that saved wave layout (.do) is loaded after the run.
# =============================================================================
set -u
cd "$(dirname "$0")/../tb"
source ../scripts/common.sh

T="${TESTNAME:-apb_sanity_test}"
S="${SEED:-1}"
B="${BUG:-}"
W="${WAVE:-}"
TAG="${T}_s${S}${B:+_$B}"
LIB="work_gui_$TAG"

mkdir -p out/gui
compile_into "$LIB" "$B" "out/gui/$TAG.compile.log" cover || exit 1

DO="do ../scripts/hidpi.do; log -r /*; run -all"
[ -n "$W" ] && DO="$DO; do $W"
WLF="out/gui/$TAG.wlf"

echo "Opening GUI: test=$T seed=$S bug=${B:-none}  (waves: tb/$WLF)"
vsim -voptargs=+acc -assertdebug -onfinish stop -coverage -lib "$LIB" tb_top \
     -wlf "$WLF" -sv_seed "$S" +UVM_TESTNAME="$T" -do "$DO"
