# Bonus: Virtual Interface in UVM, Pass It with uvm_config_db

Read the post: https://theartofverification.com/uvm-virtual-interface/

One file holds a tiny APB slave (`tav_apb_slave`: 16 registers, zero wait states), an APB interface with driver and monitor clocking blocks (`tav_apb_if`), and a UVM bench whose driver and monitor both get their virtual interface from `uvm_config_db`.

| Step | What runs |
|---|---|
| set | `tb_top` calls `uvm_config_db#(virtual tav_apb_if)::set(null, "uvm_test_top.env.agt.*", "vif", ...)` at time 0 |
| get | the driver and monitor each call `get()` in `build_phase` and stop with `uvm_fatal` if it fails |
| write | the sequence writes `A5A50001`, `12345678` and `DEADBEEF` to addresses `00`, `04` and `08` |
| read | it reads all three back, and the scoreboard checks each read (3 pass, 0 fail) |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_vif_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tb_top`.
4. Run.

## Try it yourself

| Change | What you should see |
|---|---|
| Set path `uvm_test_top.env.agent.*` instead of `...agt.*` | `[TAV_NOVIF]` fatal from the driver at time 0 |
| Field name `"apb_vif"` in the set | the same fatal: the field name is just a string |
| Add `+UVM_CONFIG_DB_TRACE` to Run Options | every set and get printed with its full path |

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
