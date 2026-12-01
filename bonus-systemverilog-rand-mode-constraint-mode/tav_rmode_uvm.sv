// tav_rmode_uvm.sv : rand_mode vs constraint_mode in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_packet      rand addr and len, constraints c_len (1..8) and c_addr (addr >= 'h10)
//   tav_axi_item    a UVM transaction with a legal-length rule, for an error test
//   tav_rmode_test  8 self-checks, each printed with `uvm_info and checked with `uvm_error
//
// Note: checks 3 and 5 make randomize() fail ON PURPOSE, so VCS prints constraint-solver messages there.
//
// Run options:
//   (none)   all 8 checks pass, 0 errors
//   +BUG=1   check 3 uses len.rand_mode(0) where it meant c_len.constraint_mode(0), so check 3 fails

`include "uvm_macros.svh"

package tav_rmode_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class tav_packet;
    rand bit [7:0] addr;
    rand bit [3:0] len;
    constraint c_len  { len inside {[1:8]}; }
    constraint c_addr { addr >= 8'h10; }
  endclass

  class tav_axi_item extends uvm_sequence_item;
    `uvm_object_utils(tav_axi_item)
    rand bit [7:0] tav_len;
    constraint c_legal_len { tav_len inside {[1:16]}; }
    function new(string name = "tav_axi_item");
      super.new(name);
    endfunction
  endclass

  class tav_rmode_test extends uvm_test;
    `uvm_component_utils(tav_rmode_test)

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
        `uvm_info("TAV_RMODE", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_RMODE", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      tav_packet   p;
      tav_axi_item it;
      string       s;
      int          ok_on, ok_off;
      phase.raise_objection(this);

      // 1. rand_mode(0) freezes one variable: addr keeps its value over 3 randomize() calls
      p = new();
      p.addr = 8'hA5;
      p.addr.rand_mode(0);
      s = "";
      repeat (3) begin
        void'(p.randomize());
        s = {s, $sformatf("%h ", p.addr)};
      end
      tav_check("1 addr after 3 randomize() with addr.rand_mode(0)", s, "a5 a5 a5 ");

      // 2. rand_mode() with no argument reads the state: 0 = frozen, 1 = random
      tav_check("2 addr.rand_mode() / len.rand_mode()",
                $sformatf("%0d / %0d", p.addr.rand_mode(), p.len.rand_mode()), "0 / 1");

      // 3. constraint_mode(0) drops one rule: len == 12 fails with c_len on, works with it off
      p = new();
      ok_on = p.randomize() with { len == 12; };                 // fails on purpose: c_len says 1..8
      if (tav_bug == 1)
        p.len.rand_mode(0);                                       // BUG: freezes len, the rule stays on
      else
        p.c_len.constraint_mode(0);
      ok_off = p.randomize() with { len == 12; };
      tav_check("3 len == 12 with c_len on / off, then len",
                $sformatf("%0d / %0d, len=%0d", ok_on, ok_off, p.len), "0 / 1, len=12");

      // 4. constraint_mode() with no argument reads the state (its own object, so check 3 does not affect it)
      p = new();
      p.c_len.constraint_mode(0);
      tav_check("4 c_len.constraint_mode() / c_addr.constraint_mode()",
                $sformatf("%0d / %0d", p.c_len.constraint_mode(), p.c_addr.constraint_mode()), "0 / 1");

      // 5. The trap: a frozen variable must still obey the rules
      p = new();
      p.addr = 8'h05;                                             // breaks c_addr (addr >= 'h10)
      p.addr.rand_mode(0);
      tav_check("5 randomize() with frozen addr='h05 and c_addr on", $sformatf("%0d", p.randomize()), "0");

      // 6. rand_mode(0) on the whole object: nothing changes, but the rules are still checked
      p = new();
      p.addr = 8'h20; p.len = 3;
      p.rand_mode(0);
      tav_check("6 p.rand_mode(0): randomize() / addr / len",
                $sformatf("%0d / %h / %0d", p.randomize(), p.addr, p.len), "1 / 20 / 3");

      // 7. randomize(len): only len is randomized this time, addr stays even though it is rand
      p = new();
      p.addr = 8'h77;
      tav_check("7 randomize(len): result / addr / len in 1..8",
                $sformatf("%0d / %h / %0d", p.randomize(len), p.addr, (p.len inside {[1:8]})), "1 / 77 / 1");

      // 8. UVM error test: switch off the legal-length rule to send a zero-length item
      it = tav_axi_item::type_id::create("it");
      it.c_legal_len.constraint_mode(0);
      tav_check("8 error item: randomize() with tav_len == 0",
                $sformatf("%0d / len=%0d", it.randomize() with { tav_len == 0; }, it.tav_len), "1 / len=0");

      `uvm_info("TAV_RMODE", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_rmode_pkg::*;
  initial run_test("tav_rmode_test");
endmodule
