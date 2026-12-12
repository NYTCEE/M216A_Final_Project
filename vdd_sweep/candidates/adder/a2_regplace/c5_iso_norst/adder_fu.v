// a2_regplace/c5_iso_norst: c2_outreg_norst (no input registers, no reset on the 65 result flops;
// only pending/done are reset) plus operand isolation: the adder inputs are ANDed with pending.
// Relies on the dispatcher holding its operands; sum/cout stable from done until the next start.
module adder_fu(input wire clk, reset_n, start,
 input wire [63:0] a,b, input wire cin,
 output reg [63:0] sum, output reg cout, output reg done);
 reg pending;
 wire [63:0] sum_w;
 wire cout_w;
 adder_64 core (.a(a & {64{pending}}),.b(b & {64{pending}}),.cin(cin & pending),
                .sum(sum_w),.cout(cout_w));
 always @(posedge clk or negedge reset_n) begin
   if (!reset_n) begin pending<=0; done<=0; end
   else begin pending<=start; done<=pending; end
 end
 always @(posedge clk) if (pending) begin sum<=sum_w; cout<=cout_w; end
endmodule
