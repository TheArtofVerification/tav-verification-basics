// tav_poly_uvm.sv : polymorphism in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_txn / tav_rd / tav_wr / tav_err_wr   a 3-level class tree, one base handle type for all
//   tav_printable                            an interface class that tav_rd also implements
//   tav_util #(type T)                       compile-time polymorphism with a type parameter
//   tav_drv / tav_err_drv                    a UVM driver swapped by a factory override
//   tav_poly_test                            8 self-checks, each printed with `uvm_info and checked with `uvm_error
//
// Run options:
//   (none)                        all 8 checks pass, 0 errors
//   compile option +define+TAV_BUG  tav_txn::kind() is declared WITHOUT virtual, so check 1 fails
//   (in EDA Playground, put +define+TAV_BUG in the "Compile Options" box, not in "Run Options")

`include "uvm_macros.svh"

package tav_poly_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // An interface class: a contract any class can implement
  // ---------------------------------------------------------------
  interface class tav_printable;
    pure virtual function string tav_print();
  endclass

  // ---------------------------------------------------------------
  // The class tree: tav_txn <- tav_rd, tav_txn <- tav_wr <- tav_err_wr
  // ---------------------------------------------------------------
  class tav_txn;
`ifdef TAV_BUG
    function string kind();               // BUG: not virtual, so the handle type decides
`else
    virtual function string kind();       // virtual: the object type decides
`endif
      return "txn";
    endfunction

    function string name();               // never virtual, on purpose (check 2)
      return "txn";
    endfunction

    virtual function int cost();
      return 0;
    endfunction
  endclass

  class tav_rd extends tav_txn implements tav_printable;
    virtual function string kind();       return "rd";  endfunction
    function string name();               return "rd";  endfunction
    virtual function int cost();          return 1;     endfunction
    virtual function string tav_print();  return "RD";  endfunction
  endclass

  class tav_wr extends tav_txn;
    virtual function string kind();       return "wr";  endfunction
    function string name();               return "wr";  endfunction
    virtual function int cost();          return 2;     endfunction
  endclass

  class tav_err_wr extends tav_wr;
    virtual function string kind();       return "err"; endfunction
    function string name();               return "err"; endfunction
    virtual function int cost();          return super.cost() + 10; endfunction   // reuses tav_wr's cost
  endclass

  // ---------------------------------------------------------------
  // Compile-time polymorphism: one piece of code, many types
  // ---------------------------------------------------------------
  class tav_util #(type T = int);
    static function T tav_max(T a, T b);
      return (a > b) ? a : b;
    endfunction
  endclass

  // ---------------------------------------------------------------
  // UVM: the env talks to a tav_drv handle, the test decides the class
  // ---------------------------------------------------------------
  class tav_drv extends uvm_component;
    `uvm_component_utils(tav_drv)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    virtual function string tav_drive();
      return "normal drive";
    endfunction
  endclass

  class tav_err_drv extends tav_drv;
    `uvm_component_utils(tav_err_drv)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    virtual function string tav_drive();
      return "error drive";
    endfunction
  endclass

  class tav_env extends uvm_env;
    `uvm_component_utils(tav_env)
    tav_drv drv;                          // the env only knows the base type
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      drv = tav_drv::type_id::create("drv", this);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test
  // ---------------------------------------------------------------
  class tav_poly_test extends uvm_test;
    `uvm_component_utils(tav_poly_test)

    tav_env env;
    int     tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      tav_drv::type_id::set_type_override(tav_err_drv::get_type());
      env = tav_env::type_id::create("env", this);
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_POLY", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_POLY", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      tav_txn       q[$];
      tav_rd        rd  = new();
      tav_wr        wr  = new();
      tav_err_wr    ew  = new();
      tav_wr        w;
      tav_printable pr;
      string        s;
      int           total, n_wr;
      phase.raise_objection(this);

      q.push_back(rd); q.push_back(wr); q.push_back(ew);   // one queue, three classes

      // 1. Virtual method through base handles: each object answers for itself
      s = "";
      foreach (q[i]) s = {s, q[i].kind(), " "};
      tav_check("1 q[i].kind() (virtual)", s, "rd wr err ");

      // 2. Non-virtual method through the same handles: the handle type answers
      s = "";
      foreach (q[i]) s = {s, q[i].name(), " "};
      tav_check("2 q[i].name() (not virtual)", s, "txn txn txn ");

      // 3. Middle-level handle holding a grandchild object
      w = ew;
      tav_check("3 tav_wr handle -> tav_err_wr object, kind()", w.kind(), "err");

      // 4. One loop, three costs, no if/case on the type
      foreach (q[i]) total += q[i].cost();
      tav_check("4 total cost (1 + 2 + (2+10))", $sformatf("%0d", total), "15");

      // 5. $cast asks "is this object a tav_wr or a child of it?"
      foreach (q[i]) if ($cast(w, q[i])) n_wr++;
      tav_check("5 objects that are a tav_wr", $sformatf("%0d", n_wr), "2");

      // 6. Compile-time polymorphism: the same tav_max for int and string
      tav_check("6 tav_max for int / string",
                $sformatf("%0d / %s", tav_util#(int)::tav_max(3, 9), tav_util#(string)::tav_max("ab", "cd")),
                "9 / cd");

      // 7. An interface class handle holding a tav_rd
      pr = rd;
      tav_check("7 tav_printable handle -> tav_print()", pr.tav_print(), "RD");

      // 8. UVM: the env's tav_drv handle holds a tav_err_drv, and the env code never changed
      tav_check("8 env.drv type / tav_drive()",
                $sformatf("%s / %s", env.drv.get_type_name(), env.drv.tav_drive()),
                "tav_err_drv / error drive");

      `uvm_info("TAV_POLY", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_poly_pkg::*;
  initial run_test("tav_poly_test");
endmodule
