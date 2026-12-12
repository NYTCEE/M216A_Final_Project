// a2_regplace/c2_outreg_norst: no input operand registers; the adder reads a/b/cin in the cycle
// after start (relies on the dispatcher holding its operands from the pop until IDLE). The 65 result
// flops have no reset (only control flops pending/done are reset). Result is only consumed when done=1,
// which always follows a capture, so the reset value of sum/cout is never observed by the dispatcher.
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
