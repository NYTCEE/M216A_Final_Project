#!/bin/bash
# Low-VDD sweep of one functional unit (equivalent-timing-target method, project spec p.7).
#
# usage: vdd_sweep/run_vdd_sweep.sh <unit> <candidate> <out_dir> [vdd ...]
#   unit       adder | alu | register_file
#   candidate  baseline, or a directory under vdd_sweep/candidates/<unit>/ (e.g. a3_lowpower/D_noinreg_behav)
#   out_dir    new directory for this run; one CSV row per VDD point in <out_dir>/sweep.csv
#   vdd        supply points (default 0.80 0.75 ... 0.40); each must be a row of syn/lowvdd/vdd_curve.csv
# Several sweeps can run at once: Genus and xrun jobs share slot pools (GENUS_SLOTS, SIM_SLOTS) through
# lock files in $LOCKS. vdd_sweep/run_all.sh runs every candidate.
#
# Method
#   k(V) = FO4 delay(V) / delay(0.8 V) from syn/lowvdd/vdd_curve.csv (HSPICE, N16ADFP TT, 25 C, SVT column).
#   The unit is synthesized alone (Genus, TT 0.8 V library, hierarchy flattened, I/O delay 0) at the
#   0.8 V-equivalent clock 580/k + 20 ps with 20 ps uncertainty, i.e. 580/k ps of 0.8 V logic per cycle.
#   Power: the 300-request Project_Top_tb +POWER workload (RTL VCD, 600 ps clock) annotated on the unit
#   netlist with the clock set back to 600 ps; nominal (0.8 V library) power, then modeled at V:
#   dynamic x (V/0.8)^2, leakage x the SPICE LVT leakage factor.
#
# RTL set: the repository baseline (filelists/baseline.f) split into one file per module; every module
# defined in the candidate directory replaces the baseline module of the same name (extra modules are added).
#
# Checks
#   RTL, once: the unit's module testbench, Project_Top_tb and the +POWER workload must pass. The FU-level
#   testbench (adder_fu_tb, alu_fu_tb) is also run and recorded in rtl.txt, but does not stop the sweep: it
#   enforces stricter rules than the spec (alu_fu_tb rejects a result that is X between reset and the first op).
#   Each VDD point: Project_Top_tb with the synthesized unit netlist in place of the unit RTL (zero delay).
#   The sweep stops at the first VDD that misses timing.
# Needs genus and xrun on PATH (source the class tool setup, or set TOOL_SETUP=<file>).
REPO=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
CURVE=$REPO/syn/lowvdd/vdd_curve.csv
CELLS=${CELL_MODELS:-/w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/IP/stdcell/N16ADFP_StdCell/VERILOG/N16ADFP_StdCell.v}
LOCKS=${LOCKS:-/tmp/vdd_sweep_locks_$USER}
GENUS_SLOTS=${GENUS_SLOTS:-6}; SIM_SLOTS=${SIM_SLOTS:-8}
[ $# -ge 3 ] || { sed -n 2,10p "$0"; exit 2; }
MOD=$1; CANDNAME=$2; OUT=$3; shift 3
VDDS=${*:-"0.80 0.75 0.70 0.65 0.60 0.55 0.50 0.45 0.40"}

case $MOD in
  adder)         UNIT=adder_fu;      INST=u_adder; UNIT_MODS="adder_fu adder_64 cla_64_unit"
                 TBS="adder/adder_64_tb.v:adder_64_tb"; INFO_TBS="adder/adder_fu_tb.v:adder_fu_tb" ;;
  alu)           UNIT=alu_fu;        INST=u_alu;   UNIT_MODS="alu_fu ALU"
                 TBS="alu/ALU_tb.v:ALU_tb";             INFO_TBS="alu/alu_fu_tb.v:alu_fu_tb" ;;
  register_file) UNIT=register_file; INST=u_reg;   UNIT_MODS="register_file"
                 TBS="register_file/register_file_tb.v:register_file_tb"; INFO_TBS="" ;;
  *) echo "unknown unit $MOD (adder | alu | register_file)"; exit 2 ;;
esac
if [ "$CANDNAME" = baseline ]; then CAND=""
else CAND=$REPO/vdd_sweep/candidates/$MOD/$CANDNAME; [ -d "$CAND" ] || { echo "no candidate $CAND"; exit 2; }; fi

[ -n "$TOOL_SETUP" ] && source "$TOOL_SETUP" >/dev/null 2>&1
command -v genus >/dev/null || { echo "genus not on PATH"; exit 2; }
[ -n "$XCELIUM_BIN" ] && XCELIUM_BIN=$(readlink -f "$XCELIUM_BIN")
# The class tool setup puts Modus first on PATH; its xrun wrapper cannot start the 64-bit simulator.
xrun -64bit -version >/dev/null 2>&1 || export PATH=${XCELIUM_BIN:-/w/apps4/Cadence/XCELIUM2403_1/tools/bin}:$PATH
xrun -64bit -version >/dev/null 2>&1 || { echo "xrun -64bit does not start (set XCELIUM_BIN to the Xcelium tools/bin)"; exit 2; }
if [ -e "$OUT" ]; then
  [ -f "$OUT/.vdd_sweep" ] || { echo "$OUT exists and was not created by this script; not touching it"; exit 2; }
  rm -rf "$OUT"
fi
mkdir -p "$OUT" "$LOCKS"; OUT=$(readlink -f "$OUT"); LOCKS=$(readlink -f "$LOCKS"); CELLS=$(readlink -f "$CELLS")
[ -n "$LIB_PATH" ] && LIB_PATH=$(readlink -f "$LIB_PATH")
touch "$OUT/.vdd_sweep"; cd "$OUT"

# ---- RTL set: one file per module ----
# Each file must hold only modules (each starting with "module" at the start of a line) and comments;
# anything else outside a module (`define, `timescale, attributes) is reported as an error.
split_modules() {  # split_modules <dest_dir> <files...>
  local d=$1; shift; mkdir -p "$d"
  awk -v d="$d" '
    /^[ \t]*module[ \t]/ { n = $2; sub(/[^A-Za-z0-9_$].*/, "", n)
                           if (n in seen) { print "duplicate module " n > "/dev/stderr"; bad = 1; exit 1 }
                           seen[n] = 1; f = d "/" n ".v" }
    f == "" && $0 !~ /^[ \t]*((\/\/|\/\*|\*).*)?$/ { print FILENAME ":" FNR ": text outside a module: " $0 > "/dev/stderr"; bad = 1 }
    f != "" { print > f }
    /^[ \t]*endmodule/ { if (f != "") close(f); f = "" }
    END { exit bad }' "$@"
}
( cd "$REPO" && split_modules "$OUT/rtl/base" $(grep -vE '^\s*(#|//|$)' filelists/baseline.f) ) || exit 1
mkdir -p rtl/set; cp rtl/base/*.v rtl/set/
if [ -n "$CAND" ]; then split_modules rtl/cand "$CAND"/*.v || exit 1; cp rtl/cand/*.v rtl/set/; fi
FILES=$(ls "$OUT"/rtl/set/*.v)
SYN_FILES=$(echo "$FILES" | grep -v '/Project_Top\.v$' | tr '\n' ' ')
OTHER=""                                   # gate-level set: baseline modules outside the unit
for f in rtl/base/*.v; do
  m=$(basename "$f" .v); echo " $UNIT_MODS " | grep -q " $m " || OTHER="$OTHER $OUT/rtl/set/$m.v"
done
{ echo "candidate $CANDNAME"; for f in $FILES; do echo "$(basename $f) $( [ -f rtl/cand/$(basename $f) ] && echo candidate || echo baseline)"; done; } > rtl/sources.txt

slot() {  # slot <pool> <n> <cmd...>: run cmd when one of n slots of the pool is free
  local pool=$1 n=$2; shift 2
  while :; do
    for i in $(seq 1 $n); do
      ( flock -n 9 || exit 99; "$@" ) 9>"$LOCKS/$pool.$i"; rc=$?
      [ $rc -ne 99 ] && return $rc
    done
    sleep 4
  done
}
sim() {  # sim <dir> <top> <files...>  (extra xrun args in SIMARGS); retries while no license
  local d=$1 top=$2; shift 2; mkdir -p "$d"
  for try in 1 2 3 4 5 6; do
    ( cd "$d" && slot xrun $SIM_SLOTS xrun -64bit -sv -timescale 1ps/1ps -access +r -vlog_ext +.vg "$@" -top $top \
        -xmlibdirname xcelium.d -l sim.log $SIMARGS -exit -input <(echo "run 100 ms; exit") > /dev/null 2>&1 )
    grep -q NOLICN "$d/sim.log" 2>/dev/null || break; sleep 20
  done
  rm -rf "$d/xcelium.d"
}
verdict() {  # same rule as sim/run_sim.sh (on the log without this run's paths)
  if [ ! -f "$1" ]; then echo MISSING
  elif sed -e "s#$OUT##g" -e "s#$REPO##g" "$1" | grep -qE '\*[EF],|FAIL|Fatal|Timeout|timed out'; then echo FAIL
  elif grep -qE '^PASS|^RESULT PASS' "$1"; then echo PASS
  else echo NO_PASS_LINE; fi
}

# ---- RTL checks and workload VCD (once) ----
: > rtl.txt; ALL=PASS
for tb in $TBS; do
  SIMARGS="" sim rtl_${tb##*:} ${tb##*:} $FILES "$REPO/${tb%%:*}"; v=$(verdict rtl_${tb##*:}/sim.log)
  echo "rtl ${tb##*:} $v" >> rtl.txt; [ "$v" = PASS ] || ALL=FAIL
done
SIMARGS="" sim rtl_top Project_Top_tb $FILES "$REPO/Project_Top/Project_Top_tb.v"; v=$(verdict rtl_top/sim.log)
echo "rtl Project_Top_tb $v" >> rtl.txt; [ "$v" = PASS ] || ALL=FAIL
SIMARGS="+POWER +VCD=$OUT/activity.vcd" sim rtl_power Project_Top_tb $FILES "$REPO/Project_Top/Project_Top_tb.v"
v=$(verdict rtl_power/sim.log); echo "rtl Project_Top_tb_power $v" >> rtl.txt; [ "$v" = PASS ] || ALL=FAIL
[ -s activity.vcd ] || { echo "rtl activity.vcd MISSING" >> rtl.txt; ALL=FAIL; }
for tb in $INFO_TBS; do
  SIMARGS="" sim rtl_${tb##*:} ${tb##*:} $FILES "$REPO/${tb%%:*}"
  echo "info ${tb##*:} $(verdict rtl_${tb##*:}/sim.log)" >> rtl.txt
done
cat rtl.txt
[ $ALL = PASS ] || { echo "RTL check failed: sweep skipped"; rm -f activity.vcd; exit 1; }

echo "module,candidate,vdd,k,syn_period_ps,timing,slack_ps,data_path_ps,area_um2,cells,seq_cells,int_uW,sw_uW,leak_uW,total_nom_uW,dyn_scale,leak_scale,dyn_mod_uW,leak_mod_uW,total_mod_uW,gls_top,vcd_flop_annot_pct" > sweep.csv
for V in $VDDS; do
  read k lf <<< "$(awk -F, -v v=$V 'NR>1 && $1+0==v+0 {print $2, $3}' "$CURVE")"
  [ -z "$k" ] && { echo "no curve point for $V V"; continue; }
  P=$(awk -v k=$k 'BEGIN{printf "%.1f", 580/k + 20}')
  d=v$V; mkdir -p $d; cd $d
  slot genus $GENUS_SLOTS genus -no_gui -log genus -execute "set DESIGN $UNIT; set RTL_FILES {$SYN_FILES}; \
    set CLK_PORT clk; set CLK_PERIOD [expr {$P/1000.0}]; set CLK_UNC 0.02; set UNGROUP both; set WRITE_OUT 1; \
    $( [ -n "$LIB_PATH" ] && echo "set LIB_PATH $LIB_PATH;" ) source $REPO/syn/synth.tcl; \
    create_clock -name clk -period 0.6 [get_ports clk]; \
    read_vcd -static -vcd_scope Project_Top_tb.dut.$INST $OUT/activity.vcd; \
    report_power > reports/power_vcd.rpt; puts EVAL_POWER_DONE; exit" < /dev/null > stdout.log 2>&1
  rm -rf fv outputs/*.sdf
  R=reports
  tline=$(grep -m1 -oE 'Path 1: (MET|VIOLATED) \(-?[0-9]+ ps\)' $R/timing.rpt 2>/dev/null)
  tstat=$(echo "$tline" | grep -oE 'MET|VIOLATED'); slack=$(echo "$tline" | grep -oE '\-?[0-9]+ ps' | grep -oE '\-?[0-9]+')
  dpath=$(grep -m1 'Data Path:-' $R/timing.rpt 2>/dev/null | awk '{print $3}')
  area=$(awk -v u=$UNIT '$1 ~ "^"u {print $3; exit}' $R/area.rpt 2>/dev/null)
  cells=$(awk -v u=$UNIT '$1 ~ "^"u {print $2; exit}' $R/area.rpt 2>/dev/null)
  flops=$(grep -m1 -E '^sequential' $R/gates.rpt 2>/dev/null | awk '{print $2}')
  read pint psw pleak ptot <<< "$(grep Subtotal $R/power_vcd.rpt 2>/dev/null | awk '{printf "%.3f %.3f %.3f %.3f", $3*1e6, $4*1e6, $2*1e6, $5*1e6}')"
  annot=$(awk '/Annotation Report/ {f=1} f && $1=="Flop" {print $6; exit}' stdout.log | tr -d '%')
  ERR=""
  if [ -z "$tstat" ] || [ -z "$ptot" ]; then  # Genus or the power step failed: no numbers, stop
    tstat=${tstat:-ERROR}; ERR=1; echo "Genus or power failed at $V V (see $OUT/$d/stdout.log)"
  fi
  G=FAIL                                   # gate-level Project_Top_tb with this netlist (zero delay)
  if [ -f outputs/$UNIT.vg ]; then
    SIMARGS="-delay_mode zero -notimingchecks" sim gls Project_Top_tb "$CELLS" $OTHER "$PWD/outputs/$UNIT.vg" \
      "$REPO/Project_Top/Project_Top_tb.v"
    G=$(verdict gls/sim.log); grep -m1 -E '^PASS|^FAIL' gls/sim.log > gls_result.txt
    gzip -f outputs/$UNIT.vg
  fi
  cd ..
  awk -v m=$MOD -v c="$CANDNAME" -v V=$V -v k=$k -v P=$P -v t="$tstat" -v s="$slack" \
      -v dp="$dpath" -v a="$area" -v ce="$cells" -v fl="$flops" -v pi="$pint" -v ps="$psw" -v pl="$pleak" -v pt="$ptot" \
      -v lf=$lf -v g=$G -v an="$annot" 'BEGIN{ds=(V/0.8)^2; dm=(pi+ps)*ds; lm=pl*lf
      dms = lms = tms = ""; if (pt != "") { dms = sprintf("%.1f", dm); lms = sprintf("%.2f", lm); tms = sprintf("%.1f", dm+lm) }
      printf "%s,%s,%.2f,%.3f,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%.3f,%.3f,%s,%s,%s,%s,%s\n",
      m,c,V,k,P,t,s,dp,a,ce,fl,pi,ps,pl,pt,ds,lf,dms,lms,tms,g,an}' >> sweep.csv
  tail -1 sweep.csv
  [ -n "$ERR" ] && break
  [ "$tstat" = MET ] || { echo "timing missed at $V V: stopping"; break; }
done
rm -f activity.vcd
