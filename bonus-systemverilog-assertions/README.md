# Bonus: SystemVerilog Assertions, What They Are and Why They Pay Off

Read the post: https://theartofverification.com/systemverilog-assertions-advantages/

Two files:

- `tav_sva_simple.sv`: start here. One assertion (`rd` and `wr` never together) and one cover (two reads in a row), with five cycles of stimulus.
- `tav_sva_uvm.sv`: a tiny design (`tav_arb`), a checker module attached with `bind`, and a UVM test with 7 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | immediate `assert` on a length: pass / fail | `1 / 1` |
| 2 | `a_req_gnt` (`req \|=> gnt`) failures | `0` |
| 3 | `c_req_gnt` hits | `3` |
| 4 | `c_btb` hits (two requests in a row) | `1` |
| 5 | rd/wr overlaps driven / `a_no_rw` failures (one inside `$assertoff`) | `2 / 1` |
| 6 | `bind`: checker instance path | `tav_top.u_arb.u_sva` |
| 7 | request during reset seen (`disable iff`) | `1` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 7 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the design misses one grant | 2 FAIL: `a_req_gnt` fails at 95 ns, `c_req_gnt` drops to 2 |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 1 Dec 2026.
