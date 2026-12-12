# alu b2_isolation/c4_pend_iso_resreg  (selected; same RTL as ../../opt_alu/ apart from comments)
Replaces the alu_fu module (the ALU module is not used by this wrapper). No operand registers: the datapath reads
fu_a/fu_b/fu_opcode in the cycle after start, which relies on the dispatcher holding them until IDLE.
The operands are ANDed with pending (start delayed one cycle), so the datapath switches only in the
cycle the result register captures it. The result register loads only when pending, so the result
is stable from done until the next start.
