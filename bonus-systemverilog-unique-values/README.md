# Bonus: Unique Values in SystemVerilog Without randomize()

Read the post: https://theartofverification.com/systemverilog-unique-values-without-randomize/

Two files:

- `tav_uniq_simple.sv`: start here. Fill 0..9, `shuffle()`, then `sort()` a check.
- `tav_uniq_uvm.sv`: the full UVM bench with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | shuffled array, sorted copy vs 0..9 | `same` |
| 2 | different values after shuffle | `10` |
| 3 | size after shuffle | `10` |
| 4 | `'h100 + i*4`: different / aligned | `8 / 1` |
| 5 | fill with `i/2` | `5` different of 10 |
| 6 | pick until unused, `$urandom_range(0, 9)` | `10` |
| 7 | shuffled pool, take 3: different / left | `3 / 7` |
| 8 | `unique` constraint, 0..99 | `10` |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | pick until unused never marks used values | 1 FAIL: 6 different values of 10 |

## Three traps when checking arrays (found on VCS)

1. `%p` output ends with a space after `}`, so do not compare it with hand-typed text.
2. `arr == '{0, 1, 2}` is illegal: assign the pattern to an array first.
3. `$sformatf("%0d", a == b)` printed `-1` for true: use `? "same" : "different"`.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 1 Dec 2026.
