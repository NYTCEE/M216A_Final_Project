// [b2_isolation c5] As c4, but isolation is per functional unit: each arithmetic
// block is enabled only by (pending & its decoded opcode), so e.g. the multiplier
// evaluates only for MUL requests. Relies on the rule-4 dispatcher contract.
// ALU.v (used by ALU_tb) is left unchanged.
module alu_fu(input wire clk,reset_n,start,
 input wire [7:0] a,b, input wire [2:0] opcode,
 output reg [15:0] result, output reg done);
 reg pending;
 wire en_add = pending & (opcode == 3'b000);
 wire en_sub = pending & ((opcode == 3'b001) | (opcode == 3'b110));
 wire en_mul = pending & (opcode == 3'b010);
 wire en_log = pending & ((opcode == 3'b011) | (opcode == 3'b100));
 wire [7:0] add_a = a & {8{en_add}}, add_b = b & {8{en_add}};
 wire [7:0] sub_a = a & {8{en_sub}}, sub_b = b & {8{en_sub}};
 wire [7:0] mul_a = a & {8{en_mul}}, mul_b = b & {8{en_mul}};
 wire [7:0] log_a = a & {8{en_log}}, log_b = b & {8{en_log}};
 reg  [15:0] f;
 wire [15:0] s_add = {8'b0, add_a} + {8'b0, add_b};
 wire [15:0] s_sub = {8'b0, sub_a} - {8'b0, sub_b};
 wire [15:0] s_mul = {8'b0, mul_a} * {8'b0, mul_b};
 always @(*) begin
   case (opcode)
     3'b000:  f = s_add;
     3'b001:  f = s_sub;
     3'b010:  f = s_mul;
     3'b011:  f = {8'b0, log_a & log_b};
     3'b100:  f = {8'b0, log_a ^ log_b};
     3'b110:  f = {s_sub[13:0], 2'b00};
     default: f = 16'b0;
   endcase
 end
 always @(posedge clk or negedge reset_n) begin
   if (!reset_n) begin pending<=0; done<=0; result<=0; end
   else begin
     pending<=start; done<=pending;
     if (pending) result<=f;
   end
 end
endmodule
