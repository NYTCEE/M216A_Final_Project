# alu b3_regorg/c4_outreg_en_norst
No input registers: the enabled result register loads alu_dp(a, b, opcode) at the edge that samples start,
so it does not rely on the dispatcher holding the operands after start. The result register has no reset
(only control flops are reset), so result is X between reset and the first operation (alu_fu_tb flags this). alu_dp.v is the shared combinational datapath (same function as
the baseline); ALU.v instantiates alu_dp so that ALU_tb exhaustively checks it. Latency unchanged (2 cycles).
