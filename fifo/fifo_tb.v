`timescale 1ps/1ps

module fifo_tb;
    localparam WIDTH = 139;
    localparam DEPTH = 3;
    localparam RANDOM_CYCLES = 2000;
    localparam [WIDTH-1:0] A = {1'b1, 138'd11};
    localparam [WIDTH-1:0] B = 139'd22;
    localparam [WIDTH-1:0] C = {69'h1fffffffffffffffff, 70'd33};
    localparam [WIDTH-1:0] D = {WIDTH{1'b1}};
    localparam [WIDTH-1:0] E = 139'd55;

    reg clk, reset_n;
    reg req_valid, want_pop;
    reg raw_mode;
    reg [WIDTH-1:0] data_in;
    wire [WIDTH-1:0] data_out;
    wire full, empty, push, pop, req_ready;

    // Model the Project_Top handshake. Raw mode exercises the FIFO's own guards.
    assign pop = raw_mode ? want_pop : (reset_n && want_pop && !empty);
    assign req_ready = reset_n && (!full || pop);
    assign push = raw_mode ? req_valid : (req_valid && req_ready);

    fifo #(.WIDTH(WIDTH), .FIFO_DEPTH(DEPTH)) dut (
        .clk(clk), .reset_n(reset_n), .push(push), .pop(pop),
        .data_in(data_in), .data_out(data_out), .full(full), .empty(empty)
    );

    // The reference shifts entries. It has no circular pointers to mirror the DUT.
    reg [WIDTH-1:0] queue [0:DEPTH-1];
    integer occupancy, accepted, removed, canceled;
    integer cycles, blocked, full_replacements, partial_exchanges;
    integer empty_requests, raw_full_pushes, raw_empty_pops, raw_empty_exchanges;
    reg last_push;
    integer seed, i;
    reg pending, consume;
    reg [WIDTH-1:0] payload;

    initial clk = 1'b0;
    always #300 clk = ~clk;

    task check_status;
        input [8*64-1:0] phase;
        reg expected_pop, expected_ready;
        begin
            if (empty !== (occupancy == 0) || full !== (occupancy == DEPTH))
                $fatal(1, "%0s cycle %0d: occupancy=%0d, empty=%b full=%b",
                       phase, cycles, occupancy, empty, full);
            if (occupancy > 0 && data_out !== queue[0])
                $fatal(1, "%0s cycle %0d: expected head %h, got %h",
                       phase, cycles, queue[0], data_out);
            if (!raw_mode) begin
                expected_pop = reset_n && want_pop && (occupancy != 0);
                expected_ready = reset_n && ((occupancy < DEPTH) || expected_pop);
                if (pop !== expected_pop || req_ready !== expected_ready ||
                    push !== (req_valid && expected_ready))
                    $fatal(1, "%0s cycle %0d: unexpected pop/ready/push", phase, cycles);
            end
        end
    endtask

    task step;
        input valid, read_request;
        input [WIDTH-1:0] value;
        reg take_push, take_pop;
        integer slot;
        begin
            @(negedge clk);
            req_valid = valid;
            want_pop = read_request;
            data_in = value;
            cycles = cycles + 1;
            #1;
            check_status("before edge");

            take_pop = reset_n && read_request && (occupancy != 0);
            take_push = reset_n && valid && ((occupancy < DEPTH) || take_pop);
            last_push = take_push;
            if (valid && !take_push && !raw_mode) blocked = blocked + 1;
            if (take_push && take_pop && occupancy == DEPTH)
                full_replacements = full_replacements + 1;
            if (take_push && take_pop && occupancy < DEPTH)
                partial_exchanges = partial_exchanges + 1;
            if (read_request && occupancy == 0) empty_requests = empty_requests + 1;
            if (raw_mode && read_request && occupancy == 0)
                raw_empty_pops = raw_empty_pops + 1;
            if (raw_mode && valid && read_request && occupancy == 0)
                raw_empty_exchanges = raw_empty_exchanges + 1;
            if (raw_mode && valid && !read_request && occupancy == DEPTH)
                raw_full_pushes = raw_full_pushes + 1;

            @(posedge clk);
            if (take_pop) begin
                if (data_out !== queue[0])
                    $fatal(1, "cycle %0d: popped %h, expected %h", cycles, data_out, queue[0]);
                for (slot = 0; slot < occupancy - 1; slot = slot + 1)
                    queue[slot] = queue[slot+1];
                occupancy = occupancy - 1;
                removed = removed + 1;
            end
            if (take_push) begin
                queue[occupancy] = value;
                occupancy = occupancy + 1;
                accepted = accepted + 1;
            end
            #1;
            check_status("after edge");
        end
    endtask

    task reset_fifo;
        begin
            @(negedge clk);
            req_valid = 1;
            want_pop = 1;
            #10;
            reset_n = 0;
            canceled = canceled + occupancy;
            occupancy = 0;
            #1;
            check_status("reset before next clock edge");
            @(posedge clk);
            #1;
            check_status("reset held across clock edge");
            @(negedge clk);
            req_valid = 0;
            want_pop = 0;
            reset_n = 1;
            #1;
            check_status("reset released");
        end
    endtask

    initial begin
        reset_n = 1;
        raw_mode = 0;
        req_valid = 0;
        want_pop = 0;
        data_in = 0;
        occupancy = 0;
        accepted = 0;
        removed = 0;
        canceled = 0;
        cycles = 0;
        blocked = 0;
        full_replacements = 0;
        partial_exchanges = 0;
        empty_requests = 0;
        raw_full_pushes = 0;
        raw_empty_pops = 0;
        raw_empty_exchanges = 0;
        seed = 2162026;
        #1;
        reset_n = 0;
        #1;
        check_status("initial reset");
        @(negedge clk);
        reset_n = 1;

        $display("Directed FIFO and request handshake checks");
        step(0, 1, 0); // A read request on empty cannot pop.
        step(1, 1, A); // A enters storage before it can be dispatched.
        if (removed != 0 || occupancy != 1)
            $fatal(1, "Empty simultaneous request bypassed storage");
        step(1, 0, B);
        step(1, 0, C);
        step(1, 0, D); // Full, D waits with valid and data held stable.
        step(1, 0, D);
        step(1, 1, D); // Full turnover consumes A, accepts D and stays full.
        step(0, 1, 0);
        step(1, 1, E); // Partially full turnover consumes C, accepts E.
        step(0, 1, 0);
        step(0, 1, 0);
        step(0, 0, 0);

        $display("Direct FIFO overflow/underflow checks");
        raw_mode = 1;
        step(0, 1, 0);
        step(1, 1, D);
        step(1, 0, C);
        step(1, 0, B);
        step(1, 0, E); // Reject this push despite a high push input.
        step(1, 1, A);
        repeat (DEPTH) step(0, 1, 0);
        raw_mode = 0;

        $display("Asynchronous reset with pending entries");
        step(1, 0, A);
        step(1, 0, B);
        step(1, 0, C);
        reset_fifo;
        step(1, 0, E);
        step(0, 1, 0);

        $display("Random traffic with fixed seed 2162026");
        pending = 0;
        payload = 0;
        for (i = 0; i < RANDOM_CYCLES; i = i + 1) begin
            if (!pending) begin
                pending = (($random(seed) & 7) < 5);
                if (pending)
                    payload = {$random(seed), $random(seed), $random(seed), i, 11'h5ab};
            end
            consume = (($random(seed) & 7) < 4);
            step(pending, consume, payload);
            if (last_push)
                pending = 0;
        end
        if (pending) step(1, 1, payload);
        repeat (DEPTH) step(0, 1, 0);
        if (occupancy != 0 || accepted != removed + canceled)
            $fatal(1, "Accounting mismatch: accepted=%0d removed=%0d canceled=%0d",
                   accepted, removed, canceled);
        if (blocked == 0 || full_replacements == 0 || partial_exchanges == 0 ||
            empty_requests == 0 || raw_full_pushes == 0 || raw_empty_pops == 0 ||
            raw_empty_exchanges == 0 || canceled != DEPTH || removed < DEPTH * 2)
            $fatal(1, "Missing required coverage");
        $display("Accepted=%0d removed=%0d reset-canceled=%0d", accepted, removed, canceled);
        $display("Backpressured=%0d full replacements=%0d partial exchanges=%0d empty read attempts=%0d",
                 blocked, full_replacements, partial_exchanges, empty_requests);
        $display("PASS: baseline FIFO");
        $finish;
    end

    initial begin
        #(600 * (RANDOM_CYCLES + 100));
        $fatal(1, "FIFO testbench timeout");
    end
endmodule
