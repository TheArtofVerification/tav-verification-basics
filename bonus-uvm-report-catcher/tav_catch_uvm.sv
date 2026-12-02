// tav_catch_uvm.sv : uvm_report_catcher in depth, 7 self-checks (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 2 Dec 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_demoter    demotes UVM_ERROR with ID TAV_ADDR to UVM_WARNING and tags the text
//   tav_drop       drops every TAV_NOISY message (returns CAUGHT)
//   tav_counter    counts TAV_HELLO, registered on env.agt_b only
//   tav_observer   added last, records what the other catchers left behind
//   tav_agent, tav_env, tav_catch_test   two agents and the test: 7 self-checks
//
// Run options:
//   (none)   all 7 checks pass, 0 errors
//   +BUG=1   the demoter returns CAUGHT instead of THROW, so the demoted message vanishes (checks 1, 2, 6 fail)

`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// 1. The error demoter
class tav_demoter extends uvm_report_catcher;
  `uvm_object_utils(tav_demoter)
  int tav_bug;
  int tav_count;
  function new(string name = "tav_demoter");
    super.new(name);
  endfunction

  virtual function action_e catch();
    if (get_severity() == UVM_ERROR && get_id() == "TAV_ADDR") begin
      set_severity(UVM_WARNING);                    // demote
      set_message({"[demoted] ", get_message()});   // tag the text
      tav_count++;
      if (tav_bug == 1) return CAUGHT;              // BUG=1: the message never reaches the log
    end
    return THROW;
  endfunction
endclass

// 2. A catcher that drops a noisy message
class tav_drop extends uvm_report_catcher;
  `uvm_object_utils(tav_drop)
  int tav_count;
  function new(string name = "tav_drop");
    super.new(name);
  endfunction

  virtual function action_e catch();
    if (get_id() == "TAV_NOISY") begin
      tav_count++;
      return CAUGHT;                                // stop it here
    end
    return THROW;
  endfunction
endclass

// 3. A catcher that only counts, registered on one component
class tav_counter extends uvm_report_catcher;
  `uvm_object_utils(tav_counter)
  int tav_count;
  function new(string name = "tav_counter");
    super.new(name);
  endfunction

  virtual function action_e catch();
    if (get_id() == "TAV_HELLO") tav_count++;
    return THROW;
  endfunction
endclass

// 4. The observer: added last, so it sees each TAV_ADDR message after the demoter
class tav_observer extends uvm_report_catcher;
  `uvm_object_utils(tav_observer)
  string tav_addr_sev[$];
  string tav_addr_msg[$];
  function new(string name = "tav_observer");
    super.new(name);
  endfunction

  virtual function action_e catch();
    uvm_severity s;
    if (get_id() == "TAV_ADDR") begin
      s = get_severity();
      tav_addr_sev.push_back(s.name());
      tav_addr_msg.push_back(get_message());
    end
    return THROW;
  endfunction
endclass

// 5. An agent that says hello twice
class tav_agent extends uvm_component;
  `uvm_component_utils(tav_agent)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    #10 `uvm_info("TAV_HELLO", "hello 1", UVM_LOW)
    #10 `uvm_info("TAV_HELLO", "hello 2", UVM_LOW)
  endtask
endclass

class tav_env extends uvm_env;
  `uvm_component_utils(tav_env)
  tav_agent agt_a, agt_b;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    agt_a = tav_agent::type_id::create("agt_a", this);
    agt_b = tav_agent::type_id::create("agt_b", this);
  endfunction
endclass

// 6. The test: registers the catchers, makes the messages, runs 7 checks
class tav_catch_test extends uvm_test;
  `uvm_component_utils(tav_catch_test)
  tav_env      env;
  tav_demoter  dem;
  tav_drop     drop;
  tav_counter  cnt;
  tav_observer obs;
  int tav_noisy_before;
  int tav_pass, tav_fail;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    env  = tav_env::type_id::create("env", this);
    dem  = tav_demoter::type_id::create("dem");
    drop = tav_drop::type_id::create("drop");
    cnt  = tav_counter::type_id::create("cnt");
    obs  = tav_observer::type_id::create("obs");
    void'($value$plusargs("BUG=%d", dem.tav_bug));
    uvm_report_cb::add(null, dem);     // for every component, in this order
    uvm_report_cb::add(null, drop);
    uvm_report_cb::add(null, obs);     // last, so it sees what the others did
  endfunction

  function void connect_phase(uvm_phase phase);
    uvm_report_cb::add(env.agt_b, cnt); // only messages from env.agt_b
  endfunction

  task run_phase(uvm_phase phase);
    uvm_report_server rs = uvm_report_server::get_server();
    phase.raise_objection(this);
    #30 `uvm_error("TAV_ADDR", "address 0x40 is out of range (known issue, reviewed)")
    #10 `uvm_warning("TAV_ADDR", "address 0x3f is close to the limit")
    #10 repeat (3) `uvm_info("TAV_NOISY", "polling status", UVM_LOW)
    tav_noisy_before = rs.get_id_count("TAV_NOISY");
    #10 uvm_report_cb::delete(null, drop);
    `uvm_info("TAV_NOISY", "polling status after delete", UVM_LOW)
    #10 phase.drop_objection(this);
  endtask

  function void tav_check(string what, string got, string exp);
    if (got == exp) begin
      tav_pass++;
      `uvm_info("TAV_CATCH", $sformatf("PASS %s: %s", what, got), UVM_LOW)
    end
    else begin
      tav_fail++;
      `uvm_error("TAV_CATCH", $sformatf("FAIL %s: got %s, expected %s", what, got, exp))
    end
  endfunction

  function void report_phase(uvm_phase phase);
    uvm_report_server rs = uvm_report_server::get_server();
    int    n_err  = rs.get_severity_count(UVM_ERROR);     // read before any check can add an error
    int    n_warn = rs.get_severity_count(UVM_WARNING);
    string first_sev, tag, last_s;
    first_sev = (obs.tav_addr_sev.size() > 0) ? obs.tav_addr_sev[0] : "none";
    tag = "untagged";
    if (obs.tav_addr_msg.size() > 0 && obs.tav_addr_msg[0].len() >= 9)
      if (obs.tav_addr_msg[0].substr(0, 8) == "[demoted]") tag = "tagged";
    last_s = "none";
    if (obs.tav_addr_msg.size() > 0) begin
      last_s = obs.tav_addr_sev[$];
      if (obs.tav_addr_msg[$].len() >= 9 && obs.tav_addr_msg[$].substr(0, 8) == "[demoted]")
        last_s = {last_s, " tagged"};
      else
        last_s = {last_s, " untagged"};
    end

    tav_check("1 TAV_ADDR reports after the demoter: count / first severity",
              $sformatf("%0d / %s", obs.tav_addr_sev.size(), first_sev), "2 / UVM_WARNING");
    tav_check("2 demoted text", tag, "tagged");
    tav_check("3 TAV_ADDR warning left alone", last_s, "UVM_WARNING untagged");
    tav_check("4 TAV_NOISY: caught by tav_drop / reached the log",
              $sformatf("%0d / %0d", drop.tav_count, tav_noisy_before), "3 / 0");
    tav_check("5 TAV_HELLO: seen by agt_b-only counter / reached the log",
              $sformatf("%0d / %0d", cnt.tav_count, rs.get_id_count("TAV_HELLO")), "2 / 4");
    tav_check("6 UVM_ERROR / UVM_WARNING count", $sformatf("%0d / %0d", n_err, n_warn), "0 / 2");
    tav_check("7 after delete: tav_drop count / TAV_NOISY in log",
              $sformatf("%0d / %0d", drop.tav_count, rs.get_id_count("TAV_NOISY")), "3 / 1");
    `uvm_info("TAV_CATCH", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_LOW)
  endfunction
endclass

module tav_top;
  initial run_test("tav_catch_test");
endmodule
