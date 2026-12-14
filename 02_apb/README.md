# APB3 Register Slave: UVM Verification

Verification of an AMBA APB3 completer with eight 32-bit registers, using a UVM 1.1d testbench in SystemVerilog on
Questa 2021.2. The environment has a reference-model scoreboard, functional coverage and twelve protocol assertions
bound to the DUT ports. It was validated by injecting RTL bugs and by forcing each assertion to fail on its own
violation.

Verification plan: [doc/APB_Verification_Plan.md](doc/APB_Verification_Plan.md)
Bugs, root causes and evidence: [doc/APB_Fix_Log.md](doc/APB_Fix_Log.md)

## Results

| | |
|---|---|
| Regression | 7 tests × 5 seeds = 35 runs, 35 pass |
| Functional coverage | 100% (45 of 45 covergroup bins), 3 of 3 cover properties hit |
| Assertions | 12 rules, 0 failures; 11 active, R4 vacuous because the DUT has no wait states |
| Assertion proof | Each of the 12 rules fails on its own violation in a stand-alone testbench |
| Code coverage | Statements, branches, expressions 100%; conditions 80%; toggles 222 of 224 |
| Total coverage | 96.34% |
| Bug injection | 4 of 5 injected bugs detected; the fifth is legal under the protocol (see below) |

![Regression](doc/evidence/L9_partial_decode/regress_35pass.png)

## Design under test

`rtl/apb_slave_reg.sv`, APB3 completer

- 8 read/write registers at `0x00` to `0x1C`, reset value 0
- `PREADY` tied to 1 (no wait states)
- Unaligned or out-of-range address: `PSLVERR = 1`, the write is ignored, a read returns 0
- Asynchronous active-low reset clears all registers

## Testbench

```
tb_top
 ├── apb_slave_reg (DUT) ── apb_sva (bind)
 ├── apb_if (drv_cb, mon_cb)
 └── apb_*_test
      └── apb_env
           ├── apb_agent: sequencer, driver, monitor
           ├── apb_scoreboard: register model, PSLVERR and PRDATA checks
           └── apb_coverage: covergroup apb_cg
```

| File | Content |
|---|---|
| `rtl/apb_if.sv` | Interface with driver and monitor clocking blocks (1 ns skew) |
| `tb/apb_seq_item.sv` | Transfer with soft address constraints and a random idle gap |
| `tb/apb_sequence.sv` | Write/read, sweep, random, error, boundary, reset and address-walk sequences |
| `tb/apb_driver.sv`, `tb/apb_monitor.sv`, `tb/apb_agent.sv` | Agent. Driver and monitor abort cleanly on a reset during a transfer |
| `tb/apb_scoreboard.sv` | Register model; clears on reset through a second analysis port |
| `tb/apb_coverage.sv` | 7 coverpoints, 2 crosses: address class, direction, error, data boundaries, idle gap, direction changes |
| `tb/apb_sva.sv` | 12 protocol assertions (R1 to R12), 3 cover properties |
| `tb/apb_sva_proof_tb.sv` | Stand-alone bench that violates one rule at a time |
| `tb/apb_test_chamber.sv` | Base test and 7 tests |

## Tests

| Test | Stimulus |
|---|---|
| `apb_sanity_test` | Write then read the same register |
| `apb_sweep_test` | Write all 8 registers, read them back, repeated with new values |
| `apb_rand_test` | 200 constrained-random transfers with random idle gaps |
| `apb_err_test` | Unaligned (`0x02`, `0x05`) and out-of-range (`0x20`, `0x100`) accesses, then read-back of the register a wrong decode would hit |
| `apb_boundary_test` | Data `0x00000000` and `0xFFFFFFFF` |
| `apb_reset_test` | Reset asserted in the ACCESS phase of a write; checks which registers survive |
| `apb_addr_walk_test` | Out-of-range address `1 << k` for k = 5 to 31, with read-back of register `0x00` |

## Findings

**Testbench bug caught by an assertion (D3).** The first transfer after reset had no SETUP phase: the driver started
in the same time step as the reset release. `a_R2` failed at 55 ns in each of the three tests that existed at the time, while the scoreboard stayed clean.

![First transfer without SETUP](doc/evidence/D3_first_transfer_no_setup/before_wave_55ns.png)

**Reset in the middle of a transfer (T024).** `PRESETn` falls during the ACCESS phase of a write to `0x0C`. Registers
written before the reset read 0, the cut write is lost, and writes issued after the release keep their value. With
the scoreboard's model clear disabled, the same test reports 4 mismatches.

![Reset during ACCESS](doc/evidence/T024_reset_mid_transfer/wave_reset_mid_access.png)

**Coverage hole found by toggle analysis (L9).** With 100% functional coverage, toggle coverage was 172 of 224:
`PADDR[7:6]` and `PADDR[31:9]` never toggled. The functional bin `out_of_range` covers `[0x20:$]` and is hit by
`0x20` alone. A decoder that ignores the upper address bits passed every test. The walking-one test closed the hole.

## Bug injection

Bugs are built into the RTL behind `` `ifdef `` switches, off by default. `make bugs` compiles each bug alone and runs
every test with every seed.

| Bug | Detected by |
|---|---|
| `BUG_NO_ERR_UNALIGNED`: no `PSLVERR` on an unaligned address | `apb_err_test`, scoreboard `PSLVERR` check |
| `BUG_WRITE_ON_ERR`: an error write still updates a register | `apb_err_test`, scoreboard on read-back |
| `BUG_REG_ALIAS`: a write to `0x04` also writes `0x08` | `apb_rand_test` only (random order) |
| `BUG_PARTIAL_DECODE`: range check ignores `PADDR[31:9]` | `apb_addr_walk_test` only |
| `BUG_PSLVERR_SETUP`: `PSLVERR` already high in SETUP | Not detected. Legal: the protocol only requires `PSLVERR` to be valid in the last ACCESS cycle |

Reports: [B10](doc/evidence/B10_bug_injection/bug_report.txt) (first four switches, 5 tests),
[L9](doc/evidence/L9_partial_decode/after_bug_report.txt) (`BUG_PARTIAL_DECODE`, 7 tests).

## Known limitations

- No wait states in this DUT, so R4 never activates and R10 is always met at once
- `BUG_REG_ALIAS` is found only by random order; there is no directed alias test
- Reset is injected at one point (ACCESS of `0x0C`) only
- The agent is a compliant master; responses to protocol violations are not tested

The full list is in section 9 of the verification plan. A second DUT version with `PSTRB`, `PPROT`, wait states and
several register types (APB4) is in progress.

## Running

Requires Questa (tested with 2021.2) and its bundled UVM 1.1d.

```bash
cd tb
make sim       TESTNAME=apb_rand_test SEED=3                # one test, batch
make result    TESTNAME=apb_err_test SEED=1                 # one run, results in out/runs/<test>_s<seed>/
make gui       TESTNAME=apb_reset_test WAVE=../doc/waves/t024_reset.do
make regress                                                # all tests x 5 seeds, merged coverage
make bugs                                                   # bug campaign
make sva_proof                                              # each assertion against its own violation
make result    TESTNAME=apb_err_test BUG=BUG_WRITE_ON_ERR   # one run with a bug switch
```

| Output | Location |
|---|---|
| Regression table and coverage summary | `tb/out/regress/summary.txt` |
| HTML coverage report | `tb/covhtmlreport/index.html` |
| Bug campaign table | `tb/out/bugs/bug_report.txt` |
| Assertion proof table | `doc/lab/sva_proof.log` |

## Author

Vũ Minh Quân
