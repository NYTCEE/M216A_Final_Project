
################################################################################
# CADENCE GENUS: Power Controller Synthesis
################################################################################

#------------------------------------------------------------------------------
# 1. Technology Libraries
#------------------------------------------------------------------------------

set LIB_PATH /w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/IP/stdcell/N16ADFP_StdCell/NLDM

# Nominal VDD = 0.8 V, typical process, 25 C
set LIB_NOMINAL $LIB_PATH/N16ADFP_StdCelltt0p8v25c.lib
set LIB_SLOW    $LIB_PATH/N16ADFP_StdCellss0p72v125c.lib
set LIB_FAST    $LIB_PATH/N16ADFP_StdCellff0p88vm40c.lib

# Verify library files and select the course-required
# mapping library and timing corner.
#
# Temporarily using the slow library for this example.
# Confirm the correct nominal library before reporting final PPA.

set_db init_lib_search_path $LIB_PATH
set_db library [list $LIB_NOMINAL]

#------------------------------------------------------------------------------
# 2. Read RTL and Elaborate
#------------------------------------------------------------------------------

set DESIGN_NAME power_controller

# This file must define module power_controller
read_hdl -language v2001 power_opt.v

elaborate $DESIGN_NAME
current_design $DESIGN_NAME

check_design -unresolved

#------------------------------------------------------------------------------
# 3. Timing Constraints - Sequential Power Controller
#------------------------------------------------------------------------------

# Clock period = 600 ps = 0.600 ns
set CLK_PERIOD 0.600

# Clock uncertainty = 20 ps = 0.020 ns
set CLK_UNCERTAINTY 0.020

# Define system clock
create_clock -name clk -period $CLK_PERIOD [get_ports clk]

# Apply clock uncertainty
set_clock_uncertainty $CLK_UNCERTAINTY [get_clocks clk]

# Temporary standalone block boundary assumptions.
# Replace with course-prescribed input/output delays and loads.
set_input_delay  0.0 -clock [get_clocks clk] \
    [get_ports {wake_req* sleep_req*}]

set_output_delay 0.0 -clock [get_clocks clk] \
    [get_ports {fu_active* fu_waking*}]

# reset_n is asynchronous and requires appropriate
# reset timing analysis in the integrated flow.

#------------------------------------------------------------------------------
# 4. Synthesis Settings
#------------------------------------------------------------------------------

set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high

#------------------------------------------------------------------------------
# 5. Logic Synthesis
#------------------------------------------------------------------------------

syn_generic
syn_map
syn_opt

#------------------------------------------------------------------------------
# 6. Reports
#------------------------------------------------------------------------------

file mkdir reports

# Timing report
report_timing -max_paths 20 -nworst 2 \
    > reports/Design_pwr2.timing

# Area report
report_area > reports/Design_pwr2.area

# Power report
report_power > reports/Design_pwr2.power

# Standard-cell resources
report_gates > reports/Design_pw2r.resources

# Check for unresolved design elements
check_design -unresolved > reports/Design_pwr2.check_design

#------------------------------------------------------------------------------
# 7. Output Files
#------------------------------------------------------------------------------

file mkdir outputs

write_hdl > outputs/${DESIGN_NAME}.vg
write_sdf > outputs/${DESIGN_NAME}.sdf
write_sdc > outputs/${DESIGN_NAME}.sdc

#------------------------------------------------------------------------------
# 8. Finish
#------------------------------------------------------------------------------

puts "============================================================"
puts "GENUS SYNTHESIS COMPLETED"
puts "Design: $DESIGN_NAME"
puts "Clock Period: $CLK_PERIOD ns"
puts "Clock Uncertainty: $CLK_UNCERTAINTY ns"
puts "============================================================"
