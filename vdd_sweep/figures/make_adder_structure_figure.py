#!/usr/bin/env python3
"""Slide figure: synthesizer-chosen adder structure (behavioral a+b+cin) vs the 3-level CLA.
Both designs use the same final adder_fu wrapper (no input registers, reset-less result register);
only adder_64 differs:  CLA = candidates/adder/a2_regplace/c2_outreg_norst (baseline 3-level CLA core),
behavioral = candidates/adder/a3_lowpower/D_noinreg_behav.
Data: ../results/vdd_sweep_results.csv (unit-level Genus synthesis at the 0.8 V-equivalent period 580/k + 20 ps,
TT library; power = dynamic x (V/0.8)^2 + leakage x SPICE factor, 300-request workload).
Outputs: adder_structure.{png,svg,pdf}
"""
import csv, os
import matplotlib
matplotlib.use('Agg')
matplotlib.rcParams['svg.hashsalt'] = 'vdd_sweep'
import matplotlib.pyplot as plt

META = {'svg': {'Date': None}, 'pdf': {'CreationDate': None}, 'png': {}}  # byte-reproducible outputs
HERE = os.path.dirname(os.path.abspath(__file__))
rows = list(csv.DictReader(open(os.path.join(HERE, '..', 'results', 'vdd_sweep_results.csv'))))
INK, INK2, GRID, FAIL = '#1d232b', '#5b6573', '#d5dbe2', '#dc3c3d'
C_CLA, C_SYN = '#8b95a3', '#257de0'
plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 11, 'axes.edgecolor': INK2, 'axes.labelcolor': INK,
                     'xtick.color': INK2, 'ytick.color': INK2, 'text.color': INK})


def series(cand):
    r = sorted([x for x in rows if x['module'] == 'adder' and x['candidate'] == cand], key=lambda x: -float(x['vdd']))
    return dict(v=[float(x['vdd']) for x in r], area=[float(x['area_um2']) for x in r],
                pwr=[float(x['total_mod_uW']) for x in r], slack=[float(x['slack_ps']) for x in r],
                dp=[float(x['data_path_ps']) for x in r], ok=[x['timing'] == 'MET' for x in r])


cla = series('a2_regplace/c2_outreg_norst')      # same wrapper as D_noinreg_behav, baseline 3-level CLA core
syn = series('a3_lowpower/D_noinreg_behav')      # behavioral core, Genus picks the structure
UNITS = [(cla, '3-level CLA (hand-written)', C_CLA, 's'), (syn, 'Synthesizer-chosen (a + b + cin)', C_SYN, 'o')]

fig = plt.figure(figsize=(13.33, 5.6))
gs = fig.add_gridspec(1, 3, width_ratios=[1.05, 1, 1], wspace=0.30, left=0.105, right=0.975, top=0.80, bottom=0.15)

# ---- Panel 1: timing at the 600 ps clock (0.80 V) ----
ax = fig.add_subplot(gs[0])
budget = 580
names = ['3-level CLA', 'Synthesizer-\nchosen']
dps = [cla['dp'][0], syn['dp'][0]]
slk = [cla['slack'][0], syn['slack'][0]]
ys = [1, 0]
ax.barh(ys, dps, height=0.5, color=[C_CLA, C_SYN], edgecolor='white', linewidth=2)
ax.axvline(budget, color=INK, lw=1.6, ls='--')
ax.text(budget - 6, 1.52, '580 ps budget\n(600 ps clock − 20 ps uncertainty)', ha='right', va='top', fontsize=9.5, color=INK)
for y, d, s in zip(ys, dps, slk):
    ax.text(d - 8, y, f'{d:.0f} ps', ha='right', va='center', color='white', fontweight='bold', fontsize=11)
    ax.text(d + 6 if d < 500 else budget + 6, y - 0.36, f'meets, {s:.0f} ps slack', ha='left', va='center',
            fontsize=9.5, color=INK2)
ax.set_yticks(ys); ax.set_yticklabels(names)
ax.set_xlim(0, 660); ax.set_ylim(-0.6, 1.6)
ax.set_xlabel('Longest data path at 0.80 V (ps)')
ax.set_title('Both meet the 600 ps clock', loc='left', fontweight='bold', fontsize=12.5)
ax.grid(True, axis='x', color=GRID, lw=0.6); ax.set_axisbelow(True)
for s in ('top', 'right'):
    ax.spines[s].set_visible(False)

# ---- Panel 2: area across the VDD sweep ----
ax2 = fig.add_subplot(gs[1])
for d, label, col, mk in UNITS:
    v_ok = [v for v, ok in zip(d['v'], d['ok']) if ok]
    a_ok = [a for a, ok in zip(d['area'], d['ok']) if ok]
    ax2.plot(v_ok, a_ok, color=col, lw=2.2, marker=mk, ms=7, mec='white', mew=1.2, label=label)
    bad = [i for i, ok in enumerate(d['ok']) if not ok and d['v'][i] >= 0.45]
    for i in bad:
        ax2.scatter(d['v'][i], d['area'][i], marker='x', s=80, c=FAIL, linewidths=2.2, zorder=5)
        ax2.text(d['v'][i] + 0.012, d['area'][i], 'CLA fails timing', color=FAIL, fontsize=9.5, ha='right', va='center')
i80, i50 = 0, cla['v'].index(0.50)
for i, txt_y in ((i80, -9), (i50, -9)):
    pct = (syn['area'][i] - cla['area'][i]) / cla['area'][i] * 100
    ax2.annotate(f'{pct:+.1f}%', xy=(syn['v'][i], syn['area'][i]), xytext=(syn['v'][i] - (0.004 if i == 0 else 0), syn['area'][i] + txt_y),
                 ha='left' if i == 0 else 'center', va='top', fontsize=10.5, fontweight='bold', color=C_SYN)
j = syn['v'].index(0.45)
ax2.annotate('still meets\nat 0.45 V', xy=(0.45, syn['area'][j]), xytext=(0.47, syn['area'][j] + 55), fontsize=9,
             color=C_SYN, ha='center', arrowprops=dict(arrowstyle='-', color=C_SYN, lw=1))
ax2.axvline(0.50, color=GRID, lw=6, zorder=0)
ax2.text(0.50, 153, 'chosen 0.50 V', ha='center', va='bottom', fontsize=9, color=INK2)
ax2.set_xlim(0.82, 0.43); ax2.set_ylim(150, 400)
ax2.legend(loc='center left', bbox_to_anchor=(0.0, 0.56), frameon=False, fontsize=9.5)
ax2.set_xlabel('Supply voltage VDD (V)'); ax2.set_ylabel('Area (µm²)')
ax2.set_title('Smaller at every VDD', loc='left', fontweight='bold', fontsize=12.5)
ax2.grid(True, color=GRID, lw=0.6)
for s in ('top', 'right'):
    ax2.spines[s].set_visible(False)

# ---- Panel 3: power across the VDD sweep ----
ax3 = fig.add_subplot(gs[2])
for d, label, col, mk in UNITS:
    v_ok = [v for v, ok in zip(d['v'], d['ok']) if ok]
    p_ok = [p for p, ok in zip(d['pwr'], d['ok']) if ok]
    if col == C_CLA:
        ax3.plot(v_ok, p_ok, color=col, lw=6, alpha=0.55, solid_capstyle='round')
    else:
        ax3.plot(v_ok, p_ok, color=col, lw=2.2, marker=mk, ms=7, mec='white', mew=1.2)
for i in (i80, i50):
    pct = (syn['pwr'][i] - cla['pwr'][i]) / cla['pwr'][i] * 100
    ax3.text(syn['v'][i] - 0.012, syn['pwr'][i] + 6, f'{pct:+.1f}%', ha='left', va='bottom', fontsize=10.5,
             fontweight='bold', color=C_SYN)
ax3.axvline(0.50, color=GRID, lw=6, zorder=0)
ax3.text(0.805, 112, 'Within 1.3% at every VDD: the\nadder\'s power is set by its 67\nflops, not by the adder logic.\nGray band = CLA, blue = chosen.',
         fontsize=9.5, color=INK2, va='bottom')
ax3.set_xlim(0.82, 0.43); ax3.set_ylim(100, 420)
ax3.set_xlabel('Supply voltage VDD (V)'); ax3.set_ylabel('Modeled power (µW)')
ax3.set_title('Power about the same', loc='left', fontweight='bold', fontsize=12.5)
ax3.grid(True, color=GRID, lw=0.6)
for s in ('top', 'right'):
    ax3.spines[s].set_visible(False)

fig.text(0.02, 0.955, 'Letting the synthesizer pick the adder structure beats the hand-written 3-level CLA',
         fontsize=15, fontweight='bold', color=INK)
fig.text(0.02, 0.905, 'Same adder FU wrapper (no input registers); only the 64-bit adder core differs. '
         'Genus spends the CLA\'s unused timing slack on a smaller adder.', fontsize=10.5, color=INK2)
fig.text(0.02, 0.015, 'Unit-level Genus synthesis, TSMC N16ADFP TT library, target = 580/k + 20 ps per VDD. '
         'Power = dynamic × (V/0.8)² + leakage × SPICE factor, 300-request workload.', fontsize=8, color=INK2)
for ext in ('png', 'svg', 'pdf'):
    fig.savefig(os.path.join(HERE, f'adder_structure.{ext}'), dpi=300, facecolor='white', metadata=META[ext])
print('wrote adder_structure.{png,svg,pdf}')
