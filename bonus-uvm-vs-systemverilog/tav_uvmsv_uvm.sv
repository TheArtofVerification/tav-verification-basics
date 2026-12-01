// tav_uvmsv_uvm.sv : the same memory test in UVM, each advantage as a self-check (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_mem / tav_mem_if         the same tiny memory as the simple example, behind an interface
//   tav_item, tav_wr_rd_seq      the transaction and a sequence (stimulus lives here, not in the test)
//   tav_drv, tav_mon, tav_agent  a reusable agent (active or passive)
//   tav_sb, tav_sb_verbose       a scoreboard, and a child of it swapped in by the factory
//   tav_env, tav_uvmsv_test      the environment and the test: 7 self-checks
//
// Run options:
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   the monitor samples read data one clock too early, so the scoreboard sees 2 mismatches (check 3 fails)

`timescale 1ns/1ns
`include "uvm_macros.svh"

module tav_mem (input logic clk, en, wr, input logic [7:0] addr, wdata, output bit [7:0] rdata);
  bit [7:0] mem [256];
  always @(posedge clk) begin
    if (en &&  wr) mem[addr] <= wdata;
    if (en && !wr) rdata     <= mem[addr];
  end
endmodule

interface tav_mem_if (input logic clk);
  logic en = 0, wr = 0;
  logic [7:0] addr, wdata;
  bit   [7:0] rdata;
endinterface

package tav_uvmsv_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  string tav_trace;                                   // phase order, filled by the test

  class tav_item extends uvm_sequence_item;
    `uvm_object_utils(tav_item)
    bit       wr;
    bit [7:0] addr, data;
    function new(string name = "tav_item"); super.new(name); endfunction
    function string convert2string();
      return $sformatf("%s addr=%h data=%h", wr ? "WR" : "RD", addr, data);
    endfunction
  endclass

  // Advantage: stimulus lives in a sequence, and its length comes from config_db
  class tav_wr_rd_seq extends uvm_sequence #(tav_item);
    `uvm_object_utils(tav_wr_rd_seq)
    int tav_num = 2;
    function new(string name = "tav_wr_rd_seq"); super.new(name); endfunction
    task body();
      tav_item it;
      // config_db, looked up through the sequencer's path (uvm_test_top.env.agt.seqr)
      void'(uvm_config_db#(int)::get(m_sequencer, "", "tav_num", tav_num));
      for (int i = 0; i < tav_num; i++) begin
        it = tav_item::type_id::create("it");
        start_item(it);
        it.wr = (i < tav_num / 2);                      // first half writes, second half reads
        it.addr = 8'h10 * ((i % (tav_num / 2)) + 1);
        it.data = it.wr ? (8'hA0 + i) : 8'h00;
        finish_item(it);
      end
    endtask
  endclass

  class tav_drv extends uvm_driver #(tav_item);
    `uvm_component_utils(tav_drv)
    virtual tav_mem_if vif;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db#(virtual tav_mem_if)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_DRV", "no virtual interface in config_db")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        seq_item_port.get_next_item(req);
        @(negedge vif.clk) vif.en = 1; vif.wr = req.wr; vif.addr = req.addr; vif.wdata = req.data;
        @(negedge vif.clk) vif.en = 0;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class tav_mon extends uvm_monitor;
    `uvm_component_utils(tav_mon)
    virtual tav_mem_if vif;
    uvm_analysis_port #(tav_item) ap;
    int tav_bug;
    function new(string name, uvm_component parent); super.new(name, parent); ap = new("ap", this); endfunction
    function void build_phase(uvm_phase phase);
      void'(uvm_config_db#(virtual tav_mem_if)::get(this, "", "vif", vif));
      void'($value$plusargs("BUG=%d", tav_bug));
    endfunction
    task run_phase(uvm_phase phase);
      tav_item it;
      forever begin
        @(posedge vif.clk);
        if (vif.en) begin
          it = tav_item::type_id::create("it");
          it.wr = vif.wr; it.addr = vif.addr; it.data = vif.wdata;
          if (!it.wr) begin
            if (tav_bug != 1) @(posedge vif.clk);       // read data is ready one clock later
            it.data = vif.rdata;                        // BUG=1: sampled one clock too early
          end
          `uvm_info("TAV_MON", it.convert2string(), UVM_MEDIUM)
          `uvm_info("TAV_DBG", "debug detail, hidden at the default verbosity", UVM_HIGH)
          ap.write(it);
        end
      end
    endtask
  endclass

  // Advantage: one agent, reused active or passive
  class tav_agent extends uvm_agent;
    `uvm_component_utils(tav_agent)
    tav_drv drv;
    uvm_sequencer #(tav_item) seqr;
    tav_mon mon;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);                         // reads is_active from config_db
      mon = tav_mon::type_id::create("mon", this);
      if (get_is_active() == UVM_ACTIVE) begin
        drv  = tav_drv::type_id::create("drv", this);
        seqr = uvm_sequencer#(tav_item)::type_id::create("seqr", this);
      end
    endfunction
    function void connect_phase(uvm_phase phase);
      if (get_is_active() == UVM_ACTIVE) drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction
  endclass

  class tav_sb extends uvm_scoreboard;
    `uvm_component_utils(tav_sb)
    uvm_analysis_imp #(tav_item, tav_sb) imp;
    bit [7:0] tav_model [bit [7:0]];
    int tav_items, tav_reads, tav_mismatch;
    function new(string name, uvm_component parent); super.new(name, parent); imp = new("imp", this); endfunction
    virtual function void write(tav_item t);
      tav_items++;
      if (t.wr) tav_model[t.addr] = t.data;
      else begin
        tav_reads++;
        if (tav_model[t.addr] != t.data) begin
          tav_mismatch++;
          `uvm_info("TAV_SB", $sformatf("MISMATCH read %h: got %h, expected %h", t.addr, t.data, tav_model[t.addr]), UVM_LOW)
        end
      end
    endfunction
  endclass

  // Advantage: a child class the factory can put in place of tav_sb, without editing tav_env
  class tav_sb_verbose extends tav_sb;
    `uvm_component_utils(tav_sb_verbose)
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
  endclass

  class tav_env extends uvm_env;
    `uvm_component_utils(tav_env)
    tav_agent agt, agt_passive;
    tav_sb    sb;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase);
      agt         = tav_agent::type_id::create("agt", this);
      agt_passive = tav_agent::type_id::create("agt_passive", this);
      sb          = tav_sb::type_id::create("sb", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(sb.imp);
    endfunction
  endclass

  class tav_uvmsv_test extends uvm_test;
    `uvm_component_utils(tav_uvmsv_test)
    tav_env       env;
    tav_wr_rd_seq seq;
    int tav_pass, tav_fail;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      tav_trace = {tav_trace, "build "};
      uvm_config_db#(int)::set(this, "env.*", "tav_num", 4);                                // config reaches deep
      uvm_config_db#(uvm_active_passive_enum)::set(this, "env.agt_passive", "is_active", UVM_PASSIVE);
      tav_sb::type_id::set_type_override(tav_sb_verbose::get_type());                      // factory swap
      env = tav_env::type_id::create("env", this);
    endfunction
    function void connect_phase(uvm_phase phase);       tav_trace = {tav_trace, "connect "}; endfunction
    function void end_of_elaboration_phase(uvm_phase phase); tav_trace = {tav_trace, "eoe "}; endfunction

    task run_phase(uvm_phase phase);
      tav_trace = {tav_trace, "run"};
      phase.raise_objection(this);
      seq = tav_wr_rd_seq::type_id::create("seq");
      seq.start(env.agt.seqr);                           // the sequence reads tav_num itself
      #20;                                               // let the last read reach the scoreboard
      phase.drop_objection(this);
    endtask

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_UVMSV", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_UVMSV", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    function void report_phase(uvm_phase phase);
      uvm_report_server rs = uvm_report_server::get_server();
      string drv_s, mon_s;                               // string variables: no padding from ? :
      tav_check("1 phase order", tav_trace, "build connect eoe run");
      tav_check("2 sequence length from config_db", $sformatf("%0d", seq.tav_num), "4");
      tav_check("3 scoreboard items / reads / mismatches",
                $sformatf("%0d / %0d / %0d", env.sb.tav_items, env.sb.tav_reads, env.sb.tav_mismatch), "4 / 2 / 0");
      drv_s = (env.agt_passive.drv == null) ? "none" : "built";
      mon_s = (env.agt_passive.mon == null) ? "none" : "built";
      tav_check("4 passive agent: driver / monitor", $sformatf("%s / %s", drv_s, mon_s), "none / built");
      tav_check("5 factory: scoreboard type", env.sb.get_type_name(), "tav_sb_verbose");
      // 2 monitors (active and passive agent) x 4 transactions; UVM_HIGH is filtered at the default verbosity
      tav_check("6 TAV_MON shown (2 monitors) / TAV_DBG (UVM_HIGH) shown",
                $sformatf("%0d / %0d", rs.get_id_count("TAV_MON"), rs.get_id_count("TAV_DBG")), "8 / 0");
      tav_check("7 driver got its virtual interface", (env.agt.drv.vif == null) ? "no" : "yes", "yes");
      `uvm_info("TAV_UVMSV", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
    endfunction
  endclass
endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_uvmsv_pkg::*;
  logic clk = 0;
  always #5 clk = ~clk;

  tav_mem_if vif (clk);
  tav_mem    u_mem (.clk, .en(vif.en), .wr(vif.wr), .addr(vif.addr), .wdata(vif.wdata), .rdata(vif.rdata));

  initial begin
    uvm_config_db#(virtual tav_mem_if)::set(null, "uvm_test_top.env.*", "vif", vif);
    run_test("tav_uvmsv_test");
  end
endmodule
