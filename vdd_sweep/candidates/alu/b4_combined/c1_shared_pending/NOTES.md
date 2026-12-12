# Shared Add/Sub with Pending-based Operand Isolation

Based on b2_isolation/c4_pend_iso_resreg.

Optimization techniques:
- Shared 9-bit addition/subtraction datapath.
- Arithmetic bit-width reduction.
- Preservation of pending-based operand isolation.
- Preservation of the original start/done protocol.

This candidate corresponds to the optimized ALU wrapper
merged in pull request #2.
