# Bonus: Inheritance in SystemVerilog, extends, super and virtual

Read the post: https://theartofverification.com/systemverilog-inheritance/

One file holds a base transaction (`tav_base_item`), a child that extends it (`tav_err_item`) and a UVM test with 9 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | constructor order with `super.new()` | `base.new err.new` |
| 2 | `b.kind()`, not virtual, through a parent handle | `base` |
| 3 | `b.vkind()`, virtual, through a parent handle | `err` |
| 4 | `len` after `b.randomize()` (child replaced `c_len`) | `8` |
| 5 | `err` after `b.randomize()` (child added `c_err`) | `1` |
| 6 | `b.describe()`, virtual override calling `super` | `len=8 err=1` |
| 7 | shadowed `tav_id` through parent / child handle | `1/2` |
| 8 | `$cast(e2, b)` when `b` holds a child | `1` |
| 9 | `$cast(e3, b2)` when `b2` holds a base object | `0` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_inherit_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 9 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the child's `describe()` forgets `super.describe()` | 1 FAIL: got "err=1", expected "len=8 err=1" |

## Note on other simulators

Run without UVM in Verilator 5.020, checks 4 and 5 came back `len=196 err=0`: the child's constraints were not applied there.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
