// tav_create_simple.sv : the smallest create() vs new() example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"
import uvm_pkg::*;

class tav_item extends uvm_object;
  `uvm_object_utils(tav_item)
  function new(string name = "tav_item");
    super.new(name);
  endfunction
endclass

class tav_err_item extends tav_item;
  `uvm_object_utils(tav_err_item)
  function new(string name = "tav_err_item");
    super.new(name);
  endfunction
endclass

module tav_top;
  tav_item a, b;

  initial begin
    tav_item::type_id::set_type_override(tav_err_item::get_type());   // "build tav_err_item instead"
    a = new("a");                                                      // skips the factory
    b = tav_item::type_id::create("b");                                // asks the factory
    `uvm_info("TAV_SIMPLE", {"1  new()    built a ", a.get_type_name()}, UVM_NONE)
    `uvm_info("TAV_SIMPLE", {"2  create() built a ", b.get_type_name()}, UVM_NONE)
  end
endmodule
