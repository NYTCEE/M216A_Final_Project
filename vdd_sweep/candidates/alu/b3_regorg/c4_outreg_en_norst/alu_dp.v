// Combinational ALU datapath (identical function to the baseline ALU core's case mux).
module alu_dp (
    input  wire [7:0]  a, b,
    input  wire [2:0]  op,
    output reg  [15:0] y
);
  wire [15:0] s0 = {8'b0, a} + {8'b0, b};
  wire [15:0] s1 = {8'b0, a} - {8'b0, b};
  wire [15:0] s2 = {8'b0, a} * {8'b0, b};
  wire [15:0] s3 = {8'b0, a & b};
  wire [15:0] s4 = {8'b0, a ^ b};
  wire [15:0] s6 = 4 * ({8'b0, a} - {8'b0, b});
  always @(*) begin
    case (op)
      3'b000:  y = s0;
      3'b001:  y = s1;
      3'b010:  y = s2;
      3'b011:  y = s3;
      3'b100:  y = s4;
      3'b110:  y = s6;
      default: y = 16'b0;
    endcase
  end
endmodule
