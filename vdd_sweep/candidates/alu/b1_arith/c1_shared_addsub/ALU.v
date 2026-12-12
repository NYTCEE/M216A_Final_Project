// ALU core, candidate b1_arith/c1_shared_addsub
// Ops 0 (a+b), 1 (a-b) and 6 (4*(a-b)) share ONE 9-bit adder/subtractor
// (two's complement: a + (b ^ {sub}) + sub); op 6 is the same difference
// shifted left by 2 (wiring only). 8x8 multiply is an 8x8 (not 16x16) product.
module ALU (
    clk_p_i,
    reset_n_i,
    data_a_i,
    data_b_i,
    inst_i,
    data_o
);
  input clk_p_i;
  input reset_n_i;
  input [7:0] data_a_i;
  input [7:0] data_b_i;
  input [2:0] inst_i;
  output [15:0] data_o;

  wire [7:0] a = data_a_i;
  wire [7:0] b = data_b_i;
  wire [2:0] op = inst_i;

  // shared adder/subtractor: sub for op 001 and 110 (op[0] | op[2])
  wire       sub = op[0] | op[2];
  wire [8:0] s   = {1'b0, a} + {sub, b ^ {8{sub}}} + {8'b0, sub};  // 9-bit two's complement
  wire       sx  = s[8] & sub;                                       // sign extension (0 for add)

  wire [15:0] mul = a * b;  // 8x8 -> 16

  reg  [15:0] alu_d;
  reg  [15:0] ALU_d2_r;
  assign data_o = ALU_d2_r;

  always @(*) begin
    case (op)
      3'b000, 3'b001: alu_d = {{7{sx}}, s};
      3'b010:         alu_d = mul;
      3'b011:         alu_d = {8'b0, a & b};
      3'b100:         alu_d = {8'b0, a ^ b};
      3'b110:         alu_d = {{5{s[8]}}, s, 2'b00};
      default:        alu_d = 16'b0;
    endcase
  end

  always @(posedge clk_p_i or negedge reset_n_i) begin
    if (reset_n_i == 1'b0) ALU_d2_r <= 16'b0;
    else                   ALU_d2_r <= alu_d;
  end
endmodule
