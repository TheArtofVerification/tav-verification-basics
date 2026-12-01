// tav_sva_simple.sv : the smallest assertion + cover example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;
  logic clk = 0, rd = 0, wr = 0;
  always #5 clk = ~clk;

  // The rule: read and write must never be high together
  a_no_rw_overlap: assert property (@(posedge clk) !(rd && wr))
    else `uvm_error("TAV_SVA", $sformatf("rd and wr both high at %0t", $time))

  // Did the test ever do two reads in a row?
  c_back_to_back_rd: cover property (@(posedge clk) rd ##1 rd)
    `uvm_info("TAV_SVA", $sformatf("cover hit: two reads in a row, ending at %0t", $time), UVM_NONE)

  initial begin
    @(negedge clk) rd = 1;            // read
    @(negedge clk) rd = 1;            // read again: the cover should hit
    @(negedge clk) rd = 0; wr = 1;    // write
    @(negedge clk) rd = 1; wr = 1;    // BOTH: the assertion should fire
    @(negedge clk) rd = 0; wr = 0;
    @(negedge clk) $finish;
  end
endmodule
