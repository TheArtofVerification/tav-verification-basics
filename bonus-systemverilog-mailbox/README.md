# Bonus: SystemVerilog Mailbox, put, get, bounded and parameterized

Read the post: https://theartofverification.com/systemverilog-mailbox/

One file holds a generator (`tav_gen`) and a driver (`tav_drv`) that share one `mailbox #(tav_item)`, and a UVM test with 8 self-checks on every mailbox method and its blocking timing.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | `get()` order after 3 puts | `11 22 33` |
| 2 | `num()` after 3 puts | `3` |
| 3 | `peek()` value / `num()` after peek | `7/1` |
| 4 | `try_get()` on empty | `0 at 0` |
| 5 | `try_put()` on a full bound-2 mailbox | `0, num=2` |
| 6 | when blocked `put()` 3 and 4 finished | `10 and 20` ns |
| 7 | `get()` value / wait for a put 15 ns later | `42 / 15` ns |
| 8 | `tav_id` order at the driver | `1 2 3 4 5` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_mbox_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the generator creates one item and reuses it for all 5 puts | 1 FAIL: got 5 5 5 5 5, expected 1 2 3 4 5 |

## Worth noticing

In the `+BUG=1` run the generator prints `tav_id=1` to `5`, yet the driver gets `tav_id=5` five times. A mailbox stores handles, not copies.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
