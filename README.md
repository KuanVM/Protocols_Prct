# SystemVerilog / UVM Verification Projects

Functional verification of digital blocks and bus interfaces with SystemVerilog and UVM 1.1d on Questa.
Each module has its own UVM environment, verification plan, regression scripts and a report with waveforms and
coverage results. All modules share the structure described in [ARCHITECTURE.md](ARCHITECTURE.md).

## Modules

| Module | Design | Highlights | Status |
|---|---|---|---|
| [00_uvm_fifo](00_uvm_fifo/) | Synchronous FIFO, 8 bit × 32 | 20/20 regression runs, 100% functional coverage, 10 assertions, 5/5 injected bugs detected | Done ([report](00_uvm_fifo/doc/report/FIFO_Verification_Report.pdf)) |
| [02_apb](02_apb/) | APB3 register slave, 8 × 32 bit | 35/35 regression runs, 100% functional coverage, 12 assertions each proven to fail, 4/5 injected bugs detected (the fifth is legal under the protocol) | v1 done; APB4 version in progress |
| AXI4-Lite, AXI4, AHB-Lite | Bus slaves | | Planned |

## Synchronous FIFO

![Fill to full waveform](00_uvm_fifo/doc/results/img/W1_fill_to_full.png)

- Layered UVM environment: agent with clocking-block driver and monitor, queue-model scoreboard, coverage subscriber
- Assertions bound to the RTL check flags, pointers and the occupancy counter every cycle
- Regression over 4 tests and 5 seeds with merged code and functional coverage
- Bug injection: 5 RTL bugs behind `` `ifdef `` switches, each run against every test and seed
- Weaknesses found in the testbench during the bug campaign are listed as open items

Details: [00_uvm_fifo/README.md](00_uvm_fifo/README.md)

## APB3 register slave

![Reset during ACCESS](02_apb/doc/evidence/T024_reset_mid_transfer/wave_reset_mid_access.png)

- Agent that handles a reset in the middle of a transfer; the scoreboard clears its model through a second analysis port
- 12 protocol assertions bound to the DUT, each shown to fail on its own violation in a stand-alone bench
- Regression over 7 tests and 5 seeds with merged code and functional coverage
- Toggle analysis exposed an address-decode hole that 100% functional coverage missed; closed with a walking-one test

Details: [02_apb/README.md](02_apb/README.md)

## Quick start

```bash
cd 00_uvm_fifo/tb
make regress        # 4 tests x 5 seeds, prints PASS/FAIL table and coverage
make bugs           # injects each RTL bug and reports which checks caught it
```

The APB testbench uses the same targets from `02_apb/tb`, plus `make sva_proof`.

## Repository layout

```
.
├── README.md
├── ARCHITECTURE.md        common testbench structure and pass criteria
├── 00_uvm_fifo/
│   ├── rtl/               design under test
│   ├── tb/                UVM testbench, assertions, Makefile
│   ├── scripts/           regression, bug injection, GUI and report scripts
│   └── doc/               verification plan, report, result images
└── 02_apb/                same layout; doc/ holds the plan, fix log and evidence
```

## Tools

Questa Sim-64 2021.2, UVM 1.1d, SystemVerilog IEEE 1800-2017. Report generation uses Python 3 and WeasyPrint.

## Author

Vũ Minh Quân
