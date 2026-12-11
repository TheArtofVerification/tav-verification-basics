// tav_env4_uvm.sv : UVM environment part 4 - package, coverage, base test, three tests, config_db wiring (UVM 1.2)
// The Art of Verification | theartofverification.com
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is new in part 4:
//   tav_pipe_pkg          every class in one package; the design, interface and top stay outside
//   tav_pipe_coverage     a uvm_subscriber with a covergroup on cf and the data corners
//   tav_pipe_rand_seq     reads its item count from uvm_config_db, through its sequencer
//   tav_pipe_corner_seq   the same sequence, with 0x0000 and 0xFFFF weighted in
//   tav_base_test         builds the env and the sequence, runs it, checks the results
//   tav_long_test         50 items, set through uvm_config_db
//   tav_corner_test       swaps the sequence with a factory override
//   tav_top               sets the interface once, with a wildcard path, and calls run_test()
//
// Pick the test with +UVM_TESTNAME (no option runs tav_base_test):
//   +UVM_TESTNAME=tav_base_test     20 random items
//   +UVM_TESTNAME=tav_long_test     50 random items
//   +UVM_TESTNAME=tav_corner_test   30 items with data corners
//
// Planted bugs:
//   +BUG=1   tav_top sets the interface without the wildcard        (any test: UVM_FATAL at 0 ns)
//   +BUG=2   tav_long_test spells the config field "n_item"          (runs 20 items, not 50)
//   +BUG=3   tav_long_test forgets super.build_phase()               (no env, no sequence: VCS stops)
//   +BUG=4   tav_corner_test sets the override after the base test created the sequence (no corners)

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// ---------------------------------------------------------------- the design (part 1)
module tav_pipe (input  logic        clk, rst_n,
                 input  logic [1:0]  i_cf,
                 input  logic        i_en,
                 input  logic [15:0] i_data1, i_data2,
                 output logic [15:0] o_data1, o_data2);
  always @(posedge clk) begin
    if (!rst_n) begin
      o_data1 <= '0; o_data2 <= '0;
    end
    else if (i_en) begin
      case (i_cf)
        2'b00:   begin o_data1 <= i_data1;           o_data2 <= i_data2;           end  // pass
        2'b01:   begin o_data1 <= i_data2;           o_data2 <= i_data1;           end  // swap
        2'b10:   begin o_data1 <= i_data1 + i_data2; o_data2 <= i_data1 - i_data2; end  // add / sub
        default: begin o_data1 <= '0;                o_data2 <= '0;                end
      endcase
    end
  end
endmodule

// ---------------------------------------------------------------- the interface (part 3)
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

  clocking mon_cb @(posedge clk);                    // inputs only, sampled just before the edge
    default input #1step;
    input cf, enable, data_in1, data_in2, data_out1, data_out2;
  endclocking

  modport DRV (clocking drv_cb, input clk, rst_n);
  modport MON (clocking mon_cb, input clk, rst_n);
endinterface

// ---------------------------------------------------------------- the package (new): every class lives here
package tav_pipe_pkg;
  import uvm_pkg::*;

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

  // ---------------------------------------------------------------- the driver (part 3)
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

  // ---------------------------------------------------------------- the monitor (part 3)
  class tav_pipe_monitor extends uvm_monitor;
    `uvm_component_utils(tav_pipe_monitor)
    virtual tav_pipe_if.MON vif;
    uvm_analysis_port #(tav_pipe_item) ap;
    int n_seen;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_pipe_if.MON)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_NOVIF", {"no virtual interface set for ", get_full_name(), ".vif"})
    endfunction

    task run_phase(uvm_phase phase);
      tav_pipe_item tr;
      wait (vif.rst_n === 1'b1);
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.enable !== 1'b1) continue;     // idle cycle: nothing to record
        tr = tav_pipe_item::type_id::create("tr");    // a new object for every item
        tr.cf       = vif.mon_cb.cf;                  // the design took these on this edge
        tr.data_in1 = vif.mon_cb.data_in1;
        tr.data_in2 = vif.mon_cb.data_in2;
        @(vif.mon_cb);                                // the result, one edge later
        tr.data_out1 = vif.mon_cb.data_out1;
        tr.data_out2 = vif.mon_cb.data_out2;
        n_seen++;
        ap.write(tr);
      end
    endtask
  endclass

  // ---------------------------------------------------------------- the agent (part 3)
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

  // ---------------------------------------------------------------- the scoreboard (part 3)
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

  // ---------------------------------------------------------------- coverage (new)
  class tav_pipe_coverage extends uvm_subscriber #(tav_pipe_item);
    `uvm_component_utils(tav_pipe_coverage)
    tav_pipe_item tr;

    covergroup cg;
      cp_cf: coverpoint tr.cf {
        bins pass = {2'b00}; bins swap = {2'b01}; bins addsub = {2'b10};
        illegal_bins zero = {2'b11};                   // the item constraint forbids it
      }
      cp_d1: coverpoint tr.data_in1 { bins zero = {16'h0000}; bins max = {16'hFFFF}; bins other = {[16'h0001:16'hFFFE]}; }
      cp_d2: coverpoint tr.data_in2 { bins zero = {16'h0000}; bins max = {16'hFFFF}; bins other = {[16'h0001:16'hFFFE]}; }
      x_cf_d1: cross cp_cf, cp_d1;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg = new();
    endfunction

    function void write(tav_pipe_item t);
      tr = t;
      cg.sample();
    endfunction
  endclass

  // ---------------------------------------------------------------- the env (part 3, plus coverage)
  class tav_pipe_env extends uvm_env;
    `uvm_component_utils(tav_pipe_env)
    tav_pipe_agent      agt;
    tav_pipe_scoreboard sb;
    tav_pipe_coverage   cov;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agt = tav_pipe_agent::type_id::create("agt", this);
      sb  = tav_pipe_scoreboard::type_id::create("sb", this);
      cov = tav_pipe_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.ap.connect(sb.item_imp);
      agt.ap.connect(cov.analysis_export);             // one port, two listeners
    endfunction
  endclass

  // ---------------------------------------------------------------- the sequences
  // The item count comes from uvm_config_db, looked up through the sequencer this sequence runs on
  class tav_pipe_rand_seq extends uvm_sequence #(tav_pipe_item);
    `uvm_object_utils(tav_pipe_rand_seq)
    int n = 20;                                        // default when nobody sets n_items
    function new(string name = "tav_pipe_rand_seq");
      super.new(name);
    endfunction
    task pre_body();
      if (!uvm_config_db#(int)::get(m_sequencer, "", "n_items", n))
        `uvm_info("TAV_SEQ", $sformatf("no n_items set for %s, using %0d", m_sequencer.get_full_name(), n), UVM_LOW)
    endtask
    virtual function void tav_rand(tav_pipe_item it);
      if (!it.randomize()) `uvm_error("TAV_SEQ", "randomize failed")
    endfunction
    task body();
      repeat (n) begin
        req = tav_pipe_item::type_id::create("req");
        start_item(req);
        tav_rand(req);
        finish_item(req);
      end
    endtask
  endclass

  // Same sequence, with each data field 0x0000, 0xFFFF or anything else, one third each
  class tav_pipe_corner_seq extends tav_pipe_rand_seq;
    `uvm_object_utils(tav_pipe_corner_seq)
    function new(string name = "tav_pipe_corner_seq");
      super.new(name);
    endfunction
    virtual function void tav_rand(tav_pipe_item it);
      if (!it.randomize() with {
            data_in1 dist { 16'h0000 :/ 1, 16'hFFFF :/ 1, [16'h0001:16'hFFFE] :/ 1 };
            data_in2 dist { 16'h0000 :/ 1, 16'hFFFF :/ 1, [16'h0001:16'hFFFE] :/ 1 }; })
        `uvm_error("TAV_SEQ", "corner randomize failed")
    endfunction
  endclass

  // ---------------------------------------------------------------- the base test (new)
  class tav_base_test extends uvm_test;
    `uvm_component_utils(tav_base_test)
    tav_pipe_env      env;
    tav_pipe_rand_seq seq;
    string exp_seq = "tav_pipe_rand_seq";              // what each test expects; derived tests change these
    int    exp_n   = 20;
    int    tav_bug, tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'($value$plusargs("BUG=%d", tav_bug));
      env = tav_pipe_env::type_id::create("env", this);
      seq = tav_pipe_rand_seq::type_id::create("seq"); // the factory decides the real class
      uvm_top.set_timeout(20us, 1);
    endfunction

    function void end_of_elaboration_phase(uvm_phase phase);
      `uvm_info("TAV_TEST", $sformatf("running %s with sequence class %s", get_type_name(), seq.get_type_name()), UVM_LOW)
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      phase.phase_done.set_drain_time(this, 20ns);
      seq.start(env.agt.sqr);
      phase.drop_objection(this);
    endtask

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_TEST", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_TEST", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    virtual function void tav_extra_checks();          // derived tests add their own
    endfunction

    function void report_phase(uvm_phase phase);
      tav_pipe_coverage cov = env.cov;
      tav_check("1 sequence class / items in the sequence", $sformatf("%s / %0d", seq.get_type_name(), seq.n),
                $sformatf("%s / %0d", exp_seq, exp_n));
      tav_check("2 driven / compared / mismatches",
                $sformatf("%0d / %0d / %0d", env.agt.drv.n_items, env.sb.n_cmp, env.sb.n_bad),
                $sformatf("%0d / %0d / 0", exp_n, exp_n));
      tav_check("3 cf coverage", $sformatf("%0.2f", cov.cg.cp_cf.get_coverage()), "100.00");
      tav_extra_checks();
      `uvm_info("TAV_TEST", $sformatf("coverage: data_in1 %0.2f%%, data_in2 %0.2f%%, cf x data_in1 %0.2f%%, whole group %0.2f%%",
                cov.cg.cp_d1.get_coverage(), cov.cg.cp_d2.get_coverage(), cov.cg.x_cf_d1.get_coverage(), cov.cg.get_coverage()), UVM_NONE)
      `uvm_info("TAV_TEST", $sformatf("%s checks: %0d pass, %0d fail", get_type_name(), tav_pass, tav_fail), UVM_NONE)
    endfunction
  endclass

  // ---------------------------------------------------------------- tav_long_test: a setting from above
  class tav_long_test extends tav_base_test;
    `uvm_component_utils(tav_long_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      exp_n = 50;
    endfunction
    function void build_phase(uvm_phase phase);
      int b;
      void'($value$plusargs("BUG=%d", b));
      if (b == 2) uvm_config_db#(int)::set(this, "env.agt.sqr", "n_item", 50);   // BUG=2: one letter short
      else        uvm_config_db#(int)::set(this, "env.agt.sqr", "n_items", 50);
      if (b != 3) super.build_phase(phase);            // BUG=3: forgotten, so no env and no sequence
    endfunction
  endclass

  // ---------------------------------------------------------------- tav_corner_test: a factory override
  class tav_corner_test extends tav_base_test;
    `uvm_component_utils(tav_corner_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      exp_seq = "tav_pipe_corner_seq";
      exp_n   = 30;
    endfunction
    function void build_phase(uvm_phase phase);
      int b;
      void'($value$plusargs("BUG=%d", b));
      uvm_config_db#(int)::set(this, "env.agt.sqr", "n_items", 30);
      if (b == 4) begin                                // BUG=4: the base test has already created seq
        super.build_phase(phase);
        tav_pipe_rand_seq::type_id::set_type_override(tav_pipe_corner_seq::get_type());
      end
      else begin                                       // override first, then let the base test create
        tav_pipe_rand_seq::type_id::set_type_override(tav_pipe_corner_seq::get_type());
        super.build_phase(phase);
      end
    endfunction
    virtual function void tav_extra_checks();
      tav_check("4 data_in1 / data_in2 corner coverage",
                $sformatf("%0.2f / %0.2f", env.cov.cg.cp_d1.get_coverage(), env.cov.cg.cp_d2.get_coverage()), "100.00 / 100.00");
    endfunction
  endclass

endpackage

// ---------------------------------------------------------------- top
module tav_top;
  import tav_pipe_pkg::*;
  logic clk = 0, rst_n = 0;
  int tav_bug;
  always #5 clk = ~clk;
  initial #22 rst_n = 1;

  tav_pipe_if pif (.clk(clk), .rst_n(rst_n));
  tav_pipe    dut (.clk(clk), .rst_n(rst_n), .i_cf(pif.cf), .i_en(pif.enable),
                   .i_data1(pif.data_in1), .i_data2(pif.data_in2),
                   .o_data1(pif.data_out1), .o_data2(pif.data_out2));
  initial begin
    void'($value$plusargs("BUG=%d", tav_bug));
    if (tav_bug == 1) begin                          // BUG=1: no wildcard, so only "agt" itself matches
      uvm_config_db#(virtual tav_pipe_if.DRV)::set(null, "uvm_test_top.env.agt", "vif", pif.DRV);
      uvm_config_db#(virtual tav_pipe_if.MON)::set(null, "uvm_test_top.env.agt", "vif", pif.MON);
    end
    else begin                                       // the driver and the monitor both sit below agt
      uvm_config_db#(virtual tav_pipe_if.DRV)::set(null, "uvm_test_top.env.agt.*", "vif", pif.DRV);
      uvm_config_db#(virtual tav_pipe_if.MON)::set(null, "uvm_test_top.env.agt.*", "vif", pif.MON);
    end
    run_test("tav_base_test");                       // +UVM_TESTNAME on the command line wins
  end
endmodule
