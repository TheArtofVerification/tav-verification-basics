# Bonus: Polymorphism in SystemVerilog, One Handle, Many Classes

Read the post: https://theartofverification.com/systemverilog-polymorphism/

One file holds a 3-level class tree behind one base handle type (`tav_txn`, `tav_rd`, `tav_wr`, `tav_err_wr`), an interface class, a parameterized class, a UVM driver swapped by a factory override, and a test with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `q[i].kind()`, virtual, over a queue of 3 classes | `rd wr err` |
| 2 | `q[i].name()`, not virtual | `txn txn txn` |
| 3 | `tav_wr` handle holding a `tav_err_wr`, `kind()` | `err` |
| 4 | total `cost()` in one loop | `15` |
| 5 | objects that `$cast` to `tav_wr` | `2` |
| 6 | `tav_util#(int)::tav_max(3, 9)` / `tav_util#(string)::tav_max("ab", "cd")` | `9 / cd` |
| 7 | `tav_printable` interface handle holding a `tav_rd` | `RD` |
| 8 | env's `tav_drv` handle after a factory override | `tav_err_drv / error drive` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_poly_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with empty options, then with `+define+TAV_BUG` in **Compile Options**.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+define+TAV_BUG` (compile) | `tav_txn::kind()` declared without `virtual` | 1 FAIL: got txn txn txn, expected rd wr err |

## Worth noticing

In the bug run, check 3 still passes. The children declare `kind()` virtual, so calls through a `tav_wr` handle still dispatch. Only calls through the base handle lost it.

## Note on other simulators

Verilator 5.020 matched checks 1 to 6 in both modes, but could not compile check 7 (interface class assignment).

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
