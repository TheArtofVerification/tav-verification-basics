// tav_encap_simple.sv : the smallest encapsulation example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"

class tav_account;
  local int tav_balance;                    // hidden: only this class can touch it

  function void deposit(int amount);        // public door in
    tav_balance += amount;
  endfunction

  function bit withdraw(int amount);        // public door out, with a rule
    if (amount > tav_balance) return 0;     // refused: not enough money
    tav_balance -= amount;
    return 1;
  endfunction

  function int get_balance();               // read-only view
    return tav_balance;
  endfunction
endclass

module tav_top;
  import uvm_pkg::*;
  tav_account a;
  bit ok;

  initial begin
    a = new();
    a.deposit(100);
    `uvm_info("TAV_SIMPLE", $sformatf("1  deposit 100       : balance = %0d", a.get_balance()), UVM_NONE)
    ok = a.withdraw(150);
    `uvm_info("TAV_SIMPLE", $sformatf("2  withdraw 150 -> %0d : balance = %0d", ok, a.get_balance()), UVM_NONE)
    ok = a.withdraw(30);
    `uvm_info("TAV_SIMPLE", $sformatf("3  withdraw 30  -> %0d : balance = %0d", ok, a.get_balance()), UVM_NONE)
    // a.tav_balance = 1000;                // would not compile: tav_balance is local
  end
endmodule
