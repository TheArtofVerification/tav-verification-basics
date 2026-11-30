// tav_rcase_simple.sv : the smallest randcase and randsequence example (UVM 1.2 reporting only)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".

`include "uvm_macros.svh"

module tav_top;
  import uvm_pkg::*;
  int    tav_c1, tav_c2, tav_c3;
  string tav_s;

  initial begin
    // randcase: pick ONE branch, using the weights
    repeat (1000) begin
      randcase
        7 : tav_c1++;     // about 7 out of 15
        3 : tav_c2++;     // about 3 out of 15
        5 : tav_c3++;     // about 5 out of 15
      endcase
    end
    `uvm_info("TAV_SIMPLE", $sformatf("randcase x1000: c1=%0d c2=%0d c3=%0d (expect about 467 / 200 / 333)",
              tav_c1, tav_c2, tav_c3), UVM_NONE)

    // randsequence: run productions, here simply in order
    randsequence (main)
      main  : one two three ;
      one   : { tav_s = {tav_s, "one "};   };
      two   : { tav_s = {tav_s, "two "};   };
      three : { tav_s = {tav_s, "three"};  };
    endsequence
    `uvm_info("TAV_SIMPLE", {"randsequence: ", tav_s}, UVM_NONE)
  end
endmodule
