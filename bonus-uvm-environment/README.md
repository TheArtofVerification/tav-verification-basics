# Bonus: Build a UVM Environment (4-part series)

One design (`tav_pipe`), one bench that grows part by part. Each part runs on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground).

| Part | Post | Files | Adds |
|---|---|---|---|
| 1 | https://theartofverification.com/build-uvm-environment-part-1/ | `tav_env1_simple.sv`, `tav_env1_uvm.sv`, `expected_output_part1.txt` | design, interface, transaction, driver skeleton |
| 2 | https://theartofverification.com/build-uvm-environment-part-2/ | `tav_env2_simple.sv`, `tav_env2_uvm.sv`, `tav_env2_rsp.sv`, `expected_output_part2.txt`, `expected_output_rsp.txt` | driver run_phase, sequencer, sequences |
| 3 | https://theartofverification.com/build-uvm-environment-part-3/ | `tav_env3_simple.sv`, `tav_env3_uvm.sv`, `expected_output_part3.txt` | monitor, agent, scoreboard, env |
| 4 | https://theartofverification.com/build-uvm-environment-part-4/ | `tav_env4_simple.sv`, `tav_env4_uvm.sv`, `expected_output_part4.txt` | package, coverage, base test, three tests, config_db wiring |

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

## Part 2 checks

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | driver port connections | `1` |
| 2 | items driven by the one-item sequence | `1` |
| 3 | random sequence: items / wrong results | `20 / 0` |
| 4 | directed: pass / swap / add-sub | `1234 abcd / abcd 1234 / 1235 1233` |
| 5 | idle cycles before the `delay = 3` item | `3` |
| 6 | `get_next_item` calls / `item_done` calls | `24 / 24` |

| Option | Planted bug | Result |
|---|---|---|
| (none) | | 6 pass, 0 fail (ends at 1385 ns) |
| `+BUG=1` | driver never calls `item_done` | 99 `Get_next_item called twice` errors, `PH_TIMEOUT` at 5000 ns |
| `+BUG=2` | driver port never connected | VCS `Error-[NOA] Null object access` at 0 ns |
| `+BUG=3` | driver reads outputs one clock early | checks 3 and 4 fail (20 of 20 wrong) |
| `+BUG=4` | no objection | run phase ends at 0 ns, 5 checks fail |

## Part 2, put_response version (`tav_env2_rsp.sv`)

| Option | Result on VCS |
|---|---|
| (none) | 7 pass, 0 fail (check 7: driver never wrote into `req`) |
| `+BUG=1` (`set_id_info` forgotten) | `UVM_FATAL [SQRPUT] Driver put a response with null sequence_id` at 65 ns |

## Part 3 checks

| Check | What it tests | Result on VCS |
|---|---|---|
| 1 | items driven / items the monitor saw | `23 / 23` |
| 2 | scoreboard: compared / mismatches | `23 / 0` |
| 3 | last three results the scoreboard kept | `1234 abcd / abcd 1234 / 1235 1233` |
| 4 | active agent / passive agent | `sqr drv mon / mon` |
| 5 | items the passive monitor saw | `23` |
| 6 | scoreboards the monitor's port reaches | `1` |

| Option | Planted bug | Result |
|---|---|---|
| (none) | | 6 pass, 0 fail (ends at 1065 ns) |
| `+BUG=1` | monitor reads the outputs on the input edge | 23 of 23 mismatches, each result is the previous item's |
| `+BUG=2` | agent port never connected to the scoreboard | `compared 0 items` error, checks 2, 3 and 6 fail |
| `+BUG=3` | design computes d2 - d1 on add/sub | 8 of 23 mismatches, all `cf=2` |
| `+BUG=4` | monitor reuses one item object | compares 23 / 0 pass, the kept items all read `1235 1233` |
| `+BUG=5` | no drain time | run ends at 1045 ns, monitors see 22 of 23 items |

## Part 4 checks

Pick the test with `+UVM_TESTNAME` (no option runs `tav_base_test`).

| Test | Sequence / items | Driven / compared / mismatches | cf coverage | data_in1 / data_in2 coverage | Ends at |
|---|---|---|---|---|---|
| `tav_base_test` | `tav_pipe_rand_seq / 20` | `20 / 20 / 0` | `100.00` | `33.33 / 33.33` | 855 ns |
| `tav_long_test` | `tav_pipe_rand_seq / 50` | `50 / 50 / 0` | `100.00` | `33.33 / 33.33` | 2305 ns |
| `tav_corner_test` | `tav_pipe_corner_seq / 30` | `30 / 30 / 0` | `100.00` | `100.00 / 100.00` | 1405 ns |

| Option | Planted bug | Result |
|---|---|---|
| `+BUG=1` | `tav_top` sets the interface without the wildcard | `UVM_FATAL [TAV_NOVIF]` for `uvm_test_top.env.agt.drv` at 0 ns |
| `+UVM_TESTNAME=tav_long_test +BUG=2` | config field spelled `n_item` | sequence uses its default: 20 items, checks 1 and 2 fail |
| `+UVM_TESTNAME=tav_long_test +BUG=3` | `super.build_phase()` forgotten | VCS `Error-[NOA] Null object access` in `end_of_elaboration_phase` |
| `+UVM_TESTNAME=tav_corner_test +BUG=4` | override set after the sequence was created | still `tav_pipe_rand_seq`, corner coverage 33.33 / 33.33 |
