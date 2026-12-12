## ECE216A Project
#### Andy, Josh, Naomi, Omar

`Project_Top`: FIFO → dispatcher → 64-bit adder / 8-bit ALU / 16×16 register file, with a power controller.
Two designs share the same top-level module name and ports and the same testbenches: the **baseline** RTL and an
**optimized** RTL, which has its own top file (`opt_top/opt_Project_Top.v`).

### Repository layout
| Path | Contents |
|---|---|
| `adder/`, `alu/`, `register_file/`, `fifo/`, `dispatcher/`, `power_controller/`, `Project_Top/` | Baseline RTL and testbenches (`*_tb.v`). `Project_Top/Project_Top_tb.v` is the system-level self-checking bench. |
| `opt_adder/`, `opt_alu/`, `opt_fifo/`, `opt_dispatcher/`, `opt_power/`, `opt_top/` | Optimized RTL. With `register_file/register_file.v`, the `.v` files in these directories make up `filelists/optimized.f`; the testbenches are shared (`opt_power/Power_Syn.tcl` is a standalone block synthesis script whose numbers are not reported). `opt_dispatcher/opt_dispatcher.v` also defines a `dispatcher` wrapper (general mode, `SPECIALIZE_FUS=0`): in the optimized design only `dispatcher_tb` uses it; the General runs in `results/final_integration/` reach it through `Project_Top/Project_Top.v`. |
| `filelists/baseline.f`, `filelists/optimized.f` | The RTL of each design (same module names: never compile both sets together) |
| `sim/run_sim.sh`, `sim/results/` | Every testbench on both designs, with logs and `summary.txt` |
| `syn/` | Genus synthesis (`synth.tcl`, `constraints.sdc`, `run_syn.sh`), low-VDD model (`lowvdd_post.tcl`, `lowvdd/`), PPA flow (`run_ppa.sh`, `signoff_sta.tcl`, `power_vcd.tcl`, `summarize.py`) |
| `results/ppa/` | Baseline and optimized PPA reports (`RESULTS.md` plus the Genus reports of each design) |
| `results/final_integration/` | Runs of the final designs with `syn/run_ppa.sh`. `Specialized_LowVDD.md` is the submitted optimized design (the same reports as `results/ppa/`); `General_*.md` uses the same blocks with the original top file (`SPECIALIZE_FUS=0`); `*_08V.md` are syntheses without the low-VDD timing targets; `optimized/` and `optimized_08/` hold the earlier Dec 4 optimized design (`73b95ae`: optimized adder and shared add/sub ALU with the baseline FIFO, dispatcher, power controller and top); `vdd_sweep/` reruns the VDD sweep and adds the final ALU (119 points) |
| `vdd_sweep/` | Unit-level low-VDD sweep of the adder, ALU and register file (14 candidates, 112 points) that chose the supply voltages: scripts, candidate RTL, per-point reports and slide figures. See `vdd_sweep/README.md` |

### How to run
Source the class tool setup first (Xcelium 24.03, Genus 21.1), then from the repository root:
```
sim/run_sim.sh all                                   # all testbenches, baseline and optimized
syn/run_syn.sh baseline  runs/baseline               # synthesis only
syn/run_syn.sh optimized runs/opt u_adder=0.50 u_alu=0.60 u_reg=0.50
syn/run_ppa.sh baseline  runs/baseline               # synthesis + timing + gate-level workload + power
syn/run_ppa.sh optimized runs/opt u_adder=0.50 u_alu=0.60 u_reg=0.50
python3 syn/summarize.py runs/baseline runs/opt > results/ppa/RESULTS.md   # then re-append the "Clock-network power" section
```
Every xrun command needs `-sv -timescale 1ps/1ps` (the RTL has no `timescale); `sim/run_sim.sh` sets it.

### Conditions
TSMC N16ADFP, TT 0.8 V 25 °C library, 600 ps clock (1.667 GHz), 20 ps clock uncertainty, I/O delay 0,
hierarchy kept for per-block reporting, no clock gating. Power: Genus with the gate-level VCD of the
deterministic 300-request workload (4,402 cycles, 2.6412 µs, 100% annotation).

### Results

#### First run of the baseline design (Dec 1, 2026)
| Block | Area (µm²) | Delay (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) |
|---|---|---|---|---|---|
| 64-bit Adder | 371.589 | 513 | 953.017 | 7.272 | 15.179 |
| 8-bit ALU | 149.299 | 374 | 179.070 | 5.567 | 5.455 |
| REG 16x16 | 434.627 | 66 | 1,269.070 | 1.274 | 16.541 |
| FIFO | 576.253 | 399 | 2,058.250 | 45.890 | 23.780 |
| Dispatcher | 311.766 | 173 | 1,095.070 | 39.864 | 12.169 |
| Power Controller | 38.154 | 111 | 94.979 | 5.794 | 1.442 |
| Other Logic | 0.933 | N/A | 1.394 | 4.391 | 0.061 |
| **Total** | 1,882.621 | 513 | 5,650.850 | 110.052 | 74.627 |

Total power 5.836 mW, 51.376 pJ per request, worst setup slack +47 ps, 2,483 cells.

#### Baseline after the design changes (all blocks 0.80 V, from `results/ppa/RESULTS.md`)
As the design evolved, the baseline was rebuilt from the committed RTL with the scripted flow that also measures the
optimized design (`syn/run_ppa.sh`). That changed the numbers:
- **64-bit adder:** the first run used a behavioral `a + b + cin` adder; the baseline now uses the 3-level
  carry-lookahead adder in `adder/adder_64.v`. Synthesizing the baseline with a behavioral adder gives the first run's
  371.589 µm² and its 513 ps critical path (`u_adder/b_q_reg[0]` to `u_adder/sum_reg[63]`, +47 ps slack). The CLA
  is 391.651 µm² with a 241 ps path, so the design's worst path is now the FIFO's 392 ps (+152 ps slack).
- **Dispatcher:** the version committed on Nov 30 (`ce20e21`) does not compile in Genus or Xcelium (signals are used before they
  are declared), so the first run used a local copy that was never committed. The committed fix (`5d74e3e`) only
  moves the declarations and gives 297.510 µm² instead of 311.766 µm². The power controller moves from 38.154 to
  37.584 µm² with it, although its RTL is unchanged. An asynchronous reset on `resp_data` reproduces the first run's
  dispatcher to within 0.4 µm² (311.455 against 311.766 µm²), so the local copy probably had one.
- **Delay column:** the first run reported the worst path from a block's own registers to its own registers. This
  table reports the worst setup path ending at the block's registers, starting anywhere. That alone moves the
  register file from 66 to 220 ps and the power controller from 111 to 308 ps, because both paths now start outside
  the block.
- **Power:** the first run simulated the gate-level netlist in ModelSim; this flow uses Xcelium. Both simulations
  are zero-delay, but each simulator writes different zero-width glitches into the VCD, and Genus counts them as
  toggles. The design changes lower power by only about 5 µW; the simulator change accounts for the rest of the
  109.5 µW difference (5,835.5 to 5,726.1 µW, 51.38 to 50.41 pJ per request).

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

#### Optimized (adder 0.50 V, ALU 0.60 V, register file 0.50 V; other blocks 0.80 V)
Lowered supplies are modeled: cell delays derated by k(V) from an HSPICE FO4 curve (`syn/lowvdd/`; the lecture
curve was not available), dynamic power × (V/0.8)², leakage × the SPICE leakage factor.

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

The per-block table with every block at 0.80 V (same netlist) is in `results/ppa/RESULTS.md`.

#### Summary

| Metric | Baseline | Optimized (nominal lib) | Optimized (modeled VDD) |
|---|---|---|---|
| Total area (µm²) | 1887.857 | 1611.757 (-14.6%) | same |
| Total power, as reported (µW) | 5726.1 | 5062.6 (-11.6%) | 4033.2 (-29.6%) |
| Total power, clock net excluded from both (µW) | 5726.1 | 4559.2 (-20.4%) | 3529.8 (-38.4%) |
| Energy / request, as reported (pJ) | 50.41 | 44.57 | 35.51 |
| Energy / request, clock net excluded (pJ) | 50.41 | 40.14 | 31.08 |
| Worst slack (ps) | 152 | 211 | 24 |
| Worst data path (ps) | 392 | 349 | 544 |

Genus reports the power of the ideal clock net only for designs with fewer than about 1,000 flip-flops. The optimized
design (934 flops) therefore carries 503.4 µW of clock power in its Other Logic switching, and the baseline (1,153
flops) carries none. The "clock net excluded" rows compare like with like and are the numbers used on the slides; see
the end of `results/ppa/RESULTS.md`.

#### Per-FU latency and supply

Latency = rising edge that samples start to rising edge where the dispatcher samples done (Project_Top_tb). Equivalent period = 580 ps / k(V) + 20 ps, k from lowvdd/vdd_curve.csv (HSPICE FO4, SVT; the lecture curve was not available).

| FU | Latency baseline (cycles) | Latency optimized (cycles) | Optimized VDD (V) | k(V) | Equivalent 0.8 V period (ps) |
|---|---|---|---|---|---|
| 64-bit Adder | 2 | 2 | 0.50 | 3.5781 | 182.1 |
| 8-bit ALU | 2 | 2 | 0.60 | 1.8970 | 325.7 |
| REG 16x16 | 1 | 1 | 0.50 | 3.5781 | 182.1 |

### What changed in the optimized design
Block effects below are baseline → optimized with every block at 0.80 V (`results/ppa/RESULTS.md`).
- **Adder** (`opt_adder/`): input operand registers removed (the dispatcher holds the operands), result register
  made reset-less, and the 3-level CLA replaced by a behavioral `a + b + cin` so Genus picks the structure.
  391.651 → 235.250 µm², 980.2 → 328.5 µW. Modeled at 0.50 V.
- **ALU** (`opt_alu/opt_alu_fu.v`): operand registers removed, datapath written inline in `alu_fu` (`ALU.v` is not
  used) with a shared 9-bit add/sub, operands isolated with `pending` so the datapath only switches when its result
  is captured, registered result kept. 149.299 → 135.251 µm², 187.9 → 104.9 µW. Modeled at 0.60 V.
- **Register file:** RTL unchanged. Modeled at 0.50 V.
- **FIFO** (`opt_fifo/`): one-hot read and write bank pointers, a thermometer-coded occupancy register and an
  AND-OR head select. The worst path ending in the FIFO drops from 392 to 293 ps (the design's worst path, 349 ps,
  now starts at the FIFO's read-bank register and ends in the power controller), but area (576.253 → 579.675 µm²)
  and power (2081.5 → 2089.8 µW) do not improve.
- **Dispatcher** (`opt_dispatcher/`, `dispatcher_core` with `SPECIALIZE_FUS=1`): on a pop it loads only the fields
  the selected unit uses, its operand registers have no reset, and the adder's low operand bits are masked unless
  an add is selected. There is no 65-bit response register: in RESPOND, `resp_data` is taken from the selected
  unit's result register, which every unit holds until its next start. 297.510 → 205.286 µm², 1081.4 → 680.9 µW.
- **Power controller** (`opt_power/power_opt.v`): one shared state machine, a selected-unit register and one 4-bit
  wake-up counter replace the three per-unit controllers, because the dispatcher serves one request at a time. The
  per-unit `fu_active`/`fu_waking` outputs are unchanged; a wake request for a second unit while another is out of
  SLEEP would be ignored, which the dispatcher never does. 37.584 → 20.218 µm², 103.4 → 64.9 µW.
- **Top** (`opt_top/opt_Project_Top.v`): the same module header as `Project_Top/Project_Top.v`. It instantiates
  `dispatcher_core` directly and feeds the ALU from `small_a[7:0]`/`small_b` and the register file's write data from
  `small_a`.
- The optimized adder and ALU read their operands in the cycle after `start` instead of capturing them at the
  `start` edge. The internal FU interface is recommended, not mandatory (spec, Project_Top section), and the
  dispatcher holds every operand from the pop until the next request is popped.
- Trade-off: without input registers the adder evaluates when its operands load, before it is ACTIVE; its switching
  power is 8.7 µW against 7.3 µW in the baseline.
