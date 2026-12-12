# Project_Top: baseline vs optimized (low-VDD FUs)

## Baseline: verification

```
rtl adder_64_tb PASS
rtl ALU_tb PASS
rtl register_file_tb PASS
rtl fifo_tb PASS
rtl dispatcher_tb PASS
rtl power_controller_tb PASS
rtl Project_Top_tb PASS
rtl alu_fu_tb PASS
rtl adder_fu_tb PASS
rtl Project_Top_tb_power PASS
gate_zero func PASS timing_checks=0
gate_zero power PASS timing_checks=0
gate_sdf func PASS timing_checks=0
gate_sdf power PASS timing_checks=0
```

Workload: 300 requests, 4402 cycles, 2.6412 µs

## Optimized: verification

```
rtl adder_64_tb PASS
rtl ALU_tb N/A (ALU.v not in optimized design)
rtl register_file_tb PASS
rtl fifo_tb PASS
rtl dispatcher_tb PASS
rtl power_controller_tb PASS
rtl Project_Top_tb PASS
rtl alu_fu_tb PASS
rtl adder_fu_tb PASS
rtl Project_Top_tb_power PASS
gate_zero func PASS timing_checks=0
gate_zero power PASS timing_checks=0
gate_sdf func PASS timing_checks=0
gate_sdf power PASS timing_checks=0
```

Workload: 300 requests, 4402 cycles, 2.6412 µs

## Baseline (all blocks 0.80 V, nominal library)

| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |
|---|---|---|---|---|---|---|---|---|
| 64-bit Adder | 0.80 | 391.651 | 241 | 287 | 955.592 | 7.317 | 17.314 | 980.224 |
| 8-bit ALU | 0.80 | 149.299 | 374 | 204 | 177.643 | 4.837 | 5.455 | 187.935 |
| REG 16x16 | 0.80 | 434.627 | 220 | 348 | 1269.020 | 1.263 | 16.541 | 1286.824 |
| FIFO | 0.80 | 576.253 | 392 | 152 | 2019.630 | 38.102 | 23.780 | 2081.512 |
| Dispatcher | 0.80 | 297.510 | 283 | 277 | 1039.900 | 29.518 | 11.941 | 1081.359 |
| Power Controller | 0.80 | 37.584 | 308 | 260 | 96.133 | 5.832 | 1.414 | 103.379 |
| Other Logic | 0.80 | 0.933 | — | — | 0.703 | 4.054 | 0.061 | 4.818 |
| **Total** |  | 1887.857 | 392 | 152 | 5558.620 | 90.924 | 76.506 | 5726.050 |

## Optimized, nominal library (every block evaluated at 0.80 V; real synthesis result)

| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |
|---|---|---|---|---|---|---|---|---|
| 64-bit Adder | 0.80 | 235.250 | 143 | 418 | 310.084 | 8.686 | 9.697 | 328.467 |
| 8-bit ALU | 0.80 | 135.251 | 287 | 281 | 92.611 | 7.480 | 4.786 | 104.877 |
| REG 16x16 | 0.80 | 435.145 | 133 | 418 | 1269.160 | 1.129 | 15.965 | 1286.254 |
| FIFO | 0.80 | 579.675 | 293 | 251 | 2030.560 | 35.429 | 23.799 | 2089.787 |
| Dispatcher | 0.80 | 205.286 | 342 | 211 | 657.779 | 14.334 | 8.743 | 680.856 |
| Power Controller | 0.80 | 20.218 | 349 | 211 | 55.555 | 8.471 | 0.833 | 64.859 |
| Other Logic | 0.80 | 0.932 | — | — | 0.191 | 507.262 | 0.061 | 507.514 |
| **Total** |  | 1611.757 | 349 | 211 | 4415.940 | 582.790 | 63.884 | 5062.614 |

## Optimized, modeled at the selected per-block VDD

Delay/slack: timing with per-block cell-delay derates k(V), 600 ps clock, 20 ps uncertainty. Power: dynamic × (V/0.8)², leakage × SPICE factor.

| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |
|---|---|---|---|---|---|---|---|---|
| 64-bit Adder | 0.50 | 235.250 | 443 | 117 | 121.127 | 3.393 | 3.962 | 128.482 |
| 8-bit ALU | 0.60 | 135.251 | 544 | 24 | 52.093 | 4.207 | 2.705 | 59.006 |
| REG 16x16 | 0.50 | 435.145 | 402 | 166 | 495.766 | 0.441 | 6.523 | 502.730 |
| FIFO | 0.80 | 579.675 | 293 | 251 | 2030.560 | 35.429 | 23.799 | 2089.787 |
| Dispatcher | 0.80 | 205.286 | 342 | 211 | 657.779 | 14.334 | 8.743 | 680.856 |
| Power Controller | 0.80 | 20.218 | 349 | 211 | 55.555 | 8.471 | 0.833 | 64.859 |
| Other Logic | 0.80 | 0.932 | — | — | 0.191 | 507.262 | 0.061 | 507.514 |
| **Total** |  | 1611.757 | 544 | 24 | 3413.071 | 573.537 | 46.627 | 4033.234 |

## Summary

| Metric | Baseline | Optimized (nominal lib) | Optimized (modeled VDD) |
|---|---|---|---|
| Total area (µm²) | 1887.857 | 1611.757 (-14.6%) | same |
| Total power (µW) | 5726.1 | 5062.6 (-11.6%) | 4033.2 (-29.6%) |
| Energy / request (pJ) | 50.41 | 44.57 | 35.51 |
| Worst slack (ps) | 152 | 211 | 24 |
| Worst data path (ps) | 392 | 349 | 544 |

## Per-FU execution latency and selected supply

Latency = rising edge that samples start to rising edge where the dispatcher samples done (Project_Top_tb). Equivalent period = 580 ps / k(V) + 20 ps, k from lowvdd/vdd_curve.csv (HSPICE FO4, SVT; the lecture curve was not available).

| FU | Latency baseline (cycles) | Latency optimized (cycles) | Optimized VDD (V) | k(V) | Equivalent 0.8 V period (ps) |
|---|---|---|---|---|---|
| 64-bit Adder | 2 | 2 | 0.50 | 3.5781 | 182.1 |
| 8-bit ALU | 2 | 2 | 0.60 | 1.8970 | 325.7 |
| REG 16x16 | 1 | 1 | 0.50 | 3.5781 | 182.1 |

## Clock-network power (read before comparing totals)

Genus reports the power of the ideal clock net only for designs with fewer than about 1,000 flip-flops (controlled test: 994 flops gives 530.9 µW, 1,004 flops gives 0). The optimized design has 934 flops, so its **Other Logic** switching of 507.262 µW is 503.409 µW of clock net plus 3.853 µW of top-level logic (`optimized/power/power_vcd.rpt`, `clock` row). The baseline has 1,153 flops, and its `clock` row is 0 (`baseline/power/power_vcd.rpt`). The totals above therefore compare an optimized total that includes clock power with a baseline total that does not.

Counted the same way in both designs:

| Convention | Baseline (µW) | Optimized, nominal lib (µW) | Optimized, modeled VDD (µW) | Energy / request, baseline / nominal / modeled (pJ) |
|---|---|---|---|---|
| As reported (mixed) | 5726.1 | 5062.6 (-11.6%) | 4033.2 (-29.6%) | 50.41 / 44.57 / 35.51 |
| Clock excluded from both (measured values only) | 5726.1 | 4559.2 (-20.4%) | 3529.8 (-38.4%) | 50.41 / 40.14 / 31.08 |
| Clock included in both (baseline clock estimated at 1,153 × 0.5341 µW = 615.8 µW) | 6341.9 | 5062.6 (-20.2%) | 4033.2 (-36.4%) | 55.83 / 44.57 / 35.51 |

The slides use the "clock excluded from both" row.
