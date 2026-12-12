// 64-bit Brent-Kung parallel-prefix adder (Brent & Kung 1982; Weste & Harris 11.2.2.8).
// cin is folded into bit 0 generate. Up-sweep (log2 n levels) + down-sweep (log2 n - 1
// levels): 2n - 2 - log2 n = 120 black/grey cells, minimal fan-out of 2.
module adder_64 (
    input  wire [63:0] a,
    input  wire [63:0] b,
    input  wire        cin,
    output wire [63:0] sum,
    output wire        cout
);
  wire [63:0] p = a ^ b;
  wire [63:0] g = a & b;
  reg  [63:0] G, P;
  integer l, i;
  always @* begin
    G = g; P = p;
    G[0] = g[0] | (p[0] & cin);
    for (l = 0; l < 6; l = l + 1)
      for (i = (2 << l) - 1; i < 64; i = i + (2 << l)) begin
        G[i] = G[i] | (P[i] & G[i - (1 << l)]);
        P[i] = P[i] & P[i - (1 << l)];
      end
    for (l = 4; l >= 0; l = l - 1)
      for (i = 3 * (1 << l) - 1; i < 64; i = i + (2 << l)) begin
        G[i] = G[i] | (P[i] & G[i - (1 << l)]);
        P[i] = P[i] & P[i - (1 << l)];
      end
  end
  assign sum  = p ^ {G[62:0], cin};
  assign cout = G[63];
endmodule
