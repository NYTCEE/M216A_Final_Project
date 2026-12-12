// The standalone interface accepts functional units whose result is valid
// only on the done edge. The integrated top selects the specialized core.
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
    output wire [64:0]  resp_data,
    output wire [1:0]   resp_unit
);
    dispatcher_core u_core (
        .clk(clk), .reset_n(reset_n), .fifo_empty(fifo_empty),
        .fifo_head(fifo_head), .fifo_pop(fifo_pop),
        .wake_req(wake_req), .sleep_req(sleep_req), .fu_start(fu_start),
        .fu_active(fu_active), .fu_done(fu_done),
        .fu_opcode(fu_opcode), .fu_a(fu_a), .fu_b(fu_b), .fu_addr(fu_addr),
        .fu_cin(fu_cin), .fu_write(fu_write), .alu_result(alu_result),
        .add_sum(add_sum), .add_cout(add_cout), .reg_rdata(reg_rdata),
        .resp_valid(resp_valid), .resp_data(resp_data), .resp_unit(resp_unit),
        .small_a(), .small_b()
    );
endmodule

module dispatcher_core #(
    parameter SPECIALIZE_FUS = 0
) (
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
    output wire [64:0]  resp_data,
    output wire [1:0]   resp_unit,

    // In specialized mode, fu_a/fu_b/fu_cin serve the ADD only.
    output wire [15:0]  small_a,
    output wire [7:0]   small_b
);
    localparam [1:0] IDLE    = 2'b00,
                     WAKE    = 2'b01,
                     EXECUTE = 2'b10,
                     RESPOND = 2'b11;

    reg [1:0] state;
    reg [2:0] unit_mask;

    wire [2:0] head_unit;
    wire capture_result;
    wire [2:0] result_unit;
    wire [15:0] narrow_result;
    wire [64:0] selected_result;

    // FIFO unit encoding: ALU 00, ADD 01, REG 10. The reserved 11 selects no unit.
    assign head_unit = 3'b001 << fifo_head[138:137];
    assign fifo_pop = reset_n && (state == IDLE) && !fifo_empty;
    assign wake_req = head_unit & {3{fifo_pop}};
    assign fu_start = unit_mask & fu_active & {3{reset_n && (state == WAKE)}};
    assign capture_result = reset_n && (state == EXECUTE) && |(unit_mask & fu_done);
    assign resp_valid = reset_n && (state == RESPOND);
    assign sleep_req = unit_mask & {3{resp_valid}};
    assign resp_unit = {unit_mask[2], unit_mask[1]};

    // Integrated FUs hold results through RESPOND, so reuse their result flops.
    // A standalone FU need only guarantee its result on the done edge.
    assign result_unit = SPECIALIZE_FUS ? sleep_req : unit_mask;
    assign narrow_result = (alu_result & {16{result_unit[0]}})
                         | (reg_rdata & {16{result_unit[2] && !fu_write}});
    assign selected_result = ({add_cout, add_sum} & {65{result_unit[1]}})
                           | {49'b0, narrow_result};

    // Only protocol state needs a reset. Every accepted request overwrites
    // its unit selector and relevant payload before start can be issued.
    always @(posedge clk)
        if (fifo_pop)
            unit_mask <= head_unit;

    generate
        if (SPECIALIZE_FUS) begin : integrated_fus
            reg [63:0] operand_a, operand_b;
            reg [2:0] opcode;
            reg [3:0] addr;
            reg write, cin;
            wire reg_write = head_unit[2] && fifo_head[0];

            assign small_a = operand_a[15:0];
            assign small_b = operand_b[7:0];
            // Hold ADD-only upper bits across ALU/REG work and mask the
            // shared low slices before they feed the ADD carry network.
            assign fu_a = {operand_a[63:16], operand_a[15:0] & {16{unit_mask[1]}}};
            assign fu_b = {operand_b[63:8], operand_b[7:0] & {8{unit_mask[1]}}};
            assign {fu_opcode, fu_addr, fu_write, fu_cin} = {opcode, addr, write, cin};
            assign resp_data = selected_result;

            always @(posedge clk) begin
                if (fifo_pop && head_unit[1]) begin
                    operand_a[63:16] <= fifo_head[133:86];
                    operand_b[63:8]  <= fifo_head[69:14];
                    cin <= fifo_head[1];
                end
                if (fifo_pop && (head_unit[1] || reg_write))
                    operand_a[15:8] <= fifo_head[85:78];
                if (fifo_pop && (head_unit[1] || head_unit[0] || reg_write))
                    operand_a[7:0] <= fifo_head[77:70];
                if (fifo_pop && (head_unit[1] || head_unit[0]))
                    operand_b[7:0] <= fifo_head[13:6];
                if (fifo_pop && head_unit[0])
                    opcode <= fifo_head[136:134];
                if (fifo_pop && head_unit[2]) begin
                    addr <= fifo_head[5:2];
                    write <= fifo_head[0];
                end
            end
        end else begin : general_fus
            reg [71:0] request_fields;
            reg [64:0] operand_or_result;

            assign {fu_opcode, fu_b, fu_addr, fu_write} = request_fields;
            assign {fu_cin, fu_a} = operand_or_result;
            assign {small_a, small_b} = {fu_a[15:0], fu_b[7:0]};
            assign resp_data = operand_or_result;

            // The A / carry-in bank holds the request up through done and
            // holds the captured result for the following response cycle.
            always @(posedge clk) begin
                if (fifo_pop)
                    request_fields <= {fifo_head[136:134], fifo_head[69:2], fifo_head[0]};
                if (fifo_pop || capture_result)
                    operand_or_result <= fifo_pop ? {fifo_head[1], fifo_head[133:70]}
                                                  : selected_result;
            end
        end
    endgenerate

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            state <= IDLE;
        else begin
            case (state)
                IDLE:    if (fifo_pop)        state <= WAKE;
                WAKE:    if (|fu_start)       state <= EXECUTE;
                EXECUTE: if (capture_result) state <= RESPOND;
                RESPOND:                     state <= IDLE;
            endcase
        end
    end
endmodule
