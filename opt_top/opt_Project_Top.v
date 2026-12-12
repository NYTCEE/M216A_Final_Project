// Naomi
module Project_Top (
    input wire         clk, reset_n,
    input wire         req_valid,
    output wire        req_ready,
    input wire [1:0] req_unit,
    input wire [2:0] req_opcode,
    input wire [63:0] req_a, req_b,
    input wire [3:0] req_addr,
    input wire         req_cin, req_write,
    output wire        resp_valid,
    output wire [64:0] resp_data,
    output wire [1:0] resp_unit
);
 wire [138:0] fifo_head;
 wire [15:0] small_a;
 wire [7:0] small_b;
 wire fifo_pop, full, empty;
 wire [2:0] wake_req,sleep_req,fu_active,fu_waking,fu_start,fu_done,fu_opcode;
 wire [63:0] fu_a,fu_b,add_sum;
 wire [3:0] fu_addr;
 wire fu_cin,fu_write,add_cout;
 wire [15:0] alu_result,reg_rdata;
 assign req_ready = reset_n && (!full || fifo_pop);
 fifo #(.WIDTH(139),.FIFO_DEPTH(3)) u_fifo (
   .clk(clk),.reset_n(reset_n),.push(req_valid && req_ready),.pop(fifo_pop),
   .data_in({req_unit,req_opcode,req_a,req_b,req_addr,req_cin,req_write}),
   .data_out(fifo_head),.full(full),.empty(empty));
 dispatcher_core #(.SPECIALIZE_FUS(1)) u_dispatcher (.clk(clk),.reset_n(reset_n),.fifo_empty(empty),
   .fifo_head(fifo_head),.fifo_pop(fifo_pop),.wake_req(wake_req),.sleep_req(sleep_req),
   .fu_start(fu_start),.fu_active(fu_active),.fu_done(fu_done),.fu_opcode(fu_opcode),
   .fu_a(fu_a),.fu_b(fu_b),.fu_addr(fu_addr),.fu_cin(fu_cin),.fu_write(fu_write),
   .alu_result(alu_result),.add_sum(add_sum),.add_cout(add_cout),.reg_rdata(reg_rdata),
   .resp_valid(resp_valid),.resp_data(resp_data),.resp_unit(resp_unit), .small_a(small_a), .small_b(small_b));
 power_controller u_power (.clk(clk),.reset_n(reset_n),.wake_req(wake_req),
   .sleep_req(sleep_req),.fu_active(fu_active),.fu_waking(fu_waking));
 alu_fu u_alu (.clk(clk),.reset_n(reset_n),.start(fu_start[0]),
   .a(small_a[7:0]),.b(small_b),.opcode(fu_opcode),.result(alu_result),.done(fu_done[0]));
 adder_fu u_adder (.clk(clk),.reset_n(reset_n),.start(fu_start[1]),
   .a(fu_a),.b(fu_b),.cin(fu_cin),.sum(add_sum),.cout(add_cout),.done(fu_done[1]));
 register_file u_reg (.clk(clk),.rst_n(reset_n),.start(fu_start[2]),
   .write(fu_write),.addr(fu_addr),.wdata(small_a),.rdata(reg_rdata),.done(fu_done[2]));
endmodule
