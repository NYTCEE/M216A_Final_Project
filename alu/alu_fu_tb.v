`timescale 1ps/1ps
// Independent FU-level checker for alu_fu (baseline wrapper+ALU.v, optimized inline, or a netlist).
// Sampling is done at the rising edge with pre-NBA values, exactly as a dispatcher flop would.
// Plusargs:
//   +GAP=<n>     idle cycles between the done-sampling edge and the next start-sampling edge
//                (0 = start sampled at the same edge as done; default 1; -1 = random 0..3)
//   +SDF         netlist with SDF: result may change up to 250 ps after a rising edge
//   +SKIPEXH     skip the exhaustive sweep (for slow SDF runs)
//   +NRAND=<n>   number of random ops (default 200000)
// Operand policy (dispatcher contract): a/b/opcode are driven 20 ps after the edge before the
// start-sampling edge, held through the done-sampling edge, then replaced by random garbage
// (including X on idle cycles if +XIDLE) until the next start.
module alu_fu_tb;
  reg clk = 0; always #300 clk = ~clk;
  reg reset_n = 0, start = 0;
  reg [7:0] a = 0, b = 0; reg [2:0] opcode = 0;
  wire [15:0] result; wire done;
  alu_fu dut(.clk(clk), .reset_n(reset_n), .start(start), .a(a), .b(b), .opcode(opcode),
             .result(result), .done(done));

  integer gap = 1, nrand = 200000, sdf = 0, skipexh = 0, xidle = 0, rdly = 1;
  integer errors = 0, cyc = 0, nops = 0, ndone = 0, nstart = 0, cancelled = 0;
  reg [31:0] rng = 32'hC0FFEE01;
  // in-flight bookkeeping (monitor side)
  reg inflight = 0; integer due = 0; reg [15:0] expv = 0;
  reg held_valid = 0; reg [15:0] held = 0;
  time last_pos = 0;
  integer lat_min = 999, lat_max = -1, start_cyc = 0;

  function [15:0] model(input [2:0] op, input [7:0] x, input [7:0] y);
    integer r;
    begin
      case (op)
        3'd0: r = x + y;
        3'd1: r = x - y + 65536;
        3'd2: r = x * y;
        3'd3: r = x & y;
        3'd4: r = x ^ y;
        3'd6: r = 4 * x - 4 * y + 65536;
        default: r = 0;
      endcase
      model = r % 65536;
    end
  endfunction
  function [31:0] nr(input [31:0] x); reg [31:0] t; begin t = x ^ (x << 13); t = t ^ (t >> 17); nr = t ^ (t << 5); end endfunction

  task err(input [8*80-1:0] m); begin errors = errors + 1; if (errors <= 30) $display("ERR t=%0t cyc=%0d: %0s", $time, cyc, m); end endtask

  // ---------------- monitor: rising-edge sampling ----------------
  always @(posedge clk) begin
    last_pos = $time;
    cyc = cyc + 1;
    if (reset_n === 1'b1) begin
      if (^{done} === 1'bx) err("done is X/Z");
      if (^result === 1'bx && held_valid) err("result is X/Z");
      if (done === 1'b1) begin
        ndone = ndone + 1;
        if (!inflight || cyc != due) err("unexpected done (no op due at this edge)");
        else begin
          if (result !== expv) begin
            errors = errors + 1;
            if (errors <= 30) $display("ERR t=%0t: op result exp=%h got=%h", $time, expv, result);
          end
          if (cyc - start_cyc < lat_min) lat_min = cyc - start_cyc;
          if (cyc - start_cyc > lat_max) lat_max = cyc - start_cyc;
          inflight = 0; held = expv; held_valid = 1;
        end
      end else if (inflight && cyc == due) begin
        err("missing done at start+2"); inflight = 0;
      end else if (!inflight && held_valid && result !== held) begin
        err("result changed while no op in flight");
        held = result;
      end
      if (start === 1'b1) begin
        if (inflight) err("TB protocol: start while op in flight");
        nstart = nstart + 1;
        // at the same edge as done (GAP=0) result must still be the old value: checked above
        inflight = 1; due = cyc + 2; start_cyc = cyc; expv = model(opcode, a, b);
      end
      if (!held_valid) begin held = result; held_valid = 1; end
    end else begin
      if (done !== 1'b0) err("done not 0 during reset");
    end
  end
  // reset cancels whatever is in flight
  always @(negedge reset_n) begin
    if (inflight) cancelled = cancelled + 1;
    inflight = 0; held_valid = 0;
    #(rdly) if (done !== 1'b0) err("done not cleared promptly by async reset");
  end
  // registered output: no change away from a rising edge (RTL / zero-delay), or > 250 ps after it (SDF)
  always @(result) if ($time > 0 && reset_n === 1'b1) begin
    if (!sdf && $time != last_pos) err("result changed away from a rising edge");
    if (sdf && ($time - last_pos) > 250) err("result changed > 250 ps after a rising edge");
  end

  // ---------------- driver ----------------
  task garbage; begin
      rng = nr(rng); a = rng[7:0]; b = rng[15:8]; opcode = rng[18:16];
      if (xidle && rng[31:29] == 3'b111) begin a = 8'bx; b = 8'bx; end
    end endtask
  // issue one op: start is high for the cycle before edge S; operands held until the done edge S+2
  task op(input [2:0] o, input [7:0] x, input [7:0] y);
    integer g, i; begin
      @(posedge clk); #20 start = 1; a = x; b = y; opcode = o;
      @(posedge clk); #20 start = 0;                // S sampled start
      @(posedge clk); #20 ;                          // S+1: pending edge, operands still held
      @(posedge clk);                                // S+2: done sampled
      nops = nops + 1;
      g = gap; if (gap < 0) begin rng = nr(rng); g = rng[1:0]; end
      if (g == 0) ; // next op() call drives start right after this edge => sampled at S+3? see below
      else begin
        #20 garbage;
        for (i = 1; i < g; i = i + 1) begin @(posedge clk); #20 garbage; end
      end
    end endtask
  // GAP=0 variant: start sampled at the same edge where done is sampled
  task op_gap0(input [2:0] o, input [7:0] x, input [7:0] y);
    begin
      // assumes we are 20 ps after edge S+1 of the previous op (or idle)
      start = 1; a = x; b = y; opcode = o;
      @(posedge clk); #20 start = 0;  // this edge samples start (and done of previous op)
      @(posedge clk); #20 ;
      nops = nops + 1;
    end endtask

  integer i, j, k, n, ph, kind, c0;
  reg [2:0] po; reg [7:0] pa, pb;
  reg [7:0] corners [0:7];
  initial begin
    if (!$value$plusargs("GAP=%d", gap)) gap = 1;
    if (!$value$plusargs("NRAND=%d", nrand)) nrand = 200000;
    sdf = $test$plusargs("SDF"); if (sdf) rdly = 150; skipexh = $test$plusargs("SKIPEXH"); xidle = $test$plusargs("XIDLE");
    corners[0] = 8'h00; corners[1] = 8'h01; corners[2] = 8'h7F; corners[3] = 8'h80;
    corners[4] = 8'hFE; corners[5] = 8'hFF; corners[6] = 8'h55; corners[7] = 8'hAA;
    #5 reset_n = 0; #200;
    if (done !== 1'b0) err("done not 0 in reset");
    $display("INFO result during reset = %h", result);
    repeat (2) @(posedge clk); #20 reset_n = 1;
    // P0: 3000 idle cycles with garbage on the bus, no start
    c0 = ndone;
    for (i = 0; i < 3000; i = i + 1) begin @(posedge clk); #20 garbage; end
    $display("P0 idle 3000 cycles: dones=%0d (exp 0) errors=%0d", ndone - c0, errors);
    // P1: spec boundary table (spec 370-376)
    op(3'd2, 255, 255); if (held !== 16'hFE01) err("boundary 255*255 != FE01");
    op(3'd0, 255, 255); if (held !== 16'h01FE) err("boundary 255+255 != 01FE");
    op(3'd1, 0, 255);   if (held !== 16'hFF01) err("boundary 0-255 != FF01");
    op(3'd6, 0, 255);   if (held !== 16'hFC04) err("boundary 4x(0-255) != FC04");
    op(3'd6, 255, 0);   if (held !== 16'h03FC) err("boundary 4x(255-0) != 03FC");
    $display("P1 boundary table: errors=%0d latency min/max=%0d/%0d", errors, lat_min, lat_max);
    // P2: exhaustive, opcode-major order (consecutive ops share opcode and A, B steps by 1)
    if (!skipexh) begin
      for (k = 0; k < 8; k = k + 1) for (i = 0; i < 256; i = i + 1) for (j = 0; j < 256; j = j + 1)
        op(k[2:0], i[7:0], j[7:0]);
      $display("P2 exhaustive 8x256x256: ops=%0d errors=%0d", nops, errors);
    end
    // P3: GAP=0 stress, start sampled at the very edge where done is sampled
    @(posedge clk); #20;
    for (n = 0; n < 20000; n = n + 1) begin
      rng = nr(rng); op_gap0(rng[2:0], rng[10:3], rng[18:11]);
    end
    @(posedge clk); #20 garbage; @(posedge clk); #20 garbage;
    $display("P3 GAP=0 back-to-back 20000 ops: errors=%0d", errors);
    // P4: random, biased to operand reuse and corners
    po = 0; pa = 0; pb = 0;
    for (n = 0; n < nrand; n = n + 1) begin
      rng = nr(rng);
      case (rng[2:0])
        3'd0, 3'd1: begin po = rng[5:3]; end                          // same a/b, new opcode
        3'd2:       begin pb = rng[13:6]; end                         // same op/a, new b
        3'd3:       begin pa = corners[rng[5:3]]; pb = corners[rng[8:6]]; po = rng[11:9]; end
        3'd4:       begin pa = 0; pb = 0; po = rng[5:3]; end           // zero operands
        default:    begin po = rng[5:3]; pa = rng[13:6]; pb = rng[21:14]; end
      endcase
      op(po, pa, pb);
    end
    $display("P4 random %0d ops: errors=%0d", nrand, errors);
    // P5: reset in every phase, short (between edges) and long (spanning 2 edges)
    for (ph = 0; ph < 5; ph = ph + 1) for (kind = 0; kind < 2; kind = kind + 1) begin
      op(3'd2, 8'hC3, 8'h5A);  // known good op first, result = 0x44CE (0xC3*0x5A)
      @(posedge clk); #20 start = 1; a = 8'h12; b = 8'h34; opcode = 3'd0;   // cycle before S
      if (ph == 0) begin #100; end                                       // reset while start high
      else begin
        @(posedge clk); #20 start = 0;                                   // S
        if (ph >= 2) begin @(posedge clk); #20; end                      // into done cycle
        if (ph >= 3) begin @(posedge clk); #20; end                      // after done edge
        if (ph >= 4) begin @(posedge clk); @(posedge clk); #20; end      // idle after done
        #100;
      end
      c0 = ndone;
      reset_n = 0; start = 0;
      if (kind == 0) #200 reset_n = 1;                                   // no edge inside
      else begin @(posedge clk); @(posedge clk); #20 reset_n = 1; end
      repeat (5) @(posedge clk);
      if (ndone != c0) err("stale done after reset");
      #20 op(3'd6, 8'h10, 8'h20);  // 4*(16-32) = -64 = FFC0
      if (held !== 16'hFFC0) err("op after reset wrong");
    end
    $display("P5 reset in 5 phases x 2 kinds: cancelled=%0d errors=%0d", cancelled, errors);
    @(posedge clk); @(posedge clk);
    $display("SUMMARY ops=%0d starts=%0d dones=%0d cancelled=%0d latency=%0d..%0d errors=%0d",
             nops, nstart, ndone, cancelled, lat_min, lat_max, errors);
    if (errors == 0) $display("RESULT PASS"); else $display("RESULT FAIL");
    $finish;
  end
  initial begin #(8.0e9); $display("TIMEOUT"); $finish; end
endmodule
