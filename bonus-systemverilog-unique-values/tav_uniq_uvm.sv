// tav_uniq_uvm.sv : unique values in SystemVerilog without randomize(), a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 1 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_uniq_item    the "fully random" alternative: rand array + unique constraint (for check 8)
//   tav_uniq_test    8 self-checks, each printed with `uvm_info and checked with `uvm_error
//     1-3  fill and shuffle      4-5  fill with a formula (good and bad)
//     6    pick until unused     7    shuffled pool, pop values on demand     8  unique constraint
//
// Run options:
//   (none)   all 8 checks pass, 0 errors
//   +BUG=1   the "pick until unused" loop forgets to mark a value as used, so duplicates appear (check 6 fails)

`include "uvm_macros.svh"

package tav_uniq_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // The fully random alternative, for comparison
  class tav_uniq_item extends uvm_sequence_item;
    `uvm_object_utils(tav_uniq_item)
    rand int tav_arr[10];
    constraint c_range  { foreach (tav_arr[i]) tav_arr[i] inside {[0:99]}; }
    constraint c_unique { unique {tav_arr}; }
    function new(string name = "tav_uniq_item");
      super.new(name);
    endfunction
  endclass

  class tav_uniq_test extends uvm_test;
    `uvm_component_utils(tav_uniq_test)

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
        `uvm_info("TAV_UNIQ", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_UNIQ", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    // How many different values does a queue hold?
    function int tav_count_unique(int q[$]);
      bit seen[int];
      foreach (q[i]) seen[q[i]] = 1;
      return seen.num();
    endfunction

    task run_phase(uvm_phase phase);
      int tav_data[10], tav_copy[10], tav_addr[8], tav_bad[10];
      int tav_ref[10] = '{0, 1, 2, 3, 4, 5, 6, 7, 8, 9};   // an assignment pattern is legal here, not inside ==
      int tav_q[$], tav_pool[$], tav_got[$];
      bit tav_used[int];
      bit tav_ok;
      int v;
      tav_uniq_item it;
      phase.raise_objection(this);

      // 1-3. Fill and shuffle
      foreach (tav_data[i]) tav_data[i] = i;
      tav_data.shuffle();
      `uvm_info("TAV_UNIQ", $sformatf("1  shuffled: %p", tav_data), UVM_LOW)
      tav_copy = tav_data;
      tav_copy.sort();
      // compare the arrays themselves, not their printed text (%p formatting differs between tools)
      tav_check("1 sorted copy vs tav_ref", (tav_copy == tav_ref) ? "same" : "different", "same");
      tav_q = tav_data;
      tav_check("2 different values after shuffle", $sformatf("%0d", tav_count_unique(tav_q)), "10");
      tav_check("3 size after shuffle", $sformatf("%0d", $size(tav_data)), "10");

      // 4. Fill with a formula: 4-byte aligned addresses from 'h100, then shuffle
      foreach (tav_addr[i]) tav_addr[i] = 'h100 + i * 4;
      tav_addr.shuffle();
      `uvm_info("TAV_UNIQ", $sformatf("4  addresses: %p", tav_addr), UVM_LOW)
      tav_q = tav_addr;
      tav_ok = 1;
      foreach (tav_addr[i]) if (tav_addr[i] % 4 != 0) tav_ok = 0;
      tav_check("4 addresses: different / all aligned", $sformatf("%0d / %0d", tav_count_unique(tav_q), tav_ok), "8 / 1");

      // 5. A formula that is not one-to-one gives duplicates: i/2 makes pairs
      foreach (tav_bad[i]) tav_bad[i] = i / 2;
      tav_q = tav_bad;
      tav_check("5 fill with i/2: different values out of 10", $sformatf("%0d", tav_count_unique(tav_q)), "5");

      // 6. Pick until unused: $urandom_range, remember what was already picked
      tav_got.delete();
      while (tav_got.size() < 10) begin
        v = $urandom_range(0, 9);
        if (tav_bug == 1) tav_got.push_back(v);                 // BUG: never checks or marks tav_used
        else if (!tav_used.exists(v)) begin
          tav_used[v] = 1;
          tav_got.push_back(v);
        end
      end
      `uvm_info("TAV_UNIQ", $sformatf("6  picked: %p", tav_got), UVM_LOW)
      tav_check("6 pick until unused: different values out of 10", $sformatf("%0d", tav_count_unique(tav_got)), "10");

      // 7. A shuffled pool: take values one at a time, on demand
      tav_pool.delete();
      for (int i = 0; i < 10; i++) tav_pool.push_back(i * 10);
      tav_pool.shuffle();
      tav_got.delete();
      repeat (3) tav_got.push_back(tav_pool.pop_front());
      `uvm_info("TAV_UNIQ", $sformatf("7  took %p, %0d left", tav_got, tav_pool.size()), UVM_LOW)
      tav_check("7 taken different / left in pool", $sformatf("%0d / %0d", tav_count_unique(tav_got), tav_pool.size()), "3 / 7");

      // 8. The fully random alternative: rand array + unique constraint
      it = tav_uniq_item::type_id::create("it");
      if (!it.randomize()) `uvm_error("TAV_UNIQ", "randomize() failed")
      `uvm_info("TAV_UNIQ", $sformatf("8  randomized: %p", it.tav_arr), UVM_LOW)
      tav_q = it.tav_arr;
      tav_check("8 unique constraint: different values out of 10", $sformatf("%0d", tav_count_unique(tav_q)), "10");

      `uvm_info("TAV_UNIQ", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_uniq_pkg::*;
  initial run_test("tav_uniq_test");
endmodule
