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
| 64-bit Adder | 0.80 | 184.499 | 516 | 45 | 329.160 | 19.884 | 7.971 | 357.015 |
| 8-bit ALU | 0.80 | 129.600 | 391 | 187 | 92.433 | 7.137 | 4.698 | 104.268 |
| REG 16x16 | 0.80 | 434.627 | 199 | 369 | 1269.060 | 1.230 | 16.544 | 1286.834 |
| FIFO | 0.80 | 579.675 | 434 | 110 | 2035.500 | 37.199 | 23.801 | 2096.499 |
| Dispatcher | 0.80 | 205.235 | 383 | 194 | 820.225 | 54.537 | 8.964 | 883.726 |
| Power Controller | 0.80 | 20.529 | 273 | 283 | 52.239 | 7.676 | 0.795 | 60.710 |
| Other Logic | 0.80 | 0.931 | — | — | 1.593 | 502.066 | 0.061 | 503.721 |
| **Total** |  | 1555.096 | 516 | 45 | 4600.210 | 629.729 | 62.834 | 5292.773 |

## Optimized, modeled at the selected per-block VDD

Delay/slack: timing with per-block cell-delay derates k(V), 600 ps clock, 20 ps uncertainty. Power: dynamic × (V/0.8)², leakage × SPICE factor.

| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |
|---|---|---|---|---|---|---|---|---|
| 64-bit Adder | 0.80 | 184.499 | 516 | 45 | 329.160 | 19.884 | 7.971 | 357.015 |
| 8-bit ALU | 0.80 | 129.600 | 391 | 187 | 92.433 | 7.137 | 4.698 | 104.268 |
| REG 16x16 | 0.80 | 434.627 | 199 | 369 | 1269.060 | 1.230 | 16.544 | 1286.834 |
| FIFO | 0.80 | 579.675 | 434 | 110 | 2035.500 | 37.199 | 23.801 | 2096.499 |
| Dispatcher | 0.80 | 205.235 | 383 | 194 | 820.225 | 54.537 | 8.964 | 883.726 |
| Power Controller | 0.80 | 20.529 | 273 | 283 | 52.239 | 7.676 | 0.795 | 60.710 |
| Other Logic | 0.80 | 0.931 | — | — | 1.593 | 502.066 | 0.061 | 503.721 |
| **Total** |  | 1555.096 | 516 | 45 | 4600.210 | 629.729 | 62.834 | 5292.773 |

## Summary

| Metric | Baseline | Optimized (nominal lib) | Optimized (modeled VDD) |
|---|---|---|---|
| Total area (µm²) | 1887.857 | 1555.096 (-17.6%) | same |
| Total power (µW) | 5726.1 | 5292.8 (-7.6%) | 5292.8 (-7.6%) |
| Energy / request (pJ) | 50.41 | 46.60 | 46.60 |
| Worst slack (ps) | 152 | 45 | 45 |
| Worst data path (ps) | 392 | 516 | 516 |

## Per-FU execution latency and selected supply

Latency = rising edge that samples start to rising edge where the dispatcher samples done (Project_Top_tb). Equivalent period = 580 ps / k(V) + 20 ps, k from lowvdd/vdd_curve.csv (HSPICE FO4, SVT; the lecture curve was not available).

| FU | Latency baseline (cycles) | Latency optimized (cycles) | Optimized VDD (V) | k(V) | Equivalent 0.8 V period (ps) |
|---|---|---|---|---|---|
| 64-bit Adder | 2 | 2 | 0.80 | 1.0000 | 600.0 |
| 8-bit ALU | 2 | 2 | 0.80 | 1.0000 | 600.0 |
| REG 16x16 | 1 | 1 | 0.80 | 1.0000 | 600.0 |
