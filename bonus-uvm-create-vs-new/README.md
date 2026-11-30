# Bonus: create() vs new() in UVM

Read the post: https://theartofverification.com/uvm-create-vs-new/

One file holds a transaction and its child (`tav_item`, `tav_err_item`), a component and its child (`tav_drv`, `tav_err_drv`), an env that builds `d0` and `d1` with `create()` and `d2` with `new()`, and a test with 8 self-checks. The test sets a type override `tav_item` -> `tav_err_item` and an instance override on `env.d1` only.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `new("a")` type | `tav_item` |
| 2 | `new("a")` constructors run | `item.new` |
| 3 | `type_id::create("b")` type | `tav_err_item` |
| 4 | `type_id::create("b")` constructors run | `item.new err.new` |
| 5 | `create_object_by_name("tav_item")` type | `tav_err_item` |
| 6 | `env.d0` (create, no override at this path) | `tav_drv` |
| 7 | `env.d1` (create, instance override) | `tav_err_drv` |
| 8 | `env.d2` (new, never overridden) | `tav_drv` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_create_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the env builds `d1` with `new()` instead of `create()` | 1 FAIL: got tav_drv, expected tav_err_drv |

## Worth noticing

In the `+BUG=1` run, the factory print still lists the instance override for `uvm_test_top.env.d1`. The override was registered, but `new()` never asked the factory. The factory print shows what you asked for, not what was built.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
