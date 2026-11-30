// tav_this_simple.sv : the smallest "this" example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"

class tav_good;
  int tav_len;
  function new(int tav_len);
    this.tav_len = tav_len;                 // this.tav_len is the member
  endfunction
endclass

class tav_bad;
  int tav_len;
  function new(int tav_len);
    tav_len = tav_len;                      // both names mean the argument
  endfunction
endclass

module tav_top;
  import uvm_pkg::*;
  tav_good g;
  tav_bad  b;

  initial begin
    g = new(4);
    b = new(4);
    `uvm_info("TAV_SIMPLE", $sformatf("1  with this    : g.tav_len = %0d", g.tav_len), UVM_NONE)
    `uvm_info("TAV_SIMPLE", $sformatf("2  without this : b.tav_len = %0d", b.tav_len), UVM_NONE)
  end
endmodule
