// c_predec_mux: two-level read mux. Level 1 selects within groups of 2^LO rows using
// addr[LO-1:0]; level 2 selects the group with addr[ADDW-1:LO]. Binary write path.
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

  localparam integer LO = (ADDW + 1) / 2;
  localparam integer HI = ADDW - LO;
  localparam integer NG = 1 << HI;
  localparam integer GS = 1 << LO;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (k = 0; k < ARR_SIZE; k = k + 1) register[k] <= {WIDTH{1'b0}};
      done <= 1'b0;
    end else begin
      done <= start;
      if (wr_en) register[addr] <= wdata;
    end
  end
  reg [WIDTH-1:0] l1 [0:NG-1];
  reg [WIDTH-1:0] rd;
  integer gi, ri;
  always @* begin
    for (gi = 0; gi < NG; gi = gi + 1) begin
      l1[gi] = {WIDTH{1'b0}};
      for (ri = 0; ri < GS; ri = ri + 1)
        if (gi*GS + ri < ARR_SIZE && addr[LO-1:0] == ri) l1[gi] = register[gi*GS + ri];
    end
    rd = {WIDTH{1'b0}};
    for (gi = 0; gi < NG; gi = gi + 1) if (addr >> LO == gi) rd = l1[gi];
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n) rdata <= {WIDTH{1'b0}}; else if (rd_en) rdata <= rd;
endmodule
