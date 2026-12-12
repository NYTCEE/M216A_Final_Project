#!/bin/bash
# PPA flow behind results/ppa/RESULTS.md, for one design:
#   1. synthesis (syn/run_syn.sh: Genus, TT 0.8 V, 600 ps / 20 ps, I/O delay 0, hierarchy kept)
#   2. RTL regression of that design (sim/run_sim.sh)
#   3. Genus timing reports on the synthesized netlist, nominal and with the low-VDD cell-delay derates
#      (syn/signoff_sta.tcl; clean SDC, no exceptions)
#   4. gate-level Project_Top_tb on the netlist: functional and the 300-request +POWER workload
#   5. VCD-annotated power of the netlist over the workload window (syn/power_vcd.tcl)
# usage:
#   syn/run_ppa.sh baseline  <out_dir>
#   syn/run_ppa.sh optimized <out_dir> u_adder=0.50 u_alu=0.60 u_reg=0.50
#   python3 syn/summarize.py <baseline_out_dir> <optimized_out_dir> > results/ppa/RESULTS.md
# Notes:
# - Per-block VDD is a model only: timing uses late cell-delay derates k(V) from syn/lowvdd/vdd_curve.csv,
#   and summarize.py scales power (dynamic x (V/0.8)^2, leakage x SPICE factor). Netlist, SDF and all
#   simulations are at 0.8 V.
# - The gl_sdf runs annotate the Genus SDF with MTM TYPICAL. Genus writes only the max field, so these runs
#   are effectively zero-delay (same activity as gl_zero). They are kept because the published power numbers
#   come from gl_sdf/power. Timing is established by step 3, not by gate-level simulation.
# Needs genus and xrun on PATH (source the class tool setup, or set TOOL_SETUP=<file>).
REPO=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd); SYN=$REPO/syn
CURVE=$SYN/lowvdd/vdd_curve.csv
CELLS=${CELL_MODELS:-/w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/IP/stdcell/N16ADFP_StdCell/VERILOG/N16ADFP_StdCell.v}
[ $# -ge 2 ] || { sed -n 2,13p "$0"; exit 2; }
SET=$1; OUT=$2; shift 2
[ -n "$TOOL_SETUP" ] && source "$TOOL_SETUP" >/dev/null 2>&1
command -v genus >/dev/null || { echo "genus not on PATH"; exit 2; }
[ -n "$XCELIUM_BIN" ] && XCELIUM_BIN=$(readlink -f "$XCELIUM_BIN")
# The class tool setup puts Modus first on PATH; its xrun wrapper cannot start the 64-bit simulator.
xrun -64bit -version >/dev/null 2>&1 || export PATH=${XCELIUM_BIN:-/w/apps4/Cadence/XCELIUM2403_1/tools/bin}:$PATH
xrun -64bit -version >/dev/null 2>&1 || { echo "xrun -64bit does not start (set XCELIUM_BIN to the Xcelium tools/bin)"; exit 2; }

# 1. synthesis (creates OUT; refuses to delete a directory it did not create)
"$SYN/run_syn.sh" "$SET" "$OUT" "$@" || exit 1
OUT=$(readlink -f "$OUT"); cd "$OUT"
LOWVDD=""
for iv in "$@"; do
  k=$(awk -F, -v v="${iv#*=}" 'NR>1 && $1+0==v+0 {print $2}' "$CURVE"); LOWVDD="$LOWVDD {${iv%%=*} $k}"
done
NET=$OUT/syn/outputs/Project_Top.vg; SDF=$OUT/syn/outputs/Project_Top.sdf; SDC=$OUT/syn/outputs/Project_Top.sdc
: > verdicts.txt

# 2. RTL regression
OUT="$OUT/rtl" "$REPO/sim/run_sim.sh" "$SET" > /dev/null
awk '{v=$3; for (i=4; i<=NF; i++) v=v" "$i; print "rtl", $2, v}' rtl/summary.txt >> verdicts.txt

# 3. timing reports on the netlist (nominal, then with the low-VDD derates)
mkdir -p signoff
( cd signoff && genus -no_gui -log genus -execute "set NETLIST $NET; set SDC $SDC; set OUT_DIR $OUT/signoff; \
    set LOWVDD {$LOWVDD}; source $SYN/signoff_sta.tcl" < /dev/null > stdout.log 2>&1; rm -rf fv )

# 4. gate-level simulation
verdict() {
  if [ ! -f "$1" ]; then echo MISSING
  elif grep -qE '\*F,|\*E,|FAIL|Fatal|fatal' "$1"; then echo FAIL
  elif grep -qE 'PASS' "$1"; then echo PASS
  else echo UNKNOWN; fi
}
for mode in zero sdf; do
  for r in func power; do
    d=gl_$mode/$r; mkdir -p $d; A="+define+GATE"
    [ $r = power ] && A="$A +POWER +VCD=$OUT/$d/activity.vcd"
    if [ $mode = sdf ]; then
      echo "SDF_FILE = \"$SDF\", SCOPE = Project_Top_tb.dut, MTM_CONTROL = \"TYPICAL\";" > $d/sdf.cmd
      A="$A -sdf_cmd_file $OUT/$d/sdf.cmd"
    else A="$A +delay_mode_zero"; fi
    ( cd $d && xrun -64bit -sv -timescale 1ps/1ps -access +r -vlog_ext +.vg $CELLS $NET $REPO/Project_Top/Project_Top_tb.v \
        $A -top Project_Top_tb -xmlibdirname xcelium.d -l sim.log -exit -input <(echo "run 100 ms; exit") > /dev/null 2>&1
      rm -rf xcelium.d )
    echo "gate_$mode $r $(verdict $d/sim.log) timing_checks=$(grep -ciE 'Timing violation' $d/sim.log)" >> verdicts.txt
  done
done

# 5. VCD-annotated power (Genus), workload window only
mkdir -p power_vcd
( cd power_vcd && genus -no_gui -log genus -execute "set NETLIST $NET; set SDC $SDC; \
    set VCD $OUT/gl_sdf/power/activity.vcd; set OUT_DIR $OUT/power_vcd; source $SYN/power_vcd.tcl; exit" \
    < /dev/null > stdout.log 2>&1; rm -rf fv )
rm -f gl_*/power/activity.vcd
gzip -f "$NET" "$SDF"
cat verdicts.txt
echo "nominal: $(grep -m1 'Path 1:' signoff/timing.nominal.rpt)"
echo "modeled: $(grep -m1 'Path 1:' signoff/timing.modeled.rpt)"
grep -E '^Project_Top' syn/reports/area.rpt; grep Subtotal power_vcd/power_vcd.rpt
