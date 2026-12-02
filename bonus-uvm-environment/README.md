# Bonus: Build a UVM Environment (4-part series)

One design (`tav_pipe`), one bench that grows part by part. Each part runs on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground).

| Part | Post | Files | Adds |
|---|---|---|---|
| 1 | https://theartofverification.com/build-uvm-environment-part-1/ | `tav_env1_simple.sv`, `tav_env1_uvm.sv`, `expected_output_part1.txt` | design, interface, transaction, driver skeleton |
| 2 | coming next | | driver run_phase, sequencer, sequences |
| 3 | | | monitor, agent, scoreboard, env |
| 4 | | | test, config_db wiring, regression |

## The design

`tav_pipe`: two 16-bit channels, results one clock later. `cf`: 00 pass, 01 swap, 10 add/sub (o1 = d1 + d2, o2 = d1 - d2), 11 zero.

## Part 1 checks

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | driver got its interface from `uvm_config_db` | `yes` |
| 2 | 50 random items: randomize failures / `cf = 11` | `0 / 0` |
| 3 | `delay` outside 0..5 | `0` |
| 4 | `copy` compares equal / after a change | `1 / 0` |
| 5 | items with a non-zero output field | `0` |
| 6 | factory type / `16'hFFFF` in at least 25 of 50 | `tav_pipe_stress_item / yes` (39 of 50) |
| 7 | design through the interface: pass / swap / add-sub | `1234 abcd / abcd 1234 / 1235 1233` |

| Option | Planted bug | Result |
|---|---|---|
| (none) | | 7 pass, 0 fail |
| `+BUG=1` | legal-cf constraint off | check 2: `0 / 11` |
| `+BUG=2` | design does not swap | check 7 fails |
| `+BUG=3` | interface never set for the driver | `UVM_FATAL TAV_NOVIF` at 0 ns |
| `+BUG=4` | `:=` instead of `:/` in the stress dist | check 6: 16'hFFFF in 0 of 50 |

## Run it

Paste a file into testbench.sv on [EDA Playground](https://www.edaplayground.com/), leave design.sv empty, pick Synopsys VCS with UVM 1.2 and set the top module to `tav_top`.
