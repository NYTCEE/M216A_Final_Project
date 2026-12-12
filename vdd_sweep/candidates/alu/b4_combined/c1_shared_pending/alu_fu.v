// Further optimization: Shared 9-bit add/sub arithmetic
//
// Optimization techniques:
// 1. Arithmetic resource sharing
// 2. Arithmetic bit-width reduction
// 3. Preservation of existing operand isolation
//
// No operand registers. Relies on the dispatcher contract:
// operands and opcode remain stable during execution.
// Operands are isolated using pending.
// The result register updates only when pending is asserted.
// Original start/done protocol and latency are preserved.

module alu_fu(input wire clk,reset_n,start,
 input wire [7:0] a,b, input wire [2:0] opcode,
 output reg [15:0] result, output reg done);
 reg pending;
 wire [7:0] ia = a & {8{pending}}, ib = b & {8{pending}};
 reg  [15:0] f;
 // Pending also gates subtraction control so the shared datapath is quiet when idle.
 wire sub = pending && ((opcode == 3'b001) || (opcode == 3'b110));
 wire [8:0] arith = {1'b0, ia} + ({1'b0, ib} ^ {9{sub}}) + {8'b0, sub};
 wire [15:0] s_mul = {8'b0, ia} * {8'b0, ib};
 always @(*) begin
   case (opcode)
     3'b000:  f = {7'b0, arith};
     3'b001:  f = {{7{arith[8]}}, arith};
     3'b010:  f = s_mul;
     3'b011:  f = {8'b0, ia & ib};
     3'b100:  f = {8'b0, ia ^ ib};
     3'b110:  f = {{5{arith[8]}}, arith, 2'b00};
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
