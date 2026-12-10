// tav_env2_simple.sv : the smallest sequence -> sequencer -> driver loop (UVM 1.2)
// The Art of Verification | theartofverification.com
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// No design yet: the driver only prints what it receives, so you can see the handshake.

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

class tav_msg_item extends uvm_sequence_item;
  rand bit [7:0] data;
  `uvm_object_utils_begin(tav_msg_item)
    `uvm_field_int(data, UVM_ALL_ON)
  `uvm_object_utils_end
  function new(string name = "tav_msg_item");
    super.new(name);
  endfunction
endclass

// The sequence makes the items
class tav_msg_seq extends uvm_sequence #(tav_msg_item);
  `uvm_object_utils(tav_msg_seq)
  function new(string name = "tav_msg_seq");
    super.new(name);
  endfunction
  task body();
    repeat (3) begin
      req = tav_msg_item::type_id::create("req");
      start_item(req);                       // wait until the driver asks
      if (!req.randomize()) `uvm_error("TAV_SEQ", "randomize failed")
      `uvm_info("TAV_SEQ", $sformatf("sending data = %0d", req.data), UVM_LOW)
      finish_item(req);                      // hand it over and wait for item_done
      `uvm_info("TAV_SEQ", "driver said done", UVM_LOW)
    end
  endtask
endclass

// The driver takes one item at a time
class tav_msg_driver extends uvm_driver #(tav_msg_item);
  `uvm_component_utils(tav_msg_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    forever begin
      seq_item_port.get_next_item(req);      // blocks until the sequence has an item
      #10;                                   // pretend to drive pins for 10 ns
      `uvm_info("TAV_DRV", $sformatf("drove data = %0d", req.data), UVM_LOW)
      seq_item_port.item_done();             // tell the sequence this item is finished
    end
  endtask
endclass

class tav_msg_test extends uvm_test;
  `uvm_component_utils(tav_msg_test)
  uvm_sequencer #(tav_msg_item) sqr;         // the sequencer needs no code of its own
  tav_msg_driver                drv;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    sqr = uvm_sequencer#(tav_msg_item)::type_id::create("sqr", this);
    drv = tav_msg_driver::type_id::create("drv", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
  task run_phase(uvm_phase phase);
    tav_msg_seq seq = tav_msg_seq::type_id::create("seq");
    phase.raise_objection(this);
    seq.start(sqr);                          // run the sequence on this sequencer
    phase.drop_objection(this);
  endtask
endclass

module tav_top;
  initial run_test("tav_msg_test");
endmodule
