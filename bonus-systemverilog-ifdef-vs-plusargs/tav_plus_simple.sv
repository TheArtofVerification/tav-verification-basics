// tav_plus_simple.sv : the smallest `ifdef vs $test$plusargs example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
//
// Run it twice:
//   run 1: no options at all
//   run 2: Compile Options +define+TAV_DEBUG   and   Run Options +TAV_DEBUG

`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;

  initial begin
    // Compile time: this line only exists in the build if +define+TAV_DEBUG was given
`ifdef TAV_DEBUG
    `uvm_info("TAV_SIMPLE", "`ifdef TAV_DEBUG       : ON  (decided when compiling)", UVM_NONE)
`else
    `uvm_info("TAV_SIMPLE", "`ifdef TAV_DEBUG       : off (decided when compiling)", UVM_NONE)
`endif

    // Run time: this code is always compiled, the check happens when the test runs
    if ($test$plusargs("TAV_DEBUG"))
      `uvm_info("TAV_SIMPLE", "$test$plusargs TAV_DEBUG: ON  (decided when running)", UVM_NONE)
    else
      `uvm_info("TAV_SIMPLE", "$test$plusargs TAV_DEBUG: off (decided when running)", UVM_NONE)
  end
endmodule
