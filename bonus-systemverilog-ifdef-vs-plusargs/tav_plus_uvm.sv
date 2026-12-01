// tav_plus_uvm.sv : `ifdef vs $plusargs in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// Set these options for the checks to pass:
//   Compile Options : +define+TAV_FAST +define+TAV_WIDTH=16
//   Run Options     : +TAV_VERBOSE +TAV_LEN=12 +TAV_MODE=burst
//
// What is in here:
//   tav_plus_test   8 self-checks, each printed with `uvm_info and checked with `uvm_error
//     1-2  compile time: `ifdef and a macro with a value
//     3-7  run time: $test$plusargs, $value$plusargs with %d and %s, a missing value, the prefix trap
//     8    UVM: uvm_cmdline_processor reads the same plusarg
//
// Planted bug:
//   add +BUG=1 to the Run Options: TAV_LEN is read with %h instead of %d, so "12" becomes 18 (check 5 fails)

`include "uvm_macros.svh"

`ifndef TAV_WIDTH
  `define TAV_WIDTH 8                      // default when +define+TAV_WIDTH=... is not given
`endif

package tav_plus_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class tav_plus_test extends uvm_test;
    `uvm_component_utils(tav_plus_test)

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
        `uvm_info("TAV_PLUS", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_PLUS", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      string           tav_build, tav_mode, tav_mode_uvm;
      bit [`TAV_WIDTH-1:0] tav_bus;
      int              tav_len   = 4;           // defaults, used if the plusarg is missing
      int              tav_addr  = 'h1000;
      int              tav_got_len, tav_got_mode, tav_got_addr;
      uvm_cmdline_processor tav_clp = uvm_cmdline_processor::get_inst();
      phase.raise_objection(this);

      // 1. `ifdef: the choice is made when compiling, the other branch is not in the build
`ifdef TAV_FAST
      tav_build = "fast";
`else
      tav_build = "slow";
`endif
      tav_check("1 `ifdef TAV_FAST", tav_build, "fast");

      // 2. A macro with a value can size things, which a plusarg never can
      tav_check("2 $bits(tav_bus) from `TAV_WIDTH", $sformatf("%0d", $bits(tav_bus)), "16");

      // 3. $test$plusargs: is the switch there?
      tav_check("3 $test$plusargs(\"TAV_VERBOSE\")", $sformatf("%0d", $test$plusargs("TAV_VERBOSE")), "1");

      // 4. Not given: returns 0, and a missing value keeps the default
      tav_got_addr = $value$plusargs("TAV_ADDR=%h", tav_addr);
      tav_check("4 TAV_QUIET / TAV_ADDR found / tav_addr",
                $sformatf("%0d / %0d / %0h", $test$plusargs("TAV_QUIET"), tav_got_addr, tav_addr), "0 / 0 / 1000");

      // 5. $value$plusargs with %d
      if (tav_bug == 1)
        tav_got_len = $value$plusargs("TAV_LEN=%h", tav_len);   // BUG: "12" read as hex
      else
        tav_got_len = $value$plusargs("TAV_LEN=%d", tav_len);
      tav_check("5 +TAV_LEN=12 read with %d", $sformatf("%0d / %0d", tav_got_len, tav_len), "1 / 12");

      // 6. $value$plusargs with %s
      tav_got_mode = $value$plusargs("TAV_MODE=%s", tav_mode);
      tav_check("6 +TAV_MODE=burst read with %s", $sformatf("%0d / %s", tav_got_mode, tav_mode), "1 / burst");

      // 7. The prefix trap: $test$plusargs matches the START of a plusarg
      tav_check("7 $test$plusargs(\"TAV_LE\") and (\"TAV\")",
                $sformatf("%0d / %0d", $test$plusargs("TAV_LE"), $test$plusargs("TAV")), "1 / 1");

      // 8. UVM's command-line processor sees the same plusargs
      void'(tav_clp.get_arg_value("+TAV_MODE=", tav_mode_uvm));
      tav_check("8 uvm_cmdline_processor +TAV_MODE=", tav_mode_uvm, "burst");

      `uvm_info("TAV_PLUS", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_plus_pkg::*;
  initial run_test("tav_plus_test");
endmodule
