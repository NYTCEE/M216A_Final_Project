################################################################################
# Gate-level, VCD-annotated power for Project_Top (Genus / Joules engine).
# Variables: NETLIST, SDC, VCD (from the +POWER workload), OUT_DIR
################################################################################
if {![info exists LIB_PATH]} { set LIB_PATH /w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/IP/stdcell/N16ADFP_StdCell/NLDM }
set_db init_lib_search_path $LIB_PATH
set_db library N16ADFP_StdCelltt0p8v25c.lib

read_netlist $NETLIST
read_sdc $SDC

# Activity over the measured workload window only (testbench drives the VCD)
read_vcd -static -vcd_scope Project_Top_tb.dut $VCD

file mkdir $OUT_DIR
report_power                          > $OUT_DIR/power_vcd.rpt
report_power -by_hierarchy -levels 1  > $OUT_DIR/power_vcd_hier.rpt
puts "POWER_VCD_DONE"
