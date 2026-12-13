# Bonus: Constraint Override in SystemVerilog

Post: https://theartofverification.com/systemverilog-constraint-override/

One UVM test (`tav_cover_test`) with four checks, ten `randomize()` calls each:

1. the base class keeps `len` in 1..16
2. a child constraint with the same name (`c_len`) replaces the parent's
3. a `soft` constraint gives way to an inline `randomize() with`
4. `constraint_mode(0)` turns a constraint off for one object

## Run it

Paste `tav_cover.sv` into testbench.sv on EDA Playground, leave design.sv empty, pick Synopsys VCS and UVM 1.2, and set the top module to `tav_top`.

| Option | Planted bug | Result on VCS |
|---|---|---|
| (none) | | 4 pass, UVM_ERROR 0 |
| `+BUG=1` | child constraint named `c_lenn` (adds instead of replacing) | solver failure 10 of 10, check 2 fails |
| `+BUG=2` | object created from the base class | no solver message; len stays 1..15, check 2 fails |
| `+BUG=3` | child makes `c_kind` hard | solver failure 10 of 10, check 3 fails |
| `+BUG=4` | `constraint_mode(0)` on the wrong object | solver failure 10 of 10, check 4 fails |

Full logs: `expected_output.txt`.
