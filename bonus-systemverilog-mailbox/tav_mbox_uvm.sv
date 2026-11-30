// tav_mbox_uvm.sv : the SystemVerilog mailbox, a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_item          a UVM transaction with a tav_id field
//   tav_gen           puts 5 items into a mailbox #(tav_item), all at time 0
//   tav_drv           takes one item out every 10 ns and records its tav_id
//   tav_env           builds gen and drv and gives them the same mailbox
//   tav_mbox_test     8 self-checks, each printed with `uvm_info and checked with `uvm_error:
//                     1 FIFO order   2 num()   3 peek() keeps the item   4 try_get() on empty
//                     5 try_put() on full   6 put() blocks on a full bounded mailbox
//                     7 get() waits for an item   8 generator to driver through the mailbox
//
// Run options:
//   (none)   all 8 checks pass, 0 errors
//   +BUG=1   tav_gen creates one item and reuses it, so the driver sees the same handle 5 times

`timescale 1ns/1ps
`include "uvm_macros.svh"

package tav_mbox_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // Transaction
  // ---------------------------------------------------------------
  class tav_item extends uvm_sequence_item;
    `uvm_object_utils(tav_item)
    int tav_id;
    function new(string name = "tav_item");
      super.new(name);
    endfunction
  endclass

  // ---------------------------------------------------------------
  // Generator: puts 5 items into the mailbox at time 0
  // ---------------------------------------------------------------
  class tav_gen extends uvm_component;
    `uvm_component_utils(tav_gen)
    mailbox #(tav_item) tav_mb;
    int tav_bug;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      tav_item it;
      void'($value$plusargs("BUG=%d", tav_bug));
      if (tav_bug == 1) it = tav_item::type_id::create("it");    // BUG: one object for all 5
      for (int i = 1; i <= 5; i++) begin
        if (tav_bug != 1) it = tav_item::type_id::create($sformatf("it%0d", i));  // a new object each time
        it.tav_id = i;
        tav_mb.put(it);
        `uvm_info("TAV_GEN", $sformatf("put tav_id=%0d, mailbox now holds %0d", i, tav_mb.num()), UVM_LOW)
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Driver: takes one item every 10 ns
  // ---------------------------------------------------------------
  class tav_drv extends uvm_component;
    `uvm_component_utils(tav_drv)
    mailbox #(tav_item) tav_mb;
    int tav_ids[$];

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      tav_item it;
      forever begin
        #10;
        tav_mb.get(it);
        tav_ids.push_back(it.tav_id);
        `uvm_info("TAV_DRV", $sformatf("got tav_id=%0d at %0t", it.tav_id, $time), UVM_LOW)
      end
    endtask
  endclass

  // ---------------------------------------------------------------
  // Env: one mailbox, shared by gen and drv
  // ---------------------------------------------------------------
  class tav_env extends uvm_env;
    `uvm_component_utils(tav_env)
    tav_gen gen;
    tav_drv drv;
    mailbox #(tav_item) tav_mb;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      gen = tav_gen::type_id::create("gen", this);
      drv = tav_drv::type_id::create("drv", this);
      tav_mb = new();                 // unbounded
    endfunction

    function void connect_phase(uvm_phase phase);
      gen.tav_mb = tav_mb;            // both handles point to the SAME mailbox
      drv.tav_mb = tav_mb;
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test
  // ---------------------------------------------------------------
  class tav_mbox_test extends uvm_test;
    `uvm_component_utils(tav_mbox_test)

    tav_env env;
    int     tav_pass, tav_fail;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = tav_env::type_id::create("env", this);
    endfunction

    function void tav_check(string what, string got, string exp);
      if (got == exp) begin
        tav_pass++;
        `uvm_info("TAV_MBOX", $sformatf("PASS %s: %s", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_MBOX", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      mailbox #(int) mb  = new();    // unbounded
      mailbox #(int) mb2 = new(2);   // bounded: holds at most 2
      int v, a, b, c, t3, t4, t0;
      string s;
      phase.raise_objection(this);

      // 1-2. FIFO order and num()
      mb.put(11); mb.put(22); mb.put(33);
      tav_check("2 num() after 3 puts", $sformatf("%0d", mb.num()), "3");
      mb.get(a); mb.get(b); mb.get(c);
      tav_check("1 get() order", $sformatf("%0d %0d %0d", a, b, c), "11 22 33");

      // 3. peek() copies the item but leaves it in the mailbox
      mb.put(7);
      mb.peek(v);
      tav_check("3 peek() value / num() after peek", $sformatf("%0d/%0d", v, mb.num()), "7/1");
      mb.get(v);

      // 4. try_get() on an empty mailbox returns 0 and does not block
      tav_check("4 try_get() on empty", $sformatf("%0d at %0t", mb.try_get(v), $time), "0 at 0");

      // 5. try_put() on a full bounded mailbox returns 0
      mb2.put(1); mb2.put(2);
      tav_check("5 try_put() on full (bound 2)", $sformatf("%0d, num=%0d", mb2.try_put(3), mb2.num()), "0, num=2");
      mb2.get(v); mb2.get(v);

      // 6. put() blocks on a full bounded mailbox until the consumer makes room
      t0 = $time;
      fork
        for (int i = 1; i <= 4; i++) begin
          mb2.put(i);
          if (i == 3) t3 = $time - t0;
          if (i == 4) t4 = $time - t0;
        end
        repeat (4) begin
          #10;
          mb2.get(v);
        end
      join
      tav_check("6 put() 3 and 4 finished at (ns)", $sformatf("%0d and %0d", t3, t4), "10 and 20");

      // 7. get() waits until an item arrives
      t0 = $time;
      fork
        begin #15; mb.put(42); end
        begin mb.get(v); t3 = $time - t0; end
      join
      tav_check("7 get() value / waited (ns)", $sformatf("%0d / %0d", v, t3), "42 / 15");

      // 8. Generator to driver: 5 items, in order, each its own object
      wait (env.drv.tav_ids.size() == 5);
      foreach (env.drv.tav_ids[i]) s = {s, $sformatf("%0d ", env.drv.tav_ids[i])};
      tav_check("8 tav_id order at the driver", s, "1 2 3 4 5 ");

      `uvm_info("TAV_MBOX", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_mbox_pkg::*;
  initial run_test("tav_mbox_test");
endmodule
