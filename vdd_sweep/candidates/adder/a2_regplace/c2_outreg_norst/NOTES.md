# adder a2_regplace/c2_outreg_norst
Replaces the adder_fu module only (core: baseline 3-level CLA). The input operand registers are removed and
the adder reads fu_a/fu_b in the cycle after start; this relies on the dispatcher holding the
operands from the FIFO pop until it returns to IDLE. The 65 result flops have no reset (only
pending/done are reset): the dispatcher samples sum/cout only when done=1, which always follows a capture.
