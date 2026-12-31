# Bonus: CDC Verification, an Async FIFO With Metastability Injection

Read the post: https://theartofverification.com/clock-domain-crossing-cdc-verification/

One file holds a 16-deep async FIFO, a synchronizer with simulation-only metastability injection (MSI), a UVM bench with a driver and monitor in each clock domain, an in-order scoreboard, assertions bound to the design, and coverage. Two bugs can be compiled in.

A clean scoreboard does not prove a clean crossing. Neither bug below upsets the scoreboard.

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_cdc_async_fifo_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. The top module is `tav_tb_top`.
4. Add the switches below. The bugs are **compile** options here, not `+BUG=1` run options.

| Compile Options | What it does |
|---|---|
| `+define+CDC_MSI` | builds the metastability injector in |
| `+define+BUG_UNSYNCED` | `full` uses the raw read pointer |
| `+define+BUG_BINARY` | the read pointer crosses in binary |

| Run Options | What it does |
|---|---|
| `+CDC_NO_MSI` | injection off |
| `+WPER_PS=8000` | write clock period in ps, default 2500 |
| `+RPER_PS=3000` | read clock period in ps, default 8000 |
| `+ntb_random_seed=2` | another seed |

## Results

| Compile Options | Run Options | Scoreboard errors | UVM_ERROR |
|---|---|---|---|
| `+define+CDC_MSI` | (none) | 0 | 0 |
| `+define+CDC_MSI +define+BUG_UNSYNCED` | (none) | 0 | 335 |
| `+define+CDC_MSI +define+BUG_BINARY` | (none) | 0 | 21 |
| `+define+CDC_MSI +define+BUG_BINARY` | `+CDC_NO_MSI` | 0 | 0, the bug is missed |
| `+define+CDC_MSI` | `+WPER_PS=8000 +RPER_PS=3000` | 0 | 0 |

Every log starts with a `TAV_RUN` line that names the design and says whether injection is on. Check it first.

See `expected_output.txt`. All five runs are from Synopsys VCS X-2025.06-SP1 (EDA Playground), 31 Dec 2026, one seed each.
