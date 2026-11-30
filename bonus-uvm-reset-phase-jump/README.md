# Bonus: Reset Testing in UVM, phase.jump() With a Working Example

Read the post: https://theartofverification.com/uvm-reset-phase-jump/

One file holds a small accumulator (`tav_acc`: every cycle `valid` is high, `acc <= acc + data`, with a synchronous active-low reset), a reset-aware UVM agent, a reset driver in `reset_phase`, a scoreboard and a test that resets in the middle of traffic with `phase.jump()`.

| Time | What happens |
|---|---|
| 0 to 35 ns | `reset_phase` pass 1 holds `rst_n` low for 3 clocks |
| 35 to 205 ns | `main_phase` pass 1: 8 steps pass (acc 1 to 36) |
| 205 ns | the test calls `stop_sequences()`, then `phase.jump(uvm_pre_reset_phase::get())` |
| 215 ns | the driver sees `rst_n` fall and flushes the sequencer. Step 9 is still legal (acc 45) |
| 225 ns | the DUT and the monitor see reset. The scoreboard clears its model |
| 245 to 585 ns | `main_phase` pass 2: all 16 steps pass, ending at acc 136 |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_reset_jump_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with no option, then with `+BUG=1`.

| Option | Planted bench mistake | Result |
|---|---|---|
| (none) | the clean bench | 25 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the scoreboard ignores reset and keeps its old total | 1 FAIL: exp acc=46, got acc=1 |

## Try it yourself

| Change | What you should see |
|---|---|
| Remove `stop_sequences()` before the jump in the test | a `[SEQREQZMB]` UVM_ERROR at 205 ns |
| Clear the scoreboard model in `pre_reset_phase` instead | a false FAIL on step 9 (exp 9, got 45) |

Both are what the first version of this bench did on VCS. The post explains why.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
