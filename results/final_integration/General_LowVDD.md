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
| 64-bit Adder | 0.80 | 235.302 | 142 | 419 | 337.533 | 29.496 | 9.832 | 376.861 |
| 8-bit ALU | 0.80 | 135.821 | 287 | 281 | 93.099 | 7.888 | 4.799 | 105.785 |
| REG 16x16 | 0.80 | 435.871 | 150 | 418 | 1269.420 | 1.371 | 16.043 | 1286.834 |
| FIFO | 0.80 | 579.675 | 436 | 108 | 2035.300 | 37.130 | 23.799 | 2096.230 |
| Dispatcher | 0.80 | 207.204 | 377 | 200 | 829.711 | 54.629 | 9.274 | 893.614 |
| Power Controller | 0.80 | 20.218 | 286 | 270 | 55.450 | 8.565 | 0.834 | 64.849 |
| Other Logic | 0.80 | 0.932 | — | — | 1.587 | 502.920 | 0.061 | 504.568 |
| **Total** |  | 1615.023 | 436 | 108 | 4622.100 | 641.998 | 64.642 | 5328.740 |

## Optimized, modeled at the selected per-block VDD

Delay/slack: timing with per-block cell-delay derates k(V), 600 ps clock, 20 ps uncertainty. Power: dynamic × (V/0.8)², leakage × SPICE factor.

| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |
|---|---|---|---|---|---|---|---|---|
| 64-bit Adder | 0.50 | 235.302 | 441 | 120 | 131.849 | 11.522 | 4.017 | 147.388 |
| 8-bit ALU | 0.60 | 135.821 | 545 | 24 | 52.368 | 4.437 | 2.712 | 59.517 |
| REG 16x16 | 0.50 | 435.871 | 392 | 176 | 495.867 | 0.536 | 6.555 | 502.958 |
| FIFO | 0.80 | 579.675 | 436 | 108 | 2035.300 | 37.130 | 23.799 | 2096.230 |
| Dispatcher | 0.80 | 207.204 | 377 | 200 | 829.711 | 54.629 | 9.274 | 893.614 |
| Power Controller | 0.80 | 20.218 | 286 | 270 | 55.450 | 8.565 | 0.834 | 64.849 |
| Other Logic | 0.80 | 0.932 | — | — | 1.587 | 502.920 | 0.061 | 504.568 |
| **Total** |  | 1615.023 | 545 | 24 | 3602.132 | 619.738 | 47.253 | 4269.123 |

## Summary

| Metric | Baseline | Optimized (nominal lib) | Optimized (modeled VDD) |
|---|---|---|---|
| Total area (µm²) | 1887.857 | 1615.023 (-14.5%) | same |
| Total power (µW) | 5726.1 | 5328.7 (-6.9%) | 4269.1 (-25.4%) |
| Energy / request (pJ) | 50.41 | 46.91 | 37.59 |
| Worst slack (ps) | 152 | 108 | 24 |
| Worst data path (ps) | 392 | 436 | 545 |

## Per-FU execution latency and selected supply

Latency = rising edge that samples start to rising edge where the dispatcher samples done (Project_Top_tb). Equivalent period = 580 ps / k(V) + 20 ps, k from lowvdd/vdd_curve.csv (HSPICE FO4, SVT; the lecture curve was not available).

| FU | Latency baseline (cycles) | Latency optimized (cycles) | Optimized VDD (V) | k(V) | Equivalent 0.8 V period (ps) |
|---|---|---|---|---|---|
| 64-bit Adder | 2 | 2 | 0.50 | 3.5781 | 182.1 |
| 8-bit ALU | 2 | 2 | 0.60 | 1.8970 | 325.7 |
| REG 16x16 | 1 | 1 | 0.50 | 3.5781 | 182.1 |
