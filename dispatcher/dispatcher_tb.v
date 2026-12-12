`timescale 1ps/1ps
// Run: sim/run_sim.sh (Xcelium). Alternatively, from the project root with Icarus installed:
// iverilog -g2005 -s dispatcher_tb -o dispatcher_sim fifo/fifo.v dispatcher/dispatcher.v power_controller/power_controller.v dispatcher/dispatcher_tb.v
// vvp dispatcher_sim
//
// This bench checks dispatcher behavior through its public ports. The FU
// models provide identifiable results and varied completion latency.
module dispatcher_tb;
    localparam DIRECTED = 6;
    localparam RANDOM_REQUESTS = 300;
    localparam TOTAL = DIRECTED + RANDOM_REQUESTS;
    reg clk, reset_n, req_valid;
    reg [138:0] req_data;
    wire req_ready, fifo_pop, full, empty;
    wire [138:0] head;
    wire [2:0] wake_req, sleep_req, fu_active, fu_waking, fu_start, fu_opcode;
    reg [2:0] pending_done, real_done;
    reg [2:0] stray_active;
    reg [2:0] stray_done;
    wire [2:0] fu_done = real_done | stray_done;
    integer cycles_to_done;
    wire [63:0] fu_a, fu_b;
    wire [3:0] fu_addr;
    wire fu_cin, fu_write, resp_valid;
    reg [15:0] alu_result, reg_rdata;
    reg [63:0] add_sum;
    reg add_cout;
    wire [64:0] resp_data;
    wire [1:0] resp_unit;

    reg [138:0] expected_request [0:TOTAL-1];
    reg [64:0] expected_result [0:TOTAL-1];
    reg [2:0] expected_mask;
    integer accepted, popped, started, done_seen, responded, cycles, wake_at;
    integer full_turnovers, stalled_cycles, same_unit_wakes, stray_done_cycles;
    integer max_outstanding;
    reg [7:0] alu_opcodes;
    reg [3:0] latency_coverage;
    reg [1:0] previous_unit;
    reg response_due;
    reg waiting_for_ready;
    reg [138:0] stalled_request;

    assign req_ready = reset_n && (!full || fifo_pop);
    fifo requests (.clk(clk), .reset_n(reset_n), .push(req_valid && req_ready),
                   .pop(fifo_pop), .data_in(req_data), .data_out(head),
                   .full(full), .empty(empty));
    dispatcher dut (.clk(clk), .reset_n(reset_n), .fifo_empty(empty), .fifo_head(head),
                    .fifo_pop(fifo_pop), .wake_req(wake_req), .sleep_req(sleep_req),
                    .fu_active(fu_active | stray_active), .fu_done(fu_done), .fu_start(fu_start),
                    .fu_opcode(fu_opcode), .fu_a(fu_a), .fu_b(fu_b), .fu_addr(fu_addr),
                    .fu_cin(fu_cin), .fu_write(fu_write), .alu_result(alu_result),
                    .add_sum(add_sum), .add_cout(add_cout), .reg_rdata(reg_rdata),
                    .resp_valid(resp_valid), .resp_data(resp_data), .resp_unit(resp_unit));
    power_controller power (.clk(clk), .reset_n(reset_n), .wake_req(wake_req),
                            .sleep_req(sleep_req), .fu_active(fu_active), .fu_waking(fu_waking));

    initial clk = 0;
    always #300 clk = ~clk;

    // Mock FUs capture inputs at start and produce done and result later.
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            pending_done <= 0;
            real_done <= 0;
            stray_active <= 0;
            stray_done <= 0;
            cycles_to_done <= 0;
            alu_result <= 0;
            add_sum <= 0;
            add_cout <= 0;
            reg_rdata <= 0;
        end else begin
            real_done <= 0;
            stray_done <= 0;
            // Give the dispatcher unrelated acknowledgements while it waits.
            stray_active <= (|wake_req) ? (wake_req == 3'b001 ? 3'b010 : 3'b001)
                            : ((|fu_start) ? 3'b000 : stray_active);
            if (|fu_start) begin
                pending_done <= fu_start;
                cycles_to_done <= 1 + {30'b0, fu_b[1:0]};
                stray_done <= (fu_start == 3'b001) ? 3'b010 : 3'b001;
            end else if (cycles_to_done > 0) begin
                cycles_to_done <= cycles_to_done - 1;
                if (cycles_to_done == 1)
                    real_done <= pending_done;
            end
            if (fu_start[0])
                alu_result <= {1'b1, fu_a[14:0]} ^ fu_b[15:0] ^ {13'b0, fu_opcode};
            if (fu_start[1])
                {add_cout, add_sum} <= {1'b0, fu_a} + {1'b0, fu_b} + {64'b0, fu_cin};
            if (fu_start[2])
                reg_rdata <= 16'h8000 | {12'b0, fu_addr};
        end
    end

    always @(posedge clk) begin
        if (!reset_n) begin
            accepted = 0;
            popped = 0;
            started = 0;
            done_seen = 0;
            responded = 0;
            cycles = 0;
            wake_at = 0;
            full_turnovers = 0;
            stalled_cycles = 0;
            same_unit_wakes = 0;
            stray_done_cycles = 0;
            max_outstanding = 0;
            alu_opcodes = 0;
            latency_coverage = 0;
            previous_unit = 2'b11;
            response_due = 0;
            waiting_for_ready = 0;
            stalled_request = 0;
        end else begin
            cycles = cycles + 1;
            if (req_ready !== (!full || fifo_pop))
                $fatal(1, "Request ready disagrees with FIFO capacity");
            if (waiting_for_ready && (req_valid !== 1'b1 || req_data !== stalled_request))
                $fatal(1, "Test driver changed a request under backpressure");
            waiting_for_ready = req_valid && !req_ready;
            if (waiting_for_ready) begin
                stalled_request = req_data;
                stalled_cycles = stalled_cycles + 1;
            end
            if (fifo_pop) begin
                if (empty || popped >= accepted || popped != responded ||
                    head !== expected_request[popped])
                    $fatal(1, "FIFO pop empty, out of order, or overlapping another request");
                expected_mask = 3'b001 << expected_request[popped][138:137];
                if (wake_req !== expected_mask || fu_active !== 3'b0 || fu_waking !== 3'b0)
                    $fatal(1, "Expected one wake command for sleeping unit on pop edge");
                if (previous_unit == expected_request[popped][138:137])
                    same_unit_wakes = same_unit_wakes + 1;
                previous_unit = expected_request[popped][138:137];
                wake_at = cycles;
                popped = popped + 1;
                if (full && req_ready && req_valid)
                    full_turnovers = full_turnovers + 1;
            end else if (wake_req !== 3'b0) begin
                $fatal(1, "Wake command repeated after dequeue");
            end
            if (req_valid && req_ready) begin
                if (accepted >= TOTAL || req_data !== expected_request[accepted])
                    $fatal(1, "Unexpected accepted request at index %0d", accepted);
                accepted = accepted + 1;
            end
            if (accepted - responded > max_outstanding)
                max_outstanding = accepted - responded;
            if (accepted - responded > 4)
                $fatal(1, "More than four requests outstanding");

            if (popped > started && cycles > wake_at && cycles <= wake_at + 10) begin
                if (fu_waking !== expected_mask || fu_start !== 3'b0)
                    $fatal(1, "Expected ten cycles in WAKING without an early start");
            end
            if (fu_start !== 3'b0) begin
                if (popped != started + 1 || cycles != wake_at + 11 ||
                    fu_start !== expected_mask || fu_active !== expected_mask ||
                    {resp_unit, fu_opcode, fu_a, fu_b, fu_addr, fu_cin, fu_write}
                        !== expected_request[started])
                    $fatal(1, "Wrong FU, operands, or start timing");
                if (fu_start[0])
                    alu_opcodes[fu_opcode] = 1;
                latency_coverage[fu_b[1:0]] = 1;
                started = started + 1;
            end
            if (resp_valid !== response_due)
                $fatal(1, "Cycle %0d: expected response valid %b, got %b", cycles,
                       response_due, resp_valid);
            if (|stray_done) stray_done_cycles = stray_done_cycles + 1;
            if (|real_done) done_seen = done_seen + 1;
            response_due = |real_done;
            if (resp_valid) begin
                if (responded >= done_seen || responded >= started ||
                    resp_unit !== expected_request[responded][138:137] ||
                    resp_data !== expected_result[responded] ||
                    sleep_req !== expected_mask)
                    $fatal(1, "Incorrect, premature, or duplicate response");
                responded = responded + 1;
            end else if (sleep_req !== 3'b0) begin
                $fatal(1, "Sleep command outside response");
            end
        end
    end

    task offer;
        input [138:0] request;
        begin
            @(negedge clk);
            req_data = request;
            req_valid = 1;
            @(posedge clk);
            while (!req_ready) @(posedge clk);
            #1;
            req_valid = 0;
        end
    endtask

    task pulse_reset;
        begin
            @(negedge clk);
            #10;
            reset_n = 0;
            #1;
            if (req_ready || resp_valid || fifo_pop || wake_req || sleep_req || fu_start ||
                !empty || fu_active || fu_waking)
                $fatal(1, "Asynchronous reset did not clear control signals");
            @(negedge clk);
            reset_n = 1;
        end
    endtask

    integer i, seed, unit_rotation;
    reg [1:0] random_unit;
    reg [2:0] random_opcode;
    reg [63:0] random_a, random_b;
    reg [3:0] random_addr;
    reg random_cin, random_write;
    initial begin
        req_valid = 0;
        req_data = 0;
        reset_n = 0;
        expected_request[0] = {2'd0, 3'd1, 64'd11, 64'd21, 4'd1, 1'b0, 1'b0};
        expected_request[1] = {2'd0, 3'd7, 64'd12, 64'd22, 4'd2, 1'b0, 1'b0};
        expected_request[2] = {2'd1, 3'd0, 64'hffffffffffffffff, 64'd0, 4'd3, 1'b1, 1'b0};
        expected_request[3] = {2'd2, 3'd0, 64'd14, 64'd24, 4'd4, 1'b0, 1'b1};
        expected_request[4] = {2'd2, 3'd0, 64'd15, 64'd25, 4'd5, 1'b0, 1'b0};
        expected_request[5] = {2'd1, 3'd0, 64'd16, 64'd26, 4'd6, 1'b0, 1'b0};
        expected_result[0] = 65'h801f;
        expected_result[1] = 65'h801d;
        expected_result[2] = {1'b1, 64'd0};
        expected_result[3] = 0;
        expected_result[4] = 65'h8005;
        expected_result[5] = 65'd42;

        seed = 2162026;
        for (i = DIRECTED; i < TOTAL; i = i + 1) begin
            // Each group has one request per unit, with randomized unit order.
            if ((i - DIRECTED) % 3 == 0)
                unit_rotation = ($random(seed) & 32'h7fffffff) % 3;
            random_unit = ((i - DIRECTED) % 3 + unit_rotation) % 3;
            random_opcode = (i - DIRECTED) / 3;
            random_a = {$random(seed), $random(seed)};
            random_b = {$random(seed), $random(seed)};
            random_addr = $random(seed);
            random_cin = $random(seed);
            random_write = $random(seed);
            expected_request[i] = {random_unit, random_opcode, random_a, random_b,
                                   random_addr, random_cin, random_write};
            case (random_unit)
                2'd0: expected_result[i] = 65'h8000 ^
                    {50'b0, random_a[14:0]} ^ {49'b0, random_b[15:0]} ^
                    {62'b0, random_opcode};
                2'd1: expected_result[i] = {1'b0, random_a} + {1'b0, random_b} +
                    {64'b0, random_cin};
                2'd2: expected_result[i] = random_write ? 65'd0 :
                    (65'h8000 | {61'b0, random_addr});
            endcase
        end
        @(negedge clk);
        reset_n = 1;
        $display("Directed bursts and %0d requests with randomized fields (seed 2162026)",
                 RANDOM_REQUESTS);
        for (i = 0; i < TOTAL; i = i + 1) begin
            if (i >= DIRECTED && (i % 17) == 0)
                repeat (80) @(negedge clk);
            offer(expected_request[i]);
        end
        wait (responded == TOTAL);
        repeat (16) @(negedge clk);
        if (accepted != TOTAL || popped != TOTAL || started != TOTAL ||
            done_seen != TOTAL || responded != TOTAL || !empty || fu_active != 0 ||
            full_turnovers == 0 || stalled_cycles == 0 || same_unit_wakes < 2 ||
            stray_done_cycles != TOTAL || max_outstanding != 4 || alu_opcodes != 8'hff ||
            latency_coverage != 4'hf)
            $fatal(1, "Missing accounting or coverage");
        $display("Responses=%0d, full turnovers=%0d, stalled cycles=%0d, same-unit wakes=%0d",
                 responded, full_turnovers, stalled_cycles, same_unit_wakes);

        $display("Reset during wake-up with a request still queued");
        pulse_reset;
        offer(expected_request[0]);
        offer(expected_request[1]);
        if (!fu_waking || empty) $fatal(1, "Reset setup did not have an in-flight and queued request");
        pulse_reset;
        repeat (16) @(negedge clk);
        if (responded != 0 || !empty) $fatal(1, "A reset-canceled wake produced a response");

        $display("Reset during execution with a request still queued");
        offer(expected_request[0]);
        offer(expected_request[1]);
        wait (started == 1);
        #1;
        if (empty || resp_valid) $fatal(1, "Reset setup did not reach execution");
        pulse_reset;
        repeat (16) @(negedge clk);
        if (responded != 0 || !empty) $fatal(1, "A reset-canceled execution produced a response");
        $display("Reset while response is asserted, before the receiver samples it");
        offer(expected_request[0]);
        wait (resp_valid === 1'b1);
        pulse_reset;
        repeat (16) @(negedge clk);
        if (responded != 0 || !empty) $fatal(1, "A response survived reset");
        offer(expected_request[0]);
        wait (responded == 1);
        repeat (2) @(negedge clk);
        if (!empty || fu_active || resp_valid) $fatal(1, "Did not return to idle after recovery");
        $display("PASS: dispatcher baseline with FIFO and power controller");
        $finish;
    end

    initial begin
        #(600 * (TOTAL * 24 + 2000));
        $fatal(1, "Dispatcher test timed out");
    end
endmodule
