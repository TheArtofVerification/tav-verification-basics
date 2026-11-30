// tav_inherit_uvm.sv : inheritance in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_base_item     a UVM transaction: rand len, a constraint, a normal method and two virtual methods
//   tav_err_item      extends it: adds an err field, replaces the len constraint, overrides methods,
//                     calls super, and shadows one data member (a classic trap)
//   tav_inherit_test  9 self-checks, each printed with `uvm_info and checked with `uvm_error:
//                     1 constructor order   2 non-virtual call   3 virtual call   4-5 constraint override
//                     6 super in an override   7 shadowed member   8 $cast down (works)   9 $cast down (fails)
//
// Run options:
//   (none)   all 9 checks pass, 0 errors
//   +BUG=1   tav_err_item::describe() forgets super.describe(), so check 6 fails

`include "uvm_macros.svh"

package tav_inherit_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // Base class
  // ---------------------------------------------------------------
  class tav_base_item extends uvm_sequence_item;
    `uvm_object_utils(tav_base_item)

    rand bit [7:0] len;
    int            tav_id = 1;      // the child declares a field with the same name
    static string  tav_trace;       // records the constructor order

    constraint c_len { len inside {[1:4]}; }

    function new(string name = "tav_base_item");
      super.new(name);
      tav_trace = {tav_trace, "base.new "};
    endfunction

    // Not virtual: the HANDLE type picks which version runs
    function string kind();
      return "base";
    endfunction

    // Virtual: the OBJECT type picks which version runs
    virtual function string vkind();
      return "base";
    endfunction

    virtual function string describe();
      return $sformatf("len=%0d", len);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Derived class
  // ---------------------------------------------------------------
  class tav_err_item extends tav_base_item;
    `uvm_object_utils(tav_err_item)

    rand bit err;
    int      tav_id = 2;            // shadows tav_base_item::tav_id
    int      tav_bug;

    constraint c_len { len == 8; }  // same name as the base constraint: replaces it
    constraint c_err { err == 1; }  // new constraint: added on top

    function new(string name = "tav_err_item");
      super.new(name);              // the base constructor runs first
      tav_trace = {tav_trace, "err.new "};
    endfunction

    function string kind();
      return "err";
    endfunction

    virtual function string vkind();
      return "err";
    endfunction

    // Extend the parent's behaviour instead of copying it
    virtual function string describe();
      if (tav_bug == 1)
        return $sformatf("err=%0d", err);                         // BUG: parent part lost
      return {super.describe(), $sformatf(" err=%0d", err)};
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test
  // ---------------------------------------------------------------
  class tav_inherit_test extends uvm_test;
    `uvm_component_utils(tav_inherit_test)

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
        `uvm_info("TAV_OOP", $sformatf("PASS %s: \"%s\"", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_OOP", $sformatf("FAIL %s: got \"%s\", expected \"%s\"", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      tav_err_item  e, e2, e3;
      tav_base_item b, b2;
      phase.raise_objection(this);

      // 1. Constructor order: super.new() runs the parent body first
      tav_base_item::tav_trace = "";
      e = tav_err_item::type_id::create("e");
      e.tav_bug = tav_bug;
      tav_check("1 constructor order", tav_base_item::tav_trace, "base.new err.new ");

      // Upcast: a parent handle can hold a child object, no cast needed
      b = e;

      // 2. Non-virtual method through a parent handle: the handle type decides
      tav_check("2 b.kind()  (not virtual)", b.kind(), "base");

      // 3. Virtual method through a parent handle: the object type decides
      tav_check("3 b.vkind() (virtual)", b.vkind(), "err");

      // 4-5. Constraint override: randomize through the parent handle,
      //    the child's constraints still apply
      if (!b.randomize()) `uvm_error("TAV_OOP", "randomize() failed")
      tav_check("4 len after randomize (c_len replaced)", $sformatf("%0d", e.len), "8");
      tav_check("5 err after randomize (c_err added)", $sformatf("%0d", e.err), "1");

      // 6. super in an override: the child adds to the parent's text
      tav_check("6 b.describe() (virtual + super)", b.describe(), "len=8 err=1");

      // 7. Shadowed data member: fields are NOT virtual, the handle type decides
      tav_check("7 shadowed tav_id via parent / child handle",
                $sformatf("%0d/%0d", b.tav_id, e.tav_id), "1/2");

      // 8. Downcast that works: b really holds a tav_err_item
      tav_check("8 $cast(e2, b) on a child object", $sformatf("%0d", $cast(e2, b)), "1");

      // 9. Downcast that fails safely: b2 holds a plain base object
      b2 = tav_base_item::type_id::create("b2");
      tav_check("9 $cast(e3, b2) on a base object", $sformatf("%0d", $cast(e3, b2)), "0");

      `uvm_info("TAV_OOP", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_inherit_pkg::*;
  initial run_test("tav_inherit_test");
endmodule
