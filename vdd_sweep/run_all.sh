#!/bin/bash
# Run the VDD sweep for every unit and candidate (baseline + vdd_sweep/candidates/<unit>/*/*), in parallel.
# usage: vdd_sweep/run_all.sh <out_dir> [vdd ...]
#   <out_dir>/<unit>/<candidate>/        one run_vdd_sweep.sh run each (log: <out_dir>/<unit>/<candidate>.log)
#   <out_dir>/vdd_sweep_results.csv      all points merged
#   <out_dir>/points/<unit>/<candidate>/ the files kept in vdd_sweep/results/points (rtl.txt, sweep.csv and,
#                                        per VDD, the Genus reports and gls_result.txt; no logs or netlists)
# To publish a run: rm -rf vdd_sweep/results/points && cp -r <out_dir>/points <out_dir>/vdd_sweep_results.csv vdd_sweep/results/
# Exit code: number of candidates that failed. Each running candidate keeps a ~200 MB RTL VCD, so put
# <out_dir> on scratch disk, not in your home directory.
HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
[ $# -ge 1 ] || { sed -n 2,10p "$0"; exit 2; }
OUT=$1; shift
mkdir -p "$OUT"; OUT=$(readlink -f "$OUT")
jobs=(); pids=()
for unit in adder alu register_file; do
  for cand in baseline $(cd "$HERE/candidates/$unit" && ls -d */*/ | sed 's#/$##'); do
    j=$unit/$cand; mkdir -p "$(dirname "$OUT/$j")"
    rm -f "$OUT/$j/sweep.csv"                  # never merge a stale result
    "$HERE/run_vdd_sweep.sh" $unit $cand "$OUT/$j" "$@" > "$OUT/$j.log" 2>&1 &
    jobs+=("$j"); pids+=($!)
  done
done

failed=0; first=1; : > "$OUT/vdd_sweep_results.csv"; rm -rf "$OUT/points"
for i in "${!jobs[@]}"; do
  j=${jobs[$i]}
  if ! wait ${pids[$i]} || [ ! -f "$OUT/$j/sweep.csv" ]; then
    echo "FAILED $j (see $OUT/$j.log)" >&2; failed=$((failed+1)); continue
  fi
  if [ $first = 1 ]; then cat "$OUT/$j/sweep.csv"; first=0; else tail -n +2 "$OUT/$j/sweep.csv"; fi >> "$OUT/vdd_sweep_results.csv"
  P=$OUT/points/$j; mkdir -p "$P"; cp "$OUT/$j/rtl.txt" "$OUT/$j/sweep.csv" "$P/"
  for d in "$OUT/$j"/v*/; do
    p=$P/$(basename "$d"); mkdir -p "$p"
    for r in timing area gates qor power_vcd; do cp "$d/reports/$r.rpt" "$p/" 2>/dev/null; done
    cp "$d/gls_result.txt" "$p/" 2>/dev/null
    sed -i -E 's/^(Hostname[[:space:]]+).*/\1(redacted)/' "$p/qor.rpt" 2>/dev/null
  done
done
echo "$(($(wc -l < "$OUT/vdd_sweep_results.csv") - 1)) points from $((${#jobs[@]} - failed)) of ${#jobs[@]} candidates in $OUT/vdd_sweep_results.csv"
exit $failed
