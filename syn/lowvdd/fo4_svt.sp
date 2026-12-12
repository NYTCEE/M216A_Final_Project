* FO4 inverter delay and leakage vs VDD, N16ADFP TT svt, 25C
.option post=0 measform=3 ingold=2 numdgt=7
.temp 25
.lib '/w/apps4/Synopsys/TSMC/CAD_TSMC-16-ADFP-FFC_Muse/Executable_Package/Collaterals/Tech/SPICE/N16ADFP_SPICE_MODEL/n16adfp_spice_model_v1d0_usage.l' TTMacro_MOS_MOSCAP
.param vdd=0.8
.subckt inv in out vdd vss
mp out in vdd vdd pch_svt_mac l=16n nfin=2
mn out in vss vss nch_svt_mac l=16n nfin=2
.ends
vsup vdd 0 vdd
vin in 0 pwl(0 0 100p 0 110p vdd 1100p vdd 1110p 0)
* driver chain shapes the input slope; each stage drives 4 inverters (FO4)
x1 in n1 vdd 0 inv
x2 n1 n2 vdd 0 inv  M=1
x2l1 n1 d1 vdd 0 inv
x2l2 n1 d2 vdd 0 inv
x2l3 n1 d3 vdd 0 inv
x3 n2 n3 vdd 0 inv
x3l1 n2 e1 vdd 0 inv
x3l2 n2 e2 vdd 0 inv
x3l3 n2 e3 vdd 0 inv
x4 n3 n4 vdd 0 inv
x4l1 n3 f1 vdd 0 inv
x4l2 n3 f2 vdd 0 inv
x4l3 n3 f3 vdd 0 inv
x5 n4 n5 vdd 0 inv
x5l1 n4 g1 vdd 0 inv
x5l2 n4 g2 vdd 0 inv
x5l3 n4 g3 vdd 0 inv
.tran 0.1p 2200p sweep vdd poi 11 0.40 0.45 0.50 0.55 0.60 0.65 0.70 0.75 0.80 0.85 0.90
* stage n3->n4 is a clean FO4 stage
.meas tran tf trig v(n3) val='vdd/2' rise=1 targ v(n4) val='vdd/2' fall=1
.meas tran tr trig v(n3) val='vdd/2' fall=1 targ v(n4) val='vdd/2' rise=1
.meas tran tpd param='(tf+tr)/2'
* leakage: static supply current with input held low (t=50p) and high (t=1000p)
.meas tran ileak_lo find i(vsup) at=90p
.meas tran ileak_hi find i(vsup) at=1050p
.end
