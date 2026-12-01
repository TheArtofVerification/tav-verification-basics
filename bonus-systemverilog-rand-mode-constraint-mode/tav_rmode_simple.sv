// tav_rmode_simple.sv : the smallest rand_mode / constraint_mode example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"
import uvm_pkg::*;

class tav_packet;
  rand bit [7:0] addr;
  rand bit [3:0] len;
  constraint c_len { len inside {[1:8]}; }
endclass

module tav_top;
  tav_packet p;

  initial begin
    p = new();
    p.addr = 8'hA5;
    p.addr.rand_mode(0);                    // freeze addr: it keeps 'hA5
    repeat (3) begin
      void'(p.randomize());
      `uvm_info("TAV_SIMPLE", $sformatf("rand_mode(0) on addr : addr=%h len=%0d", p.addr, p.len), UVM_NONE)
    end

    p.c_len.constraint_mode(0);             // drop the rule: len may now be 9..15
    void'(p.randomize() with { len == 12; });
    `uvm_info("TAV_SIMPLE", $sformatf("c_len off, len == 12 : addr=%h len=%0d", p.addr, p.len), UVM_NONE)
  end
endmodule
