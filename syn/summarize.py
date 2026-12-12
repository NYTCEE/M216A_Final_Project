#!/usr/bin/env python3
"""Per-block PPA tables (spec p.9 format) for run_top.sh results.
usage: syn/summarize.py <baseline_run_dir> <optimized_run_dir> > results/ppa/RESULTS.md   (run dirs from syn/run_ppa.sh)
Nominal = Genus, TT 0.8 V library. Timing from the independent sign-off STA (signoff/). Modeled = per-block VDD from vdd_map.txt:
dynamic x (V/0.8)^2, leakage x SPICE leakage factor (vdd_curve.csv), timing derated by k(V)."""
import csv, glob, os, re, sys

CURVE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lowvdd', 'vdd_curve.csv')
curve = {round(float(r['vdd']), 2): r for r in csv.DictReader(open(CURVE))}
BLOCKS = [('u_adder', '64-bit Adder'), ('u_alu', '8-bit ALU'), ('u_reg', 'REG 16x16'),
          ('u_fifo', 'FIFO'), ('u_dispatcher', 'Dispatcher'), ('u_power', 'Power Controller')]


def load(d):
    vdd = {}
    if os.path.exists(f'{d}/vdd_map.txt'):
        for l in open(f'{d}/vdd_map.txt'):
            if '=' in l:
                i, v = l.strip().split('='); vdd[i] = float(v)
    area = {}
    for l in open(f'{d}/syn/reports/area_hier.rpt'):
        t = l.split()
        if t and t[0] == 'Project_Top': area['top'] = float(t[2])
        elif t and t[0].startswith('u_'): area[t[0]] = float(t[3])
    pw = {}
    for l in open(f'{d}/power_vcd/power_vcd_hier.rpt'):
        t = l.split()
        if len(t) >= 8 and t[-1].startswith('/Project_Top'):
            name = t[-1].split('/')[-1]
            pw['top' if name == 'Project_Top' else name] = dict(
                leak=float(t[2]) * 1e6, int=float(t[3]) * 1e6, sw=float(t[4]) * 1e6)

    def path(f):
        if not os.path.exists(f): return None, None
        s = open(f).read()
        m = re.search(r'Path 1: (MET|VIOLATED) \((-?\d+) ps\)', s)
        dp = re.search(r'Data Path:-\s+(\d+)', s)
        return (int(m.group(2)) if m else None), (int(dp.group(1)) if dp else None)
    tim = {}
    for b, _ in BLOCKS:
        tim[b] = dict(mod=path(f'{d}/signoff/block_{b}.modeled.rpt'), nom=path(f'{d}/signoff/block_{b}.nominal.rpt'),
                      mod_from=path(f'{d}/signoff/from_{b}.modeled.rpt'))
    tim['top'] = dict(mod=path(f'{d}/signoff/timing.modeled.rpt'), nom=path(f'{d}/signoff/timing.nominal.rpt'))
    cyc = None
    log = f'{d}/gl_sdf/power/sim.log'
    if os.path.exists(log):
        m = re.search(r'POWER completed=(\d+) cycles=(\d+) duration_ps=(\d+)', open(log).read())
        if m: cyc = tuple(int(x) for x in m.groups())
    ver = open(f'{d}/verdicts.txt').read() if os.path.exists(f'{d}/verdicts.txt') else ''
    lat = None
    for lg in glob.glob(f'{d}/rtl/*/Project_Top_tb.log'):
        m = re.search(r'Start edge to dispatcher sampling done: ALU=(\d+) ADD=(\d+) REG=(\d+)', open(lg).read())
        if m: lat = dict(u_alu=int(m.group(1)), u_adder=int(m.group(2)), u_reg=int(m.group(3)))
    return dict(vdd=vdd, area=area, pw=pw, tim=tim, cyc=cyc, ver=ver, lat=lat)


def scaled(p, v):
    if v is None: return p
    ds = (v / 0.8) ** 2; lf = float(curve[round(v, 2)]['leak_factor_lvt'])
    return dict(int=p['int'] * ds, sw=p['sw'] * ds, leak=p['leak'] * lf)


def table(R, modeled):
    rows = []; tot = dict(int=0, sw=0, leak=0); blk_area = 0
    for b, label in BLOCKS:
        v = R['vdd'].get(b) if modeled else None
        p = scaled(R['pw'][b], v)
        for k in tot: tot[k] += p[k]
        blk_area += R['area'][b]
        sl, dp = R['tim'][b]['mod' if modeled else 'nom']
        vtxt = f"{v:.2f}" if v else "0.80"
        rows.append((label, vtxt, R['area'][b], dp, sl, p))
    other = {k: R['pw']['top'][k] - sum(R['pw'][b][k] for b, _ in BLOCKS) for k in tot}
    for k in tot: tot[k] += other[k]
    rows.append(('Other Logic', '0.80', R['area']['top'] - blk_area, None, None, other))
    sl, dp = R['tim']['top']['mod' if modeled else 'nom']
    rows.append(('**Total**', '', R['area']['top'], dp, sl, tot))
    out = ['| Block | VDD (V) | Area (µm²) | Delay (ps) | Slack (ps) | Internal P (µW) | Switching P (µW) | Leakage P (µW) | Total P (µW) |',
           '|---|---|---|---|---|---|---|---|---|']
    for label, vt, a, dp, sl, p in rows:
        f = lambda x: '—' if x is None else str(x)
        out.append(f"| {label} | {vt} | {a:.3f} | {f(dp)} | {f(sl)} | {p['int']:.3f} | {p['sw']:.3f} | {p['leak']:.3f} | {p['int']+p['sw']+p['leak']:.3f} |")
    return '\n'.join(out), tot


def main():
    B, O = load(sys.argv[1]), load(sys.argv[2])
    print('# Project_Top: baseline vs optimized (low-VDD FUs)\n')
    for name, R in (('Baseline', B), ('Optimized', O)):
        print(f'## {name}: verification\n\n```\n{R["ver"].strip()}\n```\n')
        if R['cyc']: print(f'Workload: {R["cyc"][0]} requests, {R["cyc"][1]} cycles, {R["cyc"][2]/1e6:.4f} µs\n')
    tb, totb = table(B, False)
    print('## Baseline (all blocks 0.80 V, nominal library)\n\n' + tb + '\n')
    tn, totn = table(O, False)
    print('## Optimized, nominal library (every block evaluated at 0.80 V; real synthesis result)\n\n' + tn + '\n')
    tm, totm = table(O, True)
    print('## Optimized, modeled at the selected per-block VDD\n\n'
          'Delay/slack: timing with per-block cell-delay derates k(V), 600 ps clock, 20 ps uncertainty. '
          'Power: dynamic × (V/0.8)², leakage × SPICE factor.\n\n' + tm + '\n')
    dur = (B['cyc'][2] if B['cyc'] else 2641200) / 1e6
    n = B['cyc'][0] if B['cyc'] else 300
    def summ(t): return sum(t.values())
    pb, pn, pm = summ(totb), summ(totn), summ(totm)
    ab, ao = B['area']['top'], O['area']['top']
    print('## Summary\n')
    print('| Metric | Baseline | Optimized (nominal lib) | Optimized (modeled VDD) |')
    print('|---|---|---|---|')
    print(f'| Total area (µm²) | {ab:.3f} | {ao:.3f} ({(ao-ab)/ab*100:+.1f}%) | same |')
    print(f'| Total power (µW) | {pb:.1f} | {pn:.1f} ({(pn-pb)/pb*100:+.1f}%) | {pm:.1f} ({(pm-pb)/pb*100:+.1f}%) |')
    print(f'| Energy / request (pJ) | {pb*dur/n:.2f} | {pn*dur/n:.2f} | {pm*dur/n:.2f} |')
    print(f'| Worst slack (ps) | {B["tim"]["top"]["nom"][0]} | {O["tim"]["top"]["nom"][0]} | {O["tim"]["top"]["mod"][0]} |')
    print(f'| Worst data path (ps) | {B["tim"]["top"]["nom"][1]} | {O["tim"]["top"]["nom"][1]} | {O["tim"]["top"]["mod"][1]} |')
    print('\n## Per-FU execution latency and selected supply\n')
    print('Latency = rising edge that samples start to rising edge where the dispatcher samples done (Project_Top_tb). '
          'Equivalent period = 580 ps / k(V) + 20 ps, k from lowvdd/vdd_curve.csv (HSPICE FO4, SVT; the lecture curve was not available).\n')
    print('| FU | Latency baseline (cycles) | Latency optimized (cycles) | Optimized VDD (V) | k(V) | Equivalent 0.8 V period (ps) |')
    print('|---|---|---|---|---|---|')
    for b, label in BLOCKS[:3]:
        lb = B['lat'][b] if B['lat'] else '?'; lo = O['lat'][b] if O['lat'] else '?'
        v = O['vdd'].get(b)
        if v:
            k = float(curve[round(v, 2)]['k_delay_svt'])
            print(f'| {label} | {lb} | {lo} | {v:.2f} | {k:.4f} | {580 / k + 20:.1f} |')
        else:
            print(f'| {label} | {lb} | {lo} | 0.80 | 1.0000 | 600.0 |')


main()
