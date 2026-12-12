// a3_lowpower / D_noinreg_behav: behavioural adder; synthesis picks the smallest
// architecture that meets 600 ps (with ~400 ps slack a ripple/short-lookahead form suffices).
module adder_64 (
    input  wire [63:0] a,
    input  wire [63:0] b,
    input  wire        cin,
    output wire [63:0] sum,
    output wire        cout
);
  assign {cout, sum} = {1'b0, a} + {1'b0, b} + {64'b0, cin};
endmodule
