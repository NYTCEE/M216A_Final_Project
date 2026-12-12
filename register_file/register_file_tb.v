`timescale 1ns / 1ps

module register_file_tb;
  parameter integer WIDTH = 16;
  parameter integer ARR_SIZE = 16;
  parameter integer ADDW = $clog2(ARR_SIZE);

  reg clk = 0;
  reg rst_n;
  reg write;
  reg start;
  reg [WIDTH-1:0] wdata;
  reg [ADDW-1:0] addr;
  wire [WIDTH-1:0] rdata;
  wire done;
  register_file #(
      .WIDTH(WIDTH),
      .ARR_SIZE(ARR_SIZE)
  ) dut (
      .clk  (clk),
      .write(write),
      .wdata(wdata),
      .rst_n(rst_n),
      .rdata(rdata),
      .start(start),
      .done (done),
      .addr (addr)
  );

  always #5 clk = ~clk;

  reg [15:0] expected_regs[0:15];
  reg expected_done;
  reg check_rdata;
  reg [15:0] expected_rdata;
  reg pass;

  integer fd;
  integer errors;
  integer seed;
  integer i;
  integer j;
  integer cycle;

  always @(posedge clk) begin
    cycle = cycle + 1;
    pass  = 1;
    if (rst_n == 0) begin
      if (done !== 0) pass = 0;
    end else begin
      if (done !== expected_done) pass = 0;
      if (check_rdata == 1 && rdata !== expected_rdata) pass = 0;
    end
    if (pass == 0) errors = errors + 1;
    if (fd != 0) begin
      $fdisplay(fd, "cycle %0d: rst_n=%b start=%b write=%b addr=%0d wdata=%h ", cycle, rst_n,
                start, write, addr, wdata);
      if (rst_n == 1 && check_rdata == 1)
        $fdisplay(fd, "\texpected \tdone=%b rdata=%h ", expected_done, expected_rdata);
      else if (rst_n == 1) $fdisplay(fd, "\texpected \tdone=%b rdata=- ", expected_done);
      else $fdisplay(fd, "\texpected \tdone=0 rdata=- ");
      if (pass == 1) $fdisplay(fd, "\t\tgot \tdone=%b rdata=%h | PASS", done, rdata);
      else $fdisplay(fd, "\t\tgot \tdone=%b rdata=%h | FAIL", done, rdata);
    end
    if (rst_n == 1) begin
      expected_done = start;
      check_rdata   = 0;
      if (start == 1 && write == 1) begin
        expected_regs[addr] = wdata;
      end
      if (start == 1 && write == 0) begin
        expected_rdata = expected_regs[addr];
        check_rdata = 1;
      end
    end
  end

  always @(negedge rst_n) begin
    for (j = 0; j < 16; j = j + 1) begin
      expected_regs[j] = 0;
    end
    expected_done = 0;
    check_rdata   = 0;
    #1
    if (done !== 0) begin
      errors = errors + 1;
      $fdisplay(fd, "reset at %0d ns: expected done=0 | got done=%b | FAIL", $time, done);
    end else begin
      $fdisplay(fd, "reset at %0d ns: expected done=0 | got done %b | PASS", $time, done);
    end
  end

  task write_reg;
    input [3:0] a;
    input [15:0] d;
    begin
      @(negedge clk);
      start = 1;
      write = 1;
      addr  = a;
      wdata = d;
    end
  endtask

  task read_reg;
    input [3:0] a;
    begin
      @(negedge clk);
      start = 1;
      write = 0;
      addr  = a;
      wdata = 0;
    end
  endtask

  task read_all;
    integer r;
    begin
      for (r = 0; r < 16; r = r + 1) begin
        read_reg(r);
      end
    end
  endtask

  task idle_cycle;
    input [3:0] a;
    input [15:0] d;
    begin
      @(negedge clk);
      start = 0;
      write = 1;
      addr  = a;
      wdata = d;
    end
  endtask

  task random_request;
    begin
      @(negedge clk);
      start = $random(seed);
      write = $random(seed);
      addr  = $random(seed);
      wdata = $random(seed);
    end
  endtask

  initial begin
    fd = $fopen("register_file_dump.txt", "w");
    errors = 0;
    cycle = 0;
    seed = 216;
    start = 0;
    write = 0;
    addr = 0;
    wdata = 0;

    rst_n = 1;
    #1 rst_n = 0;
    repeat (2) @(negedge clk);
    rst_n = 1;

    read_all;
    for (i = 0; i < 16; i = i + 1) begin
      write_reg(i, 16'hFFFF - i);
    end
    read_all;

    for (i = 0; i < 16; i = i + 1) begin
      write_reg(i, i * 16'h1111);
    end
    for (i = 0; i < 16; i = i + 1) begin
      read_reg(i);
      read_reg(i);
    end

    for (i = 0; i < 20; i = i + 1) begin
      idle_cycle(i, 16'hDEAD);
    end
    read_all;

    write_reg(5, 16'h1234);
    @(posedge clk);
    #2 rst_n = 0;
    @(negedge clk);
    start = 0;
    rst_n = 1;
    read_all;
    for (i = 0; i < 2000; i = i + 1) begin
      random_request;
    end
    @(negedge clk);
    start = 0;
    repeat (2) @(posedge clk);
    #1;
    $fdisplay(fd, "%0d errors out of %0d cycles", errors, cycle);
    $display("%0d errors out of %0d cycles", errors, cycle);
    $fclose(fd);
    fd = 0;
    if (errors == 0) $display("PASS: register file, %0d cycles", cycle);
    else $display("FAIL: %0d errors out of %0d cycles (see register_file_dump.txt)", errors, cycle);
    $finish;
  end
endmodule
