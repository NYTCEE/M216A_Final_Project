module dispatcher (
    input  wire         clk, reset_n, fifo_empty,
    input  wire [138:0] fifo_head,
    output wire         fifo_pop,
    output wire [2:0]   wake_req, sleep_req, fu_start,
    input  wire [2:0]   fu_active, fu_done,

    output wire [2:0]   fu_opcode,
    output wire [63:0]  fu_a, fu_b,
    output wire [3:0]   fu_addr,
    output wire         fu_cin, fu_write,
    input  wire [15:0]  alu_result,
    input  wire [63:0]  add_sum,
    input  wire         add_cout,
    input  wire [15:0]  reg_rdata,

    output wire         resp_valid,
    output reg  [64:0]  resp_data,
    output wire [1:0]   resp_unit
);

localparam IDLE = 2'b00, WAKE = 2'b01, EXECUTE = 2'b10, RESPOND = 2'b11;
localparam ALU = 2'b00, ADD = 2'b01, REG = 2'b10;

reg [1:0] state;
reg [138:0] current_request; 

assign fifo_pop = reset_n && (state == IDLE) && !fifo_empty;
assign wake_req = (!fifo_pop) ? 3'b000 : (fifo_head[138:137] == 2'b00) ? 3'b001 : (fifo_head[138:137] == 2'b01) ? 3'b010 : (fifo_head[138:137] == 2'b10) ? 3'b100 : 3'b000; // the ternary of doom and despair
/*assign fu_opcode = fifo_head[136:134];
assign fu_a = fifo_head[133:70];
assign fu_b = fifo_head[69:6];
assign fu_addr = fifo_head[5:2];
assign fu_cin = fifo_head[1];
assign fu_write = fifo_head[0];
VVV CAN JUST DO THIS INSTEAD -_-*/
assign {resp_unit, fu_opcode, fu_a, fu_b, fu_addr, fu_cin, fu_write} = current_request;

wire selected_active, selected_done;

assign selected_active = fu_active[resp_unit];
assign selected_done = fu_done[resp_unit];


assign fu_start = (reset_n && (state == WAKE) && selected_active) ? 3'b001 << resp_unit : 3'b000;
assign resp_valid = reset_n && (state == RESPOND);
assign sleep_req = (resp_valid) ? 3'b001 << resp_unit : 3'b000;

always @(posedge clk or negedge reset_n) begin

    if (!reset_n) begin

        state <= IDLE;
        current_request <= 139'b0;

    end else begin

        case (state)

            IDLE: begin

                if (fifo_pop) begin

                    current_request <= fifo_head; // the currently exposed data
                    state <= WAKE;

                end
            end
            WAKE: begin
                
                if (selected_active) begin

                    state <= EXECUTE;

                end
            end
            EXECUTE: begin
                
                if (selected_done) begin

                    state <= RESPOND;
                    case (resp_unit)

                        ALU: resp_data <= {49'b0, alu_result};
                        ADD: resp_data <= {add_cout, add_sum};
                        REG: resp_data <= (fu_write) ? 65'b0 : {49'b0, reg_rdata};

                    endcase
                end
            end
            RESPOND: begin
                
                state <= IDLE;

            end

        endcase
    end
end

endmodule
