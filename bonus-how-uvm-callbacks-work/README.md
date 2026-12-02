# Bonus: How UVM Callbacks Work, Hooks, Order and exit_on

Read the post: https://theartofverification.com/how-uvm-callbacks-work/

Two files:

- `tav_cbw_simple.sv`: start here. The four parts of a callback; a flip callback turns `3a 5c 70` into `3b 5d 71`.
- `tav_cbw_uvm.sv`: two sequencer/driver pairs, two hooks (`pre_send`, `do_drop`), four callbacks and 7 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `drv_b`, no callbacks: sent | `10 20 30 aa` |
| 2 | `pre_send()` order on `drv_a`, item 1 | `shift flip mark` |
| 3 | `drv_a` sent (flip off from 25 ns, `aa` dropped) | `a1 c1 e0` |
| 4 | `flip.callback_mode()` after switching it off | `0` |
| 5 | items dropped: `drv_a` / `drv_b` | `1 / 0` |
| 6 | `do_drop()` calls that reached `tav_mark_cb` (exit_on stops early) | `3` |
| 7 | enabled callbacks on `drv_a` (4 attached) | `3` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 7 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | `tav_shift_cb` added without `UVM_PREPEND`, so it runs last | checks 2 and 3 fail: order `flip mark shift`, `drv_a` sends `22 42 60` |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 2 Dec 2026.
