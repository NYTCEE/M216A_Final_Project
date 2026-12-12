module register_file #(
    parameter integer WIDTH = 16,
    parameter integer ARR_SIZE = 16,
    parameter integer ADDW = $clog2(ARR_SIZE)
) (
    clk,
    write,
    addr,
    wdata,
    rst_n,
    rdata,
    start,
    done
);

  ////////////////////////////////////////////////////////////////
  //  Inputs & Outputs
  input clk;
  input rst_n;
  input write;
  input start;
  input [WIDTH-1:0] wdata;
  input [ADDW-1:0] addr;
  output reg [WIDTH-1:0] rdata;
  output reg done;

  reg [WIDTH-1:0] register[0:ARR_SIZE-1];
  integer r_count;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (r_count = 0; r_count < ARR_SIZE; r_count = r_count + 1) begin
        register[r_count] <= 0;
      end
      rdata <= 0;
      done  <= 0;
    end else begin
      done <= start;
      if (start) begin
        if (write) begin
          register[addr] <= wdata;
        end else begin
          rdata <= register[addr];
        end
      end
    end
  end

endmodule
