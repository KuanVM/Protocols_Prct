# APB Slave Verification Plan (v2)

| | |
|---|---|
| DUT | `rtl/apb_slave_reg.sv`: APB3 slave, 8 x 32-bit register bank (DUT v1) |
| Testbench | UVM 1.1d, Questa 2021.2 (`tb/`) |
| Reference | AMBA APB Protocol Specification, ARM IHI 0024D |
| Status | 2026-12-08: 7 tests x 5 seeds, 35/35 PASS. Total coverage 96.34%, covergroup 45/45 bins, toggle 222/224 |

## 1. DUT summary

| Item | Behaviour |
|---|---|
| Registers | 8 read/write registers at `0x00, 0x04, ... 0x1C`. Reset value 0 |
| Valid address | `PADDR <= 0x1C` and `PADDR[1:0] == 0` |
| Invalid address | Unaligned or above `0x1C`. `PSLVERR = 1` in the ACCESS cycle, the write is ignored, a read returns 0 |
| `PREADY` | Tied to 1 (no wait states) |
| `PSLVERR` | High only in ACCESS of an invalid access, otherwise 0 |
| Reset | `PRESETn`, active low, asynchronous. Clears all registers |
| Not supported | `PSTRB`, `PPROT` (APB4). Planned for DUT v2 |

## 2. Testbench overview

| Component | Role |
|---|---|
| `apb_driver` | APB master. Drives SETUP then ACCESS, random idle gap of 0-3 cycles. On `PRESETn` low it aborts the current item, drives IDLE and waits for release |
| `apb_monitor` | Samples completed transfers (`PSEL && PENABLE && PREADY`) and the idle gap before each. Reports a reset on a separate port (`rst_ap`) |
| `apb_scoreboard` | Reference model of the 8 registers. Checks `PSLVERR` on every transfer and `PRDATA` on every valid read. Clears the model on reset |
| `apb_coverage` | Functional covergroup `apb_cg` (section 5) |
| `apb_sva` | 12 protocol assertions and 3 cover properties, bound to the DUT ports (section 4.2) |
| `tb_top` | Clock, power-on reset, and mid-run reset on request (global event `apb_reset_req`) |

## 3. Feature traceability

Result column: regression of 2026-12-08 (`make regress`, 7 tests x 5 seeds) unless noted.

| ID | Feature | Test(s) | Checker | Coverage | Result |
|---|---|---|---|---|---|
| F1 | Write then read the same register returns the written data | `apb_sanity_test`, `apb_rand_test` | Scoreboard `PRDATA` compare | `cp_dir`, `cx_dir_addr`, `cp_wr_rd_same` | PASS |
| F2 | All 8 registers are independent (no aliasing) | `apb_sweep_test`, `apb_rand_test` | Scoreboard | `cp_addr.valid_regs`, `cx_dir_addr` (16 bins) | PASS. See L3 |
| F3 | Registers read 0 after reset | `apb_reset_test`; reads of unwritten registers in all tests | Scoreboard (unwritten = 0), sequence self-check | - | PASS |
| F4 | Transfer phases: SETUP for one cycle, then ACCESS, then IDLE or SETUP | All tests | `a_R1`, `a_R2`, `a_R5`, `a_R6` | `c_back_to_back` | PASS |
| F5 | Address, direction and write data stable from SETUP to ACCESS | All tests | `a_R3` | - | PASS |
| F6 | Back-to-back transfers and idle gaps | `apb_rand_test` | Scoreboard, SVA | `cp_gap` (0, 1, 2+ idle cycles), `c_back_to_back` (525 hits) | PASS |
| F7 | Direction changes, including read right after write to the same address | `apb_sanity_test`, `apb_rand_test` | Scoreboard | `cp_dir_transition` (4 bins), `cp_wr_rd_same` | PASS |
| F8 | Unaligned address: `PSLVERR = 1`, write ignored, read returns 0 | `apb_err_test` | Scoreboard (`SCB_ERR_MISMATCH`), read-back of the victim register | `cp_addr.unaligned`, `cx_addr_err`, `c_err_write`, `c_err_read` | PASS |
| F9 | Out-of-range address: same as F8 | `apb_err_test` | Same as F8 | `cp_addr.out_of_range`, `cx_addr_err` | PASS |
| F10 | Data boundaries `0x00000000` and `0xFFFFFFFF` | `apb_boundary_test` | Scoreboard, sequence self-check | `cp_wdata.min_value`, `max_value` | PASS |
| F11 | No X on control, address, write data, read data or `PSLVERR` when they must be valid | All tests | `a_R7`, `a_R8`, `a_R9`, `a_R11`, `a_R12` | - | PASS |
| F12 | Reset in the middle of a transfer | `apb_reset_test` | Scoreboard (model cleared by `rst_ap`), sequence self-check, `a_R2` on the first transfer after release | - | PASS. Negative proof: without the model clear, 4 `SCB_MISMATCH` |
| F13 | Wait states (`PREADY = 0`) | None | `a_R4`, `a_R10` | - | Not applicable to DUT v1 (`PREADY` tied to 1). See L1 |
| F14 | Full address decode: every address bit above the register range makes the access invalid, with no aliasing onto a register | `apb_addr_walk_test` (walking one, bits 5..31) | Scoreboard (`SCB_ERR_MISMATCH`), sequence check, read-back of victim `0x00` | Toggle of `PADDR[31:5]` (section 6.1) | PASS. `BUG_PARTIAL_DECODE` detected |

## 4. Checkers

### 4.1 Scoreboard

- Every transfer: expected `PSLVERR = (PADDR > 0x1C) || (PADDR[1:0] != 0)`. A mismatch is `SCB_ERR_MISMATCH`.
- Valid write: store `PWDATA` in the model.
- Valid read: compare `PRDATA` with the model; an address never written since reset expects 0. A mismatch is `SCB_MISMATCH`.
- Error transfer: not applied to the model. The data effect of an error write is checked by reading the register that a wrong decode would hit (`apb_err_seq`).
- Reset: `write_rst()` clears the model.
- Proven to fail: T017 (RTL returns register 0 for every read: 12/15 reads mismatched in sanity), B10 (section 7), T024 negative proof.

### 4.2 Assertions (`tb/apb_sva.sv`)

Each assertion was shown to fail on its own violation in a stand-alone testbench (`make sva_proof`, T021). R6 always fails together with another rule, because a violation of R6 also breaks R1, R2, R4 or R5.

| ID | Rule | Regression |
|---|---|---|
| R1 | SETUP is followed by ACCESS in the next cycle | Active, 0 failures |
| R2 | `PENABLE` rises only after a SETUP cycle | Active, 0 failures. Caught the real driver bug D3 |
| R3 | `PADDR`, `PWRITE`, `PWDATA` stable from SETUP until ACCESS | Active, 0 failures |
| R4 | `PSEL`, `PENABLE` stable while `PREADY = 0` | **0 passes (vacuous on DUT v1)**. See L1 |
| R5 | `PENABLE` low after a completed transfer | Active, 0 failures |
| R6 | `PENABLE` high implies `PSEL` high | Active, 0 failures |
| R7 | `PWDATA` not X during a write | Active, 0 failures |
| R8 | `PRDATA` not X when a read completes | Active, 0 failures |
| R9 | `PENABLE`, `PADDR`, `PWRITE` not X while `PSEL` is high | Active, 0 failures |
| R10 | `PREADY` within `MAX_WAIT` (16) cycles of ACCESS | Active, but always met in cycle 0 on DUT v1 |
| R11 | `PSLVERR` not X when a transfer completes | Active, 0 failures |
| R12 | `PSEL` never X outside reset | Active, 0 failures |

All rules use `disable iff (!PRESETn)`.

Cover properties: `c_err_write` (20 hits), `c_err_read` (20), `c_back_to_back` (525). Directive coverage 3/3.

## 5. Functional coverage (`apb_cg`)

| Coverpoint / cross | Bins | Intent | Result |
|---|---|---|---|
| `cp_dir` | write, read | Both directions | 100% |
| `cp_addr` | 8 valid registers, unaligned, out_of_range | Every register and both error classes | 100% |
| `cx_dir_addr` | 2 x 8 | Every register written and read | 100% |
| `cp_err` | no_error, error | Both responses | 100% |
| `cx_addr_err` | error x {unaligned, out_of_range} x dir | Each error class in both directions | 100% |
| `cp_wdata` | 0, `FFFF_FFFF`, others | Data boundaries | 100% |
| `cp_dir_transition` | R→R, W→R, R→W, W→W | Direction changes between consecutive transfers | 100% |
| `cp_gap` | 0, 1, 2+ idle cycles | Back-to-back and idle traffic | 100% |
| `cp_wr_rd_same` | wr_then_rd | Read of the address written by the previous transfer, no error | 100% |

Total: 45/45 bins.

## 6. Regression and code coverage

Command: `make regress` (from `tb/`). Tests: sanity, sweep, rand, err, boundary, reset, addr_walk. Seeds 1-5.

| Metric | Result |
|---|---|
| Runs | 35/35 PASS |
| Covergroup bins | 45/45 (100%) |
| Directives (cover properties) | 3/3 (100%) |
| Assertions | 11/12 active (R4 vacuous, L1) |
| DUT statements / branches / expressions | 100% / 100% / 100% |
| DUT conditions | 4/5 (80%). Missing term: `PREADY = 0` in the write enable. Same cause as L1 |
| Toggles | 222/224 (99.10%). Only `PREADY` does not toggle (L1). Was 172/224 before `apb_addr_walk_test` (section 6.1) |
| Total (filtered) | 96.34% (93.55% before `apb_addr_walk_test`) |

HTML report: `tb/covhtmlreport/index.html`.

### 6.1 Toggle analysis

Toggle coverage counts 112 DUT nodes (ports and internal decode signals; the register array is not included). Each node has a 0→1 and a 1→0 bin.

With the first six tests, toggle coverage was 172/224 (76.78%). The 52 missing bins came from 26 nodes:

| Untoggled node | Bins | Why | Real hole? |
|---|---|---|---|
| `PREADY` | 2 | Tied to 1 in DUT v1 | No. Same cause as L1; closes with wait states in DUT v2 |
| `PADDR[6]`, `PADDR[7]` | 4 | No test used an address with these bits set. Directed addresses were `0x00`-`0x1C`, `0x02`, `0x05`, `0x20` (bit 5) and `0x100` (bit 8); random addresses stay in `0x00`-`0x1C` | Yes |
| `PADDR[31:9]` | 46 | Same as above | Yes |

The RTL compares the full 32-bit address (`PADDR > 0x1C`), but the testbench could not show it. An incomplete decode such as `invalid_addr = (PADDR[8:5] != 0) || unaligned` lets `0x200` alias to register `0x00`. Injected as `BUG_PARTIAL_DECODE`, it passed all 6 tests x 5 seeds. The functional bin `cp_addr.out_of_range` did not show the hole: it covers `[0x20:$]` and is hit by `0x20` alone.

`apb_addr_walk_test` closes it: an out-of-range access to `1 << k` for k = 5..31, with a read-back of `0x00` (the alias target, since `PADDR[4:2]` is 0). Toggle coverage is now 222/224; only `PREADY` remains. `BUG_PARTIAL_DECODE` is detected from bit 9 (Fix Log, L9 record).

## 7. Bug injection

`make bugs` builds the RTL with one bug switch at a time and runs all tests with 5 seeds. Results of 2026-12-01 for the first four switches (5 tests; `apb_reset_test` and `apb_addr_walk_test` were added later), and of 2026-12-08 for `BUG_PARTIAL_DECODE` (7 tests):

| Bug switch | Wrong behaviour | Detected by | Result |
|---|---|---|---|
| `BUG_NO_ERR_UNALIGNED` | Unaligned address gets no `PSLVERR` | `apb_err_test`, `SCB_ERR_MISMATCH` (5/5 seeds) | Detected |
| `BUG_WRITE_ON_ERR` | Error write still updates a register | `apb_err_test`, `SCB_MISMATCH` on read-back (5/5) | Detected |
| `BUG_REG_ALIAS` | Write to `0x04` also writes `0x08` | `apb_rand_test`, `SCB_MISMATCH` (5/5) | Detected, but only by random order. See L3 |
| `BUG_PSLVERR_SETUP` | `PSLVERR` already high in SETUP | None | Not detected. Legal per spec. See L2 |
| `BUG_PARTIAL_DECODE` | Range check ignores `PADDR[31:9]`; `0x200` aliases to `0x00` | `apb_addr_walk_test`, `SCB_ERR_MISMATCH` and `SCB_MISMATCH` (5/5) | Detected. Was not detected before the walk test (L9) |

Bugs found in the testbench itself during bring-up are listed in `APB_Fix_Log.md` (for example D3: first transfer after reset had no SETUP, caught by `a_R2`).

## 8. Design decisions

1. **`tb_top` is the only driver of `PRESETn`.** The driver and monitor only wait on it. Tests request a mid-run reset through the global `uvm_event` `apb_reset_req`, so no component writes the reset signal directly.
2. **The monitor reports reset; the scoreboard does not watch the interface.** The scoreboard stays a pure transaction-level component. It receives reset on a second analysis port (`uvm_analysis_imp_decl(_rst)`).
3. **Reset handling in driver and monitor uses `fork` / `join_any` / `disable fork`** with a `negedge PRESETn` watchdog. The driver calls `item_done()` for an aborted item, so the sequence is never left blocked.
4. **One extra clock after reset release** before the driver starts (D3). Without it the first transfer could skip SETUP.
5. **Expected read data for an unwritten register is 0**, the reset value. The model only stores written registers.
6. **Error transfers do not update the model.** Their data effect is checked by reading back the register that a wrong decode would reach (`~wdata` on the error write, original data expected).
7. **Address constraints are `soft`.** Default stimulus stays legal; directed error tests override the address with inline constraints.
8. **Assertions are a separate module bound to DUT ports**, so the same file runs in the UVM bench and in the stand-alone proof testbench.
9. **`cp_wr_rd_same` is computed in `write()`.** A transition bin can only follow one expression, so the subscriber keeps the previous transfer and passes a single flag to `sample()`.
10. **The reset test decides expected values from event state, not timing.** Before each write, `fill2` records `rst_ev.is_on()`. A write issued after the reset request is driven after release and keeps its value; earlier writes are cleared or cut.

## 9. Known limitations

| ID | Limitation | Impact | Plan |
|---|---|---|---|
| L1 | DUT v1 has no wait states (`PREADY = 1`) | `a_R4` never activates; `a_R10` is always met at once; condition `PREADY = 0` not covered | DUT v2 with wait states (T028) |
| L2 | `PSLVERR` outside ACCESS is not checked | `BUG_PSLVERR_SETUP` passes. The spec only requires `PSLVERR` to be valid in the last ACCESS cycle | Decide the DUT rule in the v2 spec (T026), then add an assertion if required |
| L3 | No directed alias test | The ascending sweep overwrites an aliased value before it is read, so `BUG_REG_ALIAS` is found only by random order | Write one register, read all others (T036) |
| L4 | `PRESETn` going X after start is not detected (D-2) | Driver would wait forever without an error | Add a check in driver or monitor |
| L5 | Reset is injected at one point only (ACCESS of `0x0C`) | Reset during SETUP and during IDLE not exercised | Add reset points to `apb_reset_test` |
| L6 | The agent is a compliant master | DUT response to protocol violations (for example SETUP without ACCESS) is not tested | Out of scope for v1 |
| L7 | When reset falls, the driver releases `PSEL`/`PENABLE` at the next clock edge (clocking block) | Bus is not IDLE for up to one cycle during reset. Harmless: the DUT is in reset and assertions are disabled | Accepted |
| L8 | No dedicated power-on read test | Reset value is checked by reads of unwritten registers and by `apb_reset_test`, not by a read-only test right after power-on | Low priority |
| L9 | **Closed 2026-12-08.** Out-of-range addresses only used bits 5 and 8 | `PADDR[7:6]` and `PADDR[31:9]` never toggled; a partial address decode passed every test | `apb_addr_walk_test` added. Toggle 222/224; `BUG_PARTIAL_DECODE` detected |

## 10. How to run

From `02_apb/tb/`:

| Command | What it does |
|---|---|
| `make regress` | All tests x 5 seeds, merged coverage, `out/regress/summary.txt`, HTML report |
| `make bugs` | Bug injection matrix, `out/bugs/bug_report.txt` |
| `make sva_proof` | Each assertion against its own violation, `doc/lab/sva_proof.log` |
| `make result TESTNAME=<test> [SEED=n] [BUG=<switch>]` | One run with verdict |
| `make gui TESTNAME=<test> [WAVE=<file.do>]` | One run in the GUI with a saved wave layout |
