// tav_env3_simple.sv : the smallest monitor -> analysis port -> two listeners example (UVM 1.2)
// The Art of Verification | theartofverification.com
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// No design: the "monitor" makes up three items so you can watch one write() reach two listeners.

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

class tav_obs_item extends uvm_sequence_item;
  bit [7:0] data;
  `uvm_object_utils_begin(tav_obs_item)
    `uvm_field_int(data, UVM_ALL_ON)
  `uvm_object_utils_end
  function new(string name = "tav_obs_item");
    super.new(name);
  endfunction
endclass

// The monitor publishes. It does not know who is listening, or how many.
class tav_obs_monitor extends uvm_monitor;
  `uvm_component_utils(tav_obs_monitor)
  uvm_analysis_port #(tav_obs_item) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  task run_phase(uvm_phase phase);
    tav_obs_item it;
    phase.raise_objection(this);
    for (int i = 1; i <= 3; i++) begin
      it = tav_obs_item::type_id::create("it");                // a new item every time
      #10 it.data = i * 10;
      `uvm_info("TAV_MON", $sformatf("saw data = %0d, writing it", it.data), UVM_LOW)
      ap.write(it);                                            // every listener gets it, in zero time
    end
    phase.drop_objection(this);
  endtask
endclass

// Listener 1: a scoreboard with its own analysis imp and write()
class tav_obs_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(tav_obs_scoreboard)
  uvm_analysis_imp #(tav_obs_item, tav_obs_scoreboard) imp;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    imp = new("imp", this);
  endfunction
  function void write(tav_obs_item t);                         // a function: it cannot wait
    if (t.data % 10 == 0) `uvm_info("TAV_SB", $sformatf("got data = %0d, OK", t.data), UVM_LOW)
    else                  `uvm_error("TAV_SB", $sformatf("got data = %0d, not a multiple of 10", t.data))
  endfunction
endclass

// Listener 2: uvm_subscriber already has the imp, called analysis_export
class tav_obs_counter extends uvm_subscriber #(tav_obs_item);
  `uvm_component_utils(tav_obs_counter)
  int n;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void write(tav_obs_item t);
    n++;
    `uvm_info("TAV_CNT", $sformatf("item number %0d", n), UVM_LOW)
  endfunction
endclass

class tav_obs_test extends uvm_test;
  `uvm_component_utils(tav_obs_test)
  tav_obs_monitor    mon;
  tav_obs_scoreboard sb;
  tav_obs_counter    cnt;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    mon = tav_obs_monitor::type_id::create("mon", this);
    sb  = tav_obs_scoreboard::type_id::create("sb", this);
    cnt = tav_obs_counter::type_id::create("cnt", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    mon.ap.connect(sb.imp);                                    // one port ...
    mon.ap.connect(cnt.analysis_export);                       // ... two listeners
  endfunction
endclass

module tav_top;
  initial run_test("tav_obs_test");
endmodule
