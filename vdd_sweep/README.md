# Low-VDD sweep: adder, ALU, register file

Each functional unit was synthesized on its own at supply voltages from 0.80 V down in 0.05 V
steps, using the spec's equivalent-timing-target method (project description, "Low-Voltage
Optimization"). Each sweep stops at the first VDD that misses timing; 0.40 V is the lowest.
The sweep covers 14 design candidates and 112 VDD points. For every point it records timing, area
and power, and runs a functional check.

The sweep chose the supply voltages of the optimized design: adder 0.50 V, ALU 0.60 V and register
file 0.50 V. The full-design results at those voltages are in `../results/ppa/` and come from
`../syn/run_ppa.sh`, not from this sweep. Paths starting with `../` are relative to this folder;
commands are run from the repository root.

## Files

| Path | Contents |
|---|---|
| `results/vdd_sweep_results.csv` | All 112 points, one row each (columns below) |
| `results/points/<unit>/<candidate>/` | `rtl.txt` (RTL checks) and `sweep.csv` for that candidate. Each `v<VDD>/` folder holds the Genus reports of that point (`timing`, `area`, `gates`, `qor`, `power_vcd`) and `gls_result.txt` |
| `candidates/<unit>/<group>/<name>/` | RTL of each candidate (only the modules it replaces or adds) and `NOTES.md` |
| `run_vdd_sweep.sh` | Sweep of one unit and candidate |
| `run_all.sh` | All 14 candidates in parallel: merged CSV plus a `points/` tree in the layout of `results/` |
| `figures/` | Slide figures (`vdd_sweep_2d`, `vdd_sweep_3d`, `adder_structure` as PNG, SVG and PDF) and the two scripts that draw them from the CSV |
| `../syn/lowvdd/` | The delay/leakage-vs-VDD characterization: HSPICE decks (`fo4_svt.sp`, `fo4_lvt.sp`), raw measurements (`*.mt0.csv`) and the curve (`vdd_curve.csv`) |

## Method

### 1. Delay and leakage vs VDD (`../syn/lowvdd/`)
The lecture curve was not available, so the curve was measured in HSPICE: a fanout-of-4 inverter
(2-fin devices, L = 16 nm) with the N16ADFP TT models at 25 °C, VDD 0.40–0.90 V.
- **Delay factor** k(V) = tpd(V) / tpd(0.8 V), where tpd is the average of the rise and fall delays
  of a clean FO4 stage. The sweep uses the SVT devices, which slow down more than LVT at low VDD, so
  this is the conservative choice (about 97% of the synthesized cells are LVT).
- **Leakage factor** = V·I_leak(V) / (0.8 V·I_leak(0.8 V)): leakage power, with I_leak the supply
  current with the input held low (`ileak_lo`), from the LVT devices. Their leakage falls more
  slowly, which is also conservative. The `ileak_hi` column is not used: at several VDDs it catches
  switching current.

| VDD (V) | 0.80 | 0.75 | 0.70 | 0.65 | 0.60 | 0.55 | 0.50 | 0.45 | 0.40 |
|---|---|---|---|---|---|---|---|---|---|
| Delay factor k | 1.000 | 1.122 | 1.288 | 1.527 | 1.897 | 2.476 | 3.578 | 5.813 | 11.435 |
| Logic budget 580/k (ps) | 580.0 | 516.9 | 450.2 | 379.9 | 305.7 | 234.3 | 162.1 | 99.8 | 50.7 |
| Synthesis period 580/k + 20 (ps) | 600.0 | 536.9 | 470.2 | 399.9 | 325.7 | 254.3 | 182.1 | 119.8 | 70.7 |
| Dynamic power factor (V/0.8)² | 1.000 | 0.879 | 0.766 | 0.660 | 0.563 | 0.473 | 0.391 | 0.316 | 0.250 |
| Leakage factor (SPICE) | 1.000 | 0.873 | 0.760 | 0.657 | 0.565 | 0.483 | 0.409 | 0.342 | 0.283 |

### 2. Timing target
The clock stays at 600 ps with 20 ps uncertainty, so each path has 580 ps of real time. At a lower
VDD every gate of the unit is k times slower, so its logic, measured in the 0.8 V library, must fit
in **580/k**. The kit has no standard-cell library at the swept voltages (TT is characterized only
at 0.8 V), so the unit is synthesized at **580/k + 20 ps** with 20 ps uncertainty. The uncertainty
is not divided by k, because clock jitter and skew do not slow down with the unit's supply. The
spec's example, k = 1.25, gives 464 ps of logic and a 484 ps period. Genus applies the period in
whole ps (for example 119.8 → 120), so each point is within ±0.3 ps of 580/k + 20.

For a path launched and captured inside the unit (for example the ALU b2/c4 path pending_reg →
result_reg), the launching flop's clock-to-Q and the capturing flop's setup are inside the 580/k
budget, so they are scaled by k along with the logic. This assumes that flops slow down like the FO4
inverter. Paths that start at a unit input begin at t = 0, because I/O delay is 0. Examples are the
selected adder (cin → sum_reg) and register file (write → rdata_reg). On those paths the 0.8 V
launching flop and the dispatcher logic in front of the unit are not counted (see Limitation 2).

### 3. Each point
- **Synthesis:** Genus with the TT 0.8 V, 25 °C library (`../syn/synth.tcl`), with the unit
  synthesized alone (`adder_fu`, `alu_fu` or `register_file`). Hierarchy is flattened, I/O delay
  is 0 and all efforts are high. Slack is against the equivalent period.
- **Power:** the activity is the 300-request `Project_Top_tb +POWER` workload (RTL simulation VCD,
  4,402 cycles at 600 ps), annotated on the unit netlist with the clock set back to 600 ps.
  - Nominal power is the Genus result with the 0.8 V library.
  - Modeled power is dynamic × (V/0.8)² + leakage × the SPICE leakage factor.
- **Checks:**
  - RTL, once per candidate: the unit's module testbench (`adder_64_tb`, `ALU_tb` or
    `register_file_tb`), `Project_Top_tb` and the `+POWER` workload must pass.
  - For candidates that replace only `alu_fu` (b2/c4, b2/c5), `ALU_tb` exercises the unused
    baseline `ALU` module; their datapath is checked by `Project_Top_tb` and `alu_fu_tb`.
  - The FU-level testbench (`adder_fu_tb`, `alu_fu_tb`) is also run and recorded in `rtl.txt` as
    `info`, but does not stop the sweep, because it is stricter than the spec. `alu_fu_tb` rejects
    a result that is X between reset and the first operation, while the spec only requires reset to
    clear `done`. ALU b3/c4, whose result register has no reset, fails it for that reason only.
  - At every point: `Project_Top_tb` with the synthesized unit netlist in place of its RTL
    (zero delay, so this checks function only).
- **Stopping rule:** the sweep stops at the first VDD that misses timing.

The RTL of each run is the repository baseline (`filelists/baseline.f`), split into one file per
module. Every module defined in the candidate directory replaces the baseline module of the same
name, and modules with new names are added.

## Results

All 112 gate-level checks pass. In the table below, "Lowest passing VDD" is the lowest supply that
meets the equivalent period; area and modeled power are given at that point. Every candidate's
slack is 0 ps at its lowest passing point. Power is for the unit alone.

| Unit | Candidate | 0.80 V area (µm²) | 0.80 V power (µW) | Lowest passing VDD | Period (ps) | Area (µm²) | Modeled power (µW) | First failing VDD (slack) |
|---|---|---|---|---|---|---|---|---|
| Adder | baseline (3-level CLA, input and result registers) | 385.1 | 1070.9 | 0.50 | 182.1 | 458.5 | 429.7 | 0.45 (−45 ps) |
| Adder | a1/behav: `a+b+cin`, registers kept | 371.7 | 1070.1 | 0.50 | 182.1 | 423.1 | 421.4 | 0.45 (−31 ps) |
| Adder | a1/bk: Brent-Kung, registers kept | 376.4 | 1069.7 | 0.50 | 182.1 | 439.7 | 423.7 | 0.45 (−39 ps) |
| Adder | a2/c2: no input registers, reset-less result register (CLA) | 197.8 | 382.8 | 0.50 | 182.1 | 205.3 | 152.7 | 0.45 (−2 ps) |
| Adder | a2/c5: c2 plus operand isolation (CLA) | 182.8 | 382.9 | 0.50 | 182.1 | 197.1 | 153.5 | 0.45 (−6 ps) |
| Adder | **a3/D: c2 wrapper with `a+b+cin` (selected)** | 180.6 | 380.6 | 0.45 | 119.8 | 283.2 | 135.9 | 0.40 (−41 ps) |
| ALU | baseline | 149.3 | 211.0 | 0.55 | 254.3 | 166.5 | 101.2 | 0.50 (−3 ps) |
| ALU | b1/c1: shared add/sub core | 148.8 | 210.5 | 0.55 | 254.3 | 165.5 | 101.0 | 0.50 (−4 ps) |
| ALU | **b2/c4: no operand registers, pending-isolated, result register (selected)** | 130.4 | 105.2 | 0.55 | 254.3 | 167.1 | 51.9 | 0.50 (−28 ps) |
| ALU | b2/c5: c4 with per-block isolation | 133.4 | 110.4 | 0.55 | 254.3 | 169.8 | 53.2 | 0.50 (−32 ps) |
| ALU | b3/c4: no input registers, enabled reset-less result register | 123.7 | 133.3 | 0.50 | 182.1 | 160.9 | 58.3 | 0.45 (−19 ps) |
| REG | **baseline (selected; RTL unchanged)** | 433.5 | 1400.8 | 0.45 | 119.8 | 435.4 | 445.7 | 0.40 (−11 ps) |
| REG | c2/predec_mux: two-level predecoded read mux | 433.4 | 1401.1 | 0.45 | 119.8 | 435.0 | 445.7 | 0.40 (−12 ps) |
| REG | c2/rd_iso: one-hot AND-OR read, read-select isolation | 434.5 | 1405.7 | 0.45 | 119.8 | 435.5 | 448.6 | 0.40 (−12 ps) |

### Selected operating points
Changes are relative to each unit's baseline at 0.80 V.

| Unit | VDD (V) | k | Period (ps) | Slack (ps) | Area (µm²) | Modeled power (µW) |
|---|---|---|---|---|---|---|
| Adder (a3/D) | 0.50 | 3.578 | 182.1 | 0 | 385.1 → 197.3 (−48.8%) | 1070.9 → 150.8 (−85.9%) |
| ALU (b2/c4) | 0.60 | 1.897 | 325.7 | 1 | 149.3 → 137.0 (−8.3%) | 211.0 → 59.3 (−71.9%) |
| REG (baseline) | 0.50 | 3.578 | 182.1 | 23 | 433.5 → 433.5 (+0.0%) | 1400.8 → 547.4 (−60.9%) |
| **Three units** | | | | | 967.9 → 767.8 (−20.7%) | 2682.7 → 757.5 (−71.8%) |

Why these points and not the lowest passing ones (the ALU was not allowed to grow beyond its baseline):
- **Adder:** 0.45 V also meets, but area grows 44% (197.3 → 283.2 µm²) for 10% less power.
- **ALU:** 0.55 V meets, but at 167.1 µm² it is larger than the 149.3 µm² baseline. 0.50 V fails.
- **REG:** 0.45 V meets in the sweep with +0.4% area and would save another 102 µW (−18.6%). In the
  full design, however, the register file at 0.45 V grows from 434.6 to 573.0 µm² (+32%; total
  1870.9 instead of 1744.7 µm²), against 459.4 µm² at 0.50 V. That run used the same flow as
  `../syn/run_ppa.sh` with `u_reg=0.45`; its results are not committed.

### What the sweep shows
- **Lowering VDD costs almost no area until close to the limit.** The register file keeps its area
  down to 0.45 V and the ALU to about 0.60 V. Adders with input registers hold their area to 0.55 V;
  adders without them (a2, a3) stay within +9% down to 0.50 V. In the last one or two passing steps,
  cells are upsized steeply.
- **Almost all of the power saving comes from the (V/0.8)² term.** Nominal-library power barely moves
  until upsizing starts. Leakage is under 5% of a unit's modeled power at every passing point except
  ALU b2/c4 and b2/c5 at 0.55 V (about 6%). It reaches 9% at the failing ALU points.
- **Architecture changes and lower VDD stack.** Removing redundant flops (adder a2/a3, ALU b2) and
  lowering VDD each cut power, and the savings multiply. The adder's carry structure (CLA,
  Brent-Kung, behavioral) barely changes power, because its flops dominate.
- **Genus does not optimize monotonically.** For example, a3/D has 1 ps of slack at 0.80 V (a 560 ps
  path: the small, slow adder is allowed there) but 100 ps at 0.75 V. Read single points with care.

## Reproduction
`results/` is the output of `vdd_sweep/run_all.sh` run from a clean clone of the repository with these
scripts (40 minutes with 6 Genus slots). It matches the original sweep exactly: all 112 points are
identical in all 21 original columns, and all 112 gate-level checks pass.

VCD annotation (`vcd_flop_annot_pct`) is 100% at 100 of the 112 points, including all three
selected operating points. It is lower where Genus restructures flops near the timing limit:
- **Passing points:** adder baseline at 0.50 V (98.5%), and ALU b2/c4 and b2/c5 at 0.55 V (17 of 18 flops).
- **Failing points:** 54–99%.

Unannotated flops use Genus's default activity, so power at those points is less certain.

## Relation to the full-design results (`../results/ppa/`)
The sweep chose the voltages; it is not the timing proof. `syn/run_ppa.sh optimized <out> u_adder=0.50
u_alu=0.60 u_reg=0.50` synthesizes all of `Project_Top` at 600 ps and constrains paths into each lowered
unit to that unit's period. Its timing check then slows only that unit's cells by k. Because that
constraint also charges the 0.8 V part of each incoming path (dispatcher, power controller) k times,
the full design is stricter than the sweep. The same RTL at the same VDD is therefore larger there:
adder 235.1 µm² vs 197.3 µm², register file 459.4 µm² vs 433.5 µm². The ALU is 137.0 µm² in both.

## Limitations (state these in the report)
1. **The curve comes from SPICE, not from the lecture.** If the lecture curve gives different k
   values, look up each point by period: every period in the table corresponds to one k.
2. **Each unit is timed alone with I/O delay 0.** A path from the 0.8 V dispatcher into a lowered
   unit arrives later in the real design than it does here, so the sweep's timing is optimistic at
   the top level. Use the full-design check in `../results/ppa/` for timing claims.
3. **Not modeled:** level shifters on the unit outputs, a multi-voltage clock tree, wires, place and
   route, and hold. At each unit's lowest passing point the slack is 0 ps, so there is no margin.
4. **The gate-level simulations are zero-delay.** They show that each netlist is functionally
   correct; timing rests on the Genus checks against the equivalent period.
5. **Power uses RTL-simulation activity** at 600 ps, annotated on the unit netlist. The same activity
   file is used at every VDD, so power changes between points through the voltage scaling and
   through the netlist itself (upsizing in the last steps raises nominal power; for example a3/D is
   +12.6% at 0.45 V). Use the values to compare points and candidates; the full-design power in
   `../results/ppa/` uses gate-level activity.

## How to run
Source the class tool setup first, then run from the repository root. If the Modus `xrun` wrapper is
first on PATH, the scripts put Xcelium's `xrun` ahead of it (override with `XCELIUM_BIN`). Write
output to scratch disk, not your home directory: each running candidate keeps a ~200 MB activity file.
```
vdd_sweep/run_vdd_sweep.sh adder a3_lowpower/D_noinreg_behav /tmp/$USER/adder_D        # one candidate, 0.80 ... 0.40 V
vdd_sweep/run_vdd_sweep.sh alu b2_isolation/c4_pend_iso_resreg /tmp/$USER/alu_c4 0.60  # chosen point only
vdd_sweep/run_vdd_sweep.sh register_file baseline /tmp/$USER/reg_base
vdd_sweep/run_all.sh /tmp/$USER/vdd_sweep_all                                          # all 14 candidates (~40 min)
python3 vdd_sweep/figures/make_vdd_figures.py                                          # vdd_sweep_2d / vdd_sweep_3d
python3 vdd_sweep/figures/make_adder_structure_figure.py                               # adder_structure
```
- **To publish a new full run:**
  `rm -rf vdd_sweep/results/points && cp -r <out>/points <out>/vdd_sweep_results.csv vdd_sweep/results/`
- **To sweep a new design,** put its `.v` files in `vdd_sweep/candidates/<unit>/<group>/<name>/`.
  Each file may hold only modules and comments. A module with a baseline name replaces that module,
  and other modules are added.
- **Optional environment variables:**
  - `TOOL_SETUP=<file>` is sourced before the run.
  - `LIB_PATH` sets the `.lib` directory.
  - `CELL_MODELS` sets the standard-cell Verilog models.
  - `GENUS_SLOTS` (default 6) and `SIM_SLOTS` (default 8) set how many Genus and xrun jobs run at
    once across all concurrent sweeps, through lock files in `LOCKS` (default `/tmp/vdd_sweep_locks_$USER`).

### CSV columns
| Column | Meaning |
|---|---|
| `module`, `candidate`, `vdd` | Unit, candidate (path under `candidates/<unit>/`, or `baseline`), supply in V |
| `k`, `syn_period_ps` | Delay factor and the 0.8 V-equivalent synthesis period 580/k + 20 |
| `timing`, `slack_ps`, `data_path_ps` | Worst path against the equivalent period (MET, VIOLATED, or ERROR if Genus failed) |
| `area_um2`, `cells`, `seq_cells` | Unit area, cell count, sequential cells |
| `int_uW`, `sw_uW`, `leak_uW`, `total_nom_uW` | Nominal (0.8 V library) power with the workload activity |
| `dyn_scale`, `leak_scale` | (V/0.8)² and the SPICE leakage factor |
| `dyn_mod_uW`, `leak_mod_uW`, `total_mod_uW` | Modeled power at VDD |
| `gls_top` | Gate-level `Project_Top_tb` with this netlist |
| `vcd_flop_annot_pct` | Share of the unit's flops whose activity came from the VCD (Genus annotation report); the rest use default activity |
