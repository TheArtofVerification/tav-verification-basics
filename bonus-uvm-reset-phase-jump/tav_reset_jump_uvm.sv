// tav_reset_jump_uvm.sv : reset testing with UVM run-time phases and phase.jump(), a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   the design       tav_acc: an 8-bit to 16-bit accumulator with a synchronous active-low reset.
//                    Every cycle valid is high, acc <= acc + data. Reset clears acc to 0.
//   the interface    tav_acc_if: pins plus drv_cb and mon_cb clocking blocks
//   the UVM bench    item, sequence, reset-aware driver and monitor (run_phase),
//                    a reset driver (reset_phase), a scoreboard that clears its model when the monitor sees reset,
//                    and a test that jumps from main_phase back to pre_reset_phase in the middle of traffic
//
// Run options:
//   (none)   the clean bench: one mid-traffic reset, then a full second pass, 0 errors
//   +BUG=1   the scoreboard ignores reset and keeps its old total, so the first check after reset fails

`include "uvm_macros.svh"

// ================================ the design ================================
module tav_acc (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        valid,
  input  logic [7:0]  data,
  output logic [15:0] acc
);
  always_ff @(posedge clk) begin
    if (!rst_n)     acc <= '0;
    else if (valid) acc <= acc + data;
  end
endmodule

// ================================ the interface ================================
interface tav_acc_if (input logic clk);
  logic        rst_n = 1'b0;
  logic        valid = 1'b0;
  logic [7:0]  data  = '0;
  logic [15:0] acc;

  clocking drv_cb @(posedge clk);
    default input #1step output #1;
    output valid, data;
  endclocking

  clocking mon_cb @(posedge clk);
    default input #1step;
    input rst_n, valid, data, acc;
  endclocking
endinterface

// ================================ the UVM bench ================================
package tav_reset_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // Transaction: one accumulate step
  // ---------------------------------------------------------------
  class tav_acc_item extends uvm_sequence_item;
    `uvm_object_utils(tav_acc_item)
    bit [7:0]  data;
    bit [15:0] acc;     // filled by the monitor: acc after this step
    bit        is_reset; // set by the monitor on the first cycle the DUT is in reset

    function new(string name = "tav_acc_item");
      super.new(name);
    endfunction

    function string convert2string();
      return is_reset ? "RESET" : $sformatf("data=%0d acc=%0d", data, acc);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Sequence: 16 back-to-back steps with data 1, 2, 3 ... 16
  // ---------------------------------------------------------------
  class tav_acc_seq extends uvm_sequence #(tav_acc_item);
    `uvm_object_utils(tav_acc_seq)

    function new(string name = "tav_acc_seq");
      super.new(name);
    endfunction

    task body();
      tav_acc_item tr;
      for (int i = 1; i <= 16; i++) begin
        tr = tav_acc_item::type_id::create("tr");
        start_item(tr);
        tr.data = 8'(i);
        finish_item(tr);
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Driver: lives in run_phase, so phase jumps never kill it.
  // It watches the reset pin itself and cleans up when reset arrives.
  // ---------------------------------------------------------------
  class tav_acc_driver extends uvm_driver #(tav_acc_item);
    `uvm_component_utils(tav_acc_driver)

    virtual tav_acc_if          vif;
    uvm_sequencer #(tav_acc_item) tav_sqr;   // set by the agent, used to flush on reset

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_acc_if)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_NOVIF", {"No virtual interface for ", get_full_name()})
    endfunction

    task run_phase(uvm_phase phase);
      forever begin
        vif.drv_cb.valid <= 1'b0;
        wait (vif.rst_n === 1'b1);
        `uvm_info("TAV_DRV", "Reset released: driving", UVM_LOW)
        fork
          tav_drive_items();
          @(negedge vif.rst_n);
        join_any
        disable fork;
        // Reset arrived: forget anything queued on the sequencer
        tav_sqr.stop_sequences();
        `uvm_info("TAV_DRV", "Reset seen: stopped driving and flushed the sequencer", UVM_LOW)
      end
    endtask

    // get() takes the item and completes it at once, so the sequencer
    // never waits on an item_done() that a reset could cut off.
    task tav_drive_items();
      tav_acc_item tr;
      forever begin
        seq_item_port.get(tr);
        @(vif.drv_cb);
        vif.drv_cb.valid <= 1'b1;
        vif.drv_cb.data  <= tr.data;
        @(vif.drv_cb);
        vif.drv_cb.valid <= 1'b0;
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Monitor: also in run_phase. Ignores everything while reset is low,
  // and drops a half-captured step if reset cuts it off.
  // ---------------------------------------------------------------
  class tav_acc_monitor extends uvm_monitor;
    `uvm_component_utils(tav_acc_monitor)

    virtual tav_acc_if vif;
    uvm_analysis_port #(tav_acc_item) ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      ap = new("ap", this);
      if (!uvm_config_db#(virtual tav_acc_if)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_NOVIF", {"No virtual interface for ", get_full_name()})
    endfunction

    task run_phase(uvm_phase phase);
      tav_acc_item tr, rst_tr;
      bit          pending, in_reset;
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.rst_n !== 1'b1) begin
          pending = 0;               // a step cut off by reset is not a step
          if (!in_reset) begin       // tell the scoreboard once, on the cycle the DUT sees reset
            rst_tr = tav_acc_item::type_id::create("rst_tr");
            rst_tr.is_reset = 1;
            ap.write(rst_tr);
            in_reset = 1;
          end
          continue;
        end
        in_reset = 0;
        if (pending) begin
          tr.acc = vif.mon_cb.acc;   // acc one cycle after valid
          ap.write(tr);
          pending = 0;
        end
        if (vif.mon_cb.valid) begin
          tr      = tav_acc_item::type_id::create("tr");
          tr.data = vif.mon_cb.data;
          pending = 1;
        end
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Reset driver: drives the reset pin in reset_phase. Because it is a
  // phase task, it runs again every time the test jumps back.
  // ---------------------------------------------------------------
  class tav_reset_driver extends uvm_component;
    `uvm_component_utils(tav_reset_driver)

    virtual tav_acc_if vif;
    int                tav_count;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual tav_acc_if)::get(this, "", "vif", vif))
        `uvm_fatal("TAV_NOVIF", {"No virtual interface for ", get_full_name()})
    endfunction

    task reset_phase(uvm_phase phase);
      phase.raise_objection(this);
      tav_count++;
      `uvm_info("TAV_RST", $sformatf("reset_phase pass %0d: asserting reset for 3 cycles", tav_count), UVM_LOW)
      @(posedge vif.clk);
      vif.rst_n <= 1'b0;
      repeat (3) @(posedge vif.clk);
      vif.rst_n <= 1'b1;
      phase.drop_objection(this);
    endtask
  endclass

  // ---------------------------------------------------------------
  // Scoreboard: a model of the accumulator. It clears the model when the
  // monitor reports reset, which is when the DUT really clears acc.
  // ---------------------------------------------------------------
  class tav_acc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(tav_acc_scoreboard)

    uvm_analysis_imp #(tav_acc_item, tav_acc_scoreboard) imp;
    bit [15:0] tav_model;
    int        tav_pass, tav_fail, tav_bug;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'($value$plusargs("BUG=%d", tav_bug));
    endfunction

    // Clear the model on the reset the DUT actually sees, not at the phase jump:
    // the DUT keeps accumulating until reset reaches its clock edge.
    function void write(tav_acc_item tr);
      if (tr.is_reset) begin
        if (tav_bug == 1)
          `uvm_info("TAV_SCB", $sformatf("BUG=1: reset seen but model NOT cleared, still %0d", tav_model), UVM_LOW)
        else begin
          tav_model = '0;
          `uvm_info("TAV_SCB", "Reset seen by the monitor: model cleared to 0", UVM_LOW)
        end
        return;
      end
      tav_model = tav_model + tr.data;
      if (tr.acc == tav_model) begin
        tav_pass++;
        `uvm_info("TAV_SCB", $sformatf("PASS %s", tr.convert2string()), UVM_MEDIUM)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_SCB", $sformatf("FAIL data=%0d exp acc=%0d got acc=%0d",
                                        tr.data, tav_model, tr.acc))
        tav_model = tr.acc;   // resync so one bug gives one error, not a cascade
      end
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("TAV_SCB", $sformatf("Steps checked: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Agent and env
  // ---------------------------------------------------------------
  class tav_acc_agent extends uvm_agent;
    `uvm_component_utils(tav_acc_agent)

    tav_acc_driver               drv;
    tav_acc_monitor              mon;
    uvm_sequencer #(tav_acc_item) sqr;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      drv = tav_acc_driver::type_id::create("drv", this);
      mon = tav_acc_monitor::type_id::create("mon", this);
      sqr = uvm_sequencer#(tav_acc_item)::type_id::create("sqr", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      drv.tav_sqr = sqr;
    endfunction
  endclass

  class tav_acc_env extends uvm_env;
    `uvm_component_utils(tav_acc_env)

    tav_acc_agent      agt;
    tav_reset_driver   rst;
    tav_acc_scoreboard scb;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agt = tav_acc_agent::type_id::create("agt", this);
      rst = tav_reset_driver::type_id::create("rst", this);
      scb = tav_acc_scoreboard::type_id::create("scb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.imp);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Test: traffic in main_phase. On the first pass, cut it off halfway
  // with phase.jump() back to pre_reset_phase. On the second pass, let
  // the sequence finish.
  // ---------------------------------------------------------------
  class tav_reset_test extends uvm_test;
    `uvm_component_utils(tav_reset_test)

    tav_acc_env env;
    int         tav_main_pass;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = tav_acc_env::type_id::create("env", this);
      uvm_top.set_timeout(5000);   // a hang ends as a clear UVM_FATAL, not a stuck run
    endfunction

    task main_phase(uvm_phase phase);
      tav_acc_seq seq = tav_acc_seq::type_id::create("seq");
      phase.raise_objection(this);
      tav_main_pass++;
      `uvm_info("TAV_TEST", $sformatf("main_phase pass %0d: starting traffic", tav_main_pass), UVM_LOW)
      if (tav_main_pass == 1) begin
        fork
          seq.start(env.agt.sqr);
        join_none
        #170;  // each step takes 2 clocks: about 8 steps reach the DUT first
        `uvm_info("TAV_TEST", "Mid-traffic reset: stopping sequences, then jumping back to pre_reset_phase", UVM_LOW)
        env.agt.sqr.stop_sequences();   // kill the sequence through the sequencer, so no zombie request is left
        phase.jump(uvm_pre_reset_phase::get());
      end
      else begin
        seq.start(env.agt.sqr);
        #50;   // get() finishes an item before it is driven: wait for the last step to be driven and checked
      end
      phase.drop_objection(this);
    endtask
  endclass

endpackage

// ================================ the top ================================
module tav_top;
  import uvm_pkg::*;
  import tav_reset_pkg::*;

  logic clk = 1'b0;
  always #5 clk = ~clk;

  tav_acc_if tav_acc_if_inst (clk);

  tav_acc dut (
    .clk   (clk),
    .rst_n (tav_acc_if_inst.rst_n),
    .valid (tav_acc_if_inst.valid),
    .data  (tav_acc_if_inst.data),
    .acc   (tav_acc_if_inst.acc)
  );

  initial begin
    uvm_config_db#(virtual tav_acc_if)::set(null, "uvm_test_top.env.*", "vif", tav_acc_if_inst);
    run_test("tav_reset_test");
  end

  initial begin
    $dumpfile("tav_reset.vcd");
    $dumpvars(0, tav_top);
  end
endmodule
