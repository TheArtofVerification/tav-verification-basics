// tav_irq.sv : handling an interrupt in UVM with an ISR sequence and grab()
// The Art of Verification - theartofverification.com
//
// Run on EDA Playground: Synopsys VCS, UVM 1.2, paste into testbench.sv, leave design.sv empty,
// top module tav_top. Options in Run options:
//   +BUG=1  the ISR sequence does not grab the sequencer
//   +BUG=2  the handler waits for a rising edge of irq instead of the level
//   +BUG=3  the test ends as soon as the main sequence ends

`timescale 1ns/1ps
`include "uvm_macros.svh"
import uvm_pkg::*;

// ---------------------------------------------------------------- interface
interface tav_irq_if (input logic clk);
  logic       rst_n;
  logic       valid, write;
  logic [3:0] addr;
  logic [7:0] wdata, rdata;
  logic       irq;
endinterface

// ---------------------------------------------------------------- design
// addr 0: DATA (writes are counted), addr 1: STATUS (read), addr 2: CLEAR (write 1 to clear)
// source 0 fires on the 5th data write, source 1 fires 6 clocks later,
// source 2 fires on the 20th data write. irq is high while any STATUS bit is set.
module tav_irq_dev (tav_irq_if bus);
  logic [7:0] wr_count;
  logic [2:0] status;
  logic [3:0] t1;
  assign bus.irq   = |status;
  assign bus.rdata = (bus.addr == 4'h1) ? {5'b0, status} : 8'h00;
  always_ff @(posedge bus.clk or negedge bus.rst_n) begin
    if (!bus.rst_n) begin
      wr_count <= '0; status <= '0; t1 <= '0;
    end
    else begin
      if (bus.valid && bus.write && bus.addr == 4'h2)
        status <= status & ~bus.wdata[2:0];
      if (t1 != 0) begin
        t1 <= t1 - 1;
        if (t1 == 1) status[1] <= 1'b1;
      end
      if (bus.valid && bus.write && bus.addr == 4'h0) begin
        wr_count <= wr_count + 1;
        if (wr_count + 1 == 5)  begin status[0] <= 1'b1; t1 <= 4'd6; end
        if (wr_count + 1 == 20) status[2] <= 1'b1;
      end
    end
  end
endmodule

// ---------------------------------------------------------------- shared counters
class tav_stats;
  static bit isr_open;      // between the ISR's status read and its clear
  static bit isr_busy;      // an ISR sequence is running
  static int main_done;     // main items driven
  static int main_in_isr;   // main items driven while isr_open
  static function void note(string src);
    if (src == "main") begin
      main_done++;
      if (isr_open) main_in_isr++;
    end
  endfunction
endclass

// ---------------------------------------------------------------- item, driver, agent, env
class tav_bus_item extends uvm_sequence_item;
  `uvm_object_utils(tav_bus_item)
  rand bit       write;
  rand bit [3:0] addr;
  rand bit [7:0] data;
  string         src = "main";
  function new(string name = "tav_bus_item");
    super.new(name);
  endfunction
endclass

class tav_bus_driver extends uvm_driver #(tav_bus_item);
  `uvm_component_utils(tav_bus_driver)
  virtual tav_irq_if vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual tav_irq_if)::get(this, "", "vif", vif))
      `uvm_fatal("TAV_NOVIF", "virtual interface not set for the driver")
  endfunction
  task run_phase(uvm_phase phase);
    vif.valid <= 1'b0;
    wait (vif.rst_n === 1'b1);
    forever begin
      seq_item_port.get_next_item(req);
      @(posedge vif.clk);
      vif.valid <= 1'b1;
      vif.write <= req.write;
      vif.addr  <= req.addr;
      vif.wdata <= req.data;
      @(posedge vif.clk);                       // the design samples the request here
      if (!req.write) req.data = vif.rdata;
      vif.valid <= 1'b0;
      tav_stats::note(req.src);
      seq_item_port.item_done();
    end
  endtask
endclass

class tav_bus_agent extends uvm_agent;
  `uvm_component_utils(tav_bus_agent)
  uvm_sequencer #(tav_bus_item) sqr;
  tav_bus_driver                drv;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    sqr = uvm_sequencer#(tav_bus_item)::type_id::create("sqr", this);
    drv = tav_bus_driver::type_id::create("drv", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass

class tav_irq_env extends uvm_env;
  `uvm_component_utils(tav_irq_env)
  tav_bus_agent agt;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = tav_bus_agent::type_id::create("agt", this);
  endfunction
endclass

// ---------------------------------------------------------------- sequences
class tav_main_seq extends uvm_sequence #(tav_bus_item);
  `uvm_object_utils(tav_main_seq)
  int n = 20;
  function new(string name = "tav_main_seq");
    super.new(name);
  endfunction
  task body();
    repeat (n) begin
      req = tav_bus_item::type_id::create("req");
      start_item(req);
      if (!req.randomize() with { write == 1'b1; addr == 4'h0; })
        `uvm_error("TAV_SEQ", "randomize failed")
      req.src = "main";
      finish_item(req);
    end
  endtask
endclass

// read STATUS, spend 10 clocks servicing, write the bits back to CLEAR
class tav_isr_seq extends uvm_sequence #(tav_bus_item);
  `uvm_object_utils(tav_isr_seq)
  bit                use_grab = 1;
  bit [7:0]          seen;
  virtual tav_irq_if vif;
  function new(string name = "tav_isr_seq");
    super.new(name);
  endfunction
  task body();
    tav_bus_item rd, wr;
    tav_stats::isr_busy = 1;
    if (use_grab) grab();
    rd = tav_bus_item::type_id::create("rd");
    start_item(rd);
    rd.write = 1'b0; rd.addr = 4'h1; rd.data = '0; rd.src = "isr";
    finish_item(rd);
    seen = rd.data;
    tav_stats::isr_open = 1;
    repeat (10) @(posedge vif.clk);
    wr = tav_bus_item::type_id::create("wr");
    start_item(wr);
    wr.write = 1'b1; wr.addr = 4'h2; wr.data = seen; wr.src = "isr";
    finish_item(wr);
    tav_stats::isr_open = 0;
    if (use_grab) ungrab();
    tav_stats::isr_busy = 0;
  endtask
endclass

// ---------------------------------------------------------------- test
class tav_irq_test extends uvm_test;
  `uvm_component_utils(tav_irq_test)
  tav_irq_env        env;
  virtual tav_irq_if vif;
  int bug, isr_runs, serviced, pass_n, fail_n;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!$value$plusargs("BUG=%d", bug)) bug = 0;
    env = tav_irq_env::type_id::create("env", this);
    if (!uvm_config_db#(virtual tav_irq_if)::get(this, "", "vif", vif))
      `uvm_fatal("TAV_NOVIF", "virtual interface not set for the test")
  endfunction

  // watch the interrupt line; start one ISR sequence per interrupt
  task tav_irq_handler();
    tav_isr_seq isr;
    forever begin
      if (bug == 2) @(posedge vif.irq);          // BUG=2: edge, misses an interrupt that is already high
      else          wait (vif.irq === 1'b1);     // level: also catches one that is already pending
      `uvm_info("TAV_ISR", $sformatf("irq seen high at %0t", $time), UVM_LOW)
      isr = tav_isr_seq::type_id::create("isr");
      isr.vif      = vif;
      isr.use_grab = (bug != 1);                 // BUG=1: no grab
      isr.start(env.agt.sqr);
      isr_runs++;
      serviced += $countones(isr.seen);
      `uvm_info("TAV_ISR", $sformatf("ISR %0d done at %0t: STATUS was %03b", isr_runs, $time, isr.seen[2:0]), UVM_LOW)
      @(posedge vif.clk);                        // let the clear reach irq before looking again
    end
  endtask

  task run_phase(uvm_phase phase);
    tav_main_seq ms;
    phase.raise_objection(this);
    `uvm_info("TAV_TEST", $sformatf("BUG=%0d", bug), UVM_LOW)
    wait (vif.rst_n === 1'b1);
    fork
      tav_irq_handler();
    join_none
    ms = tav_main_seq::type_id::create("ms");
    ms.start(env.agt.sqr);
    `uvm_info("TAV_TEST", $sformatf("main sequence done at %0t", $time), UVM_LOW)
    if (bug != 3) begin                          // BUG=3: end the test with an interrupt still to service
      repeat (2) @(posedge vif.clk);
      fork
        wait (vif.irq === 1'b0 && !tav_stats::isr_busy);
        begin
          #2000ns;
          `uvm_info("TAV_TEST", "irq still high 2000 ns after the main sequence", UVM_LOW)
        end
      join_any
      disable fork;
    end
    phase.drop_objection(this);
  endtask

  function void tav_check(string name, bit ok, string got, string exp);
    if (ok) begin pass_n++; `uvm_info("TAV_CHK", $sformatf("PASS %s: %s", name, got), UVM_LOW) end
    else    begin fail_n++; `uvm_error("TAV_CHK", $sformatf("FAIL %s: got %s, expected %s", name, got, exp)) end
  endfunction

  function void check_phase(uvm_phase phase);
    tav_check("1 main items driven", tav_stats::main_done == 20,
              $sformatf("%0d", tav_stats::main_done), "20");
    tav_check("2 interrupt sources serviced / ISR runs", serviced == 3 && isr_runs == 3,
              $sformatf("%0d / %0d", serviced, isr_runs), "3 / 3");
    tav_check("3 main items driven between an ISR's status read and clear", tav_stats::main_in_isr == 0,
              $sformatf("%0d", tav_stats::main_in_isr), "0");
    tav_check("4 irq at the end of the test", vif.irq === 1'b0,
              $sformatf("%b", vif.irq), "0");
    `uvm_info("TAV_TEST", $sformatf("%0d pass, %0d fail -> %s", pass_n, fail_n, (fail_n ? "FAIL" : "PASS")), UVM_LOW)
  endfunction
endclass

// ---------------------------------------------------------------- top
module tav_top;
  logic clk = 0;
  always #5 clk = ~clk;
  tav_irq_if  bus (clk);
  tav_irq_dev dut (bus);
  initial begin
    bus.rst_n = 1'b0;
    #22 bus.rst_n = 1'b1;
  end
  initial begin
    uvm_config_db#(virtual tav_irq_if)::set(null, "uvm_test_top*", "vif", bus);
    run_test("tav_irq_test");
  end
endmodule
