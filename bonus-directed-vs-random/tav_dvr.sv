// tav_dvr.sv : directed testing vs constrained random on one small design
// The Art of Verification - theartofverification.com
//
// Run on EDA Playground: Synopsys VCS, paste into testbench.sv, leave design.sv empty.
// Pick a run with plusargs:
//   +TEST=directed | random | both      (default: both)
//   +N=<items>                          random items (default: 1000)
//   +BUG=1  overflow flag misses a sum of exactly 256
//   +BUG=2  saturate mode gets 255 + 255 wrong
// Add +ntb_random_seed=1 so your run matches the post.

// ---------------------------------------------------------------- design
// 8-bit adder. sat=0: wraps. sat=1: clamps to 8'hFF on overflow.
module tav_sat_add (
  input  logic [7:0] a, b,
  input  logic       sat,
  output logic [7:0] y,
  output logic       ovf
);
  int bug;
  initial if (!$value$plusargs("BUG=%d", bug)) bug = 0;

  logic [8:0] s;
  always_comb begin
    s   = {1'b0, a} + {1'b0, b};
    ovf = s[8];
    if (bug == 1) ovf = (s > 9'd256);                    // BUG=1: off by one at 256
    y   = (sat && ovf) ? 8'hFF : s[7:0];
    if (bug == 2 && sat && a == 8'hFF && b == 8'hFF)     // BUG=2: one rare pair
      y = 8'hFE;
  end
endmodule

// ---------------------------------------------------------------- stimulus
class tav_item;
  rand bit [7:0] a, b;
  rand bit       sat;
  function string sprint();
    return $sformatf("a=%3d b=%3d sat=%0d", a, b, sat);
  endfunction
endclass

// ---------------------------------------------------------------- testbench
module tav_top;
  logic [7:0] a, b, y;
  logic       sat, ovf;
  tav_sat_add dut (.a(a), .b(b), .sat(sat), .y(y), .ovf(ovf));

  string test;
  int    n, checked, mismatches;
  // hits[sum bin][sat]: 0 zero, 1 low 1..254, 2 exactly 255, 3 exactly 256, 4 high 257..509, 5 max 510
  int    hits[6][2];
  string bin_name[6] = '{"sum 0", "sum 1..254", "sum 255", "sum 256", "sum 257..509", "sum 510"};

  covergroup tav_cg with function sample(bit [8:0] s, bit sm);
    cp_sum: coverpoint s { bins zero = {0}; bins low = {[1:254]}; bins b255 = {255};
                           bins b256 = {256}; bins high = {[257:509]}; bins max = {510}; }
    cp_sat: coverpoint sm;
    x_sum_sat: cross cp_sum, cp_sat;
  endgroup
  tav_cg cg = new();

  function automatic int tav_bin(bit [8:0] s);
    if (s == 0)   return 0;
    if (s < 255)  return 1;
    if (s == 255) return 2;
    if (s == 256) return 3;
    if (s < 510)  return 4;
    return 5;
  endfunction

  // drive one vector, compare with the reference model, record coverage
  task automatic tav_apply(bit [7:0] ia, bit [7:0] ib, bit isat, string tag);
    bit [8:0] s;
    bit [7:0] exp_y;
    bit       exp_ovf;
    a = ia; b = ib; sat = isat;
    #1;
    s       = ia + ib;
    exp_ovf = s[8];
    exp_y   = (isat && exp_ovf) ? 8'hFF : s[7:0];
    checked++;
    hits[tav_bin(s)][isat]++;
    cg.sample(s, isat);
    if (y !== exp_y || ovf !== exp_ovf) begin
      mismatches++;
      if (mismatches <= 3)
        $display("[TAV_CHK] %0t MISMATCH (%s) a=%0d b=%0d sat=%0d: got y=%0d ovf=%0d, expected y=%0d ovf=%0d",
                 $time, tag, ia, ib, isat, y, ovf, exp_y, exp_ovf);
    end
  endtask

  task automatic tav_directed();
    $display("[TAV_DIR] 5 hand-written vectors");
    tav_apply(  0,   0, 0, "directed");
    tav_apply( 10,  20, 1, "directed");
    tav_apply(127,   1, 0, "directed");
    tav_apply(200, 100, 1, "directed");
    tav_apply(255, 255, 0, "directed");
  endtask

  task automatic tav_random(int count);
    tav_item it = new();
    int first_fail = 0;
    int mm_start = mismatches;
    $display("[TAV_RND] %0d random vectors", count);
    for (int i = 1; i <= count; i++) begin
      if (!it.randomize()) $display("[TAV_RND] randomize failed at item %0d", i);
      tav_apply(it.a, it.b, it.sat, "random");
      if (first_fail == 0 && mismatches > mm_start) first_fail = i;
    end
    if (first_fail) $display("[TAV_RND] first mismatch at random item %0d", first_fail);
  endtask

  // after random: write one directed vector for every coverage hole
  task automatic tav_close_holes();
    bit [7:0] va[6] = '{  0,  20, 255, 255, 200, 255};
    bit [7:0] vb[6] = '{  0,  30,   0,   1, 100, 255};
    int added = 0;
    for (int i = 0; i < 6; i++)
      for (int s = 0; s < 2; s++)
        if (hits[i][s] == 0) begin
          $display("[TAV_GAP] hole %s sat=%0d -> directed a=%0d b=%0d", bin_name[i], s, va[i], vb[i]);
          tav_apply(va[i], vb[i], s, "gap closer");
          added++;
        end
    $display("[TAV_GAP] %0d directed vectors added to close holes", added);
  endtask

  function automatic void tav_report_holes(string when);
    string h = "";
    int holes = 0;
    for (int i = 0; i < 6; i++)
      for (int s = 0; s < 2; s++)
        if (hits[i][s] == 0) begin
          h = {h, $sformatf(" [%s, sat=%0d]", bin_name[i], s)};
          holes++;
        end
    $display("[TAV_COV] %s: coverage %0.2f%%, %0d of 12 bins empty%s",
             when, cg.get_coverage(), holes, (holes ? {":", h} : ""));
  endfunction

  initial begin
    int bug;
    if (!$value$plusargs("TEST=%s", test)) test = "both";
    if (!$value$plusargs("N=%d", n))       n = 1000;
    if (!$value$plusargs("BUG=%d", bug))   bug = 0;
    $display("[TAV_TOP] TEST=%s N=%0d BUG=%0d", test, n, bug);

    if (test == "directed") begin
      tav_directed();
      tav_report_holes("after directed");
    end
    else if (test == "random") begin
      tav_random(n);
      tav_report_holes("after random");
    end
    else begin
      tav_random(n);
      tav_report_holes("after random");
      tav_close_holes();
      tav_report_holes("after gap closers");
    end

    $display("[TAV_TOP] checked %0d vectors, %0d mismatches -> %s",
             checked, mismatches, (mismatches ? "FAIL" : "PASS"));
    $finish;
  end
endmodule
