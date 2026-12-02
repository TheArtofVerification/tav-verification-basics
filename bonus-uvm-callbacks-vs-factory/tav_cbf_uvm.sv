// tav_cbf_uvm.sv : callbacks vs the factory, 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_item, tav_item_err        a transaction and a child of it (for the run-time override check)
//   tav_drv_cb                    the callback hook the driver offers
//   tav_flip_cb, tav_count_cb     a callback that flips address bit 0, and one that counts items
//   tav_drv, tav_err_drv          the driver, and a child that flips bit 0 (swapped in by the factory)
//   tav_env, tav_cbf_test         three drivers and the test: 7 self-checks
//
// Run options:
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   the factory override is set in connect_phase, after drv_c was built (checks 3 and 4 fail)

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

typedef class tav_drv;

class tav_item extends uvm_object;
  `uvm_object_utils(tav_item)
  bit [7:0] addr;
  function new(string name = "tav_item");
    super.new(name);
  endfunction
endclass

class tav_item_err extends tav_item;
  `uvm_object_utils(tav_item_err)
  function new(string name = "tav_item_err");
    super.new(name);
  endfunction
endclass

// 1. The hook
class tav_drv_cb extends uvm_callback;
  `uvm_object_utils(tav_drv_cb)
  function new(string name = "tav_drv_cb");
    super.new(name);
  endfunction
  virtual function void pre_drive(tav_drv drv, tav_item it);
  endfunction
endclass

class tav_flip_cb extends tav_drv_cb;
  `uvm_object_utils(tav_flip_cb)
  function new(string name = "tav_flip_cb");
    super.new(name);
  endfunction
  virtual function void pre_drive(tav_drv drv, tav_item it);
    it.addr[0] = ~it.addr[0];
  endfunction
endclass

class tav_count_cb extends tav_drv_cb;
  `uvm_object_utils(tav_count_cb)
  int tav_count;
  function new(string name = "tav_count_cb");
    super.new(name);
  endfunction
  virtual function void pre_drive(tav_drv drv, tav_item it);
    tav_count++;
  endfunction
endclass

// 2. The driver: 3 items, at 10, 20 and 30 ns
class tav_drv extends uvm_component;
  `uvm_component_utils(tav_drv)
  `uvm_register_cb(tav_drv, tav_drv_cb)
  bit [7:0] tav_base;
  bit [7:0] tav_sent[$];
  string    tav_item_type;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    for (int i = 0; i < 3; i++) begin
      tav_item it = tav_item::type_id::create("it");
      tav_item_type = it.get_type_name();
      #10 it.addr = tav_base + 2*i;
      drive_item(it);
    end
  endtask

  virtual function void drive_item(tav_item it);
    `uvm_do_callbacks(tav_drv, tav_drv_cb, pre_drive(this, it))
    tav_sent.push_back(it.addr);
    `uvm_info("TAV_DRV", $sformatf("drove addr=%h", it.addr), UVM_LOW)
  endfunction
endclass

// 3. The factory way: a child driver that flips bit 0
class tav_err_drv extends tav_drv;
  `uvm_component_utils(tav_err_drv)
  `uvm_set_super_type(tav_err_drv, tav_drv)   // lets callbacks registered on tav_drv reach this child
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void drive_item(tav_item it);
    it.addr[0] = ~it.addr[0];
    super.drive_item(it);
  endfunction
endclass

class tav_env extends uvm_env;
  `uvm_component_utils(tav_env)
  tav_drv drv_a, drv_b, drv_c;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    drv_a = tav_drv::type_id::create("drv_a", this);  drv_a.tav_base = 8'h10;
    drv_b = tav_drv::type_id::create("drv_b", this);  drv_b.tav_base = 8'h20;
    drv_c = tav_drv::type_id::create("drv_c", this);  drv_c.tav_base = 8'h30;
  endfunction
endclass

// 4. The test
class tav_cbf_test extends uvm_test;
  `uvm_component_utils(tav_cbf_test)
  tav_env      env;
  tav_flip_cb  flip_a, flip_b;
  tav_count_cb cnt;
  int tav_bug;
  int tav_pass, tav_fail;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    void'($value$plusargs("BUG=%d", tav_bug));
    if (tav_bug != 1)
      tav_drv::type_id::set_inst_override(tav_err_drv::get_type(), "env.drv_c", this);
    env    = tav_env::type_id::create("env", this);
    flip_a = tav_flip_cb::type_id::create("flip_a");
    flip_b = tav_flip_cb::type_id::create("flip_b");
    cnt    = tav_count_cb::type_id::create("cnt");
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(null, cnt);     // type-wide: every tav_drv
  endfunction

  function void connect_phase(uvm_phase phase);
    if (tav_bug == 1)   // BUG=1: too late, env.drv_c already exists
      tav_drv::type_id::set_inst_override(tav_err_drv::get_type(), "env.drv_c", this);
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_a, flip_a);  // one instance only
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #15 uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_b, flip_b);     // on at 15 ns
    #10 uvm_callbacks#(tav_drv, tav_drv_cb)::delete(env.drv_b, flip_b);  // off at 25 ns
    #10 tav_item::type_id::set_type_override(tav_item_err::get_type());  // run-time override at 35 ns
    #5  phase.drop_objection(this);
  endtask

  function string tav_q2s(bit [7:0] q[$]);
    string s = "";
    foreach (q[i]) begin
      if (i > 0) s = {s, " "};      // no ?: between literals of different length (it pads)
      s = {s, $sformatf("%h", q[i])};
    end
    return s;
  endfunction

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_CBF", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail++;
      `uvm_error("TAV_CBF", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function void report_phase(uvm_phase phase);
    tav_item late = tav_item::type_id::create("late");
    tav_check("1 callback on drv_a only: drv_a sent", tav_q2s(env.drv_a.tav_sent), "11 13 15");
    tav_check("2 drv_a class after the callback", env.drv_a.get_type_name(), "tav_drv");
    tav_check("3 drv_c class after the factory override", env.drv_c.get_type_name(), "tav_err_drv");
    tav_check("4 factory override: drv_c sent", tav_q2s(env.drv_c.tav_sent), "31 33 35");
    tav_check("5 callback on at 15 ns, off at 25 ns: drv_b sent", tav_q2s(env.drv_b.tav_sent), "20 23 24");
    tav_check("6 type-wide counter (3 drivers, child included)", $sformatf("%0d", cnt.tav_count), "9");
    tav_check("7 run-time override: drv_a item / item created after",
              $sformatf("%s / %s", env.drv_a.tav_item_type, late.get_type_name()), "tav_item / tav_item_err");
    `uvm_info("TAV_CBF", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_LOW)
  endfunction
endclass

module tav_top;
  initial run_test("tav_cbf_test");
endmodule
