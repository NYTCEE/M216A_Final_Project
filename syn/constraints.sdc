# Project_Top timing constraints used for every reported number (baseline and optimized).
# TT 0.8 V / 25 C library, 600 ps clock (1.667 GHz), 20 ps setup+hold uncertainty (fixed by spec),
# input/output delay 0, no drive/load, no exceptions. syn/synth.tcl applies the same values inline.
create_clock -name clk -period 0.6 [get_ports clk]
set_clock_uncertainty 0.02 [get_clocks clk]
set_input_delay 0 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay 0 -clock clk [all_outputs]
