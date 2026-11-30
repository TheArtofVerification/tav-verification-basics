# Bonus: The this Keyword in SystemVerilog

Read the post: https://theartofverification.com/systemverilog-this-keyword/

One file holds a class whose constructor argument shares a member's name (`tav_pkt`), a child of it (`tav_err_pkt`), a tiny scoreboard, a UVM env and a test with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `this.tav_len = tav_len` in the constructor | `4` |
| 2 | `tav_id = id` (no clash) | `7` |
| 3 | scoreboard holds the object passed as `this` | `1` (same handle) |
| 4 | `p.tav_self() == p` (`return this`) | `1` |
| 5 | base method calls `this.vkind()` on a child object | `err` |
| 6 | child's `this.describe()` / `super.describe()` | `child/base` |
| 7 | `create("drv", this)` parent / full name | `uvm_test_top.env / uvm_test_top.env.drv` |
| 8 | `randomize() with { tav_len == local::tav_len; }` | `5` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_this_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the constructor writes `tav_len = tav_len;` without `this` | 1 FAIL: got 0, expected 4 |

## Note on other simulators

Verilator 5.020 returned 0 for check 1 even in the clean version and does not support `randomize() with` plus `local::`, so use VCS for this one.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
