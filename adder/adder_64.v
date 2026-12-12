// 64-bit classic block carry-lookahead adder (radix 4, 3 levels, 74182-style)
//   Level 1: 16 lookahead units over bit (g,p)        -> in-block carries, block (G,P)
//   Level 2:  4 lookahead units over block (G,P)      -> block carries, superblock (G,P)
//   Level 3:  1 lookahead unit over superblock (G,P)  -> superblock carries
// Every unit computes all of its internal carries in two-level (flattened)
// lookahead form; carries flow up as (G,P) and back down as carry-ins.
module adder_64 (
    input  wire [63:0] a,
    input  wire [63:0] b,
    input  wire        cin,
    output wire [63:0] sum,
    output wire        cout
);
  wire [63:0] p = a ^ b;
  wire [63:0] g = a & b;

  wire [63:0] c;  // c[i] = carry into bit i
  wire [15:0] bG, bP;  // block (4-bit) generate/propagate
  wire [15:0] bc;  // carry into block k
  wire [3:0] sG, sP;  // superblock (16-bit) generate/propagate
  wire [3:0] sc;  // carry into superblock m
  wire tG, tP;

  genvar k;
  generate
    // Level 1
    for (k = 0; k < 16; k = k + 1) begin : L1
      cla_64_unit u (
          .g (g[4*k+3:4*k]),
          .p (p[4*k+3:4*k]),
          .ci(bc[k]),
          .c (c[4*k+3:4*k+1]),
          .G (bG[k]),
          .P (bP[k])
      );
      assign c[4*k] = bc[k];
    end
    // Level 2
    for (k = 0; k < 4; k = k + 1) begin : L2
      cla_64_unit u (
          .g (bG[4*k+3:4*k]),
          .p (bP[4*k+3:4*k]),
          .ci(sc[k]),
          .c (bc[4*k+3:4*k+1]),
          .G (sG[k]),
          .P (sP[k])
      );
      assign bc[4*k] = sc[k];
    end
  endgenerate

  // Level 3
  cla_64_unit u3 (
      .g (sG),
      .p (sP),
      .ci(cin),
      .c (sc[3:1]),
      .G (tG),
      .P (tP)
  );
  assign sc[0] = cin;

  assign sum   = p ^ c;
  assign cout  = tG | (tP & cin);
endmodule

// 4-input lookahead unit: carries into positions 1..3, group G and P
module cla_64_unit (
    input  wire [3:0] g,
    input  wire [3:0] p,
    input  wire       ci,
    output wire [3:1] c,
    output wire       G,
    output wire       P
);
  assign c[1] = g[0] | (p[0] & ci);
  assign c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & ci);
  assign c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) | (p[2] & p[1] & p[0] & ci);
  assign G    = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1]) | (p[3] & p[2] & p[1] & g[0]);
  assign P    = &p;
endmodule
