// c_rd_iso: one-hot decoded AND-OR read tree whose read selects are ANDed with rd_en (operand isolation):
// the AND-OR read tree is held at 0 unless a read is being performed.
module register_file #(
    parameter integer WIDTH = 16,
    parameter integer ARR_SIZE = 16,
    parameter integer ADDW = $clog2(ARR_SIZE)
) (
    input  wire             clk,
    input  wire             write,
    input  wire [ADDW-1:0]  addr,
    input  wire [WIDTH-1:0] wdata,
    input  wire             rst_n,
    output reg  [WIDTH-1:0] rdata,
    input  wire             start,
    output reg              done
);
  wire wr_en = start & write;
  wire rd_en = start & ~write;
  reg [WIDTH-1:0] register [0:ARR_SIZE-1];
  integer k;

  // shared one-hot address decoder (used for write enables, and read select where noted)
  reg [ARR_SIZE-1:0] dec;
  always @* begin
    dec = {ARR_SIZE{1'b0}};
    for (k = 0; k < ARR_SIZE; k = k + 1) if (addr == k) dec[k] = 1'b1;
  end
  genvar g;
  generate
    for (g = 0; g < ARR_SIZE; g = g + 1) begin : g_row
      always @(posedge clk or negedge rst_n)
        if (!rst_n)                 register[g] <= {WIDTH{1'b0}};
        else if (wr_en & dec[g])    register[g] <= wdata;
    end
  endgenerate
  always @(posedge clk or negedge rst_n)
    if (!rst_n) done <= 1'b0; else done <= start;

  reg [WIDTH-1:0] rd;
  always @* begin
    rd = {WIDTH{1'b0}};
    for (k = 0; k < ARR_SIZE; k = k + 1) rd = rd | ({WIDTH{dec[k] & rd_en}} & register[k]);
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n) rdata <= {WIDTH{1'b0}}; else if (rd_en) rdata <= rd;
endmodule
