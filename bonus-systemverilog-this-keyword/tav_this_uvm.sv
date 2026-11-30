// tav_this_uvm.sv : the "this" keyword in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_pkt        a class whose constructor argument has the same name as a member
//   tav_err_pkt    a child of it, to show this vs super and virtual dispatch through this
//   tav_sb         a tiny scoreboard that objects register themselves with, using this
//   tav_item       a UVM transaction, for an inline constraint with local::
//   tav_env        builds a driver with create("drv", this)
//   tav_this_test  8 self-checks, each printed with `uvm_info and checked with `uvm_error
//
// Run options:
//   (none)   all 8 checks pass, 0 errors
//   +BUG=1   the tav_pkt constructor writes "tav_len = tav_len;" without this, so check 1 fails

`include "uvm_macros.svh"

package tav_this_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  typedef class tav_pkt;

  // ---------------------------------------------------------------
  // A tiny scoreboard: objects hand themselves to it with this
  // ---------------------------------------------------------------
  class tav_sb;
    tav_pkt tav_seen[$];
    function void tav_register(tav_pkt p);
      tav_seen.push_back(p);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Base class
  // ---------------------------------------------------------------
  class tav_pkt;
    int tav_len;          // same name as the constructor argument
    int tav_id;           // different name from the argument
    static int tav_bug;

    function new(int tav_len, int id, tav_sb sb);
      if (tav_bug == 1)
        tav_len = tav_len;        // BUG: both names mean the argument, the member stays 0
      else
        this.tav_len = tav_len;   // this.tav_len is the member, tav_len is the argument
      tav_id = id;                // no clash, so no this needed
      sb.tav_register(this);      // pass the current object to someone else
    endfunction

    function tav_pkt tav_self();
      return this;                // a method can hand back its own object
    endfunction

    virtual function string vkind();
      return "base";
    endfunction

    function string tav_ask();
      return this.vkind();        // this is the OBJECT, so a child object answers
    endfunction

    virtual function string describe();
      return "base";
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Child class
  // ---------------------------------------------------------------
  class tav_err_pkt extends tav_pkt;
    function new(int tav_len, int id, tav_sb sb);
      super.new(tav_len, id, sb);
    endfunction

    virtual function string vkind();
      return "err";
    endfunction

    virtual function string describe();
      return "child";
    endfunction

    function string tav_both();
      return {this.describe(), "/", super.describe()};   // this: my version, super: the parent's
    endfunction
  endclass

  // ---------------------------------------------------------------
  // UVM pieces
  // ---------------------------------------------------------------
  class tav_item extends uvm_sequence_item;
    `uvm_object_utils(tav_item)
    rand int tav_len;
    constraint c_len { tav_len inside {[1:100]}; }
    function new(string name = "tav_item");
      super.new(name);
    endfunction
  endclass

  class tav_drv extends uvm_component;
    `uvm_component_utils(tav_drv)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  class tav_env extends uvm_env;
    `uvm_component_utils(tav_env)
    tav_drv drv;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      drv = tav_drv::type_id::create("drv", this);   // this = the env, the new driver's parent
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test
  // ---------------------------------------------------------------
  class tav_this_test extends uvm_test;
    `uvm_component_utils(tav_this_test)

    tav_env env;
    int     tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'($value$plusargs("BUG=%d", tav_pkt::tav_bug));
      env = tav_env::type_id::create("env", this);
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_THIS", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_THIS", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      tav_sb      sb = new();
      tav_pkt     p, q, b;
      tav_err_pkt e;
      tav_item    it;
      int         tav_len = 5;    // a local with the same name as the item's field
      phase.raise_objection(this);

      p = new(4, 7, sb);

      // 1. this.tav_len = tav_len: the member gets the argument
      tav_check("1 p.tav_len (name clash, uses this)", $sformatf("%0d", p.tav_len), "4");

      // 2. No clash: tav_id = id works without this
      tav_check("2 p.tav_id (no clash)", $sformatf("%0d", p.tav_id), "7");

      // 3. The constructor passed this to the scoreboard: it holds the same object
      tav_check("3 sb holds p itself (1 = same handle)", $sformatf("%0d", sb.tav_seen[0] == p), "1");

      // 4. A method that returns this gives back the same object
      q = p.tav_self();
      tav_check("4 p.tav_self() == p", $sformatf("%0d", q == p), "1");

      // 5. this inside a base-class method still means the whole object
      e = new(8, 9, sb);
      b = e;
      tav_check("5 b.tav_ask() on a child object", b.tav_ask(), "err");

      // 6. this.method() vs super.method() in the child
      tav_check("6 e.tav_both() (this / super)", e.tav_both(), "child/base");

      // 7. In UVM, create("drv", this) makes the env the parent
      tav_check("7 drv parent / full name",
                $sformatf("%s / %s", env.drv.get_parent().get_full_name(), env.drv.get_full_name()),
                "uvm_test_top.env / uvm_test_top.env.drv");

      // 8. Inline constraint: plain names mean the item, local:: means the caller
      it = tav_item::type_id::create("it");
      if (!it.randomize() with { tav_len == local::tav_len; })
        `uvm_error("TAV_THIS", "randomize() failed")
      tav_check("8 it.tav_len with local::tav_len", $sformatf("%0d", it.tav_len), "5");

      `uvm_info("TAV_THIS", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_this_pkg::*;
  initial run_test("tav_this_test");
endmodule
