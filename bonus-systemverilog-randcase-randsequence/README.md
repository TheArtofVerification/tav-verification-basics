# Bonus: randcase vs randsequence in SystemVerilog

Read the post: https://theartofverification.com/systemverilog-randcase-randsequence/

Two files:

- `tav_rcase_simple.sv`: start here. One weighted `randcase` run 1000 times, and one `randsequence` that runs three steps in order.
- `tav_rcase_uvm.sv`: the full UVM bench with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | weights 7 : 3 over 10000 picks | 7065 / 2935 (in range) |
| 2 | error-injection branch, weight 1 vs 9, over 1000 | 900 / 100 |
| 3 | a weight of 0 | never picked |
| 4 | all weights 0 | no branch runs, VCS `Warning-[RDCE-ZTWW]` |
| 5 | `randsequence` in order | `one two three` |
| 6 | `pick_a := 1 \| pick_b := 0`, 100 times | `a=100 b=0` |
| 7 | `if (tav_is_wr) wr else rd` | `WR` |
| 8 | `wr`, then `repeat (2)` of `case (tav_op)` | `WR RD RD` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the error-injection weight stays 0 | 1 FAIL: `good=1000 err=0` |

## Note on other simulators

Verilator 5.020 does not support `randsequence`.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
