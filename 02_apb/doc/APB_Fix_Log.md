# APB Testbench: Fix Log

Issues found during code reviews of `02_apb` (2026-10-20, 2026-11-08 and 2026-11-09, Questa 2021.2) that have been fixed.
Each entry is confirmed by recompiling the affected files.

| ID | File | Problem | Root cause | Fix | Verified |
|---|---|---|---|---|---|
| C1 | `tb/apb_seq_item.sv` | `(vlog-2730) Undefined variable: 'PADDR'` | The `uvm_field_int` macros were expanded before the fields they reference were declared | Declared all fields before the `uvm_object_utils_begin` block | 2026-11-05, compiles clean |
| C3 | `tb/apb_monitor.sv` | `Illegal declaration after the statement` | `apb_seq_item item;` came after `super.run_phase(phase);`. SystemVerilog requires declarations at the top of a block | Moved the declaration to the start of `run_phase` | 2026-11-05, compiles clean |
| C2 | `tb/apb_driver.sv` | `Illegal declaration after the statement` in `drive_item` | `int timeout_cnt;` was declared after a `uvm_info` call; same rule as C3 | Moved the declaration to the first line of `drive_item` | 2026-11-09, compiles clean |
| C5a | `tb/apb_pkg.sv` | File was empty, so no class could be compiled as a unit | Package not written yet | Wrote `apb_pkg` importing `uvm_pkg` and including the TB classes in dependency order (item, sequence, sequencer, driver, monitor, agent, scoreboard, coverage, env). `apb_if` stays outside the package because an interface cannot be declared inside one | 2026-11-09, `apb_if.sv` + `apb_pkg.sv` compile with 0 errors |
| C4a | `tb/apb_coverage.sv` | Syntax errors: missing `;` after the class header, `{0:31}` used as a range, `matches` and `==` on bin names inside crosses, `if` instead of `iff` on a coverpoint, `always` block inside the class | Class header and covergroup syntax not followed: ranges need `[a:b]`, cross bins are selected with `binsof()`, conditional sampling uses `iff`, and a class cannot contain `always` | Rewrote the bins with `[a:b]` ranges, `binsof()` selections and `iff`; removed the `always` block | 2026-11-09, compiles clean |
| C4b | `tb/apb_coverage.sv` | `Sub-class 'apb_coverage' does not override virtual method 'write'`; covergroup handle never created | `uvm_subscriber::write()` is pure virtual, and an embedded covergroup must be constructed in the class constructor | Added `new()` that calls `apb_cg = new()` and `write()` that calls `apb_cg.sample(t)` | 2026-11-09, compiles clean |
| C4c | `tb/apb_env.sv` | Coverage component created but never received transactions | Monitor analysis port was connected only to the scoreboard | Connected `agt.mon.ap` to `cov.analysis_export` in `connect_phase` | 2026-11-09, compiles clean |
| C4d | `tb/apb_coverage.sv` | `(vlog-13185) Unexpected constant with_expr in bin 'unaligned'` (warning) | Inside a bin `with` clause, `item` is the candidate bin value; `packet.PADDR` is constant there, so the bin would take all 32 values or none | Changed the filter to `with (item % 4 != 0)` | 2026-11-09, compiles with 0 warnings |
| C4e | `tb/apb_monitor.sv`, `tb/apb_seq_item.sv` | Idle gap between transfers could not be covered from the subscriber | The subscriber sees transactions only, not clock cycles; `idle_cycles` is a driver input, not an observed value | Added non-rand `gap_cycles` to the item; the monitor counts cycles with `PSEL=0`, stores the count in the item and resets the counter after each transfer; added `cp_gap` (0 and 1-3) | 2026-11-09, compiles clean. Runtime verified 2026-11-30: `apb_sanity_test` seed 1, `+UVM_VERBOSITY=UVM_HIGH`, 30 transfers. `gap_cycles(k)` = `idle_cycles(k-1)` for all 29 pairs with k >= 2, including `idle = 0` (k = 5, 7, 9, 20, 28, 30). Transfer 1 is excluded: its gap is 0 because the monitor starts counting after its own reset sync. Table in `doc/evidence/C4e_gap_idle/c4e_pairs.txt`; log in `sanity_high.log` |
| E1 | `tb/apb_driver.sv`, `tb/tb_top.sv` | Driver assigned `vif.apb_if.PRESETn` in `reset_DUT()` and `run_phase()`, while `PRESETn` is an input port of `apb_if`; two places could drive the same signal | Ownership was not decided | Decision: `tb_top` owns `PRESETn` and drives it. The driver only waits for it. Driver cleanup (removing the assignments) is pending | Driver no longer assigns `PRESETn`; `tb_top` owns it. Driver compiles clean 2026-11-13 |
| D1 | `tb/apb_driver.sv` | `reset_DUT()` was dead code after E1 and still said it "holds reset"; `run_phase` had a stray `end`; reset check used `== 'X`, which never fires | E1 removed the reset driving, so the old helper and its comments were wrong; `==` with X always yields X | Removed `reset_DUT()`; the reset gate is one clock, then `$isunknown(PRESETn)` check, then `wait(PRESETn === 1)`. Dead branches and stray `end` removed | 2026-11-13, compiles clean; runtime verified 2026-11-28 (3 tests PASS) |
| D-2 (deferred) | `tb/apb_driver.sv` | A later X on `PRESETn` makes the driver hang | The check runs only once at start | Recorded in `APB_Verification_Plan.md` section 4 as D-2 |
| L6 | `tb/apb_driver.sv`, `tb/apb_monitor.sv` | Both `build_phase` functions looked up the interface under two keys (`"apb_vif"`, then `"vif"`). `tb_top` only sets `"apb_vif"`, so the fallback was dead code, and any later `set` of `"vif"` would be picked up silently | Fallback lookup kept from an earlier draft | Removed the `"vif"` lookup; each file now does one `get` with `"apb_vif"` and `uvm_fatal` if it fails | 2026-11-21, compiles clean (0 errors); runtime verified 2026-11-28 (3 tests PASS) |
| B6b | `tb/apb_sequence.sv` (`apb_sweep_seq`) | The sweep repeated the same write values on every iteration. A dropped write after the first sweep would still read back correctly, so only the first sweep tested anything | `reg_pattern` depended only on the register index | `reg_pattern(sweep, idx)` gives a new value per sweep and register; the loop is `for (int s ...)`. | 2026-11-21, compiles clean (0 errors); runtime verified 2026-11-28 (3 tests PASS) |
| L5 | `tb/apb_env.sv` | `connect_phase` connected `agt.mon.ap` directly, bypassing the agent's own `ap` port. The env then depended on the agent's internal monitor name | The env reached inside the agent instead of using its public port | Changed both connections to `agt.ap` (scoreboard and coverage). Agent already forwards `mon.ap` to `ap` | 2026-11-21, compiles clean (0 errors); runtime verified 2026-11-28 (3 tests PASS) |
| D3 | `tb/apb_driver.sv` | `a_R2` fails once at 55 ns in all three tests (`** Error: FAILED: Before PENABLE = 1, pre-phase must be SETUP`). Scoreboard and UVM report are clean | `tb_top` releases `PRESETn` on the 45 ns edge, and the driver's `wait(PRESETn === 1)` returns in that same time step. The driver then drives `PSEL` and `PENABLE` around the same clock edge, so both rise together just after 45 ns. At the 55 ns edge the bus is already in ACCESS, and no SETUP cycle was ever sampled (IHI0024D §3.1) | Added one `@(vif.drv_cb)` after `wait(PRESETn === 1)` in `run_phase`, so the first transfer starts on a fresh clocking edge like every later one | 2026-11-28: sanity, sweep, rand (seed 1) all PASS, 0 SVA errors. Wave: SETUP at 55 ns, ACCESS at 65 ns. See [D3 record](#d3-first-transfer-after-reset-has-no-setup-phase) |
| CLN-1 | `tb/apb_env.sv`, `rtl/apb_slave_reg.sv`, `tb/apb_monitor.sv`, `tb/apb_sva.sv` | Leftovers from earlier fixes: the env log still said `agt.mon.ap` (L5); four `// FIXME // v` markers stayed in the RTL after the lines were done; the monitor fatal id and the R10 label were checked | Cleanup after L5 and the RTL edits | Log text now says `agt.ap`; FIXME markers removed (logic unchanged). Checked: monitor fatal id is already `MON_NOVIF`, and `a_R10` appears once (R10 itself), so no change needed | 2026-11-30, compiles clean (0 errors) |
| B9-1 | `tb/apb_seq_item.sv` (`c_addr`) | `do_write(0x02, ...)` fails with `RND_FAIL`: the hard `c_addr` (`PADDR <= 0x1C`, aligned) contradicts the address given in the inline `with` | A hard constraint cannot be overridden by an inline constraint | Made both lines `soft`. Default randomization unchanged; inline `with` overrides them | 2026-11-30, compiles clean; sanity/sweep/rand (seed 1) unchanged: 15/80/104 reads, 0 mismatch, 0 UVM_ERROR, 0 RND_FAIL |
| B9-2 | `tb/apb_sequence.sv` (`apb_err_seq`) | (a) Read-back labels said 0x10/0x18 but read 0x00; error branch messages had wrong arguments. (b) Error writes used `wdata`, the same value the victim register already held, so a write that ignores `invalid_addr` (aliasing to reg 0 or reg 1) could not be seen | (a) Edited the sequence after the address change; (b) error writes can't be seen when the data is unchanged | (a) Labels match the address read; messages print rdata and err. (b) Error writes use `~wdata`; read-back of the victim register still expects `wdata` | 2026-11-30: clean RTL: `apb_err_test` seed 1 PASS, 0 UVM_ERROR, 0 SVA errors. Bug injected by hand (`BUG_WRITE_ON_ERR`, write ignores `!invalid_addr`), run with `make result ... BUG=BUG_WRITE_ON_ERR`: verdict FAIL, 4 sequence mismatches and 4 `SCB_MISMATCH` (read `0x00` returns `~wdata`). Clean RTL run: verdict PASS. Evidence in `doc/evidence/B9-2_alias_bug/`. **Note:** `rtl_snapshot_user.png` (screenshot) and `rtl_snapshot_lines100-108.txt` show the RTL as it is now, where the `ifdef` block sits inside `/* */` and is inactive. The detection proof is `bug_write_on_err.log` (16:55), taken before that change. |
| B9-3 | `tb/apb_sequence.sv`, `tb/apb_test_chamber.sv` | `cp_wdata.min_value` (0) and `max_value` (FFFF_FFFF) had 0 hits (random data never hits boundaries) | Random 32-bit data | Added `apb_boundary_seq` (writes 0x00000000 and 0xFFFFFFFF to 0x04 and reads back) and `apb_boundary_test` | 2026-11-30: `make regress` with 5 tests x 5 seeds: 25/25 PASS. Covergroup 43/43 bins (100%). `cp_err`, `cx_addr_err`, `cp_addr` 100%. Total 92.54%. Assertions 11/12 (R4 still 0 passes, see COV-1). Evidence: `doc/evidence/regress_final_2026-11-30/`, including a terminal screenshot of default `make regress` (17:19): 25/25 PASS, 92.54% |
| T020 | `tb/apb_sva.sv` (c_err_write, c_err_read, c_back_to_back) | Cover properties were missing (T020) | New checks, not a fix | Added 3 `cover property`. Not in assert/else form, so they cannot fail | 2026-12-01: regress `apb_sanity_test` + `apb_err_test` seed 1, `coverage_assert.txt`: c_err_write 4 hits, c_err_read 4, c_back_to_back 9. Directive coverage 3/3 covers. Full default regress (25 runs): c_back_to_back 509, c_err_read 20, c_err_write 20. Wait-state cover N/A on DUT v1 (COV-1) |
| B10 | `rtl/apb_slave_reg.sv`, `scripts/bugs.sh` | Bug injection needed 4 switches; the old `BUG_WRITE_ON_ERR` block sat inside `/* */` next to a duplicate `else if`, so enabling it would have left the write branch empty | The pasted block was added after the existing branch instead of replacing it | Rewrote the write branch as one `else if` with `` `ifndef BUG_WRITE_ON_ERR `` around `!invalid_addr`; added `BUG_NO_ERR_UNALIGNED`, `BUG_PSLVERR_SETUP` (on `PSLVERR`) and `BUG_REG_ALIAS` (write to 0x04 also writes 0x08). All OFF by default. `bugs.sh` default tests now match `regress.sh` (5 tests) | 2026-12-01: default `make regress` 25/25 PASS, 93.50%. `make bugs` (4 bugs x 5 tests x 5 seeds): 3 detected, 1 not detected (`BUG_PSLVERR_SETUP`). Re-run in an interactive terminal (regress 17:26, bugs 17:43): same results. See [B10 record](#b10-bug-injection-on-dut-v1) |
| T021 | `tb/apb_sva_proof_tb.sv`, `scripts/sva_proof.sh`, `tb/Makefile` | 11 of 12 assertions had never failed, so there was no proof they could catch anything (only `a_R2`, via D3). DUT v1 cannot produce most violations (`PREADY` is always 1, no X) | A checker that never fails may be checking nothing | Stand-alone testbench drives `apb_sva` directly (no UVM, no DUT). `+RULE=0` is a legal control, `+RULE=n` adds one violation of Rn. `make sva_proof` runs all 13 cases and classifies them | 2026-12-02: control clean, 12/12 proved (R6 as PROVED*, see record). Run at 18:05 and again after the co-fire rule. Evidence: `doc/evidence/T021_sva_proof/`, logs in `doc/lab/` |
| T022 | `tb/apb_coverage.sv` | Two items of the coverage model were missing: idle gap only had bins {0} and {1-3}; there was no bin for a read of the address the previous transfer wrote | `gap_cycles` bins too coarse; a transition bin can follow only one expression (`PWRITE`), not direction and address together | `cp_gap` split into `back_to_back` {0}, `one_idle` {1}, `multi_idle` {[2:$]}. New `cp_wr_rd_same` (bin `wr_then_rd`): `write()` keeps the previous transfer's direction and address, computes one bit (previous was a write, this is a read, same address, no error), passes it to `sample()`, then updates the stored transfer | 2026-12-02: `make regress` 25/25 PASS; covergroup 45/45 bins (100%); back_to_back 534, one_idle 557, multi_idle 1171, wr_then_rd 116 hits. Evidence: `doc/evidence/T022_coverage_bins/` |
| T024-3 | `tb/apb_env.sv` | After adding the reset port, `make compile` passed but every test failed at elaboration: `(vsim-3567) apb_env.sv(30): No field named 'analysis_export'`, then `Error loading design` (25/25 FAIL) | `agt.rst_ap.connect(scb.rst_export.analysis_export)` copied the FIFO pattern. `mon_fifo` is a `uvm_tlm_analysis_fifo`, which contains an export named `analysis_export`. `rst_export` is a `uvm_analysis_imp_rst`: it is the end point itself and has no such field. `vlog` does not check members of parameterized classes, so the error only appears in `vopt`/`vsim` | Connect to the imp directly: `agt.rst_ap.connect(scb.rst_export)` | 2026-12-07: `make regress` 25/25 PASS, 93.50% (unchanged; no test triggers a reset yet). Evidence: `doc/evidence/T024-3_rst_export_connect/`. **Note:** the "before" screenshot comes from a regression that overlapped with a second `make regress` on the same `work_reg` and `out/regress` (lock wait, SIGTERM, missing `apb_rand_test_s5.log`). Only the elaboration error is from the code; the missing logs and the `merged.ucdb` error come from the overlap. The failing log itself was overwritten by the next run |
| T024 | `tb/tb_top.sv`, `tb/apb_driver.sv`, `tb/apb_monitor.sv`, `tb/apb_agent.sv`, `tb/apb_scoreboard.sv`, `tb/apb_env.sv`, `tb/apb_sequence.sv`, `tb/apb_test_chamber.sv`, `scripts/regress.sh`, `scripts/bugs.sh` | No test asserted `PRESETn` after power-on (vPlan D-1). The driver, monitor and scoreboard had no reset handling: a reset during a transfer would leave the driver blocked inside an item, and the scoreboard model would keep the values the DUT had just cleared | Reset support was never designed; the only reset was the one at time 0 | `tb_top` drives a mid-run reset on the global event `apb_reset_req`. The driver runs items in a `fork` with a `negedge PRESETn` watchdog, finishes the aborted item with `item_done()`, drives IDLE and waits for release plus one clock. The monitor does the same and reports the reset on a new `rst_ap` port (forwarded by the agent). The scoreboard receives it with `` `uvm_analysis_imp_decl(_rst) `` and clears `ref_memory`. New `apb_reset_test` cuts the write to 0x0C in ACCESS; added to the default regress and bug lists | 2026-12-07: `apb_reset_test` PASS, regress 30/30 PASS, 93.55%. Negative proof without the model clear: 4 `SCB_MISMATCH`, as predicted. See [T024 record](#t024-reset-in-the-middle-of-a-transfer) |
| L9 | `tb/apb_sequence.sv`, `tb/apb_test_chamber.sv`, `rtl/apb_slave_reg.sv`, `scripts/regress.sh`, `scripts/bugs.sh` | Toggle coverage 172/224 (76.78%): `PADDR[7:6]` and `PADDR[31:9]` never toggled. A decoder that ignores upper address bits would pass every test. Proven with the new switch `BUG_PARTIAL_DECODE` (`invalid_addr` ignores `PADDR[31:9]`): NOT DETECTED by all 6 tests x 5 seeds | Error tests only used out-of-range addresses `0x20` (bit 5) and `0x100` (bit 8); random addresses stay in `0x00`-`0x1C` | New `apb_addr_walk_seq` / `apb_addr_walk_test`: for k = 5..31, error write of `~wdata` to `1 << k`, read it (expect `PSLVERR = 1`, data 0), then read the victim `0x00` (expect `wdata`). Added `BUG_PARTIAL_DECODE` to the RTL (off by default) and the bug list; walk test added to regress and bug lists | 2026-12-08: clean RTL PASS; with the bug FAIL from bit 9; `make bugs` DETECTED (only by the walk test, 5/5 seeds); `make regress` 35/35 PASS, toggle 222/224, total 96.34%. See [L9 record](#l9-partial-address-decode-hole) |
| COV-1 (open, recorded in vPlan section 4) | `tb/apb_sva.sv` (R4), `tb/apb_coverage.sv`, `tb/apb_sequence.sv` | Regress 2026-11-30 (15/15 PASS, 79.2% total): `a_R4` has 0 passes, so it never checked anything. `cp_wdata` min (0) and max (FFFF_FFFF) have 0 hits. `cp_err.error`, `cp_addr.unaligned/out_of_range` and `cx_addr_err` are 0 (expected, needs error tests) | `a_R4` antecedent `PSEL && PENABLE && !PREADY` can't happen: RTL hardcodes `PREADY = 1` (zero wait-state). Random 32-bit data almost never hits the boundary values | Not fixed yet. Options: (1) add a wait-state DUT variant so R4 and R10 are exercised, (2) record R4 as untestable with the zero-wait DUT in the vPlan. Boundary data: directed write of 0 and FFFF_FFFF. Error bins: B9 | Open. Tracked as L1 in the verification plan; closes with wait states in DUT v2 |
| S1 | `tb/apb_sva.sv` | `$stable` with two arguments: `Clocking event for '$stable' should have '@'` | `$stable` takes one expression | Split into separate `$stable` calls combined with `&&` | 2026-11-12, compile clean |
| S2 | `tb/apb_sva.sv` | `near "EOF": syntax error` | `endmodule` missing | Added `endmodule` | 2026-11-12, compile clean |
| S3 | `tb/apb_sva.sv` | `Undefined variable: 'PRDATA'` | `PRDATA` not in the port list, while R8 uses it | Added `PRDATA` to the port list | 2026-11-12, compile clean |
| S4 | `tb/apb_sva.sv` (R9) | `disable iff (PRESETn)` was inverted, so assertions were disabled during normal operation | Wrong polarity | Removed the extra `disable iff`; the default `disable iff (!PRESETn)` applies | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S5 | `tb/apb_sva.sv` (R7) | `(PADDR && PWRITE && PWDATA)` fails on any zero value, including valid reads and write of 0 | `&&` tests non-zero, not validity (spec A.1) | Changed to `!$isunknown(PWDATA)` under `PSEL && PWRITE` | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S6 | `tb/apb_sva.sv` (R8) | `|-> (PRDATA)` fails on a valid read of 0 | Same as S5 | Changed to `!$isunknown(PRDATA)` under `PSEL && PENABLE && PREADY && !PWRITE` | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S7 | `tb/apb_sva.sv` (R3) | Sequence without an implication, so it fails on every cycle | No antecedent | Added antecedent `(PSEL && !PENABLE)`, `|=>` for the next cycle, and `throughout ##[0:MAX_WAIT]` to ACCESS | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S8 | `tb/apb_sva.sv` (R4) | `!PREADY` fired in IDLE and SETUP; `$stable` compared the wrong cycles | Antecedent too broad; `|->` used where `|=>` was needed | Antecedent `PSEL && PENABLE && !PREADY`, consequent `|=>` | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S9 | `tb/apb_sva.sv` (R2) | Fails on every ACCESS cycle, so wait states give false errors | Checked every cycle with `PENABLE` = 1, not the first | Changed the antecedent to `$rose(PENABLE)` | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S10 | `tb/apb_sva.sv` (R1) | `$rose(PSEL)` misses back-to-back SETUP (ACCESS followed directly by SETUP) | Edge detection on `PSEL` | Antecedent is every SETUP cycle `(PSEL && !PENABLE)`, consequent `|=>` ACCESS | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |
| S-PSEL | `tb/apb_sva.sv` (R12) | `PSEL` = X was not checked, though spec A.1 says PSEL is always valid | No rule for PSEL | Added R12: `!$isunknown(PSEL)` (disabled during reset by the default `disable iff`) | 2026-11-12, compile clean; runtime verified 2026-11-28 (3 tests PASS, 0 SVA errors) |

## Bug records

### D3: first transfer after reset has no SETUP phase

**Found:** 2026-11-27, first full run of `apb_sanity_test`, `apb_sweep_test`, `apb_rand_test` (seed 1).
**Detected by:** SVA `a_R2` only. The scoreboard passed because the slave reads and writes on the ACCESS cycle, so the missing SETUP does not change the data. `a_R1` did not fire because there was no SETUP cycle for it to check.

**Symptom** (all three tests, same time):

```
** Error: FAILED: Before PENABLE = 1, pre-phase must be SETUP
   Time: 55 ns Started: 55 ns  Scope: tb_top.dut.sva_inst.a_R2 File: apb_sva.sv Line: 22
```

| Test | Writes | Reads verified / matched | Mismatch | UVM_ERROR | SVA errors |
|---|---|---|---|---|---|
| `apb_sanity_test` | 15 | 15 / 15 | 0 | 0 | 1 (`a_R2` @ 55 ns) |
| `apb_sweep_test` | 80 | 80 / 80 | 0 | 0 | 1 (`a_R2` @ 55 ns) |
| `apb_rand_test` | 96 | 104 / 104 | 0 | 0 | 1 (`a_R2` @ 55 ns) |

**Bus values at each rising edge (before fix):**

| Edge | PRESETn | PSEL | PENABLE | Phase |
|---|---|---|---|---|
| 45 ns | 0 → 1 | 0 | 0 | reset released; right after this edge `PSEL`, `PENABLE`, `PWRITE`, `PADDR`=0x18 all change together |
| 55 ns | 1 | 1 | 1 | ACCESS with no SETUP before it (`a_R2` fails here) |
| 65 ns | 1 | 0 | 0 | IDLE |
| 75 ns | 1 | 1 | 0 | SETUP (later transfers are correct) |

**Evidence (before fix):** [`evidence/D3_first_transfer_no_setup/`](evidence/D3_first_transfer_no_setup/)

| File | Content |
|---|---|
| `before_sanity_terminal.png` | `make sim TESTNAME=apb_sanity_test SEED=1` |
| `before_sweep_terminal.png` | `make sim TESTNAME=apb_sweep_test SEED=1` |
| `before_rand_terminal.png` | `make sim TESTNAME=apb_rand_test SEED=1` |
| `before_wave_overview.png` | Whole sanity run, wave overview |
| `before_wave_55ns.png` | Zoom 20-90 ns, cursors at 45 ns and 55 ns: `PSEL` and `PENABLE` rise together after the 45 ns edge |
| `before_sanity.log` | Full transcript, `make result TESTNAME=apb_sanity_test SEED=1` (2026-11-28) |
| `before_sanity_result.txt` | Verdict summary of the same run: `FAIL (sva/sim_error)` |

**Fix (2026-11-28):** one line in `apb_driver.sv` `run_phase`: wait for one more clocking event after reset is released, before the transaction loop.

```systemverilog
wait(vif.PRESETn === 1'b1);
@(vif.drv_cb);              // D3: align to a clocking edge before the first transfer
```

Every later transfer already started right after a clocking edge (the `repeat (idle_cycles) @(vif.drv_cb)` at the end of the previous one), so only the first transfer was affected. The first transfer now starts one cycle later; the bus may stay IDLE for any number of cycles, so this is legal.

**Bus values at each rising edge (after fix):**

| Edge | PSEL | PENABLE | Phase |
|---|---|---|---|
| 45 ns | 0 | 0 | reset released |
| 55 ns | 1 | 0 | SETUP |
| 65 ns | 1 | 1 | ACCESS |
| 75 ns | 0 | 0 | IDLE |

**Result after fix** (`make result`, seed 1, 2026-11-28):

| Test | Writes | Reads verified / matched | Mismatch | UVM_ERROR | SVA errors | Verdict |
|---|---|---|---|---|---|---|
| `apb_sanity_test` | 15 | 15 / 15 | 0 | 0 | 0 | PASS |
| `apb_sweep_test` | 80 | 80 / 80 | 0 | 0 | 0 | PASS |
| `apb_rand_test` | 96 | 104 / 104 | 0 | 0 | 0 | PASS |

**Evidence (after fix):**

| File | Content |
|---|---|
| `after_wave_sanity.png`, `after_wave_sweep.png`, `after_wave_rand.png` | Zoom 20-90 ns: `PSEL` rises one cycle before `PENABLE`; `a_R1` ActiveCount goes 1 at 55 ns and back to 0 at 65 ns (passed) |
| `after_{sanity,sweep,rand}.log` | Full transcripts from `make result` |
| `after_{sanity,sweep,rand}_result.txt` | Verdict summaries, all PASS |

**Lesson:** the scoreboard could not see this bug, because the slave only acts in ACCESS. Protocol timing needs assertions; data checks alone are not enough.

### B10: bug injection on DUT v1

**Date:** 2026-12-01. **Purpose:** check that the testbench catches known RTL bugs, and find the bugs it misses.

**How it works.** `rtl/apb_slave_reg.sv` has four compile-time switches. All are off by default, so the normal RTL is unchanged. `make bugs` (`scripts/bugs.sh`) recompiles the DUT once per bug with `+define+<BUG>` and runs every test with every seed. A bug counts as detected if at least one run fails.

| Switch | Wrong behaviour | Where in RTL |
|---|---|---|
| `BUG_NO_ERR_UNALIGNED` | An unaligned address (for example `0x02`) does not raise `PSLVERR`. Only addresses above `0x1C` do. | `err_addr_chk` |
| `BUG_WRITE_ON_ERR` | A write to an invalid address still writes the register that `PADDR[4:2]` points to. | write branch, `` `ifndef `` around `!invalid_addr` |
| `BUG_REG_ALIAS` | A write to `0x04` also writes `0x08`. | after `reg_bank[reg_index] <= PWDATA` |
| `BUG_PSLVERR_SETUP` | `PSLVERR` rises in the SETUP cycle instead of the ACCESS cycle. | `PSLVERR` assignment |

**Default RTL is unchanged.** `make regress` with all switches off: 25/25 PASS, total coverage 93.50%, covergroup 43/43 bins, cover directives 3/3, assertions 11/12 (`a_R4` never fires, see COV-1).

**Results** (`make bugs`, 5 tests x seeds 1-5):

| Bug | Detected? | Test that fails | Seeds failed | First error | Check that fired |
|---|---|---|---|---|---|
| `BUG_NO_ERR_UNALIGNED` | Yes | `apb_err_test` only | 5/5 | 85 ns | `SCB_ERR_MISMATCH` |
| `BUG_WRITE_ON_ERR` | Yes | `apb_err_test` only | 5/5 | 145 ns | `SCB_MISMATCH` |
| `BUG_REG_ALIAS` | Yes | `apb_rand_test` only | 5/5 | 1065 ns | `SCB_MISMATCH` |
| `BUG_PSLVERR_SETUP` | **No** | none | 0/25 runs | - | - |

**Single runs, seed 1** (`make result ... BUG=<bug>`):

| Run | Verdict | Errors | First error message |
|---|---|---|---|
| `apb_err_test` + `BUG_NO_ERR_UNALIGNED` | FAIL | 6 UVM_ERROR, 4 `SCB_ERR_MISMATCH` | `@ 105 ns: Addr 0x2: Expected PSLVERR=1, got 0` |
| `apb_err_test` + `BUG_WRITE_ON_ERR` | FAIL | 9 UVM_ERROR, 4 `SCB_MISMATCH` | `@ 165 ns: Read Addr 0x00: Expected 0x90e8e129, got 0x6f171ed6` (the error write of `~wdata` landed in register 0) |
| `apb_rand_test` + `BUG_REG_ALIAS` | FAIL | 6 UVM_ERROR, 5 `SCB_MISMATCH` | `@ 4315 ns: Read Addr 0x08: Expected 0xbc9c5cb4, got 0x008d41b9` (value written to 0x04) |
| `apb_err_test` + `BUG_PSLVERR_SETUP` | PASS | 0 | - |

**Analysis (2026-12-01)**

*1. Why only `apb_err_test` catches the two error bugs.* `BUG_NO_ERR_UNALIGNED` and `BUG_WRITE_ON_ERR` only change behaviour on an invalid address. `c_addr` is `soft`, so every other test randomizes only valid addresses. Without `apb_err_test`, both bugs would pass all 20 other runs. The error test is the only stimulus for that part of the design, which is why it must stay in the default regression.

*2. Why `BUG_REG_ALIAS` is missed by four of five tests.* The alias corrupts `0x08` only when `0x04` is written, and it is only visible if `0x08` is then read **before** it is written again.

| Test | What it does | Why the alias stays hidden |
|---|---|---|
| `apb_sweep_test` | Each sweep writes `0x00` to `0x1C` in ascending order, then reads all 8 | The write to `0x04` corrupts `0x08`, but the very next write is to `0x08` and overwrites the corrupt value. The bad value lives for one transfer and is never read. |
| `apb_sanity_test` | Write X, then read X straight away | Every read is preceded by a write to the same address, so a stale `0x08` is never read. |
| `apb_err_test`, `apb_boundary_test` | Write `0x04`, read `0x04` | They do write `0x04` (so `0x08` is corrupted), but never read `0x08`. |
| `apb_rand_test` | Random order of reads and writes | Catches it in 5/5 seeds, but only because the random order sometimes writes `0x04` after `0x08` and then reads `0x08`. The first error time varies with the seed (1065 ns at best, 4315 ns on seed 1), which shows the detection depends on luck, not on design. |

Conclusion: the sweep was meant to catch wrong-address writes, but its fixed ascending order hides every alias where the victim register has a **higher** address than the aggressor. Detection of this bug class is currently not guaranteed by any directed test. Fix idea for T036: a sweep that writes all registers, then writes one register at a time and reads **all** registers after each write (or alternates ascending and descending order between sweeps).

*3. Why `BUG_PSLVERR_SETUP` is not detected, and whether it should be.* The monitor samples a transfer only when `PSEL && PENABLE && PREADY`, and no assertion looks at `PSLVERR` in any other cycle, so the testbench cannot see the early rise. The specification decides whether that is a hole:

- IHI0024D section 3.4: "PSLVERR is only considered valid during the last cycle of an APB transfer, when PSEL, PENABLE, and PREADY are all HIGH. It is recommended, but not required, that PSLVERR is driven LOW when PSEL, PENABLE, or PREADY are LOW."
- IHI0024D Appendix A.1: `PSLVERR` must be valid when `PSEL`, `PENABLE` and `PREADY` are asserted. "It is recommended that signals which are not required to be valid are driven to zero."

So `BUG_PSLVERR_SETUP` is **not an APB protocol violation**. It breaks a recommendation, not a requirement, and a protocol checker is right to ignore it. It is still a deviation from this DUT's own intent (the RTL comment says `PSLVERR` goes high in the ACCESS phase). This splits checks into two kinds:

| Kind | Source | Example | Severity if it fails |
|---|---|---|---|
| Protocol rule | IHI0024D, "must" | R1–R12 | Error |
| Design rule | This DUT's own spec, or a spec "recommended" | `PSLVERR` low outside the last ACCESS cycle | Warning, or an error only if the DUT spec makes it a requirement |

Decision: classify `BUG_PSLVERR_SETUP` as "not detected, legal per protocol". Record the design rule in `DUT_spec_v2.md` (T026). If v2 states that `PSLVERR` is low outside ACCESS, add it then as a design-rule assertion and re-run this bug as its proof of fail (T021/T029).

**Summary for the report**

| Bug | Result | Verdict on the testbench |
|---|---|---|
| `BUG_NO_ERR_UNALIGNED` | Detected by `apb_err_test` (scoreboard `PSLVERR` check) | Covered, but by one test only |
| `BUG_WRITE_ON_ERR` | Detected by `apb_err_test` (read-back of the victim register) | Covered, but by one test only |
| `BUG_REG_ALIAS` | Detected by `apb_rand_test` only, by random order | **Weak**: no directed test guarantees it. Fix in T036 |
| `BUG_PSLVERR_SETUP` | Not detected | **Legal per IHI0024D** (recommendation only). Design-rule check planned for DUT v2 |

Detection: 3 of 4 injected bugs (75%). Counting only bugs that break the protocol or the register function: 3 of 3.

**Follow-up actions**

| Action | Step |
|---|---|
| Directed alias test (write one register, read all) | T036 |
| `PSLVERR` low outside ACCESS: decide in DUT spec v2, then add design-rule assertion | T026, T029 |
| Re-run `make bugs` after these changes | T035 |

**Figures:**

| File | Caption for the report |
|---|---|
| `user_regress_default_coverage.png` | Regression with all bug switches off. Coverage is the same as before the switches were added (covergroup 100%, directives 3/3, total 93.50%), so the switches do not change the default design. |
| `user_make_bugs_report.png` | `make bugs` result. Three of four injected bugs are detected; `BUG_PSLVERR_SETUP` passes every test with every seed. |
| `user_per_bug_results.png` | One run per bug with the test that should catch it. The first three runs fail; the `BUG_PSLVERR_SETUP` run passes. |
| `user_wave_pslverr_in_setup.png` | `apb_err_test` with `BUG_PSLVERR_SETUP`, write to `PADDR = 0x02`. `PSLVERR` is already 1 in the SETUP cycle (`PSEL = 1`, `PENABLE = 0`). On the correct RTL it rises one cycle later, in ACCESS. The testbench does not see this because the monitor samples only when `PSEL && PENABLE && PREADY`, and no assertion constrains `PSLVERR` outside ACCESS. |
| `user_wave_pslverr_correct_rtl.png` | Same view on the correct RTL (`apb_err_test`, seed 1, no bug switch), write to `PADDR = 0x02`. `PADDR` changes in SETUP, but `PSLVERR` rises one cycle later, in ACCESS (`PSEL = 1`, `PENABLE = 1`). Place it next to `user_wave_pslverr_in_setup.png` in the report: the only difference between the two is the cycle in which `PSLVERR` rises. |

**Logs:** `bug_report.txt`, `apb_err_test_s1_BUG_*.log`, `apb_rand_test_s1_BUG_REG_ALIAS.log`, `regress_default_after_switches.txt`, `coverage_assert_after_switches.txt`. RTL with the switches: `apb_slave_reg_with_bug_switches.sv`.

### T021: every assertion fails on its own violation

**Date:** 2026-12-02. **Why:** an assertion that never fails gives no evidence that it works. Before this step only `a_R2` had failed (on the real D3 bug). DUT v1 cannot create most violations: `PREADY` is always 1, so R3, R4 and R10 never see a wait state, and the design never drives X.

**How.** `tb/apb_sva_proof_tb.sv` instantiates `apb_sva` with no DUT and drives the bus itself. `+RULE=0` sends one legal write and one legal read (the control). `+RULE=n` sends the same traffic plus one violation of Rn. `make sva_proof` (`scripts/sva_proof.sh`) runs all 13 cases and reads which assertions failed.

**Verdicts:** PROVED = only `a_Rn` fails. PROVED* = `a_Rn` fails together with an assertion listed as an expected co-fire, with a written reason. NOISE = another assertion fails without a reason. NOT PROVED = `a_Rn` does not fail. The control must have no failure.

| Case | Violation | Failed | Verdict |
|---|---|---|---|
| control | none (legal write + read) | none | PASS |
| R1 | SETUP followed by IDLE instead of ACCESS | `a_R1` | PROVED |
| R2 | ACCESS straight from IDLE (no SETUP) | `a_R2` | PROVED |
| R3 | `PADDR` changes between SETUP and ACCESS | `a_R3` | PROVED |
| R4 | `PSEL`/`PENABLE` drop while `PREADY` is low | `a_R4` | PROVED |
| R5 | `PENABLE` stays high after a completed transfer | `a_R5` | PROVED |
| R6 | `PENABLE` high with `PSEL` low | `a_R6`, `a_R1` | PROVED* |
| R7 | `PWDATA` = X during a write | `a_R7` | PROVED |
| R8 | `PRDATA` = X when a read completes | `a_R8` | PROVED |
| R9 | `PADDR` = X while `PSEL` is high | `a_R9` | PROVED |
| R10 | `PREADY` low for more than `MAX_WAIT` (16) cycles | `a_R10` | PROVED |
| R11 | `PSLVERR` = X when a transfer completes | `a_R11` | PROVED |
| R12 | `PSEL` = X | `a_R12` | PROVED |

**Finding: R6 cannot be broken alone.** To raise `PENABLE` while `PSEL` is low, the previous cycle is either IDLE (then R2 fails: `PENABLE` rose without SETUP), SETUP (then R1 fails: no ACCESS follows), or ACCESS (then R5 fails if `PREADY` was high, R4 if it was low). So every R6 violation also breaks R1, R2, R4 or R5. R6 is implied by the other rules; it is kept because its message points straight at the cause. The script lists this co-fire in `EXPECTED_COFIRE`.

**Testbench pitfalls found while writing the cases** (each first showed up as NOISE):
- After a SETUP that is never followed by ACCESS, R3 keeps watching `PADDR`, `PWRITE` and `PWDATA` until its window ends. The idle cycle after the violation must hold those values, or R3 fires as well (R1 case).
- The main sequence does not drive the bus after `violate()`; the last driven cycle stays on the bus for the final 5 cycles. Every case must end in a legal IDLE, or R5 (bus left in ACCESS, R2 case) or R1 (bus left in SETUP, R12 case) fires on every cycle.
- An X that must be seen at transfer completion (`PRDATA`, `PSLVERR`) must stay until the ACCESS cycle is sampled, not be cleared right after SETUP.

**Limits.** The proof shows each assertion can fail. It does not exercise R3, R4 and R10 on the real DUT; on DUT v1 `a_R4` still has 0 passes in regression (COV-1, closes with wait states in T028).

**Evidence:** `doc/evidence/T021_sva_proof/` (`user_sva_proof_terminal.png`: terminal run, all cases except R6 PROVED and the old result line; `sva_proof.log`: run after the co-fire rule, RESULT clean; `apb_sva_proof_tb_snapshot.sv`). Per-case transcripts: `doc/lab/sva_proof_R<n>.log`.

### T024: reset in the middle of a transfer

**Date:** 2026-12-07. **Why:** vPlan item D-1. Until now `PRESETn` was asserted only at time 0. A reset during a transfer checks three things at once: the DUT clears its registers, the testbench components recover without hanging, and the scoreboard model follows the reset instead of reporting false mismatches.

**Design.** `tb_top` is the only driver of `PRESETn` (E1). Tests request a reset through the global event `apb_reset_req`; `tb_top` then holds `PRESETn` low for 5 clocks.

| Component | On `negedge PRESETn` |
|---|---|
| Driver | `fork` of the item loop and a reset watchdog, `join_any` + `disable fork`. If an item was in progress it calls `item_done()`, so the sequence is not left blocked. It drives `PSEL`/`PENABLE` low, then waits for `PRESETn` = 1 and one more clock (same rule as D3) |
| Monitor | Same `fork` pattern. A transfer cut by the reset never reaches `ap.write()`, because an item is created only on the completing edge. It writes `1` to `rst_ap` and resets the idle-gap counter |
| Scoreboard | `write_rst()` (from `` `uvm_analysis_imp_decl(_rst) ``) calls `ref_memory.delete()`. An address missing from the model reads as 0, the reset value |

**Test (`apb_reset_test`).**
1. `fill` writes `A5A5_000i` to all 8 registers.
2. `fill2` writes `5A5A_000i` to all 8 registers. A parallel thread waits on the raw signals `PSEL && PENABLE && PADDR == 0x0C` and triggers the reset. The driver raises `PENABLE` 1 ns after the clock edge, so the reset falls inside the ACCESS cycle, before the edge that would complete the write.
3. `chk` reads all 8 registers. For each write, `fill2` records `landed[i] = rst_ev.is_on()` just before issuing it. Write k+1 is only created after write k got `item_done()`, so a write that starts after the reset request is driven after the release and keeps its value. The expected value is `landed[i] ? data[i] : 0`.

**Result (seed 1).** Reset asserted at 416 ns during ACCESS to 0x0C, released at 465 ns.

| Register | Case | landed | Expected = read |
|---|---|---|---|
| 0x00, 0x04, 0x08 | written before the reset, then cleared | 0 | `0000_0000` |
| 0x0C | write cut by the reset | 0 | `0000_0000` |
| 0x10 .. 0x1C | written again after the release | 1 | `5A5A_0004` .. `5A5A_0007` |

The scoreboard counts 15 writes (8 + 3 + 4): the cut write is not reported. 0 `UVM_ERROR`, 0 SVA failures. The first transfer after the release (0x10) has a SETUP cycle, so `a_R2` stays clean. `make regress` with 6 tests x 5 seeds: 30/30 PASS, total 93.55% (toggle 171 to 172 bins from `PRESETn` falling mid-run).

**Negative proof.** With `ref_memory.delete()` commented out, the same test fails with exactly 4 `SCB_MISMATCH`: 0x00, 0x04 and 0x08 expect `5A5A_0000..0002` (the stale model), and 0x0C expects `A5A5_0003` (the cut write was never reported, so the model keeps the first fill). 0x10..0x1C do not fail, because they are written again after the reset. The 5th `UVM_ERROR` is the scoreboard summary. The sequence check still passes 8/8, because the DUT is right and only the model is wrong. So the model clear is what makes the scoreboard correct, and the scoreboard does catch a model that ignores reset.

**Wave observations.**
- `PSEL` and `PENABLE` stay high from 416 ns until the next clock edge, when the driver's IDLE takes effect through the clocking block. The DUT is already in reset and the SVA is disabled by `disable iff (!PRESETn)`, so this is harmless. Driving IDLE in the same time step would need a write to the raw signals, not the clocking block.
- `reg_bank` shows `-No Data-`: `log -r /*` in `gui.sh` did not record the memory. The register clear is shown by the read-back and the scoreboard instead.

**Evidence:** `doc/evidence/T024_reset_mid_transfer/`

| File | Content |
|---|---|
| `apb_reset_test_s1_pass.log` | `make result TESTNAME=apb_reset_test` (18:38): PASS |
| `negative_proof_no_model_clear.png`, `.log` | Same test with `ref_memory.delete()` commented out (19:08): 4 `SCB_MISMATCH` |
| `wave_reset_mid_access.png` | Wave 320-500 ns: `PRESETn` falls during ACCESS to 0x0C; after release the transfer to 0x10 has SETUP; `a_R1`/`a_R2` no failure |
| `regress_30pass.png`, `regress_summary.txt` | `make regress` (18:43): 30/30 PASS, 93.55% |

### L9: partial address decode hole

**Date:** 2026-12-08. **Found by:** toggle analysis for vPlan v2 (section 6.1). All 52 missing toggle bins came from 26 DUT nodes: `PREADY` (tied to 1, see COV-1) and 25 address bits, `PADDR[6]`, `PADDR[7]`, `PADDR[31:9]`. The directed error addresses were `0x02`, `0x05`, `0x20` and `0x100`, so only `PADDR[5:0]` and `PADDR[8]` ever changed.

**Why it matters.** The RTL compares the full address (`PADDR > 0x1C`), so it is correct, but nothing in the testbench showed it. A decoder that checks only some bits would alias high addresses onto the register bank.

**Proof of the hole.** New bug switch `BUG_PARTIAL_DECODE`: `invalid_addr = (PADDR[8:5] != 0) || unaligned`. Bits 31:9 are ignored, so `0x200` reaches register `0x00` without `PSLVERR`.

| Run | Result |
|---|---|
| `make bugs BUGS=BUG_PARTIAL_DECODE`, 6 tests x 5 seeds (before) | 0/30 failed, NOT DETECTED |

**Fix (testbench).** `apb_addr_walk_seq`: write `C0DE_0000` to `0x00`, then for each bit k = 5..31 send an error write of `~wdata` to `1 << k`, read `1 << k` (expect `PSLVERR = 1`, data 0), and read `0x00` (expect `C0DE_0000`). For every `1 << k` with k >= 5, `PADDR[4:2]` is 0, so the victim of a wrong decode is always `0x00`.

| Run | Result |
|---|---|
| `make result TESTNAME=apb_addr_walk_test` (clean RTL) | PASS: 1 write and 27 reads verified, 0 `UVM_ERROR` |
| Same with `BUG=BUG_PARTIAL_DECODE` | FAIL from bit 9 (`0x200`, 515 ns). Bits 5-8 pass because the buggy decoder still checks them. Three checks fire for each of bits 9..31: `SCB_ERR_MISMATCH` (no `PSLVERR` on the write and on the read), the sequence check, and `SCB_MISMATCH` on `0x00`, which reads `3F21_FFFF` = `~C0DE_0000`. 23 data mismatches, 116 `UVM_ERROR` in total |
| `make bugs BUGS=BUG_PARTIAL_DECODE`, 7 tests x 5 seeds (after) | DETECTED, only by `apb_addr_walk_test` (5/5 seeds, first error 515 ns, `SCB_ERR_MISMATCH SCB_MISMATCH`) |
| `make regress`, 7 tests x 5 seeds | 35/35 PASS. Toggle 172/224 → 222/224 (99.10%), only `PREADY` left. Total 93.55% → 96.34% |

**Lesson.** 100% functional coverage (45/45 bins) did not reveal this: `cp_addr.out_of_range` is one bin for `[0x20:$]`, hit by `0x20` alone. Code coverage (toggle) showed which address bits were never exercised.

**Evidence:** `doc/evidence/L9_partial_decode/`

| File | Content |
|---|---|
| `before_bugs_not_detected.png`, `before_bug_report.txt` | `make bugs BUGS=BUG_PARTIAL_DECODE` before the walk test: NOT DETECTED |
| `after_walk_test_clean_pass.png`, `walk_test_clean.log` | Clean RTL: PASS (16:59) |
| `after_walk_test_bug_fail.png`, `walk_test_bug.log` | With the bug: FAIL (17:00) |
| `after_bugs_detected.png`, `after_bug_report.txt` | `make bugs`: DETECTED by `apb_addr_walk_test` only |
| `regress_35pass.png`, `regress_summary.txt`, `toggle_after.txt` | `make regress` (17:11): 35/35 PASS, toggle 222/224, only `PREADY` untoggled |

## How to add an entry

When you fix another issue, add a row with:
- **Problem:** the exact tool message or wrong behaviour seen.
- **Root cause:** why it happened, with a spec section when relevant.
- **Fix:** what changed, in one sentence.
- **Verified:** date and how you confirmed it (compile, test name, waveform).

For a bug found at runtime, also add a record under "Bug records" and save before/after screenshots and logs in `doc/evidence/<ID>_<short_name>/`.
