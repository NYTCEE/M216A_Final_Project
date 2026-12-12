// a3_lowpower / D_noinreg_behav: the c2_outreg_norst wrapper with adder_64 written behaviourally (a+b+cin).
// Input operand registers removed (the dispatcher holds the operands until IDLE) and the
// 65-bit output hold register made reset-less (data-path flops need no reset: the
// dispatcher only samples sum/cout in the cycle done=1, which is always after a load).
// Control flops (pending/done) keep their async reset.
module adder_fu(input wire clk, reset_n, start,
 input wire [63:0] a,b, input wire cin,
 output reg [63:0] sum, output reg cout, output reg done);
 reg pending;
 wire [63:0] sum_w;
 wire cout_w;
 adder_64 core (.a(a),.b(b),.cin(cin),.sum(sum_w),.cout(cout_w));
 always @(posedge clk or negedge reset_n) begin
   if (!reset_n) begin pending<=0; done<=0; end
   else begin pending<=start; done<=pending; end
 end
 always @(posedge clk) if (pending) begin sum<=sum_w; cout<=cout_w; end
endmodule
