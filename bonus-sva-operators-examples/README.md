# Bonus: SystemVerilog Assertion Examples with Timing Diagrams

Read the post: https://theartofverification.com/systemverilog-assertion-operators-examples/

Two files:

- `tav_ops_simple.sv`: start here. One waveform checked with `req |-> gnt` and `req |=> gnt`; each fails at a different edge.
- `tav_ops_uvm.sv`: a small design, one assertion and one cover per operator (`##2`, `##[1:3]`, `|->`, `|=>`, `$rose`, `$fell`) and 7 self-checks.

| Check | Assertion | Clean result (failures / cover hits) |
|---|---|---|
| 1 | `req \|-> ##2 ack` | `0 / 3` |
| 2 | `req \|-> ##[1:3] ack` | `0 / 3` |
| 3 | `ack \|-> busy` | `0 / 3` |
| 4 | `ack \|=> !busy` | `0 / 3` |
| 5 | `req \|=> $rose(busy)` | `0 / 3` |
| 6 | `ack \|=> $fell(busy)` | `0 / 3` |
| 7 | a_fixed attempts: real / vacuous | `3 / 23` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run with no option, then each `+BUG=N`.

| Option | Design bug | Fails | VCS line |
|---|---|---|---|
| (none) | none | nothing: 7 pass | |
| `+BUG=1` | ack 1 cycle late | check 1 (`##2`) | `a_fixed: started at 35ns failed at 55ns` |
| `+BUG=2` | ack 3 cycles late | checks 1, 2 | `a_range: started at 35ns failed at 65ns` |
| `+BUG=3` | busy falls 1 cycle late | checks 4, 6 | `a_next: started at 55ns failed at 65ns` |
| `+BUG=4` | busy falls with ack | checks 3, 6 | `a_overlap: started at 55ns failed at 55ns` |
| `+BUG=5` | busy high out of reset | check 5 (first request) | `a_rose: started at 35ns failed at 45ns` |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 2 Dec 2026.
