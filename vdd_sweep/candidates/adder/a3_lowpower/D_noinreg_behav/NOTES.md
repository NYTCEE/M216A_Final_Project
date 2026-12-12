# adder a3_lowpower/D_noinreg_behav  (selected; same RTL as ../../opt_adder/ apart from comments)
The c2_outreg_norst wrapper (no input registers, reset-less result register, relies on the
dispatcher holding the operands) with adder_64 written as `a + b + cin` so Genus picks the structure.
