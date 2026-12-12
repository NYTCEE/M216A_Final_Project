module fifo #(

    parameter WIDTH = 139,
    parameter FIFO_DEPTH = 3

) (

    input wire clk, reset_n, push, pop,
    input wire [WIDTH-1:0] data_in,
    output wire [WIDTH-1:0] data_out,
    output wire full, empty

);

reg [WIDTH-1:0] storage [0:FIFO_DEPTH-1];
reg [$clog2(FIFO_DEPTH)-1:0] rd_ptr, wr_ptr;
reg [$clog2(FIFO_DEPTH):0] count;
wire do_pop, do_push;

assign empty = (count == 0);
assign full = (count == FIFO_DEPTH);
assign data_out = storage[rd_ptr];
assign do_pop = pop && !empty;
assign do_push = push && (!full || do_pop);

always @(posedge clk or negedge reset_n) begin

    if (!reset_n) begin

        rd_ptr <= 0;
        wr_ptr <= 0;
        count <= 0;

    end else begin

        case ({do_pop, do_push})

        2'b00: begin

        end
        2'b01: begin

            storage[wr_ptr] <= data_in;
            wr_ptr <= (wr_ptr + 1) % FIFO_DEPTH;
            count <= count + 1;

        end
        2'b10: begin

            rd_ptr <= (rd_ptr + 1) % FIFO_DEPTH;
            count <= count - 1;

        end
        2'b11: begin

            rd_ptr <= (rd_ptr + 1) % FIFO_DEPTH;
            storage[wr_ptr] <= data_in;
            wr_ptr <= (wr_ptr + 1) % FIFO_DEPTH;

        end
    
        
        endcase
    end
end
endmodule