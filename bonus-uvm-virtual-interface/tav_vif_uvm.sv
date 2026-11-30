// tav_vif_uvm.sv : passing a virtual interface with uvm_config_db, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tb_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   the design       tav_apb_slave: a tiny APB slave, 16 x 32-bit registers, zero wait states
//   the interface    tav_apb_if: APB pins, drv_cb and mon_cb clocking blocks, drv_mp and mon_mp modports
//   the UVM bench    item, write-then-read sequence, driver, monitor, scoreboard, agent, env, test
//   the top          tb_top: clock, reset, interface instance, and the one uvm_config_db set() call
//
// Order matters: the interface and package must come before tb_top, or VCS reports
// Error-[SV-LCM-PND] Package not defined.

`include "uvm_macros.svh"

// ================================ the design ================================
module tav_apb_slave (
  input  logic        pclk,
  input  logic        presetn,
  input  logic        psel,
  input  logic        penable,
  input  logic        pwrite,
  input  logic [7:0]  paddr,
  input  logic [31:0] pwdata,
  output logic [31:0] prdata,
  output logic        pready
);
  logic [31:0] tav_regs [16];

  assign pready = 1'b1;

  always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      foreach (tav_regs[i]) tav_regs[i] <= '0;
      prdata <= '0;
    end
    else if (psel && !penable && !pwrite) begin
      // Setup phase of a read: put data on prdata for the access phase
      prdata <= tav_regs[paddr[5:2]];
    end
    else if (psel && penable && pwrite) begin
      // Access phase of a write: store the data
      tav_regs[paddr[5:2]] <= pwdata;
    end
  end
endmodule

// ================================ the interface ================================
interface tav_apb_if (input logic pclk);
  logic        presetn;
  logic [7:0]  paddr;
  logic        psel;
  logic        penable;
  logic        pwrite;
  logic [31:0] pwdata;
  logic [31:0] prdata;
  logic        pready;

  // Driver side: outputs change 1ns after the clock edge, inputs are
  // sampled just before the edge. This removes races between TB and DUT.
  clocking drv_cb @(posedge pclk);
    default input #1step output #1;
    output psel, penable, pwrite, paddr, pwdata;
    input  pready, prdata;
  endclocking

  // Monitor side: only samples, never drives.
  clocking mon_cb @(posedge pclk);
    default input #1step;
    input psel, penable, pwrite, paddr, pwdata, prdata, pready;
  endclocking

  // Modports describe who may do what. Useful when you want the compiler
  // to stop a monitor from driving a pin by mistake.
  modport drv_mp (clocking drv_cb, input presetn);
  modport mon_mp (clocking mon_cb, input presetn);
endinterface

// ================================ the UVM bench ================================
package tav_apb_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // Transaction
  // ---------------------------------------------------------------
  class tav_apb_item extends uvm_sequence_item;
    `uvm_object_utils(tav_apb_item)

    bit [7:0]  addr;
    bit        write;
    bit [31:0] data;

    function new(string name = "tav_apb_item");
      super.new(name);
    endfunction

    function string convert2string();
      return $sformatf("%s addr=0x%02h data=0x%08h",
                       write ? "WRITE" : "READ ", addr, data);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Sequence: write three registers, then read them back
  // ---------------------------------------------------------------
  class tav_apb_wr_rd_seq extends uvm_sequence #(tav_apb_item);
    `uvm_object_utils(tav_apb_wr_rd_seq)

    bit [31:0] tav_wdata [3] = '{32'hA5A5_0001, 32'h1234_5678, 32'hDEAD_BEEF};

    function new(string name = "tav_apb_wr_rd_seq");
      super.new(name);
    endfunction

    task body();
      tav_apb_item tr;
      foreach (tav_wdata[i]) begin
        tr = tav_apb_item::type_id::create("tr");
        start_item(tr);
        tr.write = 1;
        tr.addr  = 8'(i * 4);
        tr.data  = tav_wdata[i];
        finish_item(tr);
      end
      foreach (tav_wdata[i]) begin
        tr = tav_apb_item::type_id::create("tr");
        start_item(tr);
        tr.write = 0;
        tr.addr  = 8'(i * 4);
        finish_item(tr);
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Driver: gets the virtual interface, drives pins through drv_cb
  // ---------------------------------------------------------------
  class tav_apb_driver extends uvm_driver #(tav_apb_item);
    `uvm_component_utils(tav_apb_driver)

    virtual tav_apb_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_apb_if)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_NOVIF", {"No virtual interface for ", get_full_name()})
      `uvm_info("TAV_DRV", "Got the virtual interface", UVM_LOW)
    endfunction

    task run_phase(uvm_phase phase);
      vif.drv_cb.psel    <= 1'b0;
      vif.drv_cb.penable <= 1'b0;
      wait (vif.presetn === 1'b1);

      forever begin
        seq_item_port.get_next_item(req);

        // Setup phase
        @(vif.drv_cb);
        vif.drv_cb.psel    <= 1'b1;
        vif.drv_cb.penable <= 1'b0;
        vif.drv_cb.pwrite  <= req.write;
        vif.drv_cb.paddr   <= req.addr;
        vif.drv_cb.pwdata  <= req.write ? req.data : '0;

        // Access phase
        @(vif.drv_cb);
        vif.drv_cb.penable <= 1'b1;

        // Wait for the slave to finish
        do @(vif.drv_cb); while (vif.drv_cb.pready !== 1'b1);
        if (!req.write) req.data = vif.drv_cb.prdata;

        vif.drv_cb.psel    <= 1'b0;
        vif.drv_cb.penable <= 1'b0;

        `uvm_info("TAV_DRV", {"Drove ", req.convert2string()}, UVM_MEDIUM)
        seq_item_port.item_done();
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Monitor: gets the same virtual interface, only samples
  // ---------------------------------------------------------------
  class tav_apb_monitor extends uvm_monitor;
    `uvm_component_utils(tav_apb_monitor)

    virtual tav_apb_if vif;
    uvm_analysis_port #(tav_apb_item) ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      ap = new("ap", this);
      if (!uvm_config_db#(virtual tav_apb_if)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_NOVIF", {"No virtual interface for ", get_full_name()})
      `uvm_info("TAV_MON", "Got the virtual interface", UVM_LOW)
    endfunction

    task run_phase(uvm_phase phase);
      tav_apb_item tr;
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.psel && vif.mon_cb.penable && vif.mon_cb.pready) begin
          tr       = tav_apb_item::type_id::create("tr");
          tr.addr  = vif.mon_cb.paddr;
          tr.write = vif.mon_cb.pwrite;
          tr.data  = vif.mon_cb.pwrite ? vif.mon_cb.pwdata : vif.mon_cb.prdata;
          `uvm_info("TAV_MON", {"Saw   ", tr.convert2string()}, UVM_MEDIUM)
          ap.write(tr);
        end
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Scoreboard: keeps a model of the registers and checks every read
  // ---------------------------------------------------------------
  class tav_apb_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(tav_apb_scoreboard)

    uvm_analysis_imp #(tav_apb_item, tav_apb_scoreboard) imp;
    bit [31:0] tav_model [bit [7:0]];
    int        tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
    endfunction

    function void write(tav_apb_item tr);
      if (tr.write) begin
        tav_model[tr.addr] = tr.data;
      end
      else begin
        bit [31:0] exp = tav_model.exists(tr.addr) ? tav_model[tr.addr] : '0;
        if (tr.data == exp) begin
          tav_pass++;
          `uvm_info("TAV_SCB", $sformatf("PASS addr=0x%02h data=0x%08h", tr.addr, tr.data), UVM_LOW)
        end
        else begin
          tav_fail++;
          `uvm_error("TAV_SCB", $sformatf("FAIL addr=0x%02h exp=0x%08h got=0x%08h",
                                          tr.addr, exp, tr.data))
        end
      end
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("TAV_SCB", $sformatf("Reads checked: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Agent, env, test
  // ---------------------------------------------------------------
  class tav_apb_agent extends uvm_agent;
    `uvm_component_utils(tav_apb_agent)

    tav_apb_driver               drv;
    tav_apb_monitor              mon;
    uvm_sequencer #(tav_apb_item) sqr;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      drv = tav_apb_driver::type_id::create("drv", this);
      mon = tav_apb_monitor::type_id::create("mon", this);
      sqr = uvm_sequencer#(tav_apb_item)::type_id::create("sqr", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  class tav_apb_env extends uvm_env;
    `uvm_component_utils(tav_apb_env)

    tav_apb_agent      agt;
    tav_apb_scoreboard scb;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agt = tav_apb_agent::type_id::create("agt", this);
      scb = tav_apb_scoreboard::type_id::create("scb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.imp);
    endfunction
  endclass

  class tav_apb_test extends uvm_test;
    `uvm_component_utils(tav_apb_test)

    tav_apb_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = tav_apb_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
      tav_apb_wr_rd_seq seq = tav_apb_wr_rd_seq::type_id::create("seq");
      phase.raise_objection(this);
      seq.start(env.agt.sqr);
      #20;
      phase.drop_objection(this);
    endtask
  endclass

endpackage

// ================================ the top ================================
module tb_top;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import tav_apb_pkg::*;

  logic pclk = 1'b0;
  always #5 pclk = ~pclk;          // 100 MHz

  // The real (static) interface instance
  tav_apb_if tav_apb_if_inst (pclk);

  // DUT with plain ports, wired to the interface signals
  tav_apb_slave dut (
    .pclk    (pclk),
    .presetn (tav_apb_if_inst.presetn),
    .psel    (tav_apb_if_inst.psel),
    .penable (tav_apb_if_inst.penable),
    .pwrite  (tav_apb_if_inst.pwrite),
    .paddr   (tav_apb_if_inst.paddr),
    .pwdata  (tav_apb_if_inst.pwdata),
    .prdata  (tav_apb_if_inst.prdata),
    .pready  (tav_apb_if_inst.pready)
  );

  // Reset
  initial begin
    tav_apb_if_inst.presetn = 1'b0;
    repeat (2) @(posedge pclk);
    tav_apb_if_inst.presetn = 1'b1;
  end

  initial begin
    // One set reaches every component under env.agt (drv and mon)
    uvm_config_db#(virtual tav_apb_if)::set(null, "uvm_test_top.env.agt.*",
                                            "vif", tav_apb_if_inst);
    run_test("tav_apb_test");
  end

  initial begin
    $dumpfile("tav_vif.vcd");
    $dumpvars(0, tb_top);
  end
endmodule
