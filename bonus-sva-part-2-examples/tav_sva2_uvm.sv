// tav_sva2_uvm.sv : $stable, $past, disable iff and repetition [*N] [->N] [=N], 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// The design (tav_ctl): after a go pulse it runs one transaction, step by step (st = 1, 2, 3 ...):
//   valid st 1-3, ready st 3, data a5 while valid   busy st 1-3, done st 4
//   beat st 2 and 4, last st 5
// The test sends 3 transactions (go seen at 35, 135, 235 ns) and resets in the middle of the second.
//
// Run options (each +BUG breaks one operator, for a real design reason):
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   data changes while valid waits for ready      $stable fails   (check 1)
//   +BUG=2   ready comes one step early                    $past fails     (check 2)
//   +BUG=3   a_done loses its disable iff (reset ignored)   fails in reset  (check 3)
//   +BUG=4   busy drops after 2 steps instead of 3          [*3] fails      (check 4)
//   +BUG=5   last comes 2 steps late                        [->2] fails, [=2] still passes (check 5)
//   +BUG=6   a third beat before last                       [->2] and [=2] fail (checks 5, 6)

`timescale 1ns/1ns
`include "uvm_macros.svh"

package tav_sva2_pkg;
  int tav_fail[string] = '{"hold":0, "past":0, "done":0, "busy":0, "goto":0, "nonc":0};
  int tav_hit[string]  = '{"hold":0, "past":0, "done":0, "busy":0, "goto":0, "nonc":0};
  int tav_go, tav_last;
  bit tav_stim_done;
endpackage

// The design
module tav_ctl (input logic clk, rst, go,
                output logic valid, ready, busy, done, beat, last, output logic [7:0] data);
  int tav_bug, st;
  initial void'($value$plusargs("BUG=%d", tav_bug));
  always @(posedge clk) begin
    if (rst)            st <= 0;
    else if (go)        st <= 1;
    else if (st != 0)   st <= (st == 8) ? 0 : st + 1;
  end
  always_comb begin
    valid = (st >= 1) && (st <= ((tav_bug == 2) ? 2 : 3));                // BUG=2: ready one step early
    ready = (st == ((tav_bug == 2) ? 2 : 3));
    data  = !valid ? 8'h00 : (tav_bug == 1 && st >= 2) ? 8'ha6 : 8'ha5;   // BUG=1: data changes at st 2
    busy  = (tav_bug == 4) ? (st == 1 || st == 2) : (st >= 1 && st <= 3); // BUG=4: busy too short
    done  = (st == 4);
    beat  = (st == 2) || (st == 4) || (tav_bug == 6 && st == 5);          // BUG=6: a third beat
    last  = (tav_bug == 5) ? (st == 7) : (tav_bug == 6) ? (st == 6) : (st == 5);  // BUG=5: last late
  end
endmodule

// The checker
module tav_ctl_sva (input logic clk, rst, go, valid, ready, busy, done, beat, last, input logic [7:0] data);
  import uvm_pkg::*;
  import tav_sva2_pkg::*;
  int  tav_bug;
  logic rst_g;
  initial void'($value$plusargs("BUG=%d", tav_bug));
  assign rst_g = (tav_bug == 3) ? 1'b0 : rst;    // BUG=3: a_done no longer sees reset

  // 1. $stable: data holds while valid waits for ready
  a_hold: assert property (@(posedge clk) disable iff (rst) (valid && !ready) |=> $stable(data))
            else begin tav_fail["hold"]++; `uvm_info("TAV_SVA2", $sformatf("a_hold FAILED at %0t: data %0h -> %0h", $time, $past(data), data), UVM_LOW) end
  c_hold: cover property (@(posedge clk) disable iff (rst) (valid && !ready) ##1 $stable(data)) tav_hit["hold"]++;

  // 2. $past: ready only 3 steps after a go
  a_past: assert property (@(posedge clk) disable iff (rst) ready |-> $past(go, 3))
            else begin tav_fail["past"]++; `uvm_info("TAV_SVA2", $sformatf("a_past FAILED at %0t: no go 3 edges earlier", $time), UVM_LOW) end
  c_past: cover property (@(posedge clk) disable iff (rst) ready && $past(go, 3)) tav_hit["past"]++;

  // 3. disable iff: done 4 edges after go, but not while reset is high
  a_done: assert property (@(posedge clk) disable iff (rst_g) go |-> ##4 done)
            else begin tav_fail["done"]++; `uvm_info("TAV_SVA2", $sformatf("a_done FAILED at %0t", $time), UVM_LOW) end
  c_done: cover property (@(posedge clk) disable iff (rst) go ##4 done) tav_hit["done"]++;

  // 4. [*3]: busy for 3 edges in a row, then done
  a_busy: assert property (@(posedge clk) disable iff (rst) go |=> busy[*3] ##1 done)
            else begin tav_fail["busy"]++; `uvm_info("TAV_SVA2", $sformatf("a_busy FAILED at %0t", $time), UVM_LOW) end
  c_busy: cover property (@(posedge clk) disable iff (rst) go ##1 busy[*3] ##1 done) tav_hit["busy"]++;

  // 5. [->2]: last on the edge right after the 2nd beat
  a_goto: assert property (@(posedge clk) disable iff (rst) go |=> beat[->2] ##1 last)
            else begin tav_fail["goto"]++; `uvm_info("TAV_SVA2", $sformatf("a_goto FAILED at %0t", $time), UVM_LOW) end
  c_goto: cover property (@(posedge clk) disable iff (rst) go ##1 beat[->2] ##1 last) tav_hit["goto"]++;

  // 6. [=2]: exactly 2 beats, then last, idle edges allowed in between
  a_nonc: assert property (@(posedge clk) disable iff (rst) go |=> beat[=2] ##1 last)
            else begin tav_fail["nonc"]++; `uvm_info("TAV_SVA2", $sformatf("a_nonc FAILED at %0t", $time), UVM_LOW) end
  c_nonc: cover property (@(posedge clk) disable iff (rst) go ##1 beat[=2] ##1 last) tav_hit["nonc"]++;

  // 7. transactions started / completed
  always @(posedge clk) if (!rst) begin
    if (go)   tav_go++;
    if (last) tav_last++;
  end
endmodule

class tav_sva2_test extends uvm_test;
  `uvm_component_utils(tav_sva2_test)
  int tav_pass, tav_fail_n;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    wait (tav_sva2_pkg::tav_stim_done);
    phase.drop_objection(this);
  endtask

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_SVA2", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail_n++;
      `uvm_error("TAV_SVA2", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function void report_phase(uvm_phase phase);
    tav_check("1 $stable  (valid && !ready) |=> $stable(data): failures", $sformatf("%0d", tav_sva2_pkg::tav_fail["hold"]), "0");
    tav_check("2 $past    ready |-> $past(go, 3): failures",              $sformatf("%0d", tav_sva2_pkg::tav_fail["past"]), "0");
    tav_check("3 disable iff  go |-> ##4 done: failures",                $sformatf("%0d", tav_sva2_pkg::tav_fail["done"]), "0");
    tav_check("4 [*3]     go |=> busy[*3] ##1 done: failures",            $sformatf("%0d", tav_sva2_pkg::tav_fail["busy"]), "0");
    tav_check("5 [->2]    go |=> beat[->2] ##1 last: failures",           $sformatf("%0d", tav_sva2_pkg::tav_fail["goto"]), "0");
    tav_check("6 [=2]     go |=> beat[=2] ##1 last: failures",            $sformatf("%0d", tav_sva2_pkg::tav_fail["nonc"]), "0");
    tav_check("7 transactions started / completed (one cut by reset)",
              $sformatf("%0d / %0d", tav_sva2_pkg::tav_go, tav_sva2_pkg::tav_last), "3 / 2");
    `uvm_info("TAV_SVA2", $sformatf("cover hits: hold %0d, past %0d, done %0d, busy %0d, goto %0d, nonc %0d",
              tav_sva2_pkg::tav_hit["hold"], tav_sva2_pkg::tav_hit["past"], tav_sva2_pkg::tav_hit["done"], tav_sva2_pkg::tav_hit["busy"], tav_sva2_pkg::tav_hit["goto"], tav_sva2_pkg::tav_hit["nonc"]), UVM_NONE)
    `uvm_info("TAV_SVA2", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail_n), UVM_NONE)
  endfunction
endclass

module tav_top;
  import uvm_pkg::*;
  logic clk = 0, rst = 1, go = 0;
  logic valid, ready, busy, done, beat, last;
  logic [7:0] data;
  always #5 clk = ~clk;          // rising edges at 5, 15, 25, ...

  tav_ctl     u_dut (.*);
  tav_ctl_sva u_sva (.*);

  task tav_go_at(int t);         // go seen on the rising edge at t ns
    #((t - 5) - $time) go = 1;
    #10 go = 0;
  endtask

  initial begin
    #20 rst = 0;                 // reset for the edges at 5 and 15
    tav_go_at(35);               // transaction 1
    tav_go_at(135);              // transaction 2 ...
    #20 rst = 1;                 // ... reset seen at 165 and 175 ns, in the middle of it
    #20 rst = 0;
    tav_go_at(235);              // transaction 3
    #100 tav_sva2_pkg::tav_stim_done = 1;
  end

  initial run_test("tav_sva2_test");
endmodule
