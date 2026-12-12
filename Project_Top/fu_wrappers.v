// Baseline Functional Unit Wrappers
// Author: Naomi Chen
//
// Provides sequential interfaces for the original 64-bit adder
// and 8-bit ALU, including operand capture, result delivery,
// and start/done handshaking.
//
// This file is used by filelists/baseline.f.
// Optimized implementations are provided separately in:
//   opt_adder/opt_adder_fu.v
//   opt_alu/opt_alu_fu.v
//
// Preserve this implementation as the baseline for PPA comparison.


module adder_fu(input wire clk, reset_n, start,
 input wire [63:0] a,b, input wire cin,
 output reg [63:0] sum, output reg cout, output reg done);
 reg [63:0] a_q,b_q;
 reg cin_q, pending;
 wire [63:0] sum_w;
 wire cout_w;
 adder_64 core (.a(a_q),.b(b_q),.cin(cin_q),.sum(sum_w),.cout(cout_w));
 always @(posedge clk or negedge reset_n) begin
   if (!reset_n) begin
     a_q<=0; b_q<=0; cin_q<=0; pending<=0; done<=0; sum<=0; cout<=0;
   end else begin
     pending<=start; done<=pending;
     if (start) begin a_q<=a; b_q<=b; cin_q<=cin; end
     if (pending) begin sum<=sum_w; cout<=cout_w; end
   end
 end
endmodule

module alu_fu(input wire clk,reset_n,start,
 input wire [7:0] a,b, input wire [2:0] opcode,
 output wire [15:0] result, output reg done);
 reg [7:0] a_q,b_q;
 reg [2:0] op_q;
 reg pending;
 ALU core (.clk_p_i(clk),.reset_n_i(reset_n),.data_a_i(a_q),
           .data_b_i(b_q),.inst_i(op_q),.data_o(result));
 always @(posedge clk or negedge reset_n) begin
   if (!reset_n) begin a_q<=0; b_q<=0; op_q<=0; pending<=0; done<=0; end
   else begin
     pending<=start; done<=pending;
     if (start) begin a_q<=a; b_q<=b; op_q<=opcode; end
   end
 end
endmodule
