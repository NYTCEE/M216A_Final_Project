################################################################################
# Generic Genus synthesis script for the ECE216A PPA study.
#
# Variables (set before sourcing, e.g.  genus -execute "set DESIGN fifo; ...")
#   DESIGN       top module name                      (required)
#   RTL_FILES    list of Verilog files                (required)
#   CLK_PORT     clock port name, "" = combinational  (default clk)
#   CLK_PERIOD   synthesis target period, ns          (default 0.6)
#   CLK_UNC      clock uncertainty, ns                (default 0.02)
#   IO_FRAC      input/output delay as fraction of period (default 0.0)
#   UNGROUP      none | both  (keep hierarchy or flatten) (default both)
#   CLOCK_GATE   0 | 1  insert integrated clock gating   (default 0)
#   LEAK_OPT     0 | 1  power-driven optimization (design_power_effort high) (default 0)
#   WRITE_OUT    0 | 1  write netlist / sdf / sdc         (default 0)
################################################################################

foreach {var def} {CLK_PORT clk CLK_PERIOD 0.6 CLK_UNC 0.02 IO_FRAC 0.0 \
                   UNGROUP both CLOCK_GATE 0 LEAK_OPT 0 WRITE_OUT 0} {
  if {![info exists $var]} { set $var $def }
}

#--- Library: TT corner (0.8 V, 25 C), matches the project baseline ------------
if {![info exists LIB_PATH]} { set LIB_PATH /w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/IP/stdcell/N16ADFP_StdCell/NLDM }
set_db init_lib_search_path $LIB_PATH
set_db library N16ADFP_StdCelltt0p8v25c.lib

#--- Low-power options (must be set before elaboration) ------------------------
if {$CLOCK_GATE} {
  set_db lp_insert_clock_gating true
}

#--- Read & elaborate -----------------------------------------------------------
read_hdl -language sv $RTL_FILES
elaborate $DESIGN
current_design $DESIGN
check_design -unresolved

#--- Constraints ----------------------------------------------------------------
if {$CLK_PORT ne ""} {
  create_clock -name clk -period $CLK_PERIOD [get_ports $CLK_PORT]
  set data_in [remove_from_collection [all_inputs] [get_ports $CLK_PORT]]
} else {
  # Purely combinational block: time input->output against a virtual clock
  create_clock -name clk -period $CLK_PERIOD
  set data_in [all_inputs]
}
set_clock_uncertainty $CLK_UNC [get_clocks clk]
set IO_DELAY [expr {$IO_FRAC * $CLK_PERIOD}]
set_input_delay  $IO_DELAY -clock clk $data_in
set_output_delay $IO_DELAY -clock clk [all_outputs]

# Optional extra constraints (e.g. per-block timing derates for low-VDD modeling)
if {[info exists PRE_SYN_HOOK]} { eval $PRE_SYN_HOOK }

#--- Synthesis settings ---------------------------------------------------------
set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high
set_db auto_ungroup $UNGROUP
if {$LEAK_OPT} {
  # power-driven optimization (dynamic + leakage, incl. SVT/LVT swapping)
  set_db design_power_effort high
  set_db leakage_power_effort high
}

syn_generic
syn_map
syn_opt

#--- Reports --------------------------------------------------------------------
file mkdir reports
report_timing -max_paths 10 -nworst 1 > reports/timing.rpt
report_area                           > reports/area.rpt
report_area -depth 1                  > reports/area_hier.rpt
report_power                          > reports/power.rpt
report_power -by_hierarchy -levels 1  > reports/power_hier.rpt
report_gates                          > reports/gates.rpt
report_qor                            > reports/qor.rpt
if {$CLOCK_GATE} { report_clock_gating > reports/clock_gating.rpt }
check_design -unresolved              > reports/check_design.rpt

if {$WRITE_OUT} {
  file mkdir outputs
  write_hdl > outputs/${DESIGN}.vg
  write_sdf -setuphold split -recrem split > outputs/${DESIGN}.sdf
  write_sdc > outputs/${DESIGN}.sdc
}
puts "SYNTH_DONE design=$DESIGN period=$CLK_PERIOD unc=$CLK_UNC ungroup=$UNGROUP cg=$CLOCK_GATE leak=$LEAK_OPT"
