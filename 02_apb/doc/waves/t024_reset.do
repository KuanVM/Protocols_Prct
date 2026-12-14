# t024_reset.do: wave layout for T024 (PRESETn asserted mid-ACCESS).
# Usage: make gui TESTNAME=apb_reset_test SEED=1 WAVE=../doc/waves/t024_reset.do
#    or in the Transcript, after the run:   do ../doc/waves/t024_reset.do
do ../scripts/hidpi.do
delete wave *
add wave -divider "Clock / reset"
add wave /tb_top/dut/PCLK /tb_top/dut/PRESETn
add wave -divider "APB control"
add wave /tb_top/dut/PSEL /tb_top/dut/PENABLE /tb_top/dut/PWRITE /tb_top/dut/PREADY /tb_top/dut/PSLVERR
add wave -divider "APB data"
add wave -hex /tb_top/dut/PADDR /tb_top/dut/PWDATA /tb_top/dut/PRDATA
add wave -divider "Register bank"
add wave -hex -expand /tb_top/dut/reg_bank
add wave -divider "SVA"
catch { add wave /tb_top/dut/sva_inst/a_R1 /tb_top/dut/sva_inst/a_R2 }
wave zoom range 380ns 560ns
wave cursor add -time 416ns
wave cursor add -time 465ns
