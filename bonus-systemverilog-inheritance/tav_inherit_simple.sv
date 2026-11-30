// tav_inherit_simple.sv : the smallest inheritance example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"

class tav_pkt;
  int tav_len = 4;
  function string describe();
    return $sformatf("len=%0d", tav_len);
  endfunction
endclass

class tav_err_pkt extends tav_pkt;          // gets tav_len and describe() for free
  bit tav_err = 1;                          // adds its own field
  function string describe();
    return {super.describe(), $sformatf(" err=%0d", tav_err)};   // reuses the parent's text
  endfunction
endclass

module tav_top;
  import uvm_pkg::*;
  tav_pkt     p;
  tav_err_pkt e;

  initial begin
    p = new();
    e = new();
    `uvm_info("TAV_SIMPLE", {"1  parent p.describe() : ", p.describe()}, UVM_NONE)
    `uvm_info("TAV_SIMPLE", {"2  child  e.describe() : ", e.describe()}, UVM_NONE)
    `uvm_info("TAV_SIMPLE", $sformatf("3  child  e.tav_len    : %0d (inherited)", e.tav_len), UVM_NONE)
  end
endmodule
