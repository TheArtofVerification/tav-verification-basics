// tav_env4_simple.sv : the smallest base test and derived test, picked with +UVM_TESTNAME (UVM 1.2)
// The Art of Verification | theartofverification.com
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Run it twice: with no option, then with +UVM_TESTNAME=tav_loud_test in the run options.

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// The base test holds everything every test shares
class tav_hello_test extends uvm_test;
  `uvm_component_utils(tav_hello_test)
  int n = 2;                                         // a setting a derived test may change
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function string tav_greeting();            // behaviour a derived test may change
    return "hello";
  endfunction
  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    repeat (n) begin
      #10 `uvm_info("TAV_TEST", $sformatf("%s says %s", get_type_name(), tav_greeting()), UVM_LOW)
    end
    phase.drop_objection(this);
  endtask
endclass

// A derived test changes only what is different, and inherits the rest
class tav_loud_test extends tav_hello_test;
  `uvm_component_utils(tav_loud_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
    n = 3;
  endfunction
  virtual function string tav_greeting();
    return "HELLO";
  endfunction
endclass

module tav_top;
  initial run_test("tav_hello_test");                // +UVM_TESTNAME=... on the command line wins
endmodule
