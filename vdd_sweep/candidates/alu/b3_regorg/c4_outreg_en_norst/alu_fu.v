// b3_regorg/c4_outreg_en_norst: no input registers; the enabled result register loads alu_dp(a, b, opcode)
// at the edge that samples start (no reliance on operand hold after start). The result register has no
// reset; only control flops keep their async reset.
module alu_fu(input wire clk,reset_n,start,
 input wire [7:0] a,b, input wire [2:0] opcode,
 output reg [15:0] result, output reg done);
 wire [15:0] y;
 reg pending;
 alu_dp dp (.a(a),.b(b),.op(opcode),.y(y));
 always @(posedge clk) if (start) result<=y;
 always @(posedge clk or negedge reset_n) begin
   if (!reset_n) begin pending<=0; done<=0; end
   else begin pending<=start; done<=pending; end
 end
endmodule
