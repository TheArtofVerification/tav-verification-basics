// tav_env3_uvm.sv : UVM environment part 3 - monitor, agent, scoreboard, env, 6 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_pipe              the design from part 1: cf 00 pass, 01 swap, 10 add/sub, 11 zero, 1 cycle latency
//   tav_pipe_if           the interface, with a NEW mon_cb clocking block for the monitor
//   tav_pipe_item         the transaction from part 1
//   tav_pipe_driver       from part 2, minus the result read: checking is no longer the driver's job
//   tav_pipe_monitor      NEW: watches the pins, rebuilds each item with its result, writes it to an analysis port
//   tav_pipe_agent        NEW: sequencer + driver + monitor; builds only the monitor when passive
//   tav_pipe_scoreboard   NEW: reference model, compares every item the monitor sends
//   tav_pipe_env          NEW: one active agent, one passive agent on the same pins, one scoreboard
//   tav_pipe_rand_seq     from part 2, without its own checking
//   tav_pipe_dir_seq      from part 2: pass, swap, add/sub
//   tav_env3_test         builds the env, runs 23 items, 6 self-checks
//
// Run options:
//   (none)   all 6 checks pass, 0 errors
//   +BUG=1   the monitor reads the outputs on the same edge as the inputs   (scoreboard mismatches)
//   +BUG=2   the agent's analysis port is never connected to the scoreboard (scoreboard compares nothing)
//   +BUG=3   the design computes d2 - d1 instead of d1 - d2 on add/sub      (only add/sub items fail)
//   +BUG=4   the monitor reuses one item object for every write             (compares pass, stored items are wrong)
//   +BUG=5   no drain time: the test ends before the last result appears    (monitor misses the last item)

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// ---------------------------------------------------------------- the design (part 1)
module tav_pipe (input  logic        clk, rst_n,
                 input  logic [1:0]  i_cf,
                 input  logic        i_en,
                 input  logic [15:0] i_data1, i_data2,
                 output logic [15:0] o_data1, o_data2);
  int tav_bug;
  initial void'($value$plusargs("BUG=%d", tav_bug));
  always @(posedge clk) begin
    if (!rst_n) begin
      o_data1 <= '0; o_data2 <= '0;
    end
    else if (i_en) begin
      case (i_cf)
        2'b00:   begin o_data1 <= i_data1;           o_data2 <= i_data2;           end  // pass
        2'b01:   begin o_data1 <= i_data2;           o_data2 <= i_data1;           end  // swap
        2'b10:   begin o_data1 <= i_data1 + i_data2;                                     // add / sub
                       o_data2 <= (tav_bug == 3) ? i_data2 - i_data1 : i_data1 - i_data2; end  // BUG=3
        default: begin o_data1 <= '0;                o_data2 <= '0;                end
      endcase
    end
  end
endmodule

// ---------------------------------------------------------------- the interface (mon_cb is new)
interface tav_pipe_if (input logic clk, input logic rst_n);
  logic [1:0]  cf;
  logic        enable;
  logic [15:0] data_in1, data_in2;
  logic [15:0] data_out1, data_out2;

  clocking drv_cb @(posedge clk);
    default input #1step output #1;
    output cf, enable, data_in1, data_in2;
    input  data_out1, data_out2;
  endclocking

  clocking mon_cb @(posedge clk);                    // NEW: inputs only, sampled just before the edge
    default input #1step;
    input cf, enable, data_in1, data_in2, data_out1, data_out2;
  endclocking

  modport DRV (clocking drv_cb, input clk, rst_n);
  modport MON (clocking mon_cb, input clk, rst_n);
endinterface

// ---------------------------------------------------------------- the transaction (part 1)
class tav_pipe_item extends uvm_sequence_item;
  rand bit [1:0]  cf;
  rand bit [15:0] data_in1;
  rand bit [15:0] data_in2;
       bit [15:0] data_out1;   // filled in by the monitor
       bit [15:0] data_out2;
  rand int        delay;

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

// ---------------------------------------------------------------- the driver (part 2, no result read)
class tav_pipe_driver extends uvm_driver #(tav_pipe_item);
  `uvm_component_utils(tav_pipe_driver)
  virtual tav_pipe_if.DRV vif;
  int n_items;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual tav_pipe_if.DRV)::get(this, "", "vif", vif))
      `uvm_fatal("TAV_NOVIF", {"no virtual interface set for ", get_full_name(), ".vif"})
  endfunction

  task run_phase(uvm_phase phase);
    vif.drv_cb.enable <= 0;
    wait (vif.rst_n === 1'b1);
    forever begin
      seq_item_port.get_next_item(req);
      repeat (req.delay) @(vif.drv_cb);
      @(vif.drv_cb);                                 // put the item on the pins
      vif.drv_cb.cf       <= req.cf;
      vif.drv_cb.data_in1 <= req.data_in1;
      vif.drv_cb.data_in2 <= req.data_in2;
      vif.drv_cb.enable   <= 1;
      @(vif.drv_cb);                                 // the design samples it here
      vif.drv_cb.enable   <= 0;
      n_items++;
      seq_item_port.item_done();
    end
  endtask
endclass

// ---------------------------------------------------------------- the monitor (new)
class tav_pipe_monitor extends uvm_monitor;
  `uvm_component_utils(tav_pipe_monitor)
  virtual tav_pipe_if.MON vif;
  uvm_analysis_port #(tav_pipe_item) ap;
  int tav_bug, n_seen;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    void'($value$plusargs("BUG=%d", tav_bug));
    if (!uvm_config_db#(virtual tav_pipe_if.MON)::get(this, "", "vif", vif))
      `uvm_fatal("TAV_NOVIF", {"no virtual interface set for ", get_full_name(), ".vif"})
  endfunction

  task run_phase(uvm_phase phase);
    tav_pipe_item tr;
    if (tav_bug == 4) tr = tav_pipe_item::type_id::create("tr");   // BUG=4: one object for every write
    wait (vif.rst_n === 1'b1);
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.enable !== 1'b1) continue;     // idle cycle: nothing to record
      if (tav_bug != 4) tr = tav_pipe_item::type_id::create("tr");  // a new object for every item
      tr.cf       = vif.mon_cb.cf;                  // the design took these on this edge
      tr.data_in1 = vif.mon_cb.data_in1;
      tr.data_in2 = vif.mon_cb.data_in2;
      if (tav_bug != 1) @(vif.mon_cb);              // BUG=1: no wait, so this is the previous result
      tr.data_out1 = vif.mon_cb.data_out1;
      tr.data_out2 = vif.mon_cb.data_out2;
      n_seen++;
      ap.write(tr);
    end
  endtask
endclass

// ---------------------------------------------------------------- the agent (new)
class tav_pipe_agent extends uvm_agent;
  `uvm_component_utils(tav_pipe_agent)
  uvm_sequencer #(tav_pipe_item)     sqr;
  tav_pipe_driver                    drv;
  tav_pipe_monitor                   mon;
  uvm_analysis_port #(tav_pipe_item) ap;           // the monitor's port, passed up to the env

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);                        // reads is_active from uvm_config_db
    ap  = new("ap", this);
    mon = tav_pipe_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE) begin         // passive agents only watch
      sqr = uvm_sequencer#(tav_pipe_item)::type_id::create("sqr", this);
      drv = tav_pipe_driver::type_id::create("drv", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    mon.ap.connect(ap);
    if (get_is_active() == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass

// ---------------------------------------------------------------- the scoreboard (new)
class tav_pipe_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(tav_pipe_scoreboard)
  uvm_analysis_imp #(tav_pipe_item, tav_pipe_scoreboard) item_imp;
  tav_pipe_item seen[$];                            // every item, kept for the end-of-test report
  int n_cmp, n_bad;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    item_imp = new("item_imp", this);
  endfunction

  // The reference model: what the design should return (tav_ref() from part 2, now lives here)
  function void tav_predict(tav_pipe_item t, output bit [15:0] o1, output bit [15:0] o2);
    case (t.cf)
      2'b00:   begin o1 = t.data_in1;              o2 = t.data_in2;              end
      2'b01:   begin o1 = t.data_in2;              o2 = t.data_in1;              end
      2'b10:   begin o1 = t.data_in1 + t.data_in2; o2 = t.data_in1 - t.data_in2; end
      default: begin o1 = '0;                      o2 = '0;                      end
    endcase
  endfunction

  function void write(tav_pipe_item t);
    bit [15:0] e1, e2;
    tav_predict(t, e1, e2);
    n_cmp++;
    seen.push_back(t);                              // keeps the handle, not a copy
    if (t.data_out1 != e1 || t.data_out2 != e2) begin
      n_bad++;
      if (n_bad <= 3)
        `uvm_error("TAV_SB", $sformatf("cf=%0d %h %h -> got %h %h, expected %h %h", t.cf,
                   t.data_in1, t.data_in2, t.data_out1, t.data_out2, e1, e2))
    end
  endfunction

  function void check_phase(uvm_phase phase);
    if (n_cmp == 0)                                 // silence is not a pass
      `uvm_error("TAV_SB", "compared 0 items: is the monitor connected to the scoreboard?")
    `uvm_info("TAV_SB", $sformatf("compared %0d items, %0d mismatches", n_cmp, n_bad), UVM_LOW)
  endfunction
endclass

// ---------------------------------------------------------------- the env (new)
class tav_pipe_env extends uvm_env;
  `uvm_component_utils(tav_pipe_env)
  tav_pipe_agent      agt;        // drives and watches
  tav_pipe_agent      agt_watch;  // same class, passive: watches only
  tav_pipe_scoreboard sb;
  int tav_bug;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    void'($value$plusargs("BUG=%d", tav_bug));
    uvm_config_db#(uvm_active_passive_enum)::set(this, "agt_watch", "is_active", UVM_PASSIVE);
    agt       = tav_pipe_agent::type_id::create("agt", this);
    agt_watch = tav_pipe_agent::type_id::create("agt_watch", this);
    sb        = tav_pipe_scoreboard::type_id::create("sb", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    if (tav_bug != 2)                               // BUG=2: forgotten
      agt.ap.connect(sb.item_imp);
  endfunction
endclass

// ---------------------------------------------------------------- the sequences (part 2, no checking inside)
class tav_pipe_rand_seq extends uvm_sequence #(tav_pipe_item);
  `uvm_object_utils(tav_pipe_rand_seq)
  rand int unsigned n;
  constraint c_n { n inside {[10:30]}; }
  function new(string name = "tav_pipe_rand_seq");
    super.new(name);
  endfunction
  task body();
    repeat (n) begin
      req = tav_pipe_item::type_id::create("req");
      start_item(req);
      if (!req.randomize()) `uvm_error("TAV_SEQ", "randomize failed")
      finish_item(req);
    end
  endtask
endclass

class tav_pipe_dir_seq extends uvm_sequence #(tav_pipe_item);
  `uvm_object_utils(tav_pipe_dir_seq)
  function new(string name = "tav_pipe_dir_seq");
    super.new(name);
  endfunction
  task tav_one(bit [1:0] cf, bit [15:0] d1, bit [15:0] d2, int dly);
    req = tav_pipe_item::type_id::create("req");
    start_item(req);
    if (!req.randomize() with { cf == local::cf; data_in1 == d1; data_in2 == d2; delay == dly; })
      `uvm_error("TAV_SEQ", "directed randomize failed")
    finish_item(req);
  endtask
  task body();
    tav_one(2'b00, 16'h1234, 16'habcd, 0);           // pass
    tav_one(2'b01, 16'h1234, 16'habcd, 0);           // swap
    tav_one(2'b10, 16'h1234, 16'h0001, 3);           // add / sub
  endtask
endclass

// ---------------------------------------------------------------- the test (part 4 grows this into a base test)
class tav_env3_test extends uvm_test;
  `uvm_component_utils(tav_env3_test)
  tav_pipe_env      env;
  tav_pipe_rand_seq s_rand;
  tav_pipe_dir_seq  s_dir;
  int tav_bug, tav_pass, tav_fail;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    virtual tav_pipe_if.DRV vd;
    virtual tav_pipe_if.MON vm;
    super.build_phase(phase);
    void'($value$plusargs("BUG=%d", tav_bug));
    if (!uvm_config_db#(virtual tav_pipe_if.DRV)::get(null, "tav_top", "vif", vd) ||
        !uvm_config_db#(virtual tav_pipe_if.MON)::get(null, "tav_top", "vif", vm))
      `uvm_fatal("TAV_NOVIF", "tav_top did not publish the interface")
    uvm_config_db#(virtual tav_pipe_if.DRV)::set(this, "env.agt.drv", "vif", vd);
    uvm_config_db#(virtual tav_pipe_if.MON)::set(this, "env.*.mon", "vif", vm);  // both monitors
    env    = tav_pipe_env::type_id::create("env", this);
    s_rand = tav_pipe_rand_seq::type_id::create("s_rand");
    s_dir  = tav_pipe_dir_seq::type_id::create("s_dir");
    uvm_top.set_timeout(5us, 1);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    if (tav_bug != 5)                                // BUG=5: no drain time
      phase.phase_done.set_drain_time(this, 20ns);   // let the monitor see the last result
    if (!s_rand.randomize() with { n == 20; }) `uvm_error("TAV_ENV3", "s_rand randomize failed")
    s_rand.start(env.agt.sqr);
    s_dir.start(env.agt.sqr);
    phase.drop_objection(this);
  endtask

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_ENV3", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail++;
      `uvm_error("TAV_ENV3", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function void report_phase(uvm_phase phase);
    string last3 = "-", parts = "";
    tav_pipe_scoreboard sb = env.sb;
    if (sb.seen.size() >= 3)
      last3 = $sformatf("%h %h / %h %h / %h %h",
                        sb.seen[$-2].data_out1, sb.seen[$-2].data_out2,
                        sb.seen[$-1].data_out1, sb.seen[$-1].data_out2,
                        sb.seen[$].data_out1,   sb.seen[$].data_out2);
    // no ?: between strings of different length (VCS pads them), so build the text with if
    if (env.agt.sqr != null)       parts = {parts, "sqr "};
    if (env.agt.drv != null)       parts = {parts, "drv "};
    parts = {parts, "mon / "};
    if (env.agt_watch.sqr != null) parts = {parts, "sqr "};
    if (env.agt_watch.drv != null) parts = {parts, "drv "};
    parts = {parts, "mon"};
    tav_check("1 items driven / items the monitor saw", $sformatf("%0d / %0d", env.agt.drv.n_items, env.agt.mon.n_seen), "23 / 23");
    tav_check("2 scoreboard: compared / mismatches", $sformatf("%0d / %0d", sb.n_cmp, sb.n_bad), "23 / 0");
    tav_check("3 last three results the scoreboard kept", last3, "1234 abcd / abcd 1234 / 1235 1233");
    tav_check("4 active agent / passive agent", parts, "sqr drv mon / mon");
    tav_check("5 items the passive monitor saw", $sformatf("%0d", env.agt_watch.mon.n_seen), "23");
    tav_check("6 scoreboards the monitor's port reaches", $sformatf("%0d", env.agt.mon.ap.size()), "1");
    `uvm_info("TAV_ENV3", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
  endfunction
endclass

// ---------------------------------------------------------------- top
module tav_top;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  initial #22 rst_n = 1;

  tav_pipe_if pif (.clk(clk), .rst_n(rst_n));
  tav_pipe    dut (.clk(clk), .rst_n(rst_n), .i_cf(pif.cf), .i_en(pif.enable),
                   .i_data1(pif.data_in1), .i_data2(pif.data_in2),
                   .o_data1(pif.data_out1), .o_data2(pif.data_out2));
  initial begin
    uvm_config_db#(virtual tav_pipe_if.DRV)::set(null, "tav_top", "vif", pif.DRV);
    uvm_config_db#(virtual tav_pipe_if.MON)::set(null, "tav_top", "vif", pif.MON);
    run_test("tav_env3_test");
  end
endmodule
