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
| 64-bit Adder | 0.80 | 183.928 | 533 | 28 | 310.347 | 6.087 | 7.883 | 324.317 |
| 8-bit ALU | 0.80 | 130.378 | 394 | 184 | 91.584 | 6.762 | 4.751 | 103.097 |
| REG 16x16 | 0.80 | 434.627 | 200 | 368 | 1268.840 | 1.060 | 16.545 | 1286.445 |
| FIFO | 0.80 | 579.675 | 291 | 253 | 2030.560 | 35.414 | 23.799 | 2089.773 |
| Dispatcher | 0.80 | 200.154 | 402 | 150 | 658.429 | 13.405 | 8.173 | 680.007 |
| Power Controller | 0.80 | 20.425 | 414 | 146 | 55.237 | 8.430 | 0.848 | 64.515 |
| Other Logic | 0.80 | 0.933 | — | — | 0.183 | 501.930 | 0.061 | 502.174 |
| **Total** |  | 1550.120 | 533 | 28 | 4415.180 | 573.087 | 62.060 | 5050.327 |

## Optimized, modeled at the selected per-block VDD

Delay/slack: timing with per-block cell-delay derates k(V), 600 ps clock, 20 ps uncertainty. Power: dynamic × (V/0.8)², leakage × SPICE factor.

| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |
|---|---|---|---|---|---|---|---|---|
| 64-bit Adder | 0.80 | 183.928 | 533 | 28 | 310.347 | 6.087 | 7.883 | 324.317 |
| 8-bit ALU | 0.80 | 130.378 | 394 | 184 | 91.584 | 6.762 | 4.751 | 103.097 |
| REG 16x16 | 0.80 | 434.627 | 200 | 368 | 1268.840 | 1.060 | 16.545 | 1286.445 |
| FIFO | 0.80 | 579.675 | 291 | 253 | 2030.560 | 35.414 | 23.799 | 2089.773 |
| Dispatcher | 0.80 | 200.154 | 402 | 150 | 658.429 | 13.405 | 8.173 | 680.007 |
| Power Controller | 0.80 | 20.425 | 414 | 146 | 55.237 | 8.430 | 0.848 | 64.515 |
| Other Logic | 0.80 | 0.933 | — | — | 0.183 | 501.930 | 0.061 | 502.174 |
| **Total** |  | 1550.120 | 533 | 28 | 4415.180 | 573.087 | 62.060 | 5050.327 |

## Summary

| Metric | Baseline | Optimized (nominal lib) | Optimized (modeled VDD) |
|---|---|---|---|
| Total area (µm²) | 1887.857 | 1550.120 (-17.9%) | same |
| Total power (µW) | 5726.1 | 5050.3 (-11.8%) | 5050.3 (-11.8%) |
| Energy / request (pJ) | 50.41 | 44.46 | 44.46 |
| Worst slack (ps) | 152 | 28 | 28 |
| Worst data path (ps) | 392 | 533 | 533 |

## Per-FU execution latency and selected supply

Latency = rising edge that samples start to rising edge where the dispatcher samples done (Project_Top_tb). Equivalent period = 580 ps / k(V) + 20 ps, k from lowvdd/vdd_curve.csv (HSPICE FO4, SVT; the lecture curve was not available).

| FU | Latency baseline (cycles) | Latency optimized (cycles) | Optimized VDD (V) | k(V) | Equivalent 0.8 V period (ps) |
|---|---|---|---|---|---|
| 64-bit Adder | 2 | 2 | 0.80 | 1.0000 | 600.0 |
| 8-bit ALU | 2 | 2 | 0.80 | 1.0000 | 600.0 |
| REG 16x16 | 1 | 1 | 0.80 | 1.0000 | 600.0 |
