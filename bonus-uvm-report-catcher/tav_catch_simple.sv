// tav_catch_simple.sv : the smallest uvm_report_catcher error demoter (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// The catcher: turns one known error (ID TAV_ADDR) into a warning
class tav_demoter extends uvm_report_catcher;
  `uvm_object_utils(tav_demoter)
  function new(string name = "tav_demoter");
    super.new(name);
  endfunction

  // catch() runs for every report message, before it is printed or counted
  virtual function action_e catch();
    if (get_severity() == UVM_ERROR && get_id() == "TAV_ADDR")
      set_severity(UVM_WARNING);          // demote it
    return THROW;                         // pass it on, so it still prints
  endfunction
endclass

class tav_catch_test extends uvm_test;
  `uvm_component_utils(tav_catch_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    tav_demoter dem = tav_demoter::type_id::create("dem");
    uvm_report_cb::add(null, dem);        // null = apply to every component
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #10 `uvm_error("TAV_ADDR", "address 0x40 is out of range (known issue, reviewed)")
    phase.drop_objection(this);
  endtask

  function void report_phase(uvm_phase phase);
    uvm_report_server rs = uvm_report_server::get_server();
    `uvm_info("TAV_CATCH", $sformatf("UVM_ERROR count = %0d, UVM_WARNING count = %0d",
              rs.get_severity_count(UVM_ERROR), rs.get_severity_count(UVM_WARNING)), UVM_LOW)
  endfunction
endclass

module tav_top;
  initial run_test("tav_catch_test");
endmodule
