// tav_env1_uvm.sv : UVM environment part 1 - design, interface, transaction, driver skeleton, 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_pipe              the design: 2 x 16-bit channels, cf 00 pass, 01 swap, 10 add/sub, 11 zero, 1 cycle latency
//   tav_pipe_if           the interface, with a driver clocking block and DRV / MON modports
//   tav_pipe_item         the transaction; tav_pipe_stress_item pushes data toward 16'hFFFF
//   tav_pipe_driver       the driver skeleton: gets the interface from uvm_config_db (drive logic comes in part 2)
//   tav_env1_test         7 self-checks
//
// Run options:
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   the legal-cf constraint is switched off, so illegal cf = 11 appears        (check 2 fails)
//   +BUG=2   the design does not swap on cf = 01                                       (check 7 fails)
//   +BUG=3   the test never puts the interface in uvm_config_db                         (driver stops with UVM_FATAL)
//   +BUG=4   the stress item uses := instead of :/ for the range, so 16'hFFFF is rare  (check 6 fails)

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// ---------------------------------------------------------------- the design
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
        2'b01:   if (tav_bug == 2)                                                     // BUG=2: no swap
                 begin o_data1 <= i_data1;           o_data2 <= i_data2;           end
                 else
                 begin o_data1 <= i_data2;           o_data2 <= i_data1;           end  // swap
        2'b10:   begin o_data1 <= i_data1 + i_data2; o_data2 <= i_data1 - i_data2; end  // add / sub
        default: begin o_data1 <= '0;                o_data2 <= '0;                end
      endcase
    end
  end
endmodule

// ---------------------------------------------------------------- the interface
interface tav_pipe_if (input logic clk, input logic rst_n);
  logic [1:0]  cf;
  logic        enable;
  logic [15:0] data_in1, data_in2;
  logic [15:0] data_out1, data_out2;

  clocking drv_cb @(posedge clk);          // the driver drives and samples here, race free
    default input #1step output #1;
    output cf, enable, data_in1, data_in2;
    input  data_out1, data_out2;
  endclocking

  modport DRV (clocking drv_cb, input clk, rst_n);
  modport MON (input clk, rst_n, cf, enable, data_in1, data_in2, data_out1, data_out2);
endinterface

// ---------------------------------------------------------------- the transaction
class tav_pipe_item extends uvm_sequence_item;
  rand bit [1:0]  cf;
  rand bit [15:0] data_in1;
  rand bit [15:0] data_in2;
       bit [15:0] data_out1;   // from the design, never randomized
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

  function void pre_randomize();
    int tav_bug;
    void'($value$plusargs("BUG=%d", tav_bug));
    if (tav_bug == 1) c_legal_cf.constraint_mode(0);        // BUG=1: illegal cf allowed
  endfunction
endclass

// A child item for stress: data_in1 and data_in2 are 16'hFFFF about 3 times in 4
class tav_pipe_stress_item extends tav_pipe_item;
  `uvm_object_utils(tav_pipe_stress_item)
  // :/ shares the weight 1 across the whole range, so FFFF gets 3 parts in 4
  constraint c_corner_ok  { data_in1 dist { 16'hFFFF := 3, [0:16'hFFFE] :/ 1 };
                            data_in2 dist { 16'hFFFF := 3, [0:16'hFFFE] :/ 1 }; }
  // := gives EVERY value in the range weight 1, so FFFF gets 3 parts in 65538
  constraint c_corner_bad { data_in1 dist { 16'hFFFF := 3, [0:16'hFFFE] := 1 };
                            data_in2 dist { 16'hFFFF := 3, [0:16'hFFFE] := 1 }; }
  function new(string name = "tav_pipe_stress_item");
    super.new(name);
  endfunction
  function void pre_randomize();
    int tav_bug;
    super.pre_randomize();
    void'($value$plusargs("BUG=%d", tav_bug));
    c_corner_ok.constraint_mode(tav_bug != 4);               // BUG=4: the := version is used
    c_corner_bad.constraint_mode(tav_bug == 4);
  endfunction
endclass

// ---------------------------------------------------------------- the driver skeleton
class tav_pipe_driver extends uvm_driver #(tav_pipe_item);
  `uvm_component_utils(tav_pipe_driver)
  virtual tav_pipe_if.DRV vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual tav_pipe_if.DRV)::get(this, "", "vif", vif))
      `uvm_fatal("TAV_NOVIF", {"no virtual interface set for ", get_full_name(), ".vif"})
  endfunction
  // run_phase (get_next_item, drive the pins, item_done) is written in part 2
endclass

// ---------------------------------------------------------------- the test
class tav_env1_test extends uvm_test;
  `uvm_component_utils(tav_env1_test)
  tav_pipe_driver drv;
  int tav_pass, tav_fail;
  string tav_dut_res;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    virtual tav_pipe_if.DRV v;
    int tav_bug;
    void'($value$plusargs("BUG=%d", tav_bug));
    if (!uvm_config_db#(virtual tav_pipe_if.DRV)::get(null, "tav_top", "vif", v))
      `uvm_fatal("TAV_NOVIF", "tav_top did not publish the interface")
    if (tav_bug != 3)                                         // BUG=3: never passed down
      uvm_config_db#(virtual tav_pipe_if.DRV)::set(this, "drv", "vif", v);
    drv = tav_pipe_driver::type_id::create("drv", this);
  endfunction

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_ENV1", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail++;
      `uvm_error("TAV_ENV1", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  // part 1 has no sequencer yet, so the test drives one item straight through the DRV clocking block
  task tav_send(bit [1:0] cf, bit [15:0] d1, bit [15:0] d2, output bit [15:0] o1, output bit [15:0] o2);
    @(drv.vif.drv_cb);
    drv.vif.drv_cb.cf <= cf;  drv.vif.drv_cb.data_in1 <= d1;  drv.vif.drv_cb.data_in2 <= d2;
    drv.vif.drv_cb.enable <= 1;
    @(drv.vif.drv_cb);
    drv.vif.drv_cb.enable <= 0;                               // the design samples the item on this edge
    @(drv.vif.drv_cb);
    o1 = drv.vif.drv_cb.data_out1;  o2 = drv.vif.drv_cb.data_out2;
  endtask

  task run_phase(uvm_phase phase);
    bit [15:0] a1, a2, b1, b2, c1, c2;
    phase.raise_objection(this);
    @(drv.vif.drv_cb); drv.vif.drv_cb.enable <= 0;
    wait (drv.vif.rst_n === 1'b1);
    tav_send(2'b00, 16'h1234, 16'habcd, a1, a2);              // pass
    tav_send(2'b01, 16'h1234, 16'habcd, b1, b2);              // swap
    tav_send(2'b10, 16'h1234, 16'h0001, c1, c2);              // add / sub
    tav_dut_res = $sformatf("%h %h / %h %h / %h %h", a1, a2, b1, b2, c1, c2);
    phase.drop_objection(this);
  endtask

  function void report_phase(uvm_phase phase);
    tav_pipe_item it, cp;
    tav_pipe_item st;
    int rfail, cf3, dbad, outs, ffff;
    bit eq_same, eq_changed;
    string got_vif, got_ffff;
    // 2, 3, 5: 50 random plain items
    it = tav_pipe_item::type_id::create("it");
    repeat (50) begin
      if (!it.randomize()) rfail++;
      if (it.cf == 2'b11) cf3++;
      if (!(it.delay inside {[0:5]})) dbad++;
      if (it.data_out1 != 0 || it.data_out2 != 0) outs++;
    end
    // 4: field macros give copy and compare
    cp = tav_pipe_item::type_id::create("cp");
    cp.copy(it);
    eq_same    = cp.compare(it);
    cp.data_in1 = ~it.data_in1;
    eq_changed = cp.compare(it);
    // 6: the factory swaps in the stress item; count 16'hFFFF on data_in1
    tav_pipe_item::type_id::set_type_override(tav_pipe_stress_item::get_type());
    st = tav_pipe_item::type_id::create("st");
    repeat (50) begin
      void'(st.randomize());
      if (st.data_in1 == 16'hffff) ffff++;
    end
    `uvm_info("TAV_ENV1", $sformatf("stress item: data_in1 was 16'hFFFF in %0d of 50", ffff), UVM_LOW)

    got_vif  = "no";  if (drv.vif != null) got_vif  = "yes";   // no ?: between literals of different length
    got_ffff = "no";  if (ffff >= 25)      got_ffff = "yes";
    tav_check("1 driver got its interface from uvm_config_db", got_vif, "yes");
    tav_check("2 50 random items: randomize failures / cf = 11", $sformatf("%0d / %0d", rfail, cf3), "0 / 0");
    tav_check("3 delay outside 0..5", $sformatf("%0d", dbad), "0");
    tav_check("4 copy compares equal / after a change", $sformatf("%0d / %0d", eq_same, eq_changed), "1 / 0");
    tav_check("5 items with a non-zero output field", $sformatf("%0d", outs), "0");
    tav_check("6 factory type / 16'hFFFF in at least 25 of 50", $sformatf("%s / %s", st.get_type_name(), got_ffff),
              "tav_pipe_stress_item / yes");
    tav_check("7 design through the interface: pass / swap / add-sub", tav_dut_res, "1234 abcd / abcd 1234 / 1235 1233");
    `uvm_info("TAV_ENV1", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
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
    run_test("tav_env1_test");
  end
endmodule
