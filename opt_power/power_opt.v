
////////////////////////////////////////////////////////////////
//
// Module: power_controller.v
//
// Description:
//      Optimized Power Controller for Final Project
//      Uses one shared FSM and wake-up counter since only
//      one functional unit can be in service at a time.
//
////////////////////////////////////////////////////////////////

module power_controller (clk, reset_n, wake_req, sleep_req, fu_active, fu_waking);

////////////////////////////////////////////////////////////////
// Inputs & Outputs

input clk, reset_n;
input [2:0] wake_req, sleep_req;

output [2:0] fu_active, fu_waking;

////////////////////////////////////////////////////////////////
// State registers and counters

parameter SLEEP = 2'b00, WAKING = 2'b01, ACTIVE = 2'b10;
parameter WAKE_CYCLES = 10;

// One FSM tracks the currently selected functional unit
reg [1:0] state;

// Identifies which FU is currently being controlled
// 00 = ALU, 01 = Adder, 10 = Register File
reg [1:0] selected_unit;

// One shared 4-bit wake-up counter
reg [3:0] wake_count;

// Decode the selected FU into a 3-bit one-hot signal
wire [2:0] selected_mask;

assign selected_mask = 3'b001 << selected_unit;

////////////////////////////////////////////////////////////////
// Memory Element: Power Controller

always @(posedge clk or negedge reset_n) begin

    if (reset_n == 1'b0) begin
        state <= SLEEP;
        selected_unit <= 2'b00;
        wake_count <= 4'd0;
    end

    else begin
        case (state)

            SLEEP: begin
                // Reset counter while no FU is in service
                wake_count <= 4'd0;

                // Accept a wake request only while asleep.
                // Sleep has priority if both commands are sent
                // to the same FU.

                if (wake_req[0] && !sleep_req[0]) begin
                    selected_unit <= 2'b00;
                    state <= WAKING;
                end

                else if (wake_req[1] && !sleep_req[1]) begin
                    selected_unit <= 2'b01;
                    state <= WAKING;
                end

                else if (wake_req[2] && !sleep_req[2]) begin
                    selected_unit <= 2'b10;
                    state <= WAKING;
                end
            end

            WAKING: begin
                // A sleep request for the selected FU
                // cancels the unfinished wake-up.
                if ((sleep_req & selected_mask) != 3'b000) begin
                    state <= SLEEP;
                    wake_count <= 4'd0;
                end

                // After exactly 10 complete cycles,
                // the selected FU becomes ACTIVE.
                else if (wake_count == WAKE_CYCLES - 1) begin
                    state <= ACTIVE;
                    wake_count <= 4'd0;
                end

                // Continue wake-up countdown.
                else begin
                    wake_count <= wake_count + 1'b1;
                end
            end

            ACTIVE: begin
                // Remain ACTIVE until the selected FU
                // receives a sleep request.
                if ((sleep_req & selected_mask) != 3'b000) begin
                    state <= SLEEP;
                    wake_count <= 4'd0;
                end
            end

            default: begin
                state <= SLEEP;
                selected_unit <= 2'b00;
                wake_count <= 4'd0;
            end

        endcase
    end
end

////////////////////////////////////////////////////////////////
// Output Logic
// Assert only the selected FU's status bit.

assign fu_waking = (state == WAKING) ? selected_mask : 3'b000;
assign fu_active = (state == ACTIVE) ? selected_mask : 3'b000;

endmodule
