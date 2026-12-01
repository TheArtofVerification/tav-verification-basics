// tav_uvmsv_simple.sv : a plain SystemVerilog testbench, the "before UVM" picture (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"

// The design: a tiny memory with a one-clock read latency
module tav_mem (input logic clk, en, wr, input logic [7:0] addr, wdata, output bit [7:0] rdata);
  bit [7:0] mem [256];
  always @(posedge clk) begin
    if (en &&  wr) mem[addr] <= wdata;
    if (en && !wr) rdata     <= mem[addr];
  end
endmodule

module tav_top;
  import uvm_pkg::*;
  logic clk = 0, en = 0, wr = 0;
  logic [7:0] addr, wdata;
  bit   [7:0] rdata, d;
  always #5 clk = ~clk;

  tav_mem u_mem (.*);

  // Stimulus, driving and checking all live in this one module
  task automatic tav_write(input [7:0] a, input [7:0] v);
    @(negedge clk) en = 1; wr = 1; addr = a; wdata = v;
    @(negedge clk) en = 0;
  endtask

  task automatic tav_read(input [7:0] a, output [7:0] v);
    @(negedge clk) en = 1; wr = 0; addr = a;
    @(negedge clk) en = 0;
    v = rdata;
  endtask

  initial begin
    tav_write(8'h10, 8'hA0);
    tav_write(8'h20, 8'hA1);
    tav_read (8'h10, d);
    `uvm_info("TAV_SIMPLE", $sformatf("read 'h10 = %h (expect a0) %s", d, (d == 8'hA0) ? "PASS" : "FAIL"), UVM_NONE)
    tav_read (8'h20, d);
    `uvm_info("TAV_SIMPLE", $sformatf("read 'h20 = %h (expect a1) %s", d, (d == 8'hA1) ? "PASS" : "FAIL"), UVM_NONE)
    $finish;
  end
endmodule
