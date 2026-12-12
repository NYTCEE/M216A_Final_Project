////////////////////////////////////////////////////////////////
//
// Module: power_controller.v
// Author: Andy Gonzalez
//
// Description:
//      Power Controller for Final Project
//
// Inputs:
//      clk - clock, size 1
//	    reset_n - asynchronous reset, active low, size 1
//      wake_req - request to wake a FU, size 3
//      sleep_req - request to sleep a FU, size 3
//
// Outputs:
//      fu_active - indicates which FU is active, size 3
//      fu_waking - indicates which FU is waking, size 3
//
////////////////////////////////////////////////////////////////

module power_controller (clk, reset_n, wake_req, sleep_req, fu_active, fu_waking);

////////////////////////////////////////////////////////////////
//  Inputs & Outputs
input   clk, reset_n;
input [2:0] wake_req, sleep_req;

output [2:0] fu_active, fu_waking;

////////////////////////////////////////////////////////////////
//  State registers and counters

//Internal registers
reg [1:0] state_alu;
reg [1:0] state_adder;
reg [1:0] state_reg;

parameter SLEEP=2'b00, WAKING=2'b01, ACTIVE=2'b10;
parameter WAKE_CYCLES = 10;

//Wake-up counters
reg [3:0] count_alu;
reg [3:0] count_adder;
reg [3:0] count_reg;

////////////////////////////////////////////////////////////////
// Memory Element: ALU (bit 0)
always @(posedge clk or negedge reset_n) begin
    if (reset_n == 1'b0) begin
      state_alu <= SLEEP;
      count_alu <= 4'd0;
    end
      
    else begin
      case (state_alu)
        SLEEP : begin
          count_alu <= 4'd0;
          
          if (sleep_req[0] == 1'b1) //handles edge case if wake and sleep are called
            state_alu <= SLEEP;
          else if (wake_req[0] == 1'b1)
            state_alu <= WAKING;
        end
          
        WAKING: begin
          if (sleep_req[0] == 1'b1) begin //overrides waking protocol if sleep is called
            state_alu <= SLEEP;
            count_alu <= 4'd0;
          end
          
          else if (count_alu == WAKE_CYCLES -1) begin
              state_alu <= ACTIVE;
              count_alu <= 4'd0;
            end
            
          else begin
              count_alu <= count_alu + 1'b1;
          end
        end
          
        ACTIVE: begin
          if (sleep_req[0] == 1'b1) begin
            state_alu <= SLEEP;
            count_alu <=4'd0;
          end
        end
          
        default: begin
          state_alu <= SLEEP;
          count_alu <= 4'd0;
          end
        endcase
    end
end
          
// Memory Element: Adder (bit 1) 
always @(posedge clk or negedge reset_n) begin
    if (reset_n == 1'b0) begin
      state_adder <= SLEEP;
      count_adder <= 4'd0;
    end
      
    else begin
      case (state_adder)
        SLEEP : begin
          count_adder <= 4'd0;
          if (sleep_req[1] == 1'b1) //handles edge case if wake and sleep are called
            state_adder <= SLEEP;
          else if (wake_req[1] == 1'b1)
            state_adder <= WAKING;
        end
          
        WAKING: begin
          if (sleep_req[1] == 1'b1) begin //overrides waking protocol if sleep is called
            state_adder <= SLEEP;
            count_adder <= 4'd0;
          end
          
          else if (count_adder == WAKE_CYCLES -1) begin
            state_adder <= ACTIVE;
            count_adder <= 4'd0;
          end
          else begin
            count_adder <= count_adder + 1'b1;
          end
        end
          
        ACTIVE: begin
          if (sleep_req[1] == 1'b1) begin
            state_adder <= SLEEP;
            count_adder <= 4'd0;
          end
        end
          
        default: begin
          state_adder <= SLEEP;
          count_adder <= 4'd0;
          end
        endcase
    end
end  

// Memory Element: Register File (bit 2) 
always @(posedge clk or negedge reset_n) begin
    if (reset_n == 1'b0) begin
      state_reg <= SLEEP;
      count_reg <= 4'd0;
    end
      
    else begin
      case (state_reg)
        SLEEP : begin
          count_reg <=4'd0;
          if (sleep_req[2] == 1'b1) //handles edge case if wake and sleep are called
            state_reg <= SLEEP;
          else if (wake_req[2] == 1'b1)
            state_reg <=WAKING;
        end
          
        WAKING: begin
          if (sleep_req[2] == 1'b1) begin //overrides waking protocol if sleep is called
            state_reg <= SLEEP;
            count_reg <= 4'd0;
          end
          else if (count_reg == WAKE_CYCLES -1) begin
            state_reg <= ACTIVE;
            count_reg <=4'd0;
          end
          else begin
            count_reg <= count_reg + 1'b1;
            end
        end
          
        ACTIVE: begin
          if (sleep_req[2] == 1'b1) begin
            state_reg <= SLEEP;
            count_reg <=4'd0;
          end
        end
          
        default: begin
          state_reg <= SLEEP;
          count_reg <= 4'd0;
          end
        endcase
    end
end          

// Output Logic
//Set fu_waking/active = 1 if FU is waking/active

// Bit 0: ALU
assign fu_waking[0] = (state_alu == WAKING);
assign fu_active[0] = (state_alu == ACTIVE);

// Bit 1: Adder
assign fu_waking[1] = (state_adder == WAKING);
assign fu_active[1] = (state_adder == ACTIVE);

// Bit 2: Register File
assign fu_waking[2] = (state_reg == WAKING);
assign fu_active[2] = (state_reg == ACTIVE);

endmodule
