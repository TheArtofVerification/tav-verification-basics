// tav_rcase_uvm.sv : randcase vs randsequence in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_rcase_test   8 self-checks, each printed with `uvm_info and checked with `uvm_error
//     1-4  randcase:     weights, an error-injection branch, a zero weight, all weights zero
//     5-8  randsequence: in order, weighted choice, if/else, repeat and case
//
// Run options:
//   (none)   all 8 checks pass, 0 errors
//   +BUG=1   the error-injection weight is left at 0, so error packets are never picked (check 2 fails)

`include "uvm_macros.svh"

package tav_rcase_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class tav_rcase_test extends uvm_test;
    `uvm_component_utils(tav_rcase_test)

    int tav_pass, tav_fail, tav_bug;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'($value$plusargs("BUG=%d", tav_bug));
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_RCASE", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_RCASE", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      int    tav_a, tav_b, tav_good, tav_err, tav_never, tav_pick;
      int    tav_w_good = 9;
      int    tav_w_err  = (tav_bug == 1) ? 0 : 1;   // BUG: the error weight is never set
      int    tav_w_zero = 0;
      bit    tav_is_wr  = 1;
      int    tav_op     = 1;
      string tav_s;
      phase.raise_objection(this);

      // 1. Weights 7 : 3 over 10000 picks: the first branch should land near 7000
      repeat (10000) randcase
        7 : tav_a++;
        3 : tav_b++;
      endcase
      `uvm_info("TAV_RCASE", $sformatf("1  counts: 7-weight=%0d 3-weight=%0d", tav_a, tav_b), UVM_LOW)
      tav_check("1 7:3 split, first branch in 6500..7500",
                (tav_a >= 6500 && tav_a <= 7500) ? "in range" : $sformatf("out of range (%0d)", tav_a), "in range");

      // 2. Error injection: weights are expressions, so a test can tune them
      repeat (1000) randcase
        tav_w_good : tav_good++;
        tav_w_err  : tav_err++;
      endcase
      `uvm_info("TAV_RCASE", $sformatf("2  counts: good=%0d err=%0d", tav_good, tav_err), UVM_LOW)
      tav_check("2 error packets picked at least once in 1000", (tav_err > 0) ? "yes" : "no", "yes");

      // 3. A weight of 0 is never picked
      repeat (1000) randcase
        1 : ;
        0 : tav_never++;
      endcase
      tav_check("3 zero-weight branch count", $sformatf("%0d", tav_never), "0");

      // 4. All weights 0: no branch runs at all
      tav_pick = -1;
      randcase
        tav_w_zero : tav_pick = 1;
        tav_w_zero : tav_pick = 2;
      endcase
      tav_check("4 all weights zero, tav_pick", $sformatf("%0d", tav_pick), "-1");

      // 5. randsequence: productions in order
      tav_s = "";
      randsequence (main)
        main  : one two three ;
        one   : { tav_s = {tav_s, "one "};  };
        two   : { tav_s = {tav_s, "two "};  };
        three : { tav_s = {tav_s, "three"}; };
      endsequence
      tav_check("5 sequence in order", tav_s, "one two three");

      // 6. Weighted choice with | and := (a weight of 0 is never chosen)
      tav_a = 0; tav_b = 0;
      repeat (100) randsequence (main)
        main : pick_a := 1 | pick_b := 0 ;
        pick_a : { tav_a++; };
        pick_b : { tav_b++; };
      endsequence
      tav_check("6 choice counts a / b", $sformatf("a=%0d b=%0d", tav_a, tav_b), "a=100 b=0");

      // 7. if / else inside randsequence
      tav_s = "";
      randsequence (main)
        main : if (tav_is_wr) wr else rd ;
        wr   : { tav_s = "WR"; };
        rd   : { tav_s = "RD"; };
      endsequence
      tav_check("7 if (tav_is_wr) wr else rd", tav_s, "WR");

      // 8. repeat and case: build a small traffic pattern
      tav_s = "";
      randsequence (main)
        main  : wr reads ;
        reads : repeat (2) op ;
        op    : case (tav_op) 0 : idle; 1 : rd; endcase ;
        wr    : { tav_s = {tav_s, "WR "}; };
        rd    : { tav_s = {tav_s, "RD "}; };
        idle  : { tav_s = {tav_s, "IDLE "}; };
      endsequence
      tav_check("8 wr, then repeat(2) of case(tav_op)", tav_s, "WR RD RD ");

      `uvm_info("TAV_RCASE", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_rcase_pkg::*;
  initial run_test("tav_rcase_test");
endmodule
