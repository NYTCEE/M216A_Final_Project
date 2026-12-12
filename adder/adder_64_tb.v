////////////////////////////////////////////////////////////////
//
// Module: adder_64_tb.v
//
// Description:
//      Self-checking testbench for the 64-bit carry-lookahead adder.
//      Every result is compared against the reference
//      {cout, sum} = a + b + cin computed at 65 bits.
//
//      Test groups:
//        1. Directed corner cases (zeros, all ones, max + max, ...)
//        2. Carry ripple: a carry that travels from bit 0 up to
//           every bit position (exercises all 3 lookahead levels)
//        3. Block boundaries: carries generated just below each
//           4-bit block and each 16-bit superblock
//        4. Walking ones: a single 1 at each bit of a and of b
//        5. Exhaustive lookahead units: every 4-bit block, every
//           16-bit superblock and the top-level unit sees every
//           input combination it can receive, with carry-in 0 and 1
//        6. Random vectors (fixed seed, repeatable)
//
// Run (repo, Xcelium): sim/run_sim.sh   (or by hand with ModelSim:)
//      vlog adder_64.v adder_64_tb.v
//      vsim -c adder_64_tb -do "run -all; quit"
//
////////////////////////////////////////////////////////////////

`timescale 1ns / 1ps

module adder_64_tb;

  // DUT inputs and outputs
  reg  [63:0] a;
  reg  [63:0] b;
  reg         cin;
  wire [63:0] sum;
  wire        cout;

  // Testbench bookkeeping
  integer total_tests, total_errors;
  integer group_tests, group_errors;
  integer i, k, x, y, c, s, seed;
  reg  [63:0] ta, tb, low;
  reg  [64:0] expected;

  localparam RANDOM_VECTORS = 10000;
  localparam [63:0] ONES = 64'hFFFF_FFFF_FFFF_FFFF;

  // Design Under Test
  adder_64 dut (
      .a   (a),
      .b   (b),
      .cin (cin),
      .sum (sum),
      .cout(cout)
  );

  // A 4-bit block (or 16-bit superblock) can only be in 3 lookahead
  // states: kill (G=0,P=0), propagate (P=1) or generate (G=1).
  // state 0 -> a=0,    b=0      (kill)
  // state 1 -> a=1..1, b=0      (propagate)
  // state 2 -> a=1..1, b=1..1   (generate)
  function [63:0] pat_a;
    input integer state;
    input [63:0] mask;
    pat_a = (state == 0) ? 64'd0 : mask;
  endfunction
  function [63:0] pat_b;
    input integer state;
    input [63:0] mask;
    pat_b = (state == 2) ? mask : 64'd0;
  endfunction

  // ============================================================
  // Task: apply one vector and check it
  // ============================================================
  task check;
    input [63:0] ta;
    input [63:0] tb;
    input        tcin;
    begin
      a   = ta;
      b   = tb;
      cin = tcin;
      #1;  // let the combinational logic settle

      expected     = {1'b0, ta} + {1'b0, tb} + {64'b0, tcin};
      group_tests  = group_tests + 1;
      total_tests  = total_tests + 1;

      if ({cout, sum} !== expected) begin
        group_errors = group_errors + 1;
        total_errors = total_errors + 1;
        if (total_errors <= 20)  // keep the log short
          $display("  ERROR: a=%h b=%h cin=%b | expected cout=%b sum=%h | got cout=%b sum=%h",
                   ta, tb, tcin, expected[64], expected[63:0], cout, sum);
      end
    end
  endtask

  // Check a vector with cin = 0 and with cin = 1
  task check_both;
    input [63:0] ta;
    input [63:0] tb;
    begin
      check(ta, tb, 1'b0);
      check(ta, tb, 1'b1);
    end
  endtask

  // Group start / end helpers
  task begin_group;
    input [8*40-1:0] name;
    begin
      group_tests  = 0;
      group_errors = 0;
      $write("%-40s", name);
    end
  endtask

  task end_group;
    begin
      if (group_errors == 0) $display("PASS  (%0d vectors)", group_tests);
      else $display("FAIL  (%0d of %0d vectors wrong)", group_errors, group_tests);
    end
  endtask

  // ============================================================
  // Main test sequence
  // ============================================================
  initial begin
    total_tests  = 0;
    total_errors = 0;
    seed         = 2162026;

    $display("\n======================================");
    $display("        64-BIT ADDER TESTBENCH");
    $display("======================================");

    // ---- 1. Directed corner cases ----
    begin_group("1. Directed corner cases");
    check_both(64'd0, 64'd0);                        // zero + zero
    check_both(ONES, 64'd0);                         // max + 0
    check_both(64'd0, ONES);                         // 0 + max
    check_both(ONES, 64'd1);                         // full-width carry -> 0, cout=1
    check_both(ONES, ONES);                          // max + max
    check_both(64'h8000_0000_0000_0000, 64'h8000_0000_0000_0000); // MSB carry-out only
    check_both(64'hAAAA_AAAA_AAAA_AAAA, 64'h5555_5555_5555_5555); // all propagate
    check_both(64'hAAAA_AAAA_AAAA_AAAA, 64'hAAAA_AAAA_AAAA_AAAA); // alternating generate
    check_both(64'h0123_4567_89AB_CDEF, 64'hFEDC_BA98_7654_3210); // all propagate (sum = max)
    check_both(64'h7FFF_FFFF_FFFF_FFFF, 64'd1);      // carry into MSB, no cout
    end_group;

    // ---- 2. Carry ripple to every bit ----
    // a = 2^i - 1 (i ones), b = 1 -> carry travels from bit 0 to bit i
    begin_group("2. Carry ripple to every bit position");
    for (i = 0; i < 64; i = i + 1) begin
      check(ONES >> (64 - i), 64'd1, 1'b0);
      check(ONES >> (64 - i), 64'd0, 1'b1);           // same ripple started by cin
    end
    check(ONES, 64'd0, 1'b1);                         // cin ripples all the way out
    end_group;

    // ---- 3. Block and superblock boundaries ----
    // Generate at the top bit of each block, propagate everywhere else
    begin_group("3. 4-bit / 16-bit block boundaries");
    for (i = 3; i < 64; i = i + 4) begin              // top bit of each 4-bit block
      check_both(64'd1 << i, 64'd1 << i);             // generate, carry into next block
      check_both((64'd1 << i), ONES ^ (64'd1 << i));  // propagate across the boundary
    end
    for (i = 15; i < 64; i = i + 16) begin            // top bit of each 16-bit superblock
      check_both(ONES >> (63 - i), 64'd1);            // ripple up to the superblock edge
      check_both(64'd1 << i, ONES >> (63 - i));       // generate at edge into next superblock
    end
    end_group;

    // ---- 4. Walking ones ----
    begin_group("4. Walking ones on a and b");
    for (i = 0; i < 64; i = i + 1) begin
      check_both(64'd1 << i, 64'd0);
      check_both(64'd0, 64'd1 << i);
      check_both(64'd1 << i, 64'd1 << i);             // 1 + 1 at the same bit
    end
    end_group;

    // ---- 5. Exhaustive lookahead units ----
    // Bits below the unit under test are set to "propagate" (a=1, b=0),
    // so the external cin becomes the carry into that unit.
    begin_group("5a. Level 1: each 4-bit block, all a,b");
    for (k = 0; k < 16; k = k + 1) begin
      low = ONES >> (64 - 4 * k);                     // propagate up to block k
      for (x = 0; x < 16; x = x + 1)
        for (y = 0; y < 16; y = y + 1)
          for (c = 0; c < 2; c = c + 1) begin
            ta = x;                                   // widen to 64 bits before shifting
            tb = y;
            check(low | (ta << (4 * k)), tb << (4 * k), c);
          end
    end
    end_group;

    begin_group("5b. Level 2: each superblock, all G/P");
    for (k = 0; k < 4; k = k + 1) begin
      low = ONES >> (64 - 16 * k);                    // propagate up to superblock k
      for (s = 0; s < 81; s = s + 1) begin            // 3^4 states of its 4 blocks
        ta = low;
        tb = 0;
        for (i = 0; i < 4; i = i + 1) begin
          ta = ta | pat_a((s / (3 ** i)) % 3, 64'hF << (16 * k + 4 * i));
          tb = tb | pat_b((s / (3 ** i)) % 3, 64'hF << (16 * k + 4 * i));
        end
        check_both(ta, tb);
      end
    end
    end_group;

    begin_group("5c. Level 3: top unit, all G/P");
    for (s = 0; s < 81; s = s + 1) begin              // 3^4 states of the 4 superblocks
      ta = 0;
      tb = 0;
      for (i = 0; i < 4; i = i + 1) begin
        ta = ta | pat_a((s / (3 ** i)) % 3, 64'hFFFF << (16 * i));
        tb = tb | pat_b((s / (3 ** i)) % 3, 64'hFFFF << (16 * i));
      end
      check_both(ta, tb);
    end
    end_group;

    // ---- 6. Random vectors ----
    begin_group("6. Random vectors (seed 2162026)");
    for (i = 0; i < RANDOM_VECTORS; i = i + 1)
      check({$random(seed), $random(seed)}, {$random(seed), $random(seed)}, $random(seed));
    end_group;

    // ---- Final report ----
    $display("======================================");
    $display("Total vectors : %0d", total_tests);
    $display("Errors        : %0d", total_errors);
    if (total_errors == 0) $display("PASS: All 64-bit adder tests passed!");
    else $display("FAIL: %0d mismatches (first 20 printed above)", total_errors);
    $display("======================================\n");

    $finish;
  end

endmodule
