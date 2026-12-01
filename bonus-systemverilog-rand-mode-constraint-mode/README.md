# Bonus: rand_mode vs constraint_mode in SystemVerilog

Read the post: https://theartofverification.com/systemverilog-rand-mode-constraint-mode/

Two files:

- `tav_rmode_simple.sv`: start here. Freeze `addr` with `rand_mode(0)`, then switch off `c_len` with `constraint_mode(0)`.
- `tav_rmode_uvm.sv`: the full UVM bench with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `addr` after 3 `randomize()` with `addr.rand_mode(0)` | `a5 a5 a5` |
| 2 | `addr.rand_mode()` / `len.rand_mode()` | `0 / 1` |
| 3 | `len == 12` with `c_len` on / off | `0 / 1, len=12` |
| 4 | `c_len.constraint_mode()` / `c_addr.constraint_mode()` | `0 / 1` |
| 5 | frozen `addr='h05` with `c_addr` (addr >= 'h10) | `randomize()` returns 0 |
| 6 | `p.rand_mode(0)` on the object | `1 / 20 / 3` |
| 7 | `randomize(len)`: result / addr / len legal | `1 / 77 / 1` |
| 8 | UVM item, `c_legal_len` off, `tav_len == 0` | `1 / len=0` |

Checks 3 and 5 make `randomize()` fail on purpose, so VCS prints `Solver failed` and `Error-[CNST-CIF]` there. These are simulator messages, so the UVM summary still shows `UVM_ERROR : 0`.

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | `len.rand_mode(0)` used instead of `c_len.constraint_mode(0)` | 1 FAIL: `got 0 / 0, len=0`; the solver shows `len = 4'h0; // rand_mode = OFF` |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 1 Dec 2026.
