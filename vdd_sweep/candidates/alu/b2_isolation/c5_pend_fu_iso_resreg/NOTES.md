# alu b2_isolation/c5_pend_fu_iso_resreg
As c4_pend_iso_resreg, but isolation is per arithmetic block: each block is enabled by
(pending & its decoded opcode), so e.g. the multiplier only switches for MUL requests.
