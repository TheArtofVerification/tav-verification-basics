// tav_create_uvm.sv : create() vs new() in UVM, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_item / tav_err_item   a transaction and a child of it (objects)
//   tav_drv  / tav_err_drv    a driver-like component and a child of it (components)
//   tav_env                   builds three drivers: d0 and d1 with create(), d2 with new()
//   tav_create_test           sets a type override (objects) and an instance override (components),
//                             then makes 8 self-checks with `uvm_info and `uvm_error
//
// Run options:
//   (none)   all 8 checks pass, 0 errors
//   +BUG=1   tav_env builds d1 with new() instead of create(), so its instance override is lost

`include "uvm_macros.svh"

package tav_create_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // Objects: a transaction and an error variant
  // ---------------------------------------------------------------
  class tav_item extends uvm_sequence_item;
    `uvm_object_utils(tav_item)
    static string tav_trace;   // records which constructors ran
    function new(string name = "tav_item");
      super.new(name);
      tav_trace = {tav_trace, "item.new "};
    endfunction
  endclass

  class tav_err_item extends tav_item;
    `uvm_object_utils(tav_err_item)
    function new(string name = "tav_err_item");
      super.new(name);
      tav_trace = {tav_trace, "err.new "};
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Components: a driver-like component and an error variant
  // ---------------------------------------------------------------
  class tav_drv extends uvm_component;
    `uvm_component_utils(tav_drv)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  class tav_err_drv extends tav_drv;
    `uvm_component_utils(tav_err_drv)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Env: three drivers, built two different ways
  // ---------------------------------------------------------------
  class tav_env extends uvm_env;
    `uvm_component_utils(tav_env)
    tav_drv d0, d1, d2;
    int     tav_bug;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'($value$plusargs("BUG=%d", tav_bug));
      d0 = tav_drv::type_id::create("d0", this);       // through the factory
      if (tav_bug == 1)
        d1 = new("d1", this);                          // BUG: skips the factory
      else
        d1 = tav_drv::type_id::create("d1", this);     // through the factory
      d2 = new("d2", this);                            // plain new(): never overridden
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test
  // ---------------------------------------------------------------
  class tav_create_test extends uvm_test;
    `uvm_component_utils(tav_create_test)

    tav_env env;
    int     tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      // Objects: every tav_item built through the factory becomes a tav_err_item
      tav_item::type_id::set_type_override(tav_err_item::get_type());
      // Components: only the driver at this path becomes a tav_err_drv
      tav_drv::type_id::set_inst_override(tav_err_drv::get_type(), "env.d1", this);
      env = tav_env::type_id::create("env", this);
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_CREATE", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_CREATE", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      tav_item    a, b, c;
      uvm_object  o;
      uvm_factory f = uvm_factory::get();
      phase.raise_objection(this);

      // 1. new() ignores the type override
      tav_item::tav_trace = "";
      a = new("a");
      tav_check("1 new(\"a\") type", a.get_type_name(), "tav_item");
      tav_check("2 new(\"a\") constructors", tav_item::tav_trace, "item.new ");

      // 3. create() follows the type override
      tav_item::tav_trace = "";
      b = tav_item::type_id::create("b");
      tav_check("3 create(\"b\") type", b.get_type_name(), "tav_err_item");
      // 4. create() still calls new(): the override class's constructor ran
      tav_check("4 create(\"b\") constructors", tav_item::tav_trace, "item.new err.new ");

      // 5. Creating by name goes through the same factory, so the override applies
      o = f.create_object_by_name("tav_item", "", "c");
      if (!$cast(c, o)) `uvm_error("TAV_CREATE", "create_object_by_name did not return a tav_item")
      tav_check("5 create_object_by_name(\"tav_item\") type", c.get_type_name(), "tav_err_item");

      // 6-8. Components: the instance override hits env.d1 only, and only through create()
      tav_check("6 env.d0 (create, no override at this path)", env.d0.get_type_name(), "tav_drv");
      tav_check("7 env.d1 (create, instance override)", env.d1.get_type_name(), "tav_err_drv");
      tav_check("8 env.d2 (new, never overridden)", env.d2.get_type_name(), "tav_drv");

      `uvm_info("TAV_CREATE", $sformatf("env.d1 full name: %s", env.d1.get_full_name()), UVM_LOW)
      `uvm_info("TAV_CREATE", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      uvm_factory::get().print();   // shows the overrides that were registered
    endfunction
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_create_pkg::*;
  initial run_test("tav_create_test");
endmodule
