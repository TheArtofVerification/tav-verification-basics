// tav_env2_rsp.sv : UVM environment part 2, put_response version - the driver returns results in a
//                   separate response item instead of writing into req, 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_pipe              the design from part 1: cf 00 pass, 01 swap, 10 add/sub, 11 zero, 1 cycle latency
//   tav_pipe_if           the interface from part 1 (drv_cb clocking block, DRV / MON modports)
//   tav_pipe_item         the transaction from part 1
//   tav_pipe_driver       run_phase with get_next_item / drive / item_done(rsp)
//   tav_pipe_one_seq      NEW: one random item
//   tav_pipe_rand_seq     NEW: 20 random items, each result checked against tav_ref()
//   tav_pipe_dir_seq      NEW: three directed items (pass, swap, add/sub), the last one after 3 idle cycles
//   tav_env2_rsp_test     builds the sequencer and driver, connects them, runs the sequences, 7 self-checks
//
// Run options:
//   (none)   all 7 checks pass, 0 errors: results travel back in a separate response item
//   +BUG=1   the driver forgets rsp.set_id_info(req)               (UVM_FATAL SQRPUT at the first item)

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

// ---------------------------------------------------------------- the interface (part 1)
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

  modport DRV (clocking drv_cb, input clk, rst_n);
  modport MON (input clk, rst_n, cf, enable, data_in1, data_in2, data_out1, data_out2);
endinterface

// ---------------------------------------------------------------- the transaction (part 1)
class tav_pipe_item extends uvm_sequence_item;
  rand bit [1:0]  cf;
  rand bit [15:0] data_in1;
  rand bit [15:0] data_in2;
       bit [15:0] data_out1;   // only the response item carries these in this version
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

// What the design should return. Part 3 moves this into the scoreboard.
function automatic void tav_ref(bit [1:0] cf, bit [15:0] d1, bit [15:0] d2,
                                output bit [15:0] o1, output bit [15:0] o2);
  case (cf)
    2'b00:   begin o1 = d1;      o2 = d2;      end
    2'b01:   begin o1 = d2;      o2 = d1;      end
    2'b10:   begin o1 = d1 + d2; o2 = d1 - d2; end
    default: begin o1 = '0;      o2 = '0;      end
  endcase
endfunction

// ---------------------------------------------------------------- the driver (run_phase is new)
class tav_pipe_driver extends uvm_driver #(tav_pipe_item);
  `uvm_component_utils(tav_pipe_driver)
  virtual tav_pipe_if.DRV vif;
  int  tav_bug;
  int  n_items;          // items taken with get_next_item
  int  n_done;           // item_done calls
  time t_en[$];          // when enable went high for each item

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    void'($value$plusargs("BUG=%d", tav_bug));
    if (!uvm_config_db#(virtual tav_pipe_if.DRV)::get(this, "", "vif", vif))
      `uvm_fatal("TAV_NOVIF", {"no virtual interface set for ", get_full_name(), ".vif"})
  endfunction

  task run_phase(uvm_phase phase);
    vif.drv_cb.enable <= 0;
    wait (vif.rst_n === 1'b1);
    forever begin
      seq_item_port.get_next_item(req);              // 1. wait for the next item
      n_items++;
      repeat (req.delay) @(vif.drv_cb);              // 2. idle cycles the item asked for
      rsp = tav_pipe_item::type_id::create("rsp");
      tav_drive(req, rsp);                           // 3. wiggle the pins, read the result into rsp
      if (tav_bug != 1)                              // BUG=1: set_id_info is forgotten
        rsp.set_id_info(req);                        //    so the sequencer knows which sequence it is for
      seq_item_port.item_done(rsp);                  // 4. finished, and here is the response
      n_done++;
    end
  endtask

  task tav_drive(tav_pipe_item it, tav_pipe_item r);
    @(vif.drv_cb);
    vif.drv_cb.cf       <= it.cf;
    vif.drv_cb.data_in1 <= it.data_in1;
    vif.drv_cb.data_in2 <= it.data_in2;
    vif.drv_cb.enable   <= 1;
    t_en.push_back($time);
    @(vif.drv_cb);                                   // the design samples the item on this edge
    vif.drv_cb.enable   <= 0;
    @(vif.drv_cb);                                   // the result is on the outputs
    r.data_out1 = vif.drv_cb.data_out1;              // req is left untouched
    r.data_out2 = vif.drv_cb.data_out2;
  endtask
endclass

// ---------------------------------------------------------------- the sequences (new)
// One random item: the basic start_item / randomize / finish_item pattern
class tav_pipe_one_seq extends uvm_sequence #(tav_pipe_item);
  `uvm_object_utils(tav_pipe_one_seq)
  function new(string name = "tav_pipe_one_seq");
    super.new(name);
  endfunction
  task body();
    req = tav_pipe_item::type_id::create("req");
    start_item(req);
    if (!req.randomize()) `uvm_error("TAV_SEQ", "randomize failed")
    finish_item(req);
    get_response(rsp);                               // collect the response, or it piles up
  endtask
endclass

// Many random items, each result checked against tav_ref()
class tav_pipe_rand_seq extends uvm_sequence #(tav_pipe_item);
  `uvm_object_utils(tav_pipe_rand_seq)
  rand int unsigned n;
  constraint c_n { n inside {[10:30]}; }
  int n_sent, n_bad, n_req_touched;
  function new(string name = "tav_pipe_rand_seq");
    super.new(name);
  endfunction
  task body();
    bit [15:0] e1, e2;
    repeat (n) begin
      req = tav_pipe_item::type_id::create("req");
      start_item(req);
      if (!req.randomize()) `uvm_error("TAV_SEQ", "randomize failed")
      finish_item(req);                              // returns after item_done
      get_response(rsp);                             // the result comes back in rsp
      n_sent++;
      if (req.data_out1 != 0 || req.data_out2 != 0) n_req_touched++;
      tav_ref(req.cf, req.data_in1, req.data_in2, e1, e2);
      if (rsp.data_out1 != e1 || rsp.data_out2 != e2) begin
        n_bad++;
        if (n_bad <= 2)
          `uvm_info("TAV_SEQ", $sformatf("cf=%0d %h %h -> got %h %h, expected %h %h", req.cf,
                    req.data_in1, req.data_in2, rsp.data_out1, rsp.data_out2, e1, e2), UVM_LOW)
      end
    end
  endtask
endclass

// Three directed items: inline constraints pin every field
class tav_pipe_dir_seq extends uvm_sequence #(tav_pipe_item);
  `uvm_object_utils(tav_pipe_dir_seq)
  string res;
  function new(string name = "tav_pipe_dir_seq");
    super.new(name);
  endfunction
  task tav_one(bit [1:0] cf, bit [15:0] d1, bit [15:0] d2, int dly);
    req = tav_pipe_item::type_id::create("req");
    start_item(req);
    if (!req.randomize() with { cf == local::cf; data_in1 == d1; data_in2 == d2; delay == dly; })
      `uvm_error("TAV_SEQ", "directed randomize failed")
    finish_item(req);
    get_response(rsp);
    if (res != "") res = {res, " / "};               // no ?: between strings of different length
    res = {res, $sformatf("%h %h", rsp.data_out1, rsp.data_out2)};
  endtask
  task body();
    tav_one(2'b00, 16'h1234, 16'habcd, 0);           // pass
    tav_one(2'b01, 16'h1234, 16'habcd, 0);           // swap
    tav_one(2'b10, 16'h1234, 16'h0001, 3);           // add / sub, after 3 idle cycles
  endtask
endclass

// ---------------------------------------------------------------- the test
class tav_env2_rsp_test extends uvm_test;
  `uvm_component_utils(tav_env2_rsp_test)
  uvm_sequencer #(tav_pipe_item) sqr;                // a plain sequencer is enough
  tav_pipe_driver                drv;
  tav_pipe_one_seq  s1;
  tav_pipe_rand_seq s2;
  tav_pipe_dir_seq  s3;
  int tav_bug, tav_pass, tav_fail, n_after_one;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    virtual tav_pipe_if.DRV v;
    super.build_phase(phase);
    void'($value$plusargs("BUG=%d", tav_bug));
    if (!uvm_config_db#(virtual tav_pipe_if.DRV)::get(null, "tav_top", "vif", v))
      `uvm_fatal("TAV_NOVIF", "tav_top did not publish the interface")
    uvm_config_db#(virtual tav_pipe_if.DRV)::set(this, "drv", "vif", v);
    sqr = uvm_sequencer#(tav_pipe_item)::type_id::create("sqr", this);
    drv = tav_pipe_driver::type_id::create("drv", this);
    s1 = tav_pipe_one_seq::type_id::create("s1");
    s2 = tav_pipe_rand_seq::type_id::create("s2");
    s3 = tav_pipe_dir_seq::type_id::create("s3");
    uvm_top.set_timeout(5us, 1);                     // a hang ends here instead of running for ever
  endfunction

  function void connect_phase(uvm_phase phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    if (!s2.randomize() with { n == 20; }) `uvm_error("TAV_RSP", "s2 randomize failed")
    s1.start(sqr);
    n_after_one = drv.n_items;
    s2.start(sqr);
    s3.start(sqr);
    phase.drop_objection(this);
  endtask

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_RSP", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail++;
      `uvm_error("TAV_RSP", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function void report_phase(uvm_phase phase);
    string idle = "-";
    // gap before the last directed item minus the gap between two delay = 0 items
    if (drv.t_en.size() >= 3)
      idle = $sformatf("%0d", ((drv.t_en[$] - drv.t_en[$-1]) - (drv.t_en[$-1] - drv.t_en[$-2])) / 10);
    tav_check("1 driver port connections", $sformatf("%0d", drv.seq_item_port.size()), "1");
    tav_check("2 items driven by the one-item sequence", $sformatf("%0d", n_after_one), "1");
    tav_check("3 random sequence: items / wrong results", $sformatf("%0d / %0d", s2.n_sent, s2.n_bad), "20 / 0");
    tav_check("4 directed: pass / swap / add-sub", s3.res, "1234 abcd / abcd 1234 / 1235 1233");
    tav_check("5 idle cycles before the delay = 3 item", idle, "3");
    tav_check("6 get_next_item calls / item_done calls", $sformatf("%0d / %0d", drv.n_items, drv.n_done), "24 / 24");
    tav_check("7 random items whose req was written by the driver", $sformatf("%0d", s2.n_req_touched), "0");
    `uvm_info("TAV_RSP", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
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
    run_test("tav_env2_rsp_test");
  end
endmodule
