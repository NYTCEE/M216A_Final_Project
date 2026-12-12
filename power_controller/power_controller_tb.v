`timescale 1ns/100ps

module power_controller_tb();

// Inputs
reg         clk;
reg         reset_n;
reg [2:0]   wake_req;
reg [2:0]   sleep_req;

// Outputs
wire [2:0]  fu_active;
wire [2:0]  fu_waking;

// Testbench variables
integer outfile, pat_error;
integer test_count;
integer i, j;
reg [2:0] unit_mask;

// Instantiate Design Under Test (DUT)
power_controller dut (
    .clk       (clk),
    .reset_n   (reset_n),
    .wake_req  (wake_req),
    .sleep_req (sleep_req),
    .fu_active (fu_active),
    .fu_waking (fu_waking)
);

// Clock period = 600 ps
initial clk = 1'b0;
always #0.3 clk = ~clk;

// ============================================================
// Task: Test Power Controller Outputs/logic
// ============================================================
// Compares actual FU status against expected status.
// Bit 0 = ALU, bit 1 = Adder, bit 2 = Reg.
// ============================================================

task check_status;
    input [2:0] expected_active;
    input [2:0] expected_waking;

    begin
        test_count = test_count + 1;

        if ((fu_active !== expected_active) || (fu_waking !== expected_waking)) begin

            pat_error = pat_error + 1;

            if (pat_error <= 100) begin
                $fdisplay(outfile,
                    "ERROR: test=%0d time=%0t active=%b expected=%b waking=%b expected=%b",
                    test_count, $time,
                    fu_active, expected_active,
                    fu_waking, expected_waking);
            end

            $display("ERROR: Test %0d failed", test_count);
        end
    end
endtask

// ============================================================
// Task: Test one Power Controller clock cycle
// ============================================================
// Inputs applied at falling edge. DUT processes requests at rising edge.
// Outputs are checked after state registers update.
// ============================================================

task check_power;
    input [2:0] wake_in;
    input [2:0] sleep_in;
    input [2:0] expected_active;
    input [2:0] expected_waking;

    begin
        // Apply inputs before rising clock edge
        @(negedge clk);
        wake_req = wake_in;
        sleep_req = sleep_in;

        // Rising edge updates FSM states and counters
        @(posedge clk);

        // Wait for nonblocking assignments to settle
        #0.1;

        // Verify outputs
        check_status(expected_active, expected_waking);
    end
endtask

// ============================================================
// Task: Reset Power Controller
// ============================================================
// Assert asynchronous reset between rising edges.
// All FUs must return to SLEEP.
// ============================================================

task reset_controller;
    begin
        @(negedge clk);
        //reset wake/sleep commands and reset
        wake_req = 3'b000;
        sleep_req = 3'b000;
        reset_n = 1'b0;

        #0.1;

        // Verify all outputs clear without a rising edge
        check_status(3'b000, 3'b000);

        // Undo reset
        @(negedge clk);
        reset_n = 1'b1;
    end
endtask

// ============================================================
// Task: Wake one Functional Unit
// ============================================================
// Sends a one-cycle wake request.
// Verifys exactly 10 complete clock cycles of WAKING.
// The FU must become ACTIVE at the tenth cycle.
// ============================================================

task wake_fu;
    input [2:0] unit;
    integer cycle;

    begin
        // Wake request sampled at clock edge n
        check_power(unit, 3'b000, 3'b000, unit);

        // Edges n+1 through n+9: remain WAKING
        for (cycle = 1; cycle <= 9; cycle = cycle + 1) begin
            check_power(3'b000, 3'b000, 3'b000, unit);
        end

        // Edge n+10: transition to ACTIVE
        check_power(3'b000, 3'b000, unit, 3'b000);
    end
endtask

// ============================================================
// Task: Sleep one Functional Unit
// ============================================================
// Send a one-cycle sleep request.
// Verifys the FU returns to SLEEP and stays there.
// ============================================================

task sleep_fu;
    input [2:0] unit;

    begin
    //request selected unit to sleep, after clock edge, both status outputs
    //should be zero because the unit is in SLEEP
        check_power(3'b000, unit, 3'b000, 3'b000);
        check_power(3'b000, 3'b000, 3'b000, 3'b000);
    end
endtask

// ============================================================
// Main test sequences
// ============================================================

initial begin

    outfile = $fopen("power_controller_out.txt", "w");

    if (!outfile) begin
        $display("Cannot write output file!");
        $finish;
    end

    pat_error = 0;
    test_count = 0;

    reset_n = 1'b1;
    wake_req = 3'b000;
    sleep_req = 3'b000;

    // ========================================================
    // Test 1: Verify asynchronous reset
    // ========================================================

    $display("Testing asynchronous reset: ");

    reset_controller();

    check_power(3'b000, 3'b000, 3'b000, 3'b000);

    // ========================================================
    // Test 2: Wake and sleep of each Functional Unit
    // ========================================================

    $display("Testing ALU wake-up and sleep: ");

    wake_fu(3'b001);

    // Verify ALU remains ACTIVE without sleep request
    check_power(3'b000, 3'b000, 3'b001, 3'b000);
    sleep_fu(3'b001);

    $display("Testing Adder wake-up and sleep: ");

    wake_fu(3'b010);
    check_power(3'b000, 3'b000, 3'b010, 3'b000);
    sleep_fu(3'b010);

    $display("Testing Register File wake-up and sleep: ");

    wake_fu(3'b100);
    check_power(3'b000, 3'b000, 3'b100, 3'b000);
    sleep_fu(3'b100);

    // ========================================================
    // Test 3: Consecutive wake-ups of the same FU
    // ========================================================

    $display("Testing repeated wake-up sequences for the same FU: ");

    // ALU must complete a fresh 10-cycle wake-up each time
    wake_fu(3'b001);
    sleep_fu(3'b001);

    wake_fu(3'b001);
    sleep_fu(3'b001);

    // ========================================================
    // Test 4: Consecutive requests to different FUs
    // ========================================================

    $display("Testing consecutive different FUs: ");

    // Adder
    wake_fu(3'b010);
    sleep_fu(3'b010);
    
    // Register File
    wake_fu(3'b100);
    sleep_fu(3'b100);

    // ALU
    wake_fu(3'b001);
    sleep_fu(3'b001);

    // ========================================================
    // Test 5: Canceling wake-up using sleep request
    // ========================================================

    $display("Testing sleep cancellation during WAKING: ");

    // Repeat for ALU, Adder, and Register File
    for (i = 0; i < 3; i = i + 1) begin

        // i=0: 001-ALU, i=1: 010-Adder, i=2: 100-Reg File
        unit_mask = 3'b001 << i;

        reset_controller();

        // Start wake-up
        check_power(unit_mask, 3'b000, 3'b000, unit_mask);

        // Remain WAKING for four additional cycles
        for (j = 0; j < 4; j = j + 1) begin
            check_power(3'b000, 3'b000, 3'b000, unit_mask);
        end

        // Sleep request cancels the wake-up
        check_power(3'b000, unit_mask, 3'b000, 3'b000);

        // Verify it remains asleep
        check_power(3'b000, 3'b000, 3'b000, 3'b000);

        // New wake request must restart full countdown
        wake_fu(unit_mask);
        sleep_fu(unit_mask);

    end

    // ========================================================
    // Test 6: Reset while FU is WAKING
    // ========================================================

    $display("Testing asynchronous reset during WAKING: ");

    for (i = 0; i < 3; i = i + 1) begin

        unit_mask = 3'b001 << i;

        // Enter WAKING
        check_power(unit_mask, 3'b000, 3'b000, unit_mask);

        // Advance four cycles through wake-up
        repeat (4)
            check_power(3'b000, 3'b000, 3'b000, unit_mask);

        // Reset before wake-up completes
        reset_controller();

        // Must remain SLEEP after reset release
        check_power(3'b000, 3'b000, 3'b000, 3'b000);

        // Verify the FU can wake normally afterward
        wake_fu(unit_mask);
        sleep_fu(unit_mask);

    end

    // ========================================================
    // Test 7: Reset while FU is ACTIVE
    // ========================================================

    $display("Testing asynchronous reset during ACTIVE: ");

    for (i = 0; i < 3; i = i + 1) begin

        unit_mask = 3'b001 << i;

        // Complete wake-up
        wake_fu(unit_mask);

        // Verify ACTIVE holds
        check_power(3'b000, 3'b000, unit_mask, 3'b000);

        // Reset ACTIVE FU asynchronously
        reset_controller();

        // No FU should remain ACTIVE
        check_power(3'b000, 3'b000, 3'b000, 3'b000);

    end

    // ========================================================
    // Test 8: Simultaneous wake and sleep for same FU. Sleep takes priority
    // ========================================================

    $display("Testing sleep priority over wake: ");

    for (i = 0; i < 3; i = i + 1) begin

        unit_mask = 3'b001 << i;

        // Both requests asserted while FU is SLEEP, Sleep must take priority
        check_power(unit_mask, unit_mask, 3'b000, 3'b000);

        // Confirm no delayed wake-up occurs
        check_power(3'b000, 3'b000, 3'b000, 3'b000);

    end

    // ========================================================
    // Final report
    // ========================================================

    $display("\n======================================");
    $display("    POWER CONTROLLER TEST RESULTS");
    $display("======================================");
    $display("Total checks : %0d", test_count);
    $display("Errors       : %0d", pat_error);

    if (pat_error == 0)
        $display("PASS: All Power Controller tests passed!");
    else
        $display("FAIL: Check power_controller_out.txt for details.");

    $display("======================================\n");

    $fclose(outfile);

    #1 $finish;

end

// ============================================================
// Simulation timeout
// ============================================================
// Prevent simulation from running indefinitely.
// ============================================================

initial begin
    #10000;
    $display("FAIL: Simulation timeout!");
    $finish;
end

endmodule
