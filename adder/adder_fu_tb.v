// Independent FU-level re-check of adder_fu (spec 89-102).
`timescale 1ps/1ps
module adder_fu_tb;
  reg clk = 0, reset_n = 0, start = 0;
  reg [63:0] a = 0, b = 0; reg cin = 0;
  wire [63:0] sum; wire cout, done;
  adder_fu dut(.clk(clk), .reset_n(reset_n), .start(start), .a(a), .b(b), .cin(cin),
               .sum(sum), .cout(cout), .done(done));
  always #300 clk = ~clk;   // 600 ps

  integer seed, ops, errs, lit_mis, late_err, rst_err, idle_err, wide_err, dones, cyc;
  reg [64:0] last;

  function [64:0] refadd; input [63:0] p, q; input c; reg [32:0] lo, hi;
    begin lo = {1'b0,p[31:0]} + {1'b0,q[31:0]} + c; hi = {1'b0,p[63:32]} + {1'b0,q[63:32]} + lo[32];
          refadd = {hi[32], hi[31:0], lo[31:0]}; end endfunction

  // done must never be high on two consecutive sampled edges; count dones
  reg done_prev = 0;
  always @(posedge clk) begin cyc = cyc + 1; if (done) dones = dones + 1;
    if (done && done_prev) wide_err = wide_err + 1; done_prev = done; end

  // mode 0: hold operands through done; 1: change operands 1 ps after start edge (literal capture);
  // 2: hold through S+1 edge, change 1 ps after it
  task op; input [63:0] p, q; input c; input integer mode; reg [64:0] ex; reg d1, d2, d3;
    begin
      @(negedge clk); a = p; b = q; cin = c; start = 1;
      @(posedge clk);                           // edge S
      if (mode == 1) begin #1 a = {$random(seed),$random(seed)}; b = {$random(seed),$random(seed)}; cin = ~cin; end
      @(negedge clk); start = 0;
      @(posedge clk); d1 = done;                // edge S+1 (pre-edge value)
      if (mode == 2) begin #1 a = ~a; b = {$random(seed),$random(seed)}; cin = ~cin; end
      @(posedge clk); d2 = done;                // edge S+2: dispatcher samples done
      ex = refadd(p, q, c);
      if (d1 !== 1'b0 || d2 !== 1'b1) begin errs = errs + 1; $display("[%0t] LATENCY ERR d1=%b d2=%b", $time, d1, d2); end
      if ({cout, sum} !== ex) begin
        if (mode == 1) lit_mis = lit_mis + 1;
        else if (mode == 2) late_err = late_err + 1;
        else begin errs = errs + 1; if (errs < 6) $display("[%0t] DATA ERR exp=%h got=%h", $time, ex, {cout,sum}); end
      end
      @(posedge clk); d3 = done; if (d3 !== 1'b0) begin errs = errs + 1; $display("[%0t] done not 1-cycle", $time); end
      ops = ops + 1;
    end endtask

  integer i, j, k; reg [63:0] x, y;
  initial begin
    seed = 32'h216A; ops = 0; errs = 0; lit_mis = 0; late_err = 0; rst_err = 0; idle_err = 0; wide_err = 0; dones = 0; cyc = 0;
    #50 if (done !== 1'b0) rst_err = rst_err + 1;  // done cleared during reset
    #1000 @(negedge clk) reset_n = 1;
    // first op after reset is 0+0+1 (catches cin-ignoring enables); same a,b with cin toggled; zero-sum after non-zero
    op(0, 0, 1, 0); op(7, 9, 0, 0); op(7, 9, 1, 0); op(64'hFFFF_FFFF_FFFF_FFFF, 1, 0, 0); op(1, 2, 0, 0); op(0, 0, 0, 0);
    op(~64'd0, 0, 1, 0); op(64'h00000000FFFFFFFF, 1, 0, 0); op(5, ~64'd0, 1, 0); op(5, ~64'd0, 1, 0);
    op(64'hAAAA_AAAA_AAAA_AAAA, 64'h5555_5555_5555_5555, 1, 0); op(64'h1, 64'h1 << 63, 0, 0);
    for (i = 0; i < 64; i = i + 1) op(~64'd0 >> i, 64'd1, i % 2, 0);
    for (i = 0; i < 1500; i = i + 1) begin x = {$random(seed),$random(seed)}; y = (i % 2) ? ~x : {$random(seed),$random(seed)};
      if (i % 5 == 0) y[{$random(seed)} % 64] = x[0]; op(x, y, $random(seed), 0); end
    // late change (after S+1): result must still be right for both versions
    for (i = 0; i < 200; i = i + 1) op({$random(seed),$random(seed)}, {$random(seed),$random(seed)}, $random(seed), 2);
    // literal start-edge capture
    for (i = 0; i < 200; i = i + 1) op({$random(seed),$random(seed)}, {$random(seed),$random(seed)}, $random(seed), 1);

    // ---- reset scenarios ----
    // R1: 100 ps pulse inside the pending cycle (between S and S+1)
    for (j = 0; j < 5; j = j + 1) begin
      @(negedge clk); a = {$random(seed),$random(seed)}; b = ~a; cin = 1; start = 1;
      @(posedge clk); #150 reset_n = 0; #1 if (done !== 0) rst_err = rst_err + 1; #99 reset_n = 1;
      @(negedge clk); start = 0;
      for (k = 0; k < 4; k = k + 1) begin @(posedge clk); if (done !== 0) begin rst_err = rst_err + 1; $display("[%0t] R1 spurious done", $time); end end
      op(j, 64'hFFFF_FFFF_FFFF_FFFF - j, 1, 0);   // recovery op
    end
    // R2: pulse while done=1 (after S+1 edge)
    for (j = 0; j < 5; j = j + 1) begin
      @(negedge clk); a = j + 3; b = 9; cin = 0; start = 1; @(negedge clk); start = 0;
      @(posedge clk); #150 if (done !== 1) $display("[%0t] R2 setup: done not 1", $time);
      reset_n = 0; #1 if (done !== 0) begin rst_err = rst_err + 1; $display("[%0t] R2 done not cleared async", $time); end
      #99 reset_n = 1;
      for (k = 0; k < 4; k = k + 1) begin @(posedge clk); if (done !== 0) begin rst_err = rst_err + 1; $display("[%0t] R2 stale done", $time); end end
      op(0, 0, 1, 0);
    end
    // R3: start presented while reset is held across the edge
    @(negedge clk); reset_n = 0; a = 11; b = 22; cin = 1; start = 1;
    @(negedge clk); start = 0; @(negedge clk); reset_n = 1;
    for (k = 0; k < 4; k = k + 1) begin @(posedge clk); if (done !== 0) begin rst_err = rst_err + 1; $display("[%0t] R3 spurious done", $time); end end
    // R4: reset spanning the S+1 and S+2 edges
    @(negedge clk); a = 100; b = 200; cin = 0; start = 1; @(posedge clk); @(negedge clk); start = 0; reset_n = 0;
    for (k = 0; k < 3; k = k + 1) begin @(posedge clk); if (done !== 0) rst_err = rst_err + 1; end
    @(negedge clk); reset_n = 1;
    for (k = 0; k < 4; k = k + 1) begin @(posedge clk); if (done !== 0) begin rst_err = rst_err + 1; $display("[%0t] R4 late done", $time); end end
    op(~64'd0, ~64'd0, 1, 0);
    // idle: inputs toggle, no start -> no done, result register holds
    last = {cout, sum};
    for (k = 0; k < 300; k = k + 1) begin @(negedge clk); a = {$random(seed),$random(seed)}; b = {$random(seed),$random(seed)}; cin = $random(seed);
      @(posedge clk); if (done !== 0 || {cout,sum} !== last) idle_err = idle_err + 1; end
    $display("VFU ops=%0d dones=%0d errors=%0d wide_done=%0d reset_errors=%0d idle_errors=%0d late_change_errors=%0d literal_mismatches=%0d/200",
             ops, dones, errs, wide_err, rst_err, idle_err, late_err, lit_mis);
    $display((errs + wide_err + rst_err + idle_err + late_err) == 0 ? "PASS: adder_fu contract" : "FAIL: adder_fu contract");
    $display(lit_mis == 0 ? "INFO literal start-edge capture: yes" : "INFO literal start-edge capture: no (operands sampled at start+1, allowed by spec 50-52)");
    $finish;
  end
endmodule
