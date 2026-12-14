# Bonus: Interrupt Handling in UVM

Post: https://theartofverification.com/uvm-interrupt-handling/

A small device with three interrupt sources (source 1 fires while the first ISR is still running), a main sequence of 20 writes, and an ISR sequence that grabs the sequencer, reads STATUS, services it for 10 clocks and writes CLEAR. A handler in the test waits on the level of `irq` and starts one ISR per interrupt.

## Run it

Paste `tav_irq.sv` into testbench.sv on EDA Playground, leave design.sv empty, pick Synopsys VCS and UVM 1.2, and set the top module to `tav_top`.

| Option | Planted bug | Result on VCS |
|---|---|---|
| (none) | | 3 of 3 serviced, 0 main items inside an ISR, irq low at 835 ns |
| `+BUG=1` | ISR does not call `grab()` | 10 main writes between STATUS read and CLEAR |
| `+BUG=2` | handler waits on `@(posedge irq)` | only ISR 1 runs; irq still high 2000 ns later |
| `+BUG=3` | test ends right after the main sequence | 2 of 3 serviced, irq high at the end |

Full logs: `expected_output.txt`.
