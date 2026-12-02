// tav_cbw_simple.sv : the smallest working UVM callback, all four parts (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

typedef class tav_drv;

// Part 1: the callback class, with an empty hook
class tav_drv_cb extends uvm_callback;
  `uvm_object_utils(tav_drv_cb)
  function new(string name = "tav_drv_cb");
    super.new(name);
  endfunction
  virtual task pre_send(tav_drv drv, ref bit [7:0] data);   // does nothing by default
  endtask
endclass

class tav_drv extends uvm_component;
  `uvm_component_utils(tav_drv)
  `uvm_register_cb(tav_drv, tav_drv_cb)           // Part 2: allow this callback type here
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    bit [7:0] list[3] = '{8'h3a, 8'h5c, 8'h70};
    foreach (list[i]) begin
      bit [7:0] data = list[i];
      #10;
      `uvm_do_callbacks(tav_drv, tav_drv_cb, pre_send(this, data))   // Part 3: the hook point
      `uvm_info("TAV_DRV", $sformatf("driving data=%h", data), UVM_LOW)
    end
  endtask
endclass

// Your callback: flips bit 0 on the way out
class tav_flip_cb extends tav_drv_cb;
  `uvm_object_utils(tav_flip_cb)
  function new(string name = "tav_flip_cb");
    super.new(name);
  endfunction
  virtual task pre_send(tav_drv drv, ref bit [7:0] data);
    data[0] = ~data[0];
    `uvm_info("TAV_FLIP", "flipped bit 0", UVM_LOW)
  endtask
endclass

class tav_cbw_test extends uvm_test;
  `uvm_component_utils(tav_cbw_test)
  tav_drv drv;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    drv = tav_drv::type_id::create("drv", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    tav_flip_cb flip = tav_flip_cb::type_id::create("flip");
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(drv, flip);         // Part 4: attach it
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #40 phase.drop_objection(this);
  endtask
endclass

module tav_top;
  initial run_test("tav_cbw_test");
endmodule
