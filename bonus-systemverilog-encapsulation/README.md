# Bonus: Encapsulation in SystemVerilog, local, protected and public

Read the post: https://theartofverification.com/systemverilog-encapsulation/

Two files:

- `tav_encap_simple.sv`: start here. A bank account with a `local` balance and three public methods.
- `tav_encap_uvm.sv`: the full UVM bench with 8 self-checks.

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | balance after `deposit(100)` | `100` |
| 2 | `withdraw(150)` result / balance | `0 / 100` |
| 3 | `withdraw(30)` result / balance | `1 / 70` |
| 4 | balance after `deposit(-50)` | `70` |
| 5 | child reads the `protected` owner | `savings:meera` |
| 6 | child adds 10% interest through public methods | `220` |
| 7 | `const` ids / `local static` counter | `1 / 2 / 2` |
| 8 | UVM config `set_max_len(100)` result / value | `0 / 16` (one UVM_WARNING) |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste a file into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. For the full bench, run once with empty options, then with `+define+TAV_BUG` in **Compile Options**.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 8 pass, 0 fail, 0 UVM_ERROR |
| `+define+TAV_BUG` (compile) | the test writes the `local` balance directly | VCS compile error `Error-[SV-ICVA-L] Illegal class variable access` |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
