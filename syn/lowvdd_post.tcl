# Post-synthesis low-VDD closure for Project_Top (sourced after synth.tcl).
# Inputs: LOWVDD = list of {instance k} pairs, e.g. {{u_adder 3.5781} {u_alu 1.8970}}
# 1. Remove the temporary set_max_delay exceptions used to steer mapping (PRE_SYN_HOOK).
# 2. Derate every leaf cell inside each lowered block by k (late cell delay), i.e. the modeled
#    low-VDD delays; derates on hierarchical instances are NOT applied to timing by Genus 21.1.
# 3. syn_opt -incremental against the derated timing; re-derate new cells; repeat.
# 4. Report modeled timing (all leaf cells derated).

proc lowvdd_apply_derates {LOWVDD} {
  set leaf [get_cells -hierarchical * -filter "is_hierarchical==false"]
  foreach p $LOWVDD {
    lassign $p inst k
    set cells [filter_collection $leaf "full_name=~$inst/*"]
    set_timing_derate -late -cell_delay $k $cells
    puts "LOWVDD derate $inst k=$k cells=[sizeof_collection $cells]"
  }
}

set exc [get_db exceptions]
puts "LOWVDD removing [llength $exc] temporary exceptions"
if {[llength $exc]} { delete_obj $exc }

for {set it 1} {$it <= 3} {incr it} {
  lowvdd_apply_derates $LOWVDD
  set tns [get_db current_design .tns]
  set wns [get_db current_design .slack]
  puts "LOWVDD iter $it before incremental opt: WNS=$wns TNS=$tns"
  if {$wns >= 0} break
  syn_opt -incremental
}
lowvdd_apply_derates $LOWVDD
puts "LOWVDD final WNS=[get_db current_design .slack] TNS=[get_db current_design .tns]"
report_timing -max_paths 10 -nworst 1 > reports/timing.modeled_insyn.rpt
report_area > reports/area.rpt
report_area -depth 1 > reports/area_hier.rpt
report_gates > reports/gates.rpt
