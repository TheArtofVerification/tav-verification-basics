// tav_cbf_simple.sv : the same change done twice, once with a callback and once with the factory (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

typedef class tav_drv;

// The callback base class: the hook the driver offers
class tav_drv_cb extends uvm_callback;
  `uvm_object_utils(tav_drv_cb)
  function new(string name = "tav_drv_cb");
    super.new(name);
  endfunction
  virtual function void pre_drive(tav_drv drv, ref bit [7:0] addr);
  endfunction
endclass

// The driver: calls every registered callback, then "drives" the address
class tav_drv extends uvm_component;
  `uvm_component_utils(tav_drv)
  `uvm_register_cb(tav_drv, tav_drv_cb)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void drive(bit [7:0] addr);
    `uvm_do_callbacks(tav_drv, tav_drv_cb, pre_drive(this, addr))
    `uvm_info("TAV_DRV", $sformatf("drove addr=%h", addr), UVM_LOW)
  endfunction
  task run_phase(uvm_phase phase);
    #10 drive(8'h10);
  endtask
endclass

// Way 1: a callback that flips bit 0 (the driver class stays the same)
class tav_flip_cb extends tav_drv_cb;
  `uvm_object_utils(tav_flip_cb)
  function new(string name = "tav_flip_cb");
    super.new(name);
  endfunction
  virtual function void pre_drive(tav_drv drv, ref bit [7:0] addr);
    addr[0] = ~addr[0];
  endfunction
endclass

// Way 2: a child driver that flips bit 0 (swapped in by the factory)
class tav_err_drv extends tav_drv;
  `uvm_component_utils(tav_err_drv)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void drive(bit [7:0] addr);
    addr[0] = ~addr[0];
    super.drive(addr);
  endfunction
endclass

class tav_cbf_test extends uvm_test;
  `uvm_component_utils(tav_cbf_test)
  tav_drv drv_plain, drv_cb, drv_fac;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    tav_flip_cb flip = tav_flip_cb::type_id::create("flip");
    tav_drv::type_id::set_inst_override(tav_err_drv::get_type(), "drv_fac", this); // before create
    drv_plain = tav_drv::type_id::create("drv_plain", this);
    drv_cb    = tav_drv::type_id::create("drv_cb", this);
    drv_fac   = tav_drv::type_id::create("drv_fac", this);
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(drv_cb, flip);                  // only drv_cb
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #20 phase.drop_objection(this);
  endtask

  function void report_phase(uvm_phase phase);
    `uvm_info("TAV_CBF", $sformatf("classes: drv_plain=%s drv_cb=%s drv_fac=%s",
              drv_plain.get_type_name(), drv_cb.get_type_name(), drv_fac.get_type_name()), UVM_LOW)
  endfunction
endclass

module tav_top;
  initial run_test("tav_cbf_test");
endmodule
