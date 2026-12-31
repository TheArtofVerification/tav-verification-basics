// The Art of Verification (theartofverification.com)
// CDC async FIFO bench with metastability injection. Run on Synopsys VCS X-2025.06-SP1, UVM 1.2 (EDA Playground), 31 Dec 2026
//
// Paste into the testbench.sv pane. Leave design.sv empty. Never edit this file:
// everything is chosen with switches. Synopsys VCS, UVM 1.2.
//
// COMPILE options (change what gets built)
//   +define+CDC_MSI          build the metastability injector in
//   +define+BUG_UNSYNCED     planted bug: full uses the raw read pointer
//   +define+BUG_BINARY       planted bug: read pointer crosses in binary
//
// RUN options (change one simulation)
//   +CDC_NO_MSI              injection off, only matters with CDC_MSI built in
//   +WPER_PS=8000            write clock period in ps, default 2500
//   +RPER_PS=3000            read clock period in ps, default 8000
//   +ntb_random_seed=2       VCS seed

`timescale 1ps/1ps


// tav_cdc_sync.sv
// Multi-stage synchronizer for ONE single-bit signal.
// async_in comes from another clock domain.
// sync_out is safe to use in the dst_clk domain.
module tav_cdc_sync #(
  parameter int      STAGES     = 2,       // 2 or 3, per your design rules
  parameter bit      CHECK_HOLD = 1'b1,    // 1: level signal, 0: Gray pointer bit
  parameter realtime MSI_WINDOW = 1000ps   // keep below both clock periods
) (
  input  logic dst_clk,                    // destination domain clock
  input  logic dst_rst_n,                  // destination active-low reset
  input  logic async_in,                   // crossing signal
  output logic sync_out                    // synchronized output
);
  logic [STAGES-1:0] sync_q;               // sync_q[0] may go metastable
  logic              d0;                   // value stage 0 captures

`ifdef CDC_MSI
  // ---------- simulation-only metastability injection ----------
  bit          msi_en = 1'b1;              // turn off with +CDC_NO_MSI
  bit          msi_risky;                  // input moved close to this edge
  bit          msi_late_now;               // 1 after a late capture
  int unsigned msi_late_cnt;               // late captures, for debug
  realtime     t_change;                   // when async_in last moved
  initial if ($test$plusargs("CDC_NO_MSI")) msi_en = 1'b0;
  always @(posedge async_in or negedge async_in) t_change = $realtime;
`endif

  always_ff @(posedge dst_clk or negedge dst_rst_n) begin
    if (!dst_rst_n) begin
      sync_q <= '0;
    end
    else begin
      d0 = async_in;                       // normal, on-time capture
`ifdef CDC_MSI
      // Only a change close to this edge can go metastable. Randomly keep
      // the OLD value. By the next edge the change is no longer recent, so
      // the capture is late by one cycle and never more.
      msi_risky = msi_en && (async_in !== sync_q[0])
                         && (($realtime - t_change) < MSI_WINDOW);
      msi_late_now <= 1'b0;
      if (msi_risky && ($urandom_range(0, 1) == 1)) begin
        d0            = sync_q[0];
        msi_late_now <= 1'b1;
        msi_late_cnt++;
      end
`endif
      sync_q <= {sync_q[STAGES-2:0], d0};  // shift the chain
    end
  end

  assign sync_out = sync_q[STAGES-1];      // only the settled value leaves
endmodule : tav_cdc_sync

// tav_cdc_async_fifo.sv : 16-deep async FIFO, Gray pointers cross both ways
module tav_cdc_async_fifo #(
  parameter int DW = 8,
  parameter int AW = 4
) (
  input  logic          wclk, wrst_n, wr_en,
  input  logic [DW-1:0] wdata,
  output logic          full,
  output logic [AW:0]   wr_level,          // fill level seen by the write side
  input  logic          rclk, rrst_n, rd_en,
  output logic [DW-1:0] rdata,
  output logic          empty
);
  logic [DW-1:0] mem [2**AW];
  logic [AW:0]   wptr_bin, wptr_gray, rptr_gray_sync;  // 1 extra wrap bit
  logic [AW:0]   rptr_bin, rptr_gray, wptr_gray_sync;
  logic [AW:0]   rptr_cross;               // what really crosses to wclk

  function automatic logic [AW:0] bin2gray(input logic [AW:0] b);
    return b ^ (b >> 1);                   // one bit changes per +1 step
  endfunction

  function automatic logic [AW:0] gray2bin(input logic [AW:0] g);
    logic [AW:0] b;
    b[AW] = g[AW];
    for (int i = AW-1; i >= 0; i--) b[i] = b[i+1] ^ g[i];
    return b;
  endfunction

  // ---------------- write domain ----------------
  always_ff @(posedge wclk or negedge wrst_n)
    if (!wrst_n) begin
      wptr_bin  <= '0;
      wptr_gray <= '0;
    end
    else if (wr_en && !full) begin
      wptr_bin  <= wptr_bin + 1'b1;
      wptr_gray <= bin2gray(wptr_bin + 1'b1);  // registered, never combinational
    end

  always_ff @(posedge wclk)
    if (wr_en && !full) mem[wptr_bin[AW-1:0]] <= wdata;

`ifdef BUG_BINARY
  assign rptr_cross = rptr_bin;            // several bits can change at once
  assign full       = (wptr_bin == {~rptr_gray_sync[AW], rptr_gray_sync[AW-1:0]});
  assign wr_level   = wptr_bin - rptr_gray_sync;
`else
  assign rptr_cross = rptr_gray;
  assign wr_level   = wptr_bin - gray2bin(rptr_gray_sync);
  `ifdef BUG_UNSYNCED
  assign full       = (wptr_gray == {~rptr_gray[AW:AW-1], rptr_gray[AW-2:0]});
  `else
  assign full       = (wptr_gray == {~rptr_gray_sync[AW:AW-1], rptr_gray_sync[AW-2:0]});
  `endif
`endif

  // ---------------- read domain ----------------
  always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) begin
      rptr_bin  <= '0;
      rptr_gray <= '0;
    end
    else if (rd_en && !empty) begin
      rptr_bin  <= rptr_bin + 1'b1;
      rptr_gray <= bin2gray(rptr_bin + 1'b1);
    end

  assign empty = (rptr_gray == wptr_gray_sync);
  assign rdata = mem[rptr_bin[AW-1:0]];    // valid whenever empty is 0

  // ---------------- the only two pointer crossings ----------------
  for (genvar i = 0; i <= AW; i++) begin : g_sync
    tav_cdc_sync #(.CHECK_HOLD(1'b0)) u_w2r (.dst_clk(rclk), .dst_rst_n(rrst_n),
      .async_in(wptr_gray[i]), .sync_out(wptr_gray_sync[i]));
    tav_cdc_sync #(.CHECK_HOLD(1'b0)) u_r2w (.dst_clk(wclk), .dst_rst_n(wrst_n),
      .async_in(rptr_cross[i]), .sync_out(rptr_gray_sync[i]));
  end
endmodule : tav_cdc_async_fifo

// tav_tb.sv : interfaces, UVM package and top

// ---------------- interfaces: one per clock domain ----------------
interface tav_fifo_wr_if (input logic wclk);
  logic       wrst_n;
  logic       wr_en;
  logic [7:0] wdata;
  logic       full;
  logic [4:0] wr_level;
  clocking drv_cb @(posedge wclk);
    output wr_en, wdata;
    input  full;
  endclocking
  clocking mon_cb @(posedge wclk);
    input wrst_n, wr_en, wdata, full, wr_level;
  endclocking
endinterface : tav_fifo_wr_if

interface tav_fifo_rd_if (input logic rclk);
  logic       rrst_n;
  logic       rd_en;
  logic [7:0] rdata;
  logic       empty;
  clocking drv_cb @(posedge rclk);
    output rd_en;
    input  empty;
  endclocking
  clocking mon_cb @(posedge rclk);
    input rrst_n, rd_en, rdata, empty;
  endclocking
endinterface : tav_fifo_rd_if

// ---------------- package with all UVM classes ----------------
package tav_cdc_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // One word crossing the FIFO. gap = idle clocks before the access.
  class tav_fifo_item extends uvm_sequence_item;
    rand bit [7:0]    data;
    rand int unsigned gap;
    constraint c_gap { gap dist {0 := 7, [1:3] :/ 3}; }
    `uvm_object_utils(tav_fifo_item)
    function new(string name = "tav_fifo_item");
      super.new(name);
    endfunction
  endclass : tav_fifo_item

  // Used on both sides: n accesses, with an optional wait before the first
  class tav_fifo_seq extends uvm_sequence #(tav_fifo_item);
    `uvm_object_utils(tav_fifo_seq)
    int unsigned n         = 300;
    int unsigned first_gap = 0;
    function new(string name = "tav_fifo_seq");
      super.new(name);
    endfunction
    task body();
      for (int unsigned i = 0; i < n; i++) begin
        req = tav_fifo_item::type_id::create("req");
        start_item(req);
        if (!req.randomize()) `uvm_error("RAND", "randomize failed")
        if (i == 0) req.gap = first_gap;
        finish_item(req);
      end
    endtask
  endclass : tav_fifo_seq

  // Write-side driver: runs only on wclk
  class tav_wr_driver extends uvm_driver #(tav_fifo_item);
    `uvm_component_utils(tav_wr_driver)
    virtual tav_fifo_wr_if vif;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_fifo_wr_if)::get(this, "", "wr_vif", vif))
        `uvm_fatal("NOVIF", "wr_vif not set")
    endfunction
    task run_phase(uvm_phase phase);
      wait (vif.wrst_n === 1'b1);
      @(vif.drv_cb);
      forever begin
        seq_item_port.get_next_item(req);
        repeat (req.gap) @(vif.drv_cb);
        vif.drv_cb.wr_en <= 1'b1;
        vif.drv_cb.wdata <= req.data;
        do @(vif.drv_cb); while (vif.drv_cb.full);   // hold until accepted
        vif.drv_cb.wr_en <= 1'b0;
        seq_item_port.item_done();
      end
    endtask
  endclass : tav_wr_driver

  // Read-side driver: runs only on rclk
  class tav_rd_driver extends uvm_driver #(tav_fifo_item);
    `uvm_component_utils(tav_rd_driver)
    virtual tav_fifo_rd_if vif;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_fifo_rd_if)::get(this, "", "rd_vif", vif))
        `uvm_fatal("NOVIF", "rd_vif not set")
    endfunction
    task run_phase(uvm_phase phase);
      wait (vif.rrst_n === 1'b1);
      @(vif.drv_cb);
      forever begin
        seq_item_port.get_next_item(req);
        repeat (req.gap) @(vif.drv_cb);
        vif.drv_cb.rd_en <= 1'b1;
        do @(vif.drv_cb); while (vif.drv_cb.empty);  // hold until a word is popped
        vif.drv_cb.rd_en <= 1'b0;
        seq_item_port.item_done();
      end
    endtask
  endclass : tav_rd_driver

  // Write-side monitor: reports every accepted write
  class tav_wr_monitor extends uvm_monitor;
    `uvm_component_utils(tav_wr_monitor)
    virtual tav_fifo_wr_if vif;
    uvm_analysis_port #(tav_fifo_item) ap;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_fifo_wr_if)::get(this, "", "wr_vif", vif))
        `uvm_fatal("NOVIF", "wr_vif not set")
    endfunction
    task run_phase(uvm_phase phase);
      tav_fifo_item t;
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.wrst_n && vif.mon_cb.wr_en && !vif.mon_cb.full) begin
          t = tav_fifo_item::type_id::create("t");
          t.data = vif.mon_cb.wdata;
          ap.write(t);                     // a word entered the FIFO
        end
      end
    endtask
  endclass : tav_wr_monitor

  // Read-side monitor: reports every word popped
  class tav_rd_monitor extends uvm_monitor;
    `uvm_component_utils(tav_rd_monitor)
    virtual tav_fifo_rd_if vif;
    uvm_analysis_port #(tav_fifo_item) ap;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_fifo_rd_if)::get(this, "", "rd_vif", vif))
        `uvm_fatal("NOVIF", "rd_vif not set")
    endfunction
    task run_phase(uvm_phase phase);
      tav_fifo_item t;
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.rrst_n && vif.mon_cb.rd_en && !vif.mon_cb.empty) begin
          t = tav_fifo_item::type_id::create("t");
          t.data = vif.mon_cb.rdata;
          ap.write(t);                     // a word left the FIFO
        end
      end
    endtask
  endclass : tav_rd_monitor

  // Cross-domain scoreboard: in-order queue, no cycle timing assumed.
  // CDC latency is allowed to wobble, data is not.
  `uvm_analysis_imp_decl(_wr)
  `uvm_analysis_imp_decl(_rd)
  class tav_cdc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(tav_cdc_scoreboard)
    uvm_analysis_imp_wr #(tav_fifo_item, tav_cdc_scoreboard) wr_imp;
    uvm_analysis_imp_rd #(tav_fifo_item, tav_cdc_scoreboard) rd_imp;
    bit [7:0]    expq[$];                  // words written, not yet read
    int unsigned n_wr, n_rd, n_err;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      wr_imp = new("wr_imp", this);
      rd_imp = new("rd_imp", this);
    endfunction
    function void write_wr(tav_fifo_item t);
      expq.push_back(t.data);
      n_wr++;
    endfunction
    function void write_rd(tav_fifo_item t);
      bit [7:0] exp;
      n_rd++;
      if (expq.size() == 0) begin
        `uvm_error("CDC_SB", $sformatf("Read 0x%0h but the model is empty (underflow or duplicate)", t.data))
        n_err++;
        return;
      end
      exp = expq.pop_front();
      if (t.data !== exp) begin
        `uvm_error("CDC_SB", $sformatf("Data mismatch: exp 0x%0h got 0x%0h (read #%0d)", exp, t.data, n_rd))
        n_err++;
      end
    endfunction
    function void check_phase(uvm_phase phase);
      super.check_phase(phase);
      if (n_wr == 0) `uvm_error("CDC_SB", "No traffic: this run proved nothing")
      if (expq.size() != 0) begin
        `uvm_error("CDC_SB", $sformatf("%0d words never came out (lost in crossing?)", expq.size()))
        n_err++;
      end
    endfunction
    function void report_phase(uvm_phase phase);
      `uvm_info("CDC_SB", $sformatf("writes=%0d reads=%0d errors=%0d", n_wr, n_rd, n_err), UVM_LOW)
    endfunction
  endclass : tav_cdc_scoreboard

  // Clock ratio and FIFO behaviour. Lives in tav_cdc_pkg, created in the env.
  class tav_cdc_cov extends uvm_component;
    `uvm_component_utils(tav_cdc_cov)
    virtual tav_fifo_wr_if vif;
    int          wper_ps, rper_ps;
    int unsigned ratio_x10;                // (wclk freq / rclk freq) * 10
    int unsigned level;                    // fill level seen by the write side
    bit          full_seen, drained;

    covergroup cg_ratio;
      option.per_instance = 1;
      cp_ratio: coverpoint ratio_x10 {
        bins slow_to_fast = {[1:9]};       // write slower than read
        bins near_equal   = {[10:11]};     // nearly the same, slow phase drift
        bins fast_to_slow = {[12:39]};
        bins very_fast    = {[40:1000]};   // 4x or more
      }
    endgroup

    covergroup cg_fifo;
      option.per_instance = 1;
      cp_level: coverpoint level {
        bins empty = {0};
        bins low   = {[1:4]};
        bins mid   = {[5:11]};
        bins high  = {[12:15]};
        bins full  = {16};
      }
      cp_full_then_empty: coverpoint drained {
        bins hit = {1};                    // went full, then drained to empty
      }
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg_ratio = new();
      cg_fifo  = new();
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_fifo_wr_if)::get(this, "", "wr_vif", vif))
        `uvm_fatal("NOVIF", "wr_vif not set")
      if (!uvm_config_db#(int)::get(this, "", "wper_ps", wper_ps) ||
          !uvm_config_db#(int)::get(this, "", "rper_ps", rper_ps))
        `uvm_fatal("NOCFG", "clock periods not set")
    endfunction

    task run_phase(uvm_phase phase);
      ratio_x10 = (10 * rper_ps) / wper_ps;
      cg_ratio.sample();                   // once per run
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.wrst_n !== 1'b1) continue;
        level = vif.mon_cb.wr_level;
        if (vif.mon_cb.full) full_seen = 1;
        drained = full_seen && (level == 0);
        cg_fifo.sample();                  // every write clock
      end
    endtask

    function void report_phase(uvm_phase phase);
      `uvm_info("CDC_COV", $sformatf("ratio_x10=%0d ratio=%0.1f%% fifo=%0.1f%%",
        ratio_x10, cg_ratio.get_coverage(), cg_fifo.get_coverage()), UVM_LOW)
    endfunction
  endclass : tav_cdc_cov

  // Environment: a driver, sequencer and monitor per clock domain
  class tav_cdc_env extends uvm_env;
    `uvm_component_utils(tav_cdc_env)
    uvm_sequencer #(tav_fifo_item) wsqr, rsqr;
    tav_wr_driver      wdrv;
    tav_rd_driver      rdrv;
    tav_wr_monitor     wmon;
    tav_rd_monitor     rmon;
    tav_cdc_scoreboard sb;
    tav_cdc_cov        cov;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      wsqr = uvm_sequencer#(tav_fifo_item)::type_id::create("wsqr", this);
      rsqr = uvm_sequencer#(tav_fifo_item)::type_id::create("rsqr", this);
      wdrv = tav_wr_driver::type_id::create("wdrv", this);
      rdrv = tav_rd_driver::type_id::create("rdrv", this);
      wmon = tav_wr_monitor::type_id::create("wmon", this);
      rmon = tav_rd_monitor::type_id::create("rmon", this);
      sb   = tav_cdc_scoreboard::type_id::create("sb", this);
      cov  = tav_cdc_cov::type_id::create("cov", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      wdrv.seq_item_port.connect(wsqr.seq_item_export);
      rdrv.seq_item_port.connect(rsqr.seq_item_export);
      wmon.ap.connect(sb.wr_imp);
      rmon.ap.connect(sb.rd_imp);
    endfunction
  endclass : tav_cdc_env

  // Writes start at once, reads wait 60 clocks, so the FIFO fills up first
  // and then drains.
  class tav_cdc_test extends uvm_test;
    `uvm_component_utils(tav_cdc_test)
    tav_cdc_env env;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = tav_cdc_env::type_id::create("env", this);
    endfunction
    task run_phase(uvm_phase phase);
      tav_fifo_seq wseq = tav_fifo_seq::type_id::create("wseq");
      tav_fifo_seq rseq = tav_fifo_seq::type_id::create("rseq");
      rseq.first_gap = 60;
      phase.raise_objection(this);
      fork
        wseq.start(env.wsqr);
        rseq.start(env.rsqr);
      join
      #200ns;                              // let the last pointers cross back
      phase.drop_objection(this);
    endtask
  endclass : tav_cdc_test
endpackage : tav_cdc_pkg

// ---------------- top: two unrelated clocks ----------------
module tav_tb_top;
  import uvm_pkg::*;
  import tav_cdc_pkg::*;
  `include "uvm_macros.svh"
  logic wclk = 0, rclk = 0;
  int   wper_ps, rper_ps;

  initial begin
    // Pick periods per run so many clock ratios get exercised across seeds
    if (!$value$plusargs("WPER_PS=%d", wper_ps)) wper_ps = 2500;  // 400 MHz
    if (!$value$plusargs("RPER_PS=%d", rper_ps)) rper_ps = 8000;  // 125 MHz
    uvm_config_db#(int)::set(null, "*", "wper_ps", wper_ps);
    uvm_config_db#(int)::set(null, "*", "rper_ps", rper_ps);
    fork
      forever #(wper_ps/2 + $urandom_range(0, 40) - 20) wclk = ~wclk;
      begin
        #($urandom_range(1, 1000));        // random phase between the domains
        forever #(rper_ps/2 + $urandom_range(0, 40) - 20) rclk = ~rclk;
      end
    join_none                              // +/-20 ps jitter keeps phase moving
  end

  tav_fifo_wr_if wif (wclk);
  tav_fifo_rd_if rif (rclk);

  tav_cdc_async_fifo #(.DW(8), .AW(4)) dut (
    .wclk(wclk), .wrst_n(wif.wrst_n), .wr_en(wif.wr_en), .wdata(wif.wdata),
    .full(wif.full), .wr_level(wif.wr_level),
    .rclk(rclk), .rrst_n(rif.rrst_n), .rd_en(rif.rd_en), .rdata(rif.rdata),
    .empty(rif.empty));

  initial begin                            // each reset is released on its own clock
    wif.wrst_n = 1'b0;  wif.wr_en = 1'b0;  wif.wdata = '0;
    repeat (5) @(posedge wclk);
    wif.wrst_n <= 1'b1;
  end
  initial begin
    rif.rrst_n = 1'b0;  rif.rd_en = 1'b0;
    repeat (5) @(posedge rclk);
    rif.rrst_n <= 1'b1;
  end

  initial begin                            // says which run this is
    string dut_name, inj;
    dut_name = "CORRECT FIFO";
    inj      = "OFF";
`ifdef BUG_UNSYNCED
    dut_name = "BUG_UNSYNCED (full uses the raw read pointer)";
`endif
`ifdef BUG_BINARY
    dut_name = "BUG_BINARY (read pointer crosses in binary)";
`endif
`ifdef CDC_MSI
    inj = $test$plusargs("CDC_NO_MSI") ? "OFF" : "ON";
`endif
    `uvm_info("TAV_RUN", $sformatf("===== %s, injection %s =====", dut_name, inj), UVM_NONE)
  end

  initial begin                            // tick "Open EPWave after run"
    $dumpfile("dump.vcd");
    $dumpvars(0, tav_tb_top);
  end

  initial begin
    uvm_config_db#(virtual tav_fifo_wr_if)::set(null, "*", "wr_vif", wif);
    uvm_config_db#(virtual tav_fifo_rd_if)::set(null, "*", "rd_vif", rif);
    run_test("tav_cdc_test");
  end
endmodule : tav_tb_top

// tav_cdc_sync_sva.sv : checks for the single-bit synchronizer and its source
module tav_cdc_sync_sva #(
  parameter int STAGES     = 2,
  parameter bit CHECK_HOLD = 1'b1          // 0 for Gray pointer bits
) (
  input logic dst_clk, dst_rst_n,
  input logic async_in, sync_out
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  if (CHECK_HOLD) begin : g_level
    // 1. A new value must hold for STAGES more destination edges,
    //    otherwise a short pulse can be missed entirely.
    a_src_stable: assert property (
      @(posedge dst_clk) disable iff (!dst_rst_n)
        $changed(async_in) |=> $stable(async_in) [*STAGES])
      else `uvm_error("CDC_SVA", "async_in changed again too soon")

    // 2. The new value comes out after STAGES edges, or STAGES+1 when
    //    metastability injection made the capture late.
    a_seen_in_time: assert property (
      @(posedge dst_clk) disable iff (!dst_rst_n)
        $changed(async_in) |->
          (##STAGES     (sync_out == $past(async_in, STAGES))) or
          (##(STAGES+1) (sync_out == $past(async_in, STAGES+1))))
      else `uvm_error("CDC_SVA", "change did not reach sync_out in time")
  end

  // 3. Output is never X once out of reset
  a_no_x: assert property (
    @(posedge dst_clk) disable iff (!dst_rst_n) !$isunknown(sync_out))
    else `uvm_error("CDC_SVA", "sync_out is X")
endmodule : tav_cdc_sync_sva

bind tav_cdc_sync tav_cdc_sync_sva #(.STAGES(STAGES), .CHECK_HOLD(CHECK_HOLD))
  u_tav_cdc_sync_sva (.*);

// Async FIFO rules, bound to the real signal names in tav_cdc_async_fifo
module tav_cdc_fifo_sva #(parameter int AW = 4) (
  input logic        wclk, wrst_n, wr_en, full,
  input logic        rclk, rrst_n, rd_en, empty,
  input logic [AW:0] wptr_bin, wptr_gray, wr_level,
  input logic [AW:0] rptr_bin, rptr_gray
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Gray pointers: at most one bit changes per source clock
  a_wgray_onehot: assert property (@(posedge wclk) disable iff (!wrst_n)
    $onehot0(wptr_gray ^ $past(wptr_gray)))
    else `uvm_error("CDC_SVA", "wptr_gray changed more than one bit")
  a_rgray_onehot: assert property (@(posedge rclk) disable iff (!rrst_n)
    $onehot0(rptr_gray ^ $past(rptr_gray)))
    else `uvm_error("CDC_SVA", "rptr_gray changed more than one bit")

  // A write while full, or a read while empty, must not move the pointer
  a_no_overflow: assert property (@(posedge wclk) disable iff (!wrst_n)
    full && wr_en |=> $stable(wptr_bin))
    else `uvm_error("CDC_SVA", "write accepted while full")
  a_no_underflow: assert property (@(posedge rclk) disable iff (!rrst_n)
    empty && rd_en |=> $stable(rptr_bin))
    else `uvm_error("CDC_SVA", "read accepted while empty")
  a_level_legal: assert property (@(posedge wclk) disable iff (!wrst_n)
    wr_level <= 2**AW)
    else `uvm_error("CDC_SVA", "more words stored than the FIFO can hold")
endmodule : tav_cdc_fifo_sva

bind tav_cdc_async_fifo tav_cdc_fifo_sva #(.AW(AW)) u_tav_cdc_fifo_sva (.*);

// Req/ack handshake (4-phase), bound on the source side
module tav_cdc_hs_sva #(parameter int DW = 32) (
  input logic src_clk, src_rst_n, req, ack_synced,
  input logic [DW-1:0] data
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  a_data_stable: assert property (@(posedge src_clk) disable iff (!src_rst_n)
    req && !$rose(req) |-> $stable(data))
    else `uvm_error("CDC_SVA", "data moved while req was high")
  a_req_held: assert property (@(posedge src_clk) disable iff (!src_rst_n)
    $fell(req) |-> $past(ack_synced))
    else `uvm_error("CDC_SVA", "req dropped before ack arrived")
  a_no_early_req: assert property (@(posedge src_clk) disable iff (!src_rst_n)
    $rose(req) |-> !$past(ack_synced))
    else `uvm_error("CDC_SVA", "new req before the old ack dropped")
endmodule : tav_cdc_hs_sva

// Pulse synchronizer: one destination pulse for every source pulse.
// Plain binary counters on each side. The checker is simulation only, so
// reading src_cnt from dst_clk here is safe: a source pulse is always counted
// at least one full synchronizer delay before its destination pulse.
module tav_cdc_pulse_sva (
  input logic src_clk, src_rst_n, src_pulse,
  input logic dst_clk, dst_rst_n, dst_pulse
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  int unsigned src_cnt, dst_cnt;

  always_ff @(posedge src_clk or negedge src_rst_n)
    if (!src_rst_n)     src_cnt <= 0;
    else if (src_pulse) src_cnt <= src_cnt + 1;
  always_ff @(posedge dst_clk or negedge dst_rst_n)
    if (!dst_rst_n)     dst_cnt <= 0;
    else if (dst_pulse) dst_cnt <= dst_cnt + 1;

  a_pulse_no_extra: assert property (@(posedge dst_clk) disable iff (!dst_rst_n)
    dst_cnt <= src_cnt)
    else `uvm_error("CDC_SVA", "more destination pulses than source pulses")

  final                                    // end of test: nothing was lost
    if (dst_cnt != src_cnt)
      `uvm_error("CDC_SVA", $sformatf("src pulses=%0d dst pulses=%0d", src_cnt, dst_cnt))
endmodule : tav_cdc_pulse_sva

// Bound to every synchronizer: did injection really happen on THIS crossing?
// Sampled on negedge, after the posedge decision has settled.
`ifdef CDC_MSI
module tav_cdc_msi_cov (
  input logic        dst_clk, msi_risky, msi_late_now,
  input int unsigned msi_late_cnt
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  covergroup cg_msi @(negedge dst_clk);
    option.per_instance = 1;
    cp_capture: coverpoint {msi_risky, msi_late_now} {
      bins on_time = {2'b10};              // risky edge, new value captured
      bins late    = {2'b11};              // risky edge, old value kept
    }
  endgroup
  cg_msi u_cg_msi = new();

  final                                    // proof that injection really fired
    `uvm_info("CDC_MSI", $sformatf("%m late captures=%0d", msi_late_cnt), UVM_LOW)
endmodule : tav_cdc_msi_cov

bind tav_cdc_sync tav_cdc_msi_cov u_tav_cdc_msi_cov (.*);
`endif
