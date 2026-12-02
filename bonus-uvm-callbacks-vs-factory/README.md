# Bonus: UVM Callbacks vs Factory, When to Use Each

Read the post: https://theartofverification.com/uvm-callbacks-vs-factory/

Two files, both making the same change (flip address bit 0) two ways:

- `tav_cbf_simple.sv`: start here. Three drivers: one plain, one with a callback, one swapped by the factory.
- `tav_cbf_uvm.sv`: three drivers, a callback hook, a factory child driver and 7 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | callback on `drv_a` only: `drv_a` sent | `11 13 15` |
| 2 | `drv_a` class after the callback | `tav_drv` |
| 3 | `drv_c` class after the factory override | `tav_err_drv` |
| 4 | factory override: `drv_c` sent | `31 33 35` |
| 5 | callback on at 15 ns, off at 25 ns: `drv_b` sent | `20 23 24` |
| 6 | type-wide counter (3 drivers, child included) | `9` |
| 7 | override set at 35 ns: `drv_a` item / item created after | `tav_item / tav_item_err` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 7 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | the factory override is set in `connect_phase`, after `drv_c` was built | checks 3 and 4 fail: `drv_c` stays `tav_drv` and sends `30 32 34`, with no warning |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 2 Dec 2026.
