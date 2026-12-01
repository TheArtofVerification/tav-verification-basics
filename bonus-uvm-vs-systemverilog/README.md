# Bonus: UVM vs SystemVerilog, the Real Advantages Shown in Code

Read the post: https://theartofverification.com/uvm-vs-systemverilog-advantages/

Two files, both testing the same tiny memory (one-clock read latency):

- `tav_uvmsv_simple.sv`: start here. Plain SystemVerilog: two writes, two reads, a PASS or FAIL line per read.
- `tav_uvmsv_uvm.sv`: the same test in UVM (sequence, driver, monitor, active and passive agents, scoreboard, env, test) with 7 self-checks, one per advantage.

| Check | Advantage | What it tests | Result on VCS |
|---|---|---|---|
| 1 | Phases | phase order seen by the test | `build connect eoe run` |
| 2 | config_db | sequence length set by the test | `4` |
| 3 | Sequences and scoreboard | items / reads / mismatches | `4 / 2 / 0` |
| 4 | Reuse | passive agent: driver / monitor | `none / built` |
| 5 | Factory | scoreboard type after the override | `tav_sb_verbose` |
| 6 | Reporting | `TAV_MON` shown (2 monitors) / `UVM_HIGH` debug shown | `8 / 0` |
| 7 | Virtual interface | driver got its interface from config_db | `yes` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 7 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the monitor samples read data one clock early | check 3 fails: `4 / 2 / 2` (reads at 55 and 75 ns with stale data) |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 1 Dec 2026.
