# Bonus: uvm_report_catcher, Demote a UVM_ERROR to a Warning

Read the post: https://theartofverification.com/uvm-report-catcher-error-demoter/

Two files:

- `tav_catch_simple.sv`: start here. One catcher that demotes one known `TAV_ADDR` error to a warning.
- `tav_catch_uvm.sv`: a demoter, a drop catcher, a counter scoped to one agent and an observer, with 7 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `TAV_ADDR` reports after the demoter: count / first severity | `2 / UVM_WARNING` |
| 2 | demoted text starts with `[demoted]` | `tagged` |
| 3 | a `TAV_ADDR` warning is left alone | `UVM_WARNING untagged` |
| 4 | `TAV_NOISY`: caught by `tav_drop` / reached the log | `3 / 0` |
| 5 | `TAV_HELLO`: seen by the `agt_b`-only counter / reached the log | `2 / 4` |
| 6 | `UVM_ERROR` / `UVM_WARNING` count | `0 / 2` |
| 7 | after `uvm_report_cb::delete`: `tav_drop` count / `TAV_NOISY` in log | `3 / 1` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 7 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the demoter returns `CAUGHT` instead of `THROW` | checks 1, 2, 6 fail; the demoted line never prints, only the catcher summary shows `caught UVM_ERROR reports : 1` |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 2 Dec 2026.
