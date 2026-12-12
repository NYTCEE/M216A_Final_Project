module fifo #(
    parameter WIDTH = 139,
    parameter FIFO_DEPTH = 3
) (
    input  wire             clk, reset_n, push, pop,
    input  wire [WIDTH-1:0] data_in,
    output wire [WIDTH-1:0] data_out,
    output wire             full, empty
);

    localparam [FIFO_DEPTH-1:0] FIRST_BANK = 1;

    // Complement bit 0 in storage so reset selects bank 0 with async-clear flops.
    reg [FIFO_DEPTH-1:0] read_bank_state, write_bank_state;
    wire [FIFO_DEPTH-1:0] read_bank = read_bank_state ^ FIRST_BANK;
    wire [FIFO_DEPTH-1:0] write_bank = write_bank_state ^ FIRST_BANK;
    // occupied[i] is set when there are at least i+1 queued requests.
    reg [FIFO_DEPTH-1:0] occupied;
    wire take_push, take_pop;

    // Each bank has its own shared enable, covering all WIDTH payload bits.
    reg [WIDTH-1:0] storage [0:FIFO_DEPTH-1];
    wire [WIDTH-1:0] selected_data [0:FIFO_DEPTH-1];
    reg [WIDTH-1:0] head;

    assign empty = !occupied[0];
    assign full = occupied[FIFO_DEPTH-1];
    assign take_pop = pop && !empty;
    // Full implies nonempty, so a simultaneous pop makes room immediately.
    assign take_push = reset_n && push && (!full || pop);
    assign data_out = head;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            read_bank_state <= {FIFO_DEPTH{1'b0}};
            write_bank_state <= {FIFO_DEPTH{1'b0}};
            occupied <= {FIFO_DEPTH{1'b0}};
        end else begin
            if (take_pop)
                read_bank_state <= ((read_bank << 1) | (read_bank >> (FIFO_DEPTH - 1))) ^ FIRST_BANK;
            if (take_push)
                write_bank_state <= ((write_bank << 1) | (write_bank >> (FIFO_DEPTH - 1))) ^ FIRST_BANK;

            case ({take_push, take_pop})
                2'b10: occupied <= (occupied << 1) | FIRST_BANK;
                2'b01: occupied <= occupied >> 1;
                default: ; // Occupancy stays constant on a simultaneous exchange.
            endcase
        end
    end

    genvar bank;
    generate
        for (bank = 0; bank < FIFO_DEPTH; bank = bank + 1) begin : banks
            wire write_enable = take_push && write_bank[bank];
            // Reset clears occupancy. Stale payload bits are invisible when empty.
            always @(posedge clk)
                if (write_enable)
                    storage[bank] <= data_in;

            assign selected_data[bank] = storage[bank] & {WIDTH{read_bank[bank]}};
        end
    endgenerate

    integer index;
    always @* begin
        head = {WIDTH{1'b0}};
        for (index = 0; index < FIFO_DEPTH; index = index + 1)
            head = head | selected_data[index];
    end

endmodule
