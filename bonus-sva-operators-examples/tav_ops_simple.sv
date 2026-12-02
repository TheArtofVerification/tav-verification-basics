// tav_ops_simple.sv : the same waveform checked with |-> and with |=> (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;
  logic clk = 0, req = 0, gnt = 0;
  always #5 clk = ~clk;          // rising edges at 5, 15, 25, ...

  // |-> : gnt must be high in the SAME cycle as req
  a_same: assert property (@(posedge clk) req |-> gnt)
    else `uvm_info("TAV_OPS", $sformatf("a_same (req |-> gnt) FAILED at %0t", $time), UVM_NONE)

  // |=> : gnt must be high in the NEXT cycle after req
  a_next: assert property (@(posedge clk) req |=> gnt)
    else `uvm_info("TAV_OPS", $sformatf("a_next (req |=> gnt) FAILED at %0t", $time), UVM_NONE)

  initial begin
    @(negedge clk) begin req = 1; gnt = 0; end   // seen at 15: gnt is late by one cycle
    @(negedge clk) begin req = 0; gnt = 1; end   // seen at 25
    @(negedge clk) begin req = 1; gnt = 1; end   // seen at 35: gnt in the same cycle
    @(negedge clk) begin req = 0; gnt = 0; end   // seen at 45
    @(negedge clk) $finish;
  end
endmodule
