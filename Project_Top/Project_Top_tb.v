`timescale 1ps/1ps

module Project_Top_tb;
 reg clk=0;
 always #300 clk=~clk;
 reg reset_n=0, req_valid=0;
 reg [1:0] req_unit=0;
 reg [2:0] req_opcode=0;
 reg [63:0] req_a=0,req_b=0;
 reg [3:0] req_addr=0;
 reg req_cin=0,req_write=0;
 wire req_ready,resp_valid;
 wire [64:0] resp_data;
 wire [1:0] resp_unit;
 Project_Top dut(.clk(clk),.reset_n(reset_n),.req_valid(req_valid),.req_ready(req_ready),
  .req_unit(req_unit),.req_opcode(req_opcode),.req_a(req_a),.req_b(req_b),
  .req_addr(req_addr),.req_cin(req_cin),.req_write(req_write),
  .resp_valid(resp_valid),.resp_data(resp_data),.resp_unit(resp_unit));
 reg [15:0] regs_model[0:15];
 reg [64:0] expected[0:2047];
 reg [1:0] expected_unit[0:2047];
 reg [138:0] expected_payload[0:2047];
 wire [138:0] payload={req_unit,req_opcode,req_a,req_b,req_addr,req_cin,req_write};
 integer accepted,responded,cycle,stalls,full_replace,partial_exchange,popped,started,done_count;
 integer max_queued,empty_seen,partial_seen,full_seen,wake_cycle,start_cycle,done_cycle;
 integer same_unit,other_unit,lat_alu,lat_add,lat_reg;
 reg [1:0] prev_unit;
 reg [2:0] mask;
 reg [7:0] opcode_seen;
 reg stalled;
 reg [138:0] held;
 integer j,i,k;
 reg [31:0] rng;
 reg [63:0] ra,rb;
 reg [8*256-1:0] vcd_name;
 time measure_start,measure_end;
 function [15:0] alu_ref;
  input [2:0] op;
  input [7:0] a,b;
  integer ai,bi,x;
  begin
   ai=a; bi=b;
   case(op)
    0:x=ai+bi; 1:x=ai-bi; 2:x=ai*bi; 3:x=ai&bi;
    4:x=ai^bi; 6:x=4*(ai-bi); default:x=0;
   endcase
   alu_ref=x[15:0];
  end
 endfunction
 function [31:0] next_rng;
  input [31:0] x;
  reg [31:0] t;
  begin t=x^(x<<13); t=t^(t>>17); next_rng=t^(t<<5); end
 endfunction
 task operands;
  begin
   rng=next_rng(rng); ra[63:32]=rng; rng=next_rng(rng); ra[31:0]=rng;
   rng=next_rng(rng); rb[63:32]=rng; rng=next_rng(rng); rb[31:0]=rng;
  end
 endtask
 // Sample pre-NBA values at rising edges, just as the requester/dispatcher do.
 always @(posedge clk or negedge reset_n) begin
  if (!reset_n) begin
   accepted=0; responded=0; cycle=0; stalls=0; full_replace=0; partial_exchange=0;
   popped=0; started=0; done_count=0; max_queued=0; empty_seen=0; partial_seen=0; full_seen=0;
   wake_cycle=0; start_cycle=0; done_cycle=0; mask=0; prev_unit=3; same_unit=0; other_unit=0;
   lat_alu=-1; lat_add=-1; lat_reg=-1; opcode_seen=0; stalled=0; held=0;
   for(j=0;j<16;j=j+1) regs_model[j]=0;
  end else begin
   cycle=cycle+1;
   if (stalled && (req_valid!==1'b1 || payload!==held)) $fatal(1,"Producer violated backpressure");
   stalled=req_valid && !req_ready;
   if(stalled) begin stalls=stalls+1; held=payload; end
`ifndef GATE
   if (dut.empty !== (accepted-popped==0) || dut.full !== (accepted-popped==3))
     $fatal(1,"FIFO occupancy flags incorrect at cycle %0d",cycle);
   if (req_ready !== (!dut.full || dut.fifo_pop)) $fatal(1,"Incorrect ready");
   if (dut.empty) empty_seen=empty_seen+1;
   else if(dut.full) full_seen=full_seen+1;
   else partial_seen=partial_seen+1;
   if (dut.fifo_pop) begin
    if(popped>=accepted || popped!=responded || dut.fifo_head!==expected_payload[popped])
      $fatal(1,"FIFO ordering, bypass or overlap error");
    mask=3'b001 << expected_unit[popped];
    if(dut.wake_req!==mask || dut.fu_active!==0 || dut.fu_waking!==0) $fatal(1,"Bad wake command");
    if(prev_unit==expected_unit[popped]) same_unit=same_unit+1;
    else if(prev_unit!=3) other_unit=other_unit+1;
    prev_unit=expected_unit[popped]; wake_cycle=cycle;
    if(req_valid && req_ready) begin
     if(dut.full) full_replace=full_replace+1; else partial_exchange=partial_exchange+1;
    end
    popped=popped+1;
   end else if(dut.wake_req!==0) $fatal(1,"Repeated wake command");
   if(popped>started && cycle>wake_cycle && cycle<=wake_cycle+10) begin
    if(dut.fu_waking!==mask || dut.fu_active!==0 || dut.fu_start!==0)
      $fatal(1,"Wake-up not exactly ten complete cycles");
   end
   if(dut.fu_start!==0) begin
    if(started+1!=popped || cycle!=wake_cycle+11 || dut.fu_start!==mask ||
       dut.fu_active!==mask || dut.fu_waking!==0) $fatal(1,"Early/late/incorrect start");
    started=started+1; start_cycle=cycle;
   end
   if(dut.fu_done!==0) begin
    if(done_count+1!=started || dut.fu_done!==mask || dut.fu_active!==mask)
      $fatal(1,"Unexpected done");
    done_count=done_count+1; done_cycle=cycle;
    case(mask)
      1:lat_alu=cycle-start_cycle;
      2:lat_add=cycle-start_cycle;
      4:lat_reg=cycle-start_cycle;
    endcase
   end
   if(resp_valid) begin
    if(done_count!=responded+1 || cycle!=done_cycle+1 || dut.sleep_req!==mask)
      $fatal(1,"Response before completion or missing sleep");
   end else if(dut.sleep_req!==0) $fatal(1,"Unexpected sleep command");
`endif
   // Consume before enqueue; a response must correspond to an earlier accepted request.
   if(resp_valid) begin
    if(responded>=accepted || resp_unit!==expected_unit[responded] || resp_data!==expected[responded])
     $fatal(1,"Response %0d: got unit=%b data=%h expected unit=%b data=%h",responded,
       resp_unit,resp_data,expected_unit[responded],expected[responded]);
    responded=responded+1;
   end
   if(req_valid && req_ready) begin
    expected_unit[accepted]=req_unit; expected_payload[accepted]=payload;
    case(req_unit)
     0:begin expected[accepted]={49'b0,alu_ref(req_opcode,req_a[7:0],req_b[7:0])}; opcode_seen[req_opcode]=1; end
     1:expected[accepted]={1'b0,req_a}+{1'b0,req_b}+{64'b0,req_cin};
     2:begin
       if(req_write) begin regs_model[req_addr]=req_a[15:0]; expected[accepted]=0; end
       else expected[accepted]={49'b0,regs_model[req_addr]};
     end
     default:$fatal(1,"Reserved unit generated");
    endcase
    accepted=accepted+1;
   end
   if(accepted-responded>4) $fatal(1,"More than four outstanding");
`ifndef GATE
   if(accepted-popped>max_queued) max_queued=accepted-popped;
   if(accepted-popped>3) $fatal(1,"FIFO overflow");
`endif
  end
 end
 task send;
  input [1:0] unit;
  input [2:0] op;
  input [63:0] a,b;
  input [3:0] addr;
  input cin,wr;
  begin
   @(negedge clk); req_valid=1; req_unit=unit; req_opcode=op;
   req_a=a; req_b=b; req_addr=addr; req_cin=cin; req_write=wr;
   @(posedge clk);
   while(req_ready!==1'b1) @(posedge clk);
  end
 endtask
 task idle;
  begin @(negedge clk); req_valid=0; end
 endtask
 task drain;
  begin idle; while(responded!=accepted) @(negedge clk); end
 endtask
 task reset_all;
  begin
   @(negedge clk); reset_n=0; req_valid=0;
   #1; if(req_ready!==0 || resp_valid!==0) $fatal(1,"Handshake active during reset");
   repeat(3) @(negedge clk); reset_n=1;
  end
 endtask
 task quiet;
  begin
   idle; repeat(20) @(negedge clk);
   if(resp_valid!==0 || responded!=accepted) $fatal(1,"Unexpected response after drain/reset");
`ifndef GATE
   if(dut.fu_active!==0 || dut.fu_waking!==0 || !dut.empty) $fatal(1,"Not idle/asleep");
`endif
  end
 endtask
 task power_workload;
  begin
   rng=32'h216A2026;
   for(k=0;k<100;k=k+1) begin
    operands; send(0,k%8,ra,rb,0,0,0);
    operands; send(1,0,ra,rb,0,k%2,0);
    operands; send(2,0,ra,rb,(k/2)%16,0,(k%2)==0);
   end
   drain;
   if(accepted!=300 || responded!=300) $fatal(1,"Wrong workload count");
  end
 endtask
 initial begin
  reset_all;
  if($test$plusargs("POWER")) begin
   if(!$value$plusargs("VCD=%s",vcd_name)) vcd_name="activity.vcd";
   $dumpfile(vcd_name); $dumpvars(0,dut);
   measure_start=$time;
   power_workload;
   measure_end=$time;
   $display("POWER completed=%0d cycles=%0d duration_ps=%0t seed=216A2026",responded,(measure_end-measure_start)/600,measure_end-measure_start);
   $display("PASS: deterministic power workload"); $finish;
  end
  // Reset during wake, with waiting requests. All old results must disappear.
  send(1,0,64'hffffffffffffffff,1,0,0,0);
  send(2,0,16'h1234,0,4,0,1);
  send(0,2,255,255,0,0,0); idle;
`ifndef GATE
  if(dut.fu_waking==0 || accepted-popped<1) $fatal(1,"Wake reset not exercised");
`endif
  reset_all; quiet;
  // Reset after ADD start, before result is sampled, with pending writes.
  send(1,0,64'hffffffffffffffff,0,0,1,0);
  send(2,0,16'hbeef,0,5,0,1); idle;
`ifndef GATE
  wait(dut.fu_start[1]===1'b1); @(posedge clk);
`else
  repeat(9) @(posedge clk);
`endif
  reset_all; quiet;
  // Directed ALU opcodes and signed boundaries; upper 56 input bits ignored.
  for(i=0;i<8;i=i+1) begin
   send(0,i,64'h123456789abcdeff,255,0,0,0);
   send(0,i,0,255,0,0,0);
   send(0,i,255,0,0,0,0);
  end
  send(1,0,64'hffffffffffffffff,0,0,1,0);
  send(1,0,64'hffffffffffffffff,64'hffffffffffffffff,0,1,0);
  send(1,0,64'haaaaaaaaaaaaaaaa,64'h5555555555555555,0,0,0);
  send(1,0,0,0,0,1,0); drain;
  for(i=0;i<16;i=i+1) send(2,0,0,0,i,0,0);
  for(i=0;i<16;i=i+1) send(2,0,16'h0100+i,0,i,0,1);
  send(2,0,16'hface,0,5,0,1); drain; quiet;
  // Leave REG sleeping across unrelated operations and read all values back.
  send(0,2,255,255,0,0,0); send(1,0,1,2,0,0,0);
  for(i=0;i<16;i=i+1) send(2,0,0,0,i,0,0);
  // Force partial FIFO turnover: queue one request during a preceding operation,
  // then offer one precisely at a subsequent pop edge.
  drain;
`ifndef GATE
  send(1,0,1,1,0,0,0); send(1,0,2,2,0,0,0); idle;
  wait(resp_valid===1'b1); @(negedge clk);
  // At this negedge response is asserted; following edge returns to IDLE.
  @(posedge clk); send(1,0,3,3,0,0,0); drain;
`endif
  rng=32'h6d216a01;
  for(i=0;i<400;i=i+1) begin
   operands; rng=next_rng(rng);
   send((rng%3),rng[4:2],ra,rb,rng[8:5],rng[9],rng[10]);
  end
  drain; quiet;
  if(opcode_seen!==8'hff || stalls==0 || accepted!=responded) $fatal(1,"External coverage missing");
`ifndef GATE
  if(full_replace==0 || partial_exchange==0 || max_queued!=3 || empty_seen==0 || partial_seen==0 || full_seen==0 || same_unit==0 || other_unit==0 || popped!=accepted || done_count!=accepted)
    $fatal(1,"Internal coverage missing: full=%0d partial=%0d max=%0d same=%0d other=%0d",full_replace,partial_exchange,max_queued,same_unit,other_unit);
  $display("Coverage: full_turnover=%0d partial_turnover=%0d stalls=%0d same_unit=%0d other_unit=%0d",full_replace,partial_exchange,stalls,same_unit,other_unit);
  $display("Start edge to dispatcher sampling done: ALU=%0d ADD=%0d REG=%0d cycles",lat_alu,lat_add,lat_reg);
`endif
  $display("PASS: Project_Top accepted=%0d responded=%0d",accepted,responded); $finish;
 end
 initial begin #20000000; $fatal(1,"Timeout: missing response or deadlock"); end
endmodule
