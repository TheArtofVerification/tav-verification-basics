// tav_env1_simple.sv : the pipe transaction on its own, randomized and printed (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// One unit of work for the pipe: what to send, and (later) what came back
class tav_pipe_item extends uvm_sequence_item;
  rand bit [1:0]  cf;          // control field: 00 pass, 01 swap, 10 add/sub
  rand bit [15:0] data_in1;
  rand bit [15:0] data_in2;
       bit [15:0] data_out1;   // filled in later by the monitor, never randomized
       bit [15:0] data_out2;
  rand int        delay;       // idle cycles before this item

  constraint c_legal_cf { cf != 2'b11; }
  constraint c_delay    { delay inside {[0:5]}; }

  `uvm_object_utils_begin(tav_pipe_item)
    `uvm_field_int(cf,        UVM_ALL_ON)
    `uvm_field_int(data_in1,  UVM_ALL_ON)
    `uvm_field_int(data_in2,  UVM_ALL_ON)
    `uvm_field_int(data_out1, UVM_ALL_ON)
    `uvm_field_int(data_out2, UVM_ALL_ON)
    `uvm_field_int(delay,     UVM_ALL_ON | UVM_DEC)
  `uvm_object_utils_end

  function new(string name = "tav_pipe_item");
    super.new(name);
  endfunction
endclass

module tav_top;
  initial begin
    tav_pipe_item it = tav_pipe_item::type_id::create("it");
    repeat (3) begin
      if (!it.randomize()) `uvm_error("TAV_ITEM", "randomize failed")
      `uvm_info("TAV_ITEM", {"\n", it.sprint()}, UVM_LOW)
    end
  end
endmodule
