// tav_poly_simple.sv : the smallest polymorphism example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"

class tav_base;
  function string print();                  // NOT virtual
    return "This is tav_base";
  endfunction
  virtual function string vprint();         // virtual
    return "This is tav_base";
  endfunction
endclass

class tav_child extends tav_base;
  function string print();
    return "This is tav_child";
  endfunction
  virtual function string vprint();
    return "This is tav_child";
  endfunction
endclass

module tav_top;
  import uvm_pkg::*;
  tav_base  b;
  tav_child c;

  initial begin
    b = new();
    `uvm_info("TAV_SIMPLE", {"1  b holds a tav_base,  b.print()  : ", b.print()},  UVM_NONE)

    c = new();
    b = c;                                  // the base handle now points at a child object
    `uvm_info("TAV_SIMPLE", {"2  b holds a tav_child, b.print()  : ", b.print()},  UVM_NONE)  // not virtual
    `uvm_info("TAV_SIMPLE", {"3  b holds a tav_child, b.vprint() : ", b.vprint()}, UVM_NONE)  // virtual
  end
endmodule
