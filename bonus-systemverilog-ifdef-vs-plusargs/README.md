# Bonus: `ifdef vs $plusargs in SystemVerilog, Compile Time vs Run Time

Read the post: https://theartofverification.com/systemverilog-ifdef-vs-plusargs/

Two files:

- `tav_plus_simple.sv`: start here. One `TAV_DEBUG` switch done with `` `ifdef `` and with `$test$plusargs`. Run it with no options, then with `+define+TAV_DEBUG` (compile) and `+TAV_DEBUG` (run).
- `tav_plus_uvm.sv`: the full UVM bench with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `` `ifdef TAV_FAST `` | `fast` |
| 2 | `$bits` of a bus sized by `` `TAV_WIDTH `` | `16` |
| 3 | `$test$plusargs("TAV_VERBOSE")` | `1` |
| 4 | absent `TAV_QUIET` / missing `TAV_ADDR` / its default | `0 / 0 / 1000` |
| 5 | `+TAV_LEN=12` with `%d` | `1 / 12` |
| 6 | `+TAV_MODE=burst` with `%s` | `1 / burst` |
| 7 | prefix trap: `"TAV_LE"` and `"TAV"` | `1 / 1` |
| 8 | `uvm_cmdline_processor` reads `+TAV_MODE=` | `burst` |

## Run the full bench

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_plus_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Compile Options: `+define+TAV_FAST +define+TAV_WIDTH=16`
5. Run Options: `+TAV_VERBOSE +TAV_LEN=12 +TAV_MODE=burst`

| Option | Planted mistake | Result |
|---|---|---|
| (as above) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| add `+BUG=1` | `TAV_LEN` read with `%h` instead of `%d` | 1 FAIL: got 1 / 18 |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 1 Dec 2026.
