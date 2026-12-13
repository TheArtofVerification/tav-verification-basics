// tav_cover.sv : constraint override in SystemVerilog, with four planted bugs
// The Art of Verification - theartofverification.com
//
// Run on EDA Playground: Synopsys VCS, paste into testbench.sv, leave design.sv empty,
// top module tav_top. Options in Run options:
//   +BUG=1  child constraint has a different name (typo), so both constraints apply
//   +BUG=2  object created from the base class, not the child
//   +BUG=3  child makes the soft constraint hard, so an inline constraint cannot win
//   +BUG=4  constraint_mode(0) called on the wrong object
// Pick UVM 1.2 on EDA Playground.

`include "uvm_macros.svh"
import uvm_pkg::*;

class tav_pkt;
  rand bit [7:0] len;
  rand bit [1:0] kind;
  constraint c_len  { len inside {[1:16]}; }
  constraint c_kind { soft kind != 2'd3; }        // soft: an inline constraint may override it
  virtual function string tav_name(); return "tav_pkt"; endfunction
endclass

class tav_long_pkt extends tav_pkt;
  constraint c_len { len inside {[64:128]}; }     // same name: replaces the parent's c_len
  virtual function string tav_name(); return "tav_long_pkt"; endfunction
endclass

class tav_long_pkt_typo extends tav_pkt;          // +BUG=1
  constraint c_lenn { len inside {[64:128]}; }    // new name: adds to c_len, nothing satisfies both
  virtual function string tav_name(); return "tav_long_pkt_typo"; endfunction
endclass

class tav_pkt_hard extends tav_pkt;               // +BUG=3
  constraint c_kind { kind != 2'd3; }             // same name, but now hard
  virtual function string tav_name(); return "tav_pkt_hard"; endfunction
endclass

class tav_cover_test extends uvm_test;
  `uvm_component_utils(tav_cover_test)
  localparam int N = 10;
  int bug, pass_n, fail_n;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void tav_check(string name, bit ok, string got, string exp);
    if (ok) begin pass_n++; `uvm_info("TAV_CHK", $sformatf("PASS %s: %s", name, got), UVM_LOW) end
    else    begin fail_n++; `uvm_error("TAV_CHK", $sformatf("FAIL %s: got %s, expected %s", name, got, exp)) end
  endfunction

  function string tav_range(int fails, int lo, int hi);
    if (fails == N) return $sformatf("%0d / no values", fails);
    return $sformatf("%0d / %0d..%0d", fails, lo, hi);
  endfunction

  // randomize N times through a base-class handle; constraints come from the object's real class
  function void tav_run(tav_pkt h, output int fails, output int lo, output int hi);
    fails = 0; lo = 255; hi = 0;
    repeat (N) begin
      if (!h.randomize()) fails++;
      else begin
        if (h.len < lo) lo = h.len;
        if (h.len > hi) hi = h.len;
      end
    end
  endfunction

  task run_phase(uvm_phase phase);
    tav_pkt           p, q;
    tav_long_pkt      lp;
    tav_long_pkt_typo tp;
    tav_pkt_hard      hp;
    int fails, lo, hi, k3;
    phase.raise_objection(this);
    if (!$value$plusargs("BUG=%d", bug)) bug = 0;
    `uvm_info("TAV_TEST", $sformatf("BUG=%0d, %0d randomize calls per check", bug, N), UVM_LOW)

    // 1. the base class on its own
    p = new();
    tav_run(p, fails, lo, hi);
    tav_check("1 base class: randomize failures / len", fails == 0 && lo >= 1 && hi <= 16,
              tav_range(fails, lo, hi), "0 / inside 1..16");

    // 2. same-name override, randomized through a base-class handle
    if (bug == 1)      begin tp = new(); p = tp; end
    else if (bug == 2) p = new();
    else               begin lp = new(); p = lp; end
    `uvm_info("TAV_TEST", $sformatf("check 2 object class: %s", p.tav_name()), UVM_LOW)
    tav_run(p, fails, lo, hi);
    tav_check("2 child override: randomize failures / len", fails == 0 && lo >= 64 && hi <= 128,
              tav_range(fails, lo, hi), "0 / inside 64..128");

    // 3. a soft constraint gives way to an inline constraint
    if (bug == 3) begin hp = new(); p = hp; end
    else          p = new();
    fails = 0; k3 = 0;
    repeat (N) begin
      if (!p.randomize() with { kind == 2'd3; }) fails++;
      else if (p.kind == 2'd3) k3++;
    end
    tav_check("3 inline kind == 3 over soft c_kind: failures / items with kind 3", fails == 0 && k3 == N,
              $sformatf("%0d / %0d", fails, k3), $sformatf("0 / %0d", N));

    // 4. constraint_mode(0) switches a constraint off for one object only
    p = new(); q = new();
    if (bug == 4) q.c_len.constraint_mode(0);
    else          p.c_len.constraint_mode(0);
    `uvm_info("TAV_TEST", $sformatf("check 4 c_len.constraint_mode(): p=%0d q=%0d",
              p.c_len.constraint_mode(), q.c_len.constraint_mode()), UVM_LOW)
    fails = 0; lo = 255; hi = 0;
    repeat (N) begin
      if (!p.randomize() with { len > 8'd200; }) fails++;
      else begin
        if (p.len < lo) lo = p.len;
        if (p.len > hi) hi = p.len;
      end
    end
    tav_check("4 c_len off, inline len > 200: failures / len", fails == 0 && lo > 200,
              tav_range(fails, lo, hi), "0 / inside 201..255");

    `uvm_info("TAV_TEST", $sformatf("%0d pass, %0d fail -> %s", pass_n, fail_n, (fail_n ? "FAIL" : "PASS")), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass

module tav_top;
  initial run_test("tav_cover_test");
endmodule
