#!/bin/bash
# RTL regression for the baseline and optimized designs (Cadence Xcelium 24.03).
#   sim/run_sim.sh [baseline|optimized|all]          (default: all)
# Needs xrun on PATH (source the class tool-setup first). Every bench is compiled with the
# design's file list from filelists/<set>.f; -timescale is required because the RTL has no
# `timescale, -sv because the benches use $fatal, -access +r so the +POWER VCD has signals.
# Logs: sim/results/<set>/<bench>.log, verdicts: sim/results/summary.txt. Exit code = #fails.
ROOT=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
OUT=${OUT:-$ROOT/sim/results}
SETS=${1:-all}; [ "$SETS" = all ] && SETS="baseline optimized"
# The class tool setup puts Modus first on PATH; its xrun wrapper cannot start the 64-bit simulator.
[ -n "$XCELIUM_BIN" ] && XCELIUM_BIN=$(readlink -f "$XCELIUM_BIN")
xrun -64bit -version >/dev/null 2>&1 || export PATH=${XCELIUM_BIN:-/w/apps4/Cadence/XCELIUM2403_1/tools/bin}:$PATH
xrun -64bit -version >/dev/null 2>&1 || { echo "xrun -64bit does not start (set XCELIUM_BIN to the Xcelium tools/bin)"; exit 99; }
BENCHES="adder/adder_64_tb alu/ALU_tb register_file/register_file_tb fifo/fifo_tb
         dispatcher/dispatcher_tb power_controller/power_controller_tb Project_Top/Project_Top_tb
         alu/alu_fu_tb adder/adder_fu_tb Project_Top/Project_Top_tb+POWER"
mkdir -p "$OUT"; : > "$OUT/summary.txt"; fails=0
for set in $SETS; do
  [ -f "$ROOT/filelists/$set.f" ] || { echo "unknown set $set"; exit 99; }
  mkdir -p "$OUT/$set"; W=$(mktemp -d)
  FILES=$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' -e "s#^#$ROOT/#" "$ROOT/filelists/$set.f")
  for tb in $BENCHES; do
    src=${tb%+POWER}; top=$(basename $src); args=""; name=$top
    [ "$tb" != "$src" ] && { args="+POWER +VCD=$W/activity.vcd"; name=${top}_power; }
    [ -f "$ROOT/$src.v" ] || { printf "%-10s %-22s %s\n" $set $name MISSING | tee -a "$OUT/summary.txt"; fails=$((fails+1)); continue; }
    # ALU_tb tests alu/ALU.v (Lab 2 ALU), which the optimized design does not instantiate; alu_fu_tb covers it
    if [ $set = optimized ] && [ $top = ALU_tb ]; then
      printf "%-10s %-22s %s\n" $set $name "N/A (ALU.v not in optimized design)" | tee -a "$OUT/summary.txt"; continue; fi
    log="$OUT/$set/$name.log"
    for try in 1 2 3 4 5; do   # retry only on a license checkout failure
      ( cd $W && xrun -64bit -sv -timescale 1ps/1ps -access +r $FILES "$ROOT/$src.v" -top $top $args \
          -xmlibdirname xcelium.d -l "$log" -exit -input <(echo "run 20 ms; exit") >/dev/null 2>&1 )
      grep -q 'NOLICN' "$log" || break; sleep 20
    done
    rm -f "$OUT/$set/$name.history"
    sed -i -e "s#$ROOT/##g" -e "s#$W/##g" -e "s#$OUT/##g" "$log"   # no checkout-specific paths in committed logs
    [ -f $W/register_file_dump.txt ] && mv $W/register_file_dump.txt "$OUT/$set/"
    if grep -qE '\*[EF],|FAIL|Fatal|Timeout|timed out' "$log"; then v=FAIL
    elif grep -qE '^PASS|^RESULT PASS' "$log"; then v=PASS
    else v="FAIL (no PASS line)"; fi
    [ "$v" = PASS ] || fails=$((fails+1))
    printf "%-10s %-22s %s\n" $set $name "$v" | tee -a "$OUT/summary.txt"
  done
  rm -rf $W
done
exit $fails
