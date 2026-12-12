#!/bin/bash
# Synthesize Project_Top with Cadence Genus 21.1 (TT 0p8v 25C, 600 ps clock, 20 ps uncertainty,
# I/O delay 0, hierarchy kept, no clock gating, no power-driven optimization).
#   syn/run_syn.sh baseline  <out_dir>
#   syn/run_syn.sh optimized <out_dir> u_adder=0.50 u_alu=0.60 u_reg=0.50
# inst=vdd: low-VDD model for that FU. Mapping is steered with set_max_delay to the equivalent
# 0.8 V period (580 ps / k(V) + 20 ps, k from syn/lowvdd/vdd_curve.csv), then syn/lowvdd_post.tcl
# removes the steering, derates the block's leaf cells by k and re-checks timing.
# Output: <out_dir>/syn/{reports,outputs}/ (netlist .vg, .sdf, clean .sdc), genus.log, stdout.log
REPO=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd); SYN=$REPO/syn
CURVE=$SYN/lowvdd/vdd_curve.csv
[ $# -ge 2 ] || { sed -n 2,9p "$0"; exit 2; }
SET=$1; OUT=$2; shift 2
LIST=$REPO/filelists/$SET.f; [ -f "$LIST" ] || { echo "no file list $LIST"; exit 2; }
RTL=$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' -e "s#^#$REPO/#" "$LIST" | tr '\n' ' ')
STEER=""; LOWVDD=""
for iv in "$@"; do
  inst=${iv%%=*}; v=${iv#*=}
  k=$(awk -F, -v v="$v" 'NR>1 && $1+0==v+0 {print $2}' "$CURVE")
  [ -z "$k" ] && { echo "no curve point for $v"; exit 2; }
  P=$(awk -v k="$k" 'BEGIN{printf "%.4f", (580/k + 20)/1000}')
  STEER="$STEER set_max_delay $P -to [filter_collection [all_registers] \"full_name=~$inst/*\"];"
  LOWVDD="$LOWVDD {$inst $k}"
  echo "$inst vdd=$v k=$k equivalent_period_ns=$P"
done
[ -n "$TOOL_SETUP" ] && source "$TOOL_SETUP" >/dev/null 2>&1
command -v genus >/dev/null || { echo "genus not on PATH (source the tool setup or set TOOL_SETUP)"; exit 2; }
# only ever delete a directory this script created
if [ -e "$OUT" ]; then
  [ -f "$OUT/.run_syn" ] || { echo "$OUT exists and is not a run_syn output; refusing to delete it"; exit 2; }
  rm -rf "$OUT"
fi
mkdir -p "$OUT/syn" && OUT=$(readlink -f "$OUT") && touch "$OUT/.run_syn"
printf "%s\n" "$@" > "$OUT/vdd_map.txt"
sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$LIST" > "$OUT/files.txt"
cd "$OUT/syn" && genus -no_gui -log genus -execute "set DESIGN Project_Top; set RTL_FILES {$RTL}; \
  set CLK_PORT clk; set CLK_PERIOD 0.6; set CLK_UNC 0.02; set IO_FRAC 0.0; set UNGROUP none; set WRITE_OUT 0; \
  set PRE_SYN_HOOK {$STEER}; \
  source $SYN/synth.tcl; \
  file rename -force reports/timing.rpt reports/timing.steered.rpt; \
  set LOWVDD {$LOWVDD}; if {[llength \$LOWVDD]} { source $SYN/lowvdd_post.tcl }; \
  file mkdir outputs; write_hdl > outputs/Project_Top.vg; \
  reset_timing_derate; write_sdf -setuphold split -recrem split > outputs/Project_Top.sdf; \
  puts TOP_SYN_DONE; exit" < /dev/null > stdout.log 2>&1
rm -rf fv
grep -q TOP_SYN_DONE stdout.log || { echo "Genus failed, see $OUT/syn/stdout.log"; exit 1; }
mkdir -p outputs && cp "$SYN/constraints.sdc" outputs/Project_Top.sdc   # clean SDC for downstream STA/power
grep -m1 'Path 1:' reports/timing.steered.rpt
[ -f reports/timing.modeled_insyn.rpt ] && grep -m1 'Path 1:' reports/timing.modeled_insyn.rpt
grep -E '^Project_Top' reports/area.rpt
