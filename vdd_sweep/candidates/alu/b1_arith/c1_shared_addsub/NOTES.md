# alu b1_arith/c1_shared_addsub
Replaces the ALU module only (alu_fu is the baseline wrapper). Ops 0/1/6 share one 9-bit adder/subtractor
(a + (b^sub) + sub); op 6 is the same difference shifted left 2 and sign-extended. Multiply is a
behavioral 8x8 a*b. Unloaded input registers of the original core removed; output register kept.
