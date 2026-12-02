// tav_cbw_uvm.sv : how a UVM callback works inside a real driver loop, 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_item, tav_seq            a byte of data, and a sequence that sends 10 20 30 aa
//   tav_drv_cb                   the callback class with two hooks: pre_send() and do_drop()
//   tav_shift_cb, tav_flip_cb,   three callbacks that change data (shift left, flip bit 0, set bit 7)
//   tav_mark_cb, tav_drop_cb     and one that asks the driver to drop item aa
//   tav_drv, tav_env, test       two sequencer/driver pairs (drv_a gets callbacks, drv_b none): 7 self-checks
//
// Callback order on drv_a: drop (prepend), shift (prepend), flip, mark.
// At 25 ns the test turns tav_flip_cb off with callback_mode(0).
//
// Run options:
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   tav_shift_cb is added without UVM_PREPEND, so it runs last (checks 2 and 3 fail)

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

typedef class tav_drv;

class tav_item extends uvm_sequence_item;
  `uvm_object_utils(tav_item)
  bit [7:0] data;
  function new(string name = "tav_item");
    super.new(name);
  endfunction
endclass

class tav_seq extends uvm_sequence #(tav_item);
  `uvm_object_utils(tav_seq)
  function new(string name = "tav_seq");
    super.new(name);
  endfunction
  task body();
    bit [7:0] list[4] = '{8'h10, 8'h20, 8'h30, 8'haa};
    foreach (list[i]) begin
      tav_item it = tav_item::type_id::create("it");
      start_item(it);
      it.data = list[i];
      finish_item(it);
    end
  endtask
endclass

// 1. The callback class: two empty hooks
class tav_drv_cb extends uvm_callback;
  `uvm_object_utils(tav_drv_cb)
  function new(string name = "tav_drv_cb");
    super.new(name);
  endfunction
  virtual task pre_send(tav_drv drv, tav_item it);        // change the item before it is driven
  endtask
  virtual function bit do_drop(tav_drv drv, tav_item it); // return 1 to drop the item
    return 0;
  endfunction
endclass

// 2. The driver: registers the callback type and calls both hooks
class tav_drv extends uvm_driver #(tav_item);
  `uvm_component_utils(tav_drv)
  `uvm_register_cb(tav_drv, tav_drv_cb)
  bit [7:0] tav_sent[$];
  string    tav_trace;      // which pre_send() ran, in order, for the first item
  int       tav_dropped;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // records the order the pre_send() hooks ran in, for the first item only
  function void tav_note(string n);
    if (tav_sent.size() != 0) return;
    if (tav_trace != "") tav_trace = {tav_trace, " "};
    tav_trace = {tav_trace, n};
  endfunction

  // `uvm_do_callbacks_exit_on returns from this function as soon as one callback returns 1
  function bit tav_should_drop(tav_item it);
    `uvm_do_callbacks_exit_on(tav_drv, tav_drv_cb, do_drop(this, it), 1)
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      seq_item_port.get_next_item(req);
      #10;
      if (tav_should_drop(req)) begin
        tav_dropped++;
        `uvm_info("TAV_DRV", $sformatf("dropped data=%h", req.data), UVM_LOW)
      end
      else begin
        `uvm_do_callbacks(tav_drv, tav_drv_cb, pre_send(this, req))
        tav_sent.push_back(req.data);
        `uvm_info("TAV_DRV", $sformatf("driving data=%h", req.data), UVM_LOW)
      end
      seq_item_port.item_done();
    end
  endtask
endclass

// 3. Four callbacks
class tav_shift_cb extends tav_drv_cb;
  `uvm_object_utils(tav_shift_cb)
  function new(string name = "tav_shift_cb");
    super.new(name);
  endfunction
  virtual task pre_send(tav_drv drv, tav_item it);
    it.data = it.data << 1;
    drv.tav_note("shift");
  endtask
endclass

class tav_flip_cb extends tav_drv_cb;
  `uvm_object_utils(tav_flip_cb)
  function new(string name = "tav_flip_cb");
    super.new(name);
  endfunction
  virtual task pre_send(tav_drv drv, tav_item it);
    it.data[0] = ~it.data[0];
    drv.tav_note("flip");
  endtask
endclass

class tav_mark_cb extends tav_drv_cb;
  `uvm_object_utils(tav_mark_cb)
  int tav_drop_calls;       // how many times do_drop() reached this callback
  function new(string name = "tav_mark_cb");
    super.new(name);
  endfunction
  virtual task pre_send(tav_drv drv, tav_item it);
    it.data[7] = 1'b1;
    drv.tav_note("mark");
  endtask
  virtual function bit do_drop(tav_drv drv, tav_item it);
    tav_drop_calls++;
    return 0;
  endfunction
endclass

class tav_drop_cb extends tav_drv_cb;
  `uvm_object_utils(tav_drop_cb)
  function new(string name = "tav_drop_cb");
    super.new(name);
  endfunction
  virtual function bit do_drop(tav_drv drv, tav_item it);
    return (it.data == 8'haa);
  endfunction
endclass

class tav_env extends uvm_env;
  `uvm_component_utils(tav_env)
  uvm_sequencer #(tav_item) sqr_a, sqr_b;
  tav_drv drv_a, drv_b;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    sqr_a = uvm_sequencer#(tav_item)::type_id::create("sqr_a", this);
    sqr_b = uvm_sequencer#(tav_item)::type_id::create("sqr_b", this);
    drv_a = tav_drv::type_id::create("drv_a", this);
    drv_b = tav_drv::type_id::create("drv_b", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    drv_a.seq_item_port.connect(sqr_a.seq_item_export);
    drv_b.seq_item_port.connect(sqr_b.seq_item_export);
  endfunction
endclass

// 4. The test: attaches the callbacks to drv_a only
class tav_cbw_test extends uvm_test;
  `uvm_component_utils(tav_cbw_test)
  tav_env      env;
  tav_shift_cb shift;
  tav_flip_cb  flip;
  tav_mark_cb  mark;
  tav_drop_cb  drop;
  int tav_bug;
  int tav_pass, tav_fail;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    env = tav_env::type_id::create("env", this);
    void'($value$plusargs("BUG=%d", tav_bug));
  endfunction

  function void connect_phase(uvm_phase phase);
    shift = tav_shift_cb::type_id::create("shift");
    flip  = tav_flip_cb::type_id::create("flip");
    mark  = tav_mark_cb::type_id::create("mark");
    drop  = tav_drop_cb::type_id::create("drop");
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_a, flip);                 // appended
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_a, mark);                 // appended
    if (tav_bug == 1)
      uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_a, shift);              // BUG=1: appended, runs last
    else
      uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_a, shift, UVM_PREPEND); // runs first
    uvm_callbacks#(tav_drv, tav_drv_cb)::add(env.drv_a, drop, UVM_PREPEND);    // ahead of all of them
  endfunction

  task run_phase(uvm_phase phase);
    tav_seq seq_a = tav_seq::type_id::create("seq_a");
    tav_seq seq_b = tav_seq::type_id::create("seq_b");
    phase.raise_objection(this);
    fork
      seq_a.start(env.sqr_a);
      seq_b.start(env.sqr_b);
      #25 void'(flip.callback_mode(0));   // off, but still attached
    join
    phase.drop_objection(this);
  endtask

  function string tav_q2s(bit [7:0] q[$]);
    string s = "";
    foreach (q[i]) begin
      if (i > 0) s = {s, " "};
      s = {s, $sformatf("%h", q[i])};
    end
    return s;
  endfunction

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_CBW", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail++;
      `uvm_error("TAV_CBW", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function void report_phase(uvm_phase phase);
    uvm_callback_iter #(tav_drv, tav_drv_cb) iter = new(env.drv_a);
    tav_drv_cb cb;
    int n_on;
    cb = iter.first();
    while (cb != null) begin
      n_on++;
      cb = iter.next();
    end
    uvm_callbacks#(tav_drv, tav_drv_cb)::display(env.drv_a);

    tav_check("1 drv_b, no callbacks: sent", tav_q2s(env.drv_b.tav_sent), "10 20 30 aa");
    tav_check("2 pre_send order on drv_a, item 1", env.drv_a.tav_trace, "shift flip mark");
    tav_check("3 drv_a sent (flip off from 25 ns, aa dropped)", tav_q2s(env.drv_a.tav_sent), "a1 c1 e0");
    tav_check("4 flip after callback_mode(0)", $sformatf("%0d", flip.callback_mode()), "0");
    tav_check("5 drv_a / drv_b items dropped", $sformatf("%0d / %0d", env.drv_a.tav_dropped, env.drv_b.tav_dropped), "1 / 0");
    tav_check("6 exit_on: do_drop calls that reached tav_mark_cb", $sformatf("%0d", mark.tav_drop_calls), "3");
    tav_check("7 enabled callbacks on drv_a (4 attached)", $sformatf("%0d", n_on), "3");
    `uvm_info("TAV_CBW", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_LOW)
  endfunction
endclass

module tav_top;
  initial run_test("tav_cbw_test");
endmodule
