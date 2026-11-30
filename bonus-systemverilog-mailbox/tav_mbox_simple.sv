// tav_mbox_simple.sv : the smallest mailbox example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`timescale 1ns/1ns
`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;
  mailbox #(int) tav_mb = new();            // unbounded

  initial begin
    fork
      begin                                 // producer: puts 3 values at time 0
        for (int i = 1; i <= 3; i++) begin
          tav_mb.put(i * 10);
          `uvm_info("TAV_SIMPLE", $sformatf("put %0d at %0t ns, holds %0d", i * 10, $time, tav_mb.num()), UVM_NONE)
        end
      end
      begin                                 // consumer: takes one every 5 ns
        int v;
        repeat (3) begin
          #5;
          tav_mb.get(v);
          `uvm_info("TAV_SIMPLE", $sformatf("got %0d at %0t ns", v, $time), UVM_NONE)
        end
      end
    join
  end
endmodule
