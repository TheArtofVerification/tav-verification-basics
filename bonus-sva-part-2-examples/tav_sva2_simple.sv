// tav_sva2_simple.sv : $stable in one handshake rule (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;
  logic clk = 0, valid = 0, ready = 0;
  logic [7:0] data = 0;
  always #5 clk = ~clk;          // rising edges at 5, 15, 25, ...

  // While valid waits for ready, data must not change
  a_hold: assert property (@(posedge clk) (valid && !ready) |=> $stable(data))
    else `uvm_info("TAV_SVA2", $sformatf("a_hold FAILED at %0t: data went %0h -> %0h while waiting",
                   $time, $past(data), data), UVM_NONE)

  initial begin
    @(negedge clk) begin valid = 1; data = 8'h10; end   // seen at 15: waiting
    @(negedge clk);                                     // seen at 25: waiting, data held
    @(negedge clk) ready = 1;                           // seen at 35: handshake
    @(negedge clk) begin valid = 0; ready = 0; end      // seen at 45: idle
    @(negedge clk) begin valid = 1; data = 8'h20; end   // seen at 55: waiting
    @(negedge clk) data = 8'h21;                        // seen at 65: data changed while waiting
    @(negedge clk) ready = 1;                           // seen at 75: handshake
    @(negedge clk) begin valid = 0; ready = 0; end
    @(negedge clk) $finish;
  end
endmodule
