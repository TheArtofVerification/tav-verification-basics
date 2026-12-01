// tav_uniq_simple.sv : the smallest "unique values without randomize" example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;
  int tav_data[10];

  initial begin
    foreach (tav_data[i]) tav_data[i] = i;   // 1. fill: 0..9, every value once
    `uvm_info("TAV_SIMPLE", $sformatf("after fill    : %p", tav_data), UVM_NONE)

    tav_data.shuffle();                      // 2. shuffle: new order, same values
    `uvm_info("TAV_SIMPLE", $sformatf("after shuffle : %p", tav_data), UVM_NONE)

    tav_data.sort();                         // 3. sort a check: still 0..9, so no duplicates
    `uvm_info("TAV_SIMPLE", $sformatf("sorted again  : %p", tav_data), UVM_NONE)
  end
endmodule
