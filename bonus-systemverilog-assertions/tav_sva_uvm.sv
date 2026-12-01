// tav_sva_uvm.sv : assertions and their advantages, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_sva_pkg     counters that the assertion and cover action blocks update
//   tav_arb         a tiny design: gnt follows req one clock later (registered)
//   tav_arb_sva     the checker: assertions and covers, attached to tav_arb with bind
//   tav_top         clock, reset and a fixed stimulus, including two rd/wr overlaps on purpose
//   tav_sva_test    7 self-checks on the counters, each printed with `uvm_info and checked with `uvm_error
//
// Run options:
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   the design misses one grant, so the assertion fires and the cover count drops (checks 2 and 3 fail)

`timescale 1ns/1ns
`include "uvm_macros.svh"

package tav_sva_pkg;
  int    tav_req_gnt_fail, tav_req_gnt_hit, tav_btb_hit, tav_rst_req_hit;
  int    tav_rw_fail, tav_rw_driven;
  string tav_sva_path;
  bit    tav_done;
endpackage

// ---------------------------------------------------------------
// The design: gnt follows req one clock later
// ---------------------------------------------------------------
module tav_arb (input logic clk, rst, req, rd, wr, output logic gnt);
  int tav_bug, tav_cyc;
  initial void'($value$plusargs("BUG=%d", tav_bug));
  always_ff @(posedge clk) begin
    tav_cyc <= tav_cyc + 1;
    if (rst)                              gnt <= 1'b0;
    else if (tav_bug == 1 && tav_cyc == 8) gnt <= 1'b0;    // BUG: one grant is missed (the request driven in cycle 7)
    else                                  gnt <= req;
  end
endmodule

// ---------------------------------------------------------------
// The checker, kept separate from the design
// ---------------------------------------------------------------
module tav_arb_sva (input logic clk, rst, req, gnt, rd, wr);
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import tav_sva_pkg::*;

  initial tav_sva_path = $sformatf("%m");

  // Rule 1: every request is granted on the next clock (switched off during reset)
  a_req_gnt: assert property (@(posedge clk) disable iff (rst) req |=> gnt)
    else begin
      tav_req_gnt_fail++;
      `uvm_info("TAV_SVA", $sformatf("a_req_gnt FAILED at %0t: req was not granted", $time), UVM_LOW)
    end

  // Rule 2: rd and wr never together
  a_no_rw: assert property (@(posedge clk) !(rd && wr))
    else begin
      tav_rw_fail++;
      `uvm_info("TAV_SVA", $sformatf("a_no_rw FAILED at %0t: rd and wr both high", $time), UVM_LOW)
    end

  // Coverage: did these things really happen?
  c_req_gnt: cover property (@(posedge clk) disable iff (rst) req ##1 gnt) tav_req_gnt_hit++;
  c_btb:     cover property (@(posedge clk) disable iff (rst) req ##1 req) tav_btb_hit++;
  c_rst_req: cover property (@(posedge clk) rst && req)                    tav_rst_req_hit++;
endmodule

// Attach the checker to every tav_arb, without touching the design file
bind tav_arb tav_arb_sva u_sva (.*);

// ---------------------------------------------------------------
// The test: reads the counters at the end
// ---------------------------------------------------------------
package tav_sva_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import tav_sva_pkg::*;

  class tav_sva_test extends uvm_test;
    `uvm_component_utils(tav_sva_test)

    int tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_SVA", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_SVA", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      int tav_len, tav_imm_pass, tav_imm_fail;
      phase.raise_objection(this);

      // 1. Immediate assertion: checked right now, inside procedural code
      tav_len = 4;
      assert (tav_len inside {[1:8]}) tav_imm_pass++; else tav_imm_fail++;
      tav_len = 12;
      assert (tav_len inside {[1:8]}) tav_imm_pass++;
      else begin
        tav_imm_fail++;
        `uvm_info("TAV_SVA", "immediate assert caught tav_len = 12", UVM_LOW)
      end
      tav_check("1 immediate assert: pass / fail", $sformatf("%0d / %0d", tav_imm_pass, tav_imm_fail), "1 / 1");

      wait (tav_done);

      // 2-7. Concurrent assertions and covers, counted by their action blocks
      tav_check("2 a_req_gnt failures", $sformatf("%0d", tav_req_gnt_fail), "0");
      tav_check("3 c_req_gnt hits (req then gnt)", $sformatf("%0d", tav_req_gnt_hit), "3");
      tav_check("4 c_btb hits (two requests in a row)", $sformatf("%0d", tav_btb_hit), "1");
      tav_check("5 rd/wr overlaps driven / a_no_rw failures (one inside $assertoff)",
                $sformatf("%0d / %0d", tav_rw_driven, tav_rw_fail), "2 / 1");
      tav_check("6 bind: checker instance path", tav_sva_path, "tav_top.u_arb.u_sva");
      // (check 2 already shows that this request did not cause an a_req_gnt failure)
      tav_check("7 req during reset seen (disable iff ignores it)", $sformatf("%0d", tav_rst_req_hit), "1");

      `uvm_info("TAV_SVA", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass
endpackage

// ---------------------------------------------------------------
// Top: clock, reset, stimulus (driven on the falling edge, sampled on the rising edge)
// ---------------------------------------------------------------
module tav_top;
  import uvm_pkg::*;
  import tav_sva_pkg::*;
  import tav_sva_test_pkg::*;

  logic clk = 0, rst = 1, req = 0, rd = 0, wr = 0, gnt;
  always #5 clk = ~clk;

  tav_arb u_arb (.clk, .rst, .req, .rd, .wr, .gnt);

  task automatic tav_cycle(bit r, bit q, bit rd_v, bit wr_v);
    @(negedge clk);
    rst = r; req = q; rd = rd_v; wr = wr_v;
    if (rd_v && wr_v) tav_rw_driven++;
  endtask

  initial begin
    //        rst req rd wr
    tav_cycle(1,  0,  0, 0);
    tav_cycle(1,  1,  0, 0);   // a request during reset: disable iff ignores it
    tav_cycle(1,  0,  0, 0);
    tav_cycle(0,  0,  0, 0);   // reset released
    tav_cycle(0,  1,  0, 0);   // request
    tav_cycle(0,  1,  0, 0);   // request again: back to back
    tav_cycle(0,  0,  0, 0);
    tav_cycle(0,  1,  0, 0);   // request (the one +BUG=1 does not grant)
    tav_cycle(0,  0,  0, 0);
    tav_cycle(0,  0,  1, 1);   // rd and wr together: a_no_rw fires
    tav_cycle(0,  0,  0, 0);
    $assertoff(0, tav_top.u_arb.u_sva.a_no_rw);
    tav_cycle(0,  0,  1, 1);   // rd and wr together again, but a_no_rw is off
    tav_cycle(0,  0,  0, 0);
    $asserton(0, tav_top.u_arb.u_sva.a_no_rw);
    tav_cycle(0,  0,  0, 0);
    tav_cycle(0,  0,  0, 0);
    tav_done = 1;
  end

  initial run_test("tav_sva_test");
endmodule
