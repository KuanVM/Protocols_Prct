# a_r2.do: wave layout for diagnosing a_R2 (first transfer after reset).
# Usage: make gui TESTNAME=apb_sanity_test SEED=1 WAVE=../doc/waves/a_r2.do
#    or in the Transcript, after the run:   do ../doc/waves/a_r2.do
do ../scripts/hidpi.do
delete wave *
add wave -divider "Clock / reset"
add wave /tb_top/dut/PCLK /tb_top/dut/PRESETn
add wave -divider "APB control"
add wave /tb_top/dut/PSEL /tb_top/dut/PENABLE /tb_top/dut/PWRITE /tb_top/dut/PREADY
add wave -divider "APB data"
add wave -hex /tb_top/dut/PADDR /tb_top/dut/PWDATA /tb_top/dut/PRDATA
add wave -divider "SVA"
catch { add wave /tb_top/dut/sva_inst/a_R1 /tb_top/dut/sva_inst/a_R2 }
wave zoom range 20ns 90ns
wave cursor add -time 45ns
wave cursor add -time 55ns
