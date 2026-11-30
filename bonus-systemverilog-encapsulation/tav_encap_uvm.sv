// tav_encap_uvm.sv : encapsulation in SystemVerilog, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_account    local balance, protected owner, const id, local static counter, public methods
//   tav_savings    a child class: can use the protected owner, must go through methods for the balance
//   tav_cfg        a UVM config object whose setter refuses bad values
//   tav_encap_test 8 self-checks, each printed with `uvm_info and checked with `uvm_error
//
// Options:
//   (none)                           all 8 checks pass, 0 errors
//   compile option +define+TAV_BUG   the test writes a.tav_balance directly, so VCS refuses to compile
//   (in EDA Playground, put +define+TAV_BUG in the "Compile Options" box)

`include "uvm_macros.svh"

package tav_encap_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // The account: data hidden, methods public
  // ---------------------------------------------------------------
  class tav_account;
    local     int        tav_balance;       // only tav_account can touch it
    protected string     tav_owner;         // tav_account and its children
    const     int        tav_id;            // set once in new(), then read-only
    local static int     tav_count;         // how many accounts exist, hidden

    function new(string owner);
      tav_owner = owner;
      tav_count++;
      tav_id    = tav_count;                // a const member may be set in the constructor
    endfunction

    function void deposit(int amount);
      if (amount > 0) tav_balance += amount;
    endfunction

    function bit withdraw(int amount);
      if (amount <= 0 || amount > tav_balance) return 0;   // the rule lives in one place
      tav_balance -= amount;
      return 1;
    endfunction

    function int get_balance();
      return tav_balance;
    endfunction

    static function int get_count();
      return tav_count;
    endfunction
  endclass

  // ---------------------------------------------------------------
  // A child class
  // ---------------------------------------------------------------
  class tav_savings extends tav_account;
    function new(string owner);
      super.new(owner);
    endfunction

    function string get_tag();
      return {"savings:", tav_owner};       // protected: allowed in a child
    endfunction

    function void add_interest();
      deposit(get_balance() / 10);          // local balance: only through the parent's methods
    endfunction
  endclass

  // ---------------------------------------------------------------
  // UVM: a config object that protects its own rule
  // ---------------------------------------------------------------
  class tav_cfg extends uvm_object;
    `uvm_object_utils(tav_cfg)
    local int tav_max_len = 16;

    function new(string name = "tav_cfg");
      super.new(name);
    endfunction

    function bit set_max_len(int v);
      if (v < 1 || v > 64) begin
        `uvm_warning("TAV_CFG", $sformatf("set_max_len(%0d) refused: allowed range is 1 to 64", v))
        return 0;
      end
      tav_max_len = v;
      return 1;
    endfunction

    function int get_max_len();
      return tav_max_len;
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test
  // ---------------------------------------------------------------
  class tav_encap_test extends uvm_test;
    `uvm_component_utils(tav_encap_test)

    int tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_ENCAP", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_ENCAP", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      tav_account a;
      tav_savings s;
      tav_cfg     cfg;
      bit         ok;
      phase.raise_objection(this);

      a = new("ravi");

      // 1. The only way in is deposit()
      a.deposit(100);
      tav_check("1 balance after deposit(100)", $sformatf("%0d", a.get_balance()), "100");

      // 2. The rule inside withdraw() refuses an overdraw
      ok = a.withdraw(150);
      tav_check("2 withdraw(150) result / balance", $sformatf("%0d / %0d", ok, a.get_balance()), "0 / 100");

      // 3. A valid withdraw goes through
      ok = a.withdraw(30);
      tav_check("3 withdraw(30) result / balance", $sformatf("%0d / %0d", ok, a.get_balance()), "1 / 70");

      // 4. A bad deposit is ignored by the class, not by every caller
      a.deposit(-50);
      tav_check("4 balance after deposit(-50)", $sformatf("%0d", a.get_balance()), "70");

`ifdef TAV_BUG
      a.tav_balance = 1000000;              // BUG: writes a local member from outside the class
`endif

      // 5. A child can read a protected member
      s = new("meera");
      tav_check("5 s.get_tag() (protected owner)", s.get_tag(), "savings:meera");

      // 6. A child reaches the local balance only through public methods
      s.deposit(200);
      s.add_interest();
      tav_check("6 savings balance after interest", $sformatf("%0d", s.get_balance()), "220");

      // 7. const id and the hidden static counter
      tav_check("7 a.tav_id / s.tav_id / get_count()",
                $sformatf("%0d / %0d / %0d", a.tav_id, s.tav_id, tav_account::get_count()), "1 / 2 / 2");

      // 8. UVM config object: the setter refuses a bad value and keeps the old one
      cfg = tav_cfg::type_id::create("cfg");
      ok  = cfg.set_max_len(100);
      tav_check("8 set_max_len(100) result / value", $sformatf("%0d / %0d", ok, cfg.get_max_len()), "0 / 16");

      `uvm_info("TAV_ENCAP", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_encap_pkg::*;
  initial run_test("tav_encap_test");
endmodule
