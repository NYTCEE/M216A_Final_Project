// [b2_isolation c4] No operand registers. Relies on the rule-4 dispatcher contract
// (fu_a/fu_b/fu_opcode held stable from pop until IDLE, hence valid in the cycle after
// start). The shared fu_a/fu_b bus toggles for every ADD/REG request too, so the
// operands are isolated (AND-gated) with `pending` (= start delayed one cycle): the
// datapath only evaluates in the single cycle where the result register captures it.
// result_r loads only when pending, so result is stable from done until next start.
// ALU.v (used by ALU_tb) is left unchanged.
module alu_fu(input wire clk,reset_n,start,
 input wire [7:0] a,b, input wire [2:0] opcode,
 output reg [15:0] result, output reg done);
 reg pending;
 wire [7:0] ia = a & {8{pending}}, ib = b & {8{pending}};
 reg  [15:0] f;
 wire [15:0] s_add = {8'b0, ia} + {8'b0, ib};
 wire [15:0] s_sub = {8'b0, ia} - {8'b0, ib};
 wire [15:0] s_mul = {8'b0, ia} * {8'b0, ib};
 always @(*) begin
   case (opcode)
     3'b000:  f = s_add;
     3'b001:  f = s_sub;
     3'b010:  f = s_mul;
     3'b011:  f = {8'b0, ia & ib};
     3'b100:  f = {8'b0, ia ^ ib};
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
