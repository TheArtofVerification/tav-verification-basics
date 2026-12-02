# Bonus: SVA Examples Part 2, $stable, $past, disable iff and Repetition

Read the post: https://theartofverification.com/sva-stable-past-repetition-examples/

Two files:

- `tav_sva2_simple.sv`: start here. One handshake rule, `(valid && !ready) |=> $stable(data)`, failing once when data changes while waiting.
- `tav_sva2_uvm.sv`: a small controller, one assertion and one cover per operator, a reset in the middle of transaction 2, and 7 self-checks.

| Check | Assertion | Clean failures |
|---|---|---|
| 1 | `(valid && !ready) \|=> $stable(data)` | `0` |
| 2 | `ready \|-> $past(go, 3)` | `0` |
| 3 | `disable iff (rst) go \|-> ##4 done` | `0` |
| 4 | `go \|=> busy[*3] ##1 done` | `0` |
| 5 | `go \|=> beat[->2] ##1 last` | `0` |
| 6 | `go \|=> beat[=2] ##1 last` | `0` |
| 7 | transactions started / completed | `3 / 2` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run with no option, then each `+BUG=N`.

| Option | Design bug | Fails | VCS line |
|---|---|---|---|
| (none) | none | nothing: 7 pass | |
| `+BUG=1` | data changes while waiting | check 1 | `a_hold: started at 45ns failed at 55ns` |
| `+BUG=2` | ready one step early | check 2 | `a_past: started at 55ns failed at 55ns` |
| `+BUG=3` | disable iff not connected | check 3 | `a_done: started at 135ns failed at 175ns` |
| `+BUG=4` | busy 2 steps, not 3 | check 4 | `a_busy: started at 35ns failed at 65ns` |
| `+BUG=5` | last 2 steps late | check 5 only | `a_goto: started at 35ns failed at 85ns` |
| `+BUG=6` | a third beat | checks 5, 6 | `a_nonc: started at 35ns failed at 85ns` |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 2 Dec 2026.
