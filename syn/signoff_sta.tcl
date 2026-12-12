# Independent STA of the final Project_Top netlist, nominal and with modeled low-VDD derates.
# Inputs: NETLIST, SDC (clean: 600 ps clock, 20 ps uncertainty, I/O delay 0, no exceptions), OUT_DIR,
#         LOWVDD = list of {instance k} pairs (empty for the baseline)
if {![info exists LIB_PATH]} { set LIB_PATH /w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/IP/stdcell/N16ADFP_StdCell/NLDM }
set_db init_lib_search_path $LIB_PATH
set_db library N16ADFP_StdCelltt0p8v25c.lib
read_netlist $NETLIST
read_sdc $SDC
file mkdir $OUT_DIR
set BLOCKS {u_adder u_alu u_reg u_fifo u_dispatcher u_power}

proc block_reports {tag} {
  global BLOCKS OUT_DIR
  report_timing -max_paths 10 -nworst 1 > $OUT_DIR/timing.$tag.rpt
  foreach b $BLOCKS {
    report_timing -max_paths 1 -to [filter_collection [all_registers] "full_name=~$b/*"] > $OUT_DIR/block_$b.$tag.rpt
    report_timing -max_paths 1 -from [filter_collection [all_registers] "full_name=~$b/*"] > $OUT_DIR/from_$b.$tag.rpt
  }
  report_timing -max_paths 1 -to [all_outputs] > $OUT_DIR/to_outputs.$tag.rpt
}

if {[llength [get_db exceptions]]} { puts "SIGNOFF WARNING: SDC has [llength [get_db exceptions]] exceptions" }
block_reports nominal
set leaf [get_cells -hierarchical * -filter "is_hierarchical==false"]
foreach p $LOWVDD {
  lassign $p inst k
  set cells [filter_collection $leaf "full_name=~$inst/*"]
  set_timing_derate -late -cell_delay $k $cells
  puts "SIGNOFF derate $inst k=$k cells=[sizeof_collection $cells]"
}
block_reports modeled
puts SIGNOFF_DONE
exit
