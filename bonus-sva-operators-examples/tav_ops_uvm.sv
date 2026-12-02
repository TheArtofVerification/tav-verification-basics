// tav_ops_uvm.sv : the basic SVA operators on a small design, 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_ops_pkg    counters that the assertion and cover action blocks update
//   tav_resp       the design: on req, busy rises next cycle, ack pulses 2 cycles after req, then busy falls
//   tav_resp_sva   one assertion and one cover per operator: ##2, ##[1:3], |->, |=>, $rose, $fell
//   tav_ops_test   7 self-checks on the counters
//
// Run options (each +BUG makes a different operator fail, for a real reason):
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   ack comes 3 cycles after req, not 2:        ##2 fails, ##[1:3] still passes   (check 1 fails)
//   +BUG=2   ack comes 5 cycles after req:                ##2 and ##[1:3] both fail         (checks 1, 2 fail)
//   +BUG=3   busy stays high one cycle after ack:         |=> !busy and $fell fail           (checks 4, 6 fail)
//   +BUG=4   busy drops on the same edge ack rises:       |-> busy and $fell fail            (checks 3, 6 fail)
//   +BUG=5   busy comes out of reset high:                $rose fails for the first request (check 5 fails)

`timescale 1ns/1ns
`include "uvm_macros.svh"

package tav_ops_pkg;
  int tav_fail[string] = '{"fixed":0, "range":0, "overlap":0, "next":0, "rose":0, "fell":0};  // assertion failures
  int tav_hit[string]  = '{"fixed":0, "range":0, "overlap":0, "next":0, "rose":0, "fell":0};  // cover matches
  int tav_cycles, tav_reqs;    // clock edges out of reset, and edges with req high
  bit tav_stim_done;
endpackage

// The design
module tav_resp (input logic clk, rst, req, output logic busy, ack);
  int tav_bug, tav_lat;
  int cnt;
  logic late;
  initial begin
    void'($value$plusargs("BUG=%d", tav_bug));
    tav_lat = (tav_bug == 1) ? 3 : (tav_bug == 2) ? 5 : 2;    // BUG=1 / BUG=2: slower ack
  end
  always @(posedge clk) begin
    if (rst) begin
      busy <= (tav_bug == 5);                                // BUG=5: busy high out of reset
      ack <= 0; cnt <= 0; late <= 0;
    end
    else begin
      ack <= 0; late <= 0;
      if (req) begin
        busy <= 1; cnt <= 1;
      end
      else if (cnt != 0) begin
        if (cnt == tav_lat - 1) begin
          ack <= 1; cnt <= 0;
          if (tav_bug == 4) busy <= 0;                       // BUG=4: busy drops as ack rises
        end
        else cnt <= cnt + 1;
      end
      if (ack) begin
        if (tav_bug == 3) late <= 1;                         // BUG=3: busy drops one cycle late
        else busy <= 0;
      end
      if (late) busy <= 0;
    end
  end
endmodule

// The checker: one assertion + one cover per operator
module tav_resp_sva (input logic clk, rst, req, busy, ack);
  import uvm_pkg::*;
  import tav_ops_pkg::*;

  // 1. ##N: ack exactly 2 cycles after req
  a_fixed:   assert property (@(posedge clk) disable iff (rst) req |-> ##2 ack)
               else begin tav_fail["fixed"]++; `uvm_info("TAV_OPS", $sformatf("a_fixed FAILED at %0t", $time), UVM_LOW) end
  c_fixed:   cover property (@(posedge clk) disable iff (rst) req ##2 ack) tav_hit["fixed"]++;

  // 2. ##[m:n]: ack somewhere 1 to 3 cycles after req
  a_range:   assert property (@(posedge clk) disable iff (rst) req |-> ##[1:3] ack)
               else begin tav_fail["range"]++; `uvm_info("TAV_OPS", $sformatf("a_range FAILED at %0t", $time), UVM_LOW) end
  c_range:   cover property (@(posedge clk) disable iff (rst) req ##[1:3] ack) tav_hit["range"]++;

  // 3. |-> : busy is still high in the same cycle as ack
  a_overlap: assert property (@(posedge clk) disable iff (rst) ack |-> busy)
               else begin tav_fail["overlap"]++; `uvm_info("TAV_OPS", $sformatf("a_overlap FAILED at %0t", $time), UVM_LOW) end
  c_overlap: cover property (@(posedge clk) disable iff (rst) ack && busy) tav_hit["overlap"]++;

  // 4. |=> : busy is low in the cycle after ack
  a_next:    assert property (@(posedge clk) disable iff (rst) ack |=> !busy)
               else begin tav_fail["next"]++; `uvm_info("TAV_OPS", $sformatf("a_next FAILED at %0t", $time), UVM_LOW) end
  c_next:    cover property (@(posedge clk) disable iff (rst) ack ##1 !busy) tav_hit["next"]++;

  // 5. $rose: busy goes 0 -> 1 in the cycle after req
  a_rose:    assert property (@(posedge clk) disable iff (rst) req |=> $rose(busy))
               else begin tav_fail["rose"]++; `uvm_info("TAV_OPS", $sformatf("a_rose FAILED at %0t", $time), UVM_LOW) end
  c_rose:    cover property (@(posedge clk) disable iff (rst) req ##1 $rose(busy)) tav_hit["rose"]++;

  // 6. $fell: busy goes 1 -> 0 in the cycle after ack
  a_fell:    assert property (@(posedge clk) disable iff (rst) ack |=> $fell(busy))
               else begin tav_fail["fell"]++; `uvm_info("TAV_OPS", $sformatf("a_fell FAILED at %0t", $time), UVM_LOW) end
  c_fell:    cover property (@(posedge clk) disable iff (rst) ack ##1 $fell(busy)) tav_hit["fell"]++;

  // 7. vacuity: count every edge, and the edges where a_fixed really had something to check
  always @(posedge clk) if (!rst) begin
    tav_cycles++;
    if (req) tav_reqs++;
  end
endmodule

class tav_ops_test extends uvm_test;
  `uvm_component_utils(tav_ops_test)
  int tav_pass, tav_fail_n;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    wait (tav_ops_pkg::tav_stim_done);
    phase.drop_objection(this);
  endtask

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_OPS", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail_n++;
      `uvm_error("TAV_OPS", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function string tav_fh(string k);   // "failures / cover hits" for one operator
    int f = tav_ops_pkg::tav_fail.exists(k) ? tav_ops_pkg::tav_fail[k] : 0;
    int h = tav_ops_pkg::tav_hit.exists(k)  ? tav_ops_pkg::tav_hit[k]  : 0;
    return $sformatf("%0d / %0d", f, h);
  endfunction

  function void report_phase(uvm_phase phase);
    tav_check("1 ##2      req |-> ##2 ack: failures / cover hits", tav_fh("fixed"), "0 / 3");
    tav_check("2 ##[1:3]  req |-> ##[1:3] ack: failures / cover hits", tav_fh("range"), "0 / 3");
    tav_check("3 |->      ack |-> busy: failures / cover hits", tav_fh("overlap"), "0 / 3");
    tav_check("4 |=>      ack |=> !busy: failures / cover hits", tav_fh("next"), "0 / 3");
    tav_check("5 $rose    req |=> $rose(busy): failures / cover hits", tav_fh("rose"), "0 / 3");
    tav_check("6 $fell    ack |=> $fell(busy): failures / cover hits", tav_fh("fell"), "0 / 3");
    tav_check("7 a_fixed attempts: real (req high) / vacuous",
              $sformatf("%0d / %0d", tav_ops_pkg::tav_reqs, tav_ops_pkg::tav_cycles - tav_ops_pkg::tav_reqs), "3 / 23");
    `uvm_info("TAV_OPS", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail_n), UVM_NONE)
  endfunction
endclass

module tav_top;
  import uvm_pkg::*;
  logic clk = 0, rst = 1, req = 0;
  logic busy, ack;
  always #5 clk = ~clk;          // rising edges at 5, 15, 25, ...

  tav_resp     u_dut (.*);
  tav_resp_sva u_sva (.*);

  task tav_req();
    @(negedge clk) req = 1;
    @(negedge clk) req = 0;
    repeat (5) @(negedge clk);
  endtask

  initial begin
    repeat (2) @(negedge clk);   // reset for the edges at 5 and 15
    rst = 0;
    repeat (3) tav_req();        // requests seen at 35, 105 and 175 ns
    repeat (5) @(negedge clk);   // room for the slowest design (+BUG=2) to finish
    tav_ops_pkg::tav_stim_done = 1;
  end

  initial run_test("tav_ops_test");
endmodule
