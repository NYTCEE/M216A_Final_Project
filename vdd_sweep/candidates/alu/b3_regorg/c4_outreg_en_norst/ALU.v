// ALU core: same ports and cycle behaviour as baseline (registered output, async reset to 0).
// The baseline's Data_A_o_r/Data_B_o_r/Inst_o_r had no fanout (removed by synthesis) and are
// dropped here; the datapath is the shared alu_dp module.
module ALU (
    input  wire        clk_p_i,
    input  wire        reset_n_i,
    input  wire [7:0]  data_a_i,
    input  wire [7:0]  data_b_i,
    input  wire [2:0]  inst_i,
    output wire [15:0] data_o
);
  wire [15:0] y;
  reg  [15:0] ALU_d2_r;
  alu_dp dp (.a(data_a_i), .b(data_b_i), .op(inst_i), .y(y));
  assign data_o = ALU_d2_r;
  always @(posedge clk_p_i or negedge reset_n_i)
    if (!reset_n_i) ALU_d2_r <= 16'b0;
    else            ALU_d2_r <= y;
endmodule
