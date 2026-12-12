#!/usr/bin/env python3
"""Static VDD-sweep figures for the slides (adder a3/D, ALU b2/c4, register file baseline RTL).
Data: ../results/vdd_sweep_results.csv (unit-level synthesis at the equivalent period 580/k + 20 ps,
TT 0.8 V library, power = dynamic x (V/0.8)^2 + leakage x SPICE factor, 300-request workload).
Outputs (next to this script): vdd_sweep_3d.{png,svg,pdf}, vdd_sweep_2d.{png,svg,pdf}
usage: python3 make_vdd_figures.py
"""
import csv, math, os
import matplotlib
matplotlib.use('Agg')
matplotlib.rcParams['svg.hashsalt'] = 'vdd_sweep'
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap, TwoSlopeNorm
from mpl_toolkits.mplot3d import Axes3D  # noqa: F401

META = {'svg': {'Date': None}, 'pdf': {'CreationDate': None}, 'png': {}}  # byte-reproducible outputs
HERE = os.path.dirname(os.path.abspath(__file__))
CSV = os.path.join(HERE, '..', 'results', 'vdd_sweep_results.csv')
UNITS = [  # (module, candidate, label, marker, linestyle, chosen VDD, categorical color for the 2D view)
    ('adder', 'a3_lowpower/D_noinreg_behav', '64-bit adder', 'o', '-', 0.50, '#257de0'),
    ('alu', 'b2_isolation/c4_pend_iso_resreg', '8-bit ALU', '^', '--', 0.60, '#f47230'),
    ('register_file', 'baseline', 'Register file 16x16', 's', ':', 0.50, '#00b894'),
]
INK, INK2, GRID = '#1d232b', '#5b6573', '#d5dbe2'
FAIL = '#dc3c3d'

plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 11, 'axes.edgecolor': INK2,
                     'axes.labelcolor': INK, 'xtick.color': INK2, 'ytick.color': INK2, 'text.color': INK})

rows = list(csv.DictReader(open(CSV)))
data = {}
for mod, cand, *_ in UNITS:
    r = [x for x in rows if x['module'] == mod and x['candidate'] == cand]
    r.sort(key=lambda x: -float(x['vdd']))
    data[mod] = dict(v=[float(x['vdd']) for x in r], area=[float(x['area_um2']) for x in r],
                     pwr=[float(x['total_mod_uW']) for x in r], slack=[float(x['slack_ps']) for x in r],
                     period=[float(x['syn_period_ps']) for x in r], ok=[x['timing'] == 'MET' for x in r])

# Diverging slack scale: red = fails timing, gray = just meets (0 ps), blue = margin
# Timing margin: sequential gray (just meets, 0 ps) -> blue (large margin); failing points (slack < 0) are drawn in status red
cmap = LinearSegmentedColormap.from_list('slack', [(0.0, '#c9ccd1'), (0.25, '#84b9f3'), (0.6, '#2370cd'), (1.0, '#0e3d7e')])
from matplotlib.colors import Normalize
norm = Normalize(vmin=0, vmax=450)
def pt_colors(sl):
    return [FAIL if x < 0 else cmap(norm(x)) for x in sl]
FOOT = ('Unit-level Genus synthesis at the 0.8 V-equivalent period 580/k + 20 ps (k from an HSPICE FO4 delay curve), '
        'TSMC N16ADFP TT library. Power = dynamic x (V/0.8)^2 + leakage x SPICE factor, 300-request workload.')


def save(fig, name):
    for ext in ('png', 'svg', 'pdf'):
        fig.savefig(os.path.join(HERE, f'{name}.{ext}'), dpi=300, facecolor='white', bbox_inches='tight', metadata=META[ext])


# ---------------- 3D: VDD x area x power, color = slack (4th dimension) ----------------
fig = plt.figure(figsize=(12, 6.75))
ax = fig.add_axes([-0.02, 0.06, 0.84, 0.88], projection='3d')
L = math.log10
Z0 = L(40)
ax.set_facecolor('white')
for pane in (ax.xaxis.pane, ax.yaxis.pane, ax.zaxis.pane):
    pane.set_facecolor('#f6f8fa'); pane.set_edgecolor(GRID)
for a in (ax.xaxis, ax.yaxis, ax.zaxis):
    a._axinfo['grid'].update(color=GRID, linewidth=0.6)

for mod, cand, label, mk, ls, chosen, _ in UNITS:
    d = data[mod]
    z = [L(p) for p in d['pwr']]
    for v, a_, zz in zip(d['v'], d['area'], z):                  # faint drop lines to the floor
        ax.plot([v, v], [a_, a_], [Z0, zz], color=GRID, lw=0.8, zorder=1)
    ax.plot(d['v'], d['area'], [Z0] * len(d['v']), color='#b8c0ca', lw=1.0, ls=ls, zorder=1)  # floor shadow
    ax.plot(d['v'], d['area'], z, color=INK2, lw=1.6, ls=ls, zorder=2)
    ax.scatter(d['v'], d['area'], z, c=pt_colors(d['slack']), marker=mk, s=95,
               edgecolors=INK, linewidths=0.9, depthshade=False, zorder=3)
    i = d['v'].index(chosen)                                     # chosen operating point
    ax.scatter([chosen], [d['area'][i]], [z[i]], marker='o', s=420, facecolors='none',
               edgecolors=INK, linewidths=1.8, depthshade=False, zorder=4)
    ax.text(chosen, d['area'][i], z[i] + 0.10, f'{chosen:.2f} V', fontsize=10, fontweight='bold',
            ha='center', color=INK, zorder=5)
    ax.text(d['v'][0] + 0.012, d['area'][0], z[0] + 0.06, label, fontsize=11, fontweight='bold',
            ha='left', color=INK, zorder=5)                      # unit label at the 0.80 V end

ax.set_xlim(0.82, 0.38)                                           # sweep reads left -> right as VDD drops
ax.set_xticks([0.8, 0.7, 0.6, 0.5, 0.4])
ax.set_xlabel('Supply voltage VDD (V)', labelpad=10)
ax.set_ylabel('Area (µm²)', labelpad=10)
ax.set_zlabel('Modeled power (µW, log scale)', labelpad=12)
ax.set_zlim(Z0, L(1600))
ax.set_zticks([L(t) for t in (50, 100, 200, 500, 1000)])
ax.set_zticklabels(['50', '100', '200', '500', '1000'])
ax.view_init(elev=20, azim=-58)

cax = fig.add_axes([0.80, 0.14, 0.018, 0.46])
cb = fig.colorbar(plt.cm.ScalarMappable(norm=norm, cmap=cmap), cax=cax)
cb.set_label('Timing slack at the equivalent period (ps)', color=INK)
cb.set_ticks([0, 100, 200, 300, 400])
cb.outline.set_edgecolor(INK2)
leg = [plt.Line2D([], [], marker='o', ls='-', color=INK2, mfc='white', mec=INK, ms=9, label='64-bit adder'),
       plt.Line2D([], [], marker='^', ls='--', color=INK2, mfc='white', mec=INK, ms=9, label='8-bit ALU'),
       plt.Line2D([], [], marker='s', ls=':', color=INK2, mfc='white', mec=INK, ms=9, label='Register file'),
       plt.Line2D([], [], marker='o', ls='', mfc='none', mec=INK, ms=15, mew=1.8, label='Chosen VDD'),
       plt.Line2D([], [], marker='o', ls='', mfc=FAIL, mec=INK, ms=9, label='Fails timing (slack < 0)')]
fig.legend(handles=leg, loc='upper left', bbox_to_anchor=(0.765, 0.93), frameon=False, fontsize=10, labelspacing=0.7)
fig.text(0.01, 0.95, 'VDD sweep: power, area and timing slack per functional unit', fontsize=15,
         fontweight='bold', color=INK)
fig.text(0.01, 0.025, FOOT, fontsize=8.5, color=INK2, wrap=True)
save(fig, 'vdd_sweep_3d')
plt.close(fig)

# ---------------- 2D companion: three panels sharing the VDD axis ----------------
fig, axs = plt.subplots(1, 3, figsize=(13.33, 4.6), sharex=True)
panels = [('pwr', 'Modeled power (µW)'), ('area', 'Area (µm²)'), ('slack', 'Timing slack (ps)')]
for ax2, (key, ylab) in zip(axs, panels):
    for mod, cand, label, mk, ls, chosen, col in UNITS:
        d = data[mod]
        ax2.plot(d['v'], d[key], color=col, lw=2, ls='-', marker=mk, ms=7, mec='white', mew=1.2, label=label)
        bad = [k_ for k_, ok in enumerate(d['ok']) if not ok]
        if bad:
            ax2.scatter([d['v'][k_] for k_ in bad], [d[key][k_] for k_ in bad], marker='x', s=70, c=FAIL,
                        linewidths=2, zorder=5)
        i = d['v'].index(chosen)
        ax2.scatter([chosen], [d[key][i]], s=230, facecolors='none', edgecolors=INK, linewidths=1.6, zorder=6)
    ax2.set_ylabel(ylab)
    ax2.set_xlabel('VDD (V)')
    ax2.grid(True, color=GRID, lw=0.6)
    ax2.set_xlim(0.82, 0.38)
    for s in ('top', 'right'):
        ax2.spines[s].set_visible(False)
axs[2].axhline(0, color=FAIL, lw=1, ls='--')
axs[2].text(0.815, -18, 'fails below 0', color=FAIL, fontsize=9, va='top')
axs[0].set_yscale('log')
axs[0].set_yticks([50, 100, 200, 500, 1000])
axs[0].get_yaxis().set_major_formatter(matplotlib.ticker.ScalarFormatter())
h, l = axs[0].get_legend_handles_labels()
fig.legend(h + [plt.Line2D([], [], marker='o', ls='', mfc='none', mec=INK, ms=13, mew=1.6),
                plt.Line2D([], [], marker='x', ls='', color=FAIL, ms=9, mew=2)],
           l + ['Chosen VDD', 'Fails timing'], loc='upper center', ncol=5, frameon=False, bbox_to_anchor=(0.5, 1.04))
fig.text(0.01, -0.04, FOOT + ' Power axis is logarithmic.', fontsize=8.5, color=INK2)
fig.tight_layout()
save(fig, 'vdd_sweep_2d')
plt.close(fig)
print('wrote', [f for f in sorted(os.listdir(HERE)) if f.startswith('vdd_sweep_')])
