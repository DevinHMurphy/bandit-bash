import sys, io, contextlib, itertools, time
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import combos as C
from sim import *
from roster import SWORD, LANCE, STEP_LEVEL
R, W, P = C.R, C.W, C.P
STD = [p for p, v in R.cap2.items() if v[0] in ("basic", "hard")]
T0 = time.time()

def survival(u, step=1):
    two = sum(enemy_phase(W.pack(p, step)[:2], u)["dead"] for p in STD) / len(STD)
    allp = sum(enemy_phase(W.pack(p, step), u)["dead"] for p in STD) / len(STD)
    return two, allp

ES = {s: W.enemy_units(s) for s in (1, 2, 3)}
def offense(u, step=1):
    os_ = [one_exchange(u, e) for e in ES[step]]
    return sum(o["dealt"] for o in os_) / len(os_)

def budget(u):
    return u.hp / 2 + u.mgt + u.spd + u.df + u.res

ref_off = {k: offense(P[k]) for k in ("sellsword", "fighter", "brawler")}
ref_surv = {k: survival(P[k])[1] for k in ("lance_armor", "ward")}
print("references at step 1: striker offense", {P[k].name: round(v, 1) for k, v in ref_off.items()},
      "| tank whole-pack death", {P[k].name: f"{v:.0%}" for k, v in ref_surv.items()})

best = []
for hp, mgt, spd, df, res in itertools.product(range(20, 31), (3, 4, 5), (4, 5, 6), (2, 3, 4), (0, 1)):
    u = U("Striker", hp, mgt, spd, df, res, 10, 2, SWORD, role="front")
    off = offense(u)
    if off >= min(ref_off.values()):
        continue
    two, allp = survival(u)
    if two <= 0.10 and allp <= 0.50:
        best.append((budget(u), -off, u, off, two, allp))
best.sort(key=lambda r: (r[0], r[1]))
print(f"\nSTRIKER candidates meeting the bar with offense under the Sellsword's ({len(best)}), plainest first:")
for b, _, u, off, two, allp in best[:6]:
    print(f"  HP {u.hp} MGT {u.mgt} SPD {u.spd} DEF {u.df} RES {u.res} CON 10 Stance 2: budget {b:.1f}, offense {off:.1f}, 2 atk {two:.0%}, pack {allp:.0%}")
print(f"  ({time.time()-T0:.0f}s)")

gbest = []
lo = max(ref_surv.values())
for hp, mgt, spd, df, res, st in itertools.product(range(22, 33, 2), (2, 3), (2, 3, 4), (4, 5, 6), (0, 1, 2), (2, 3)):
    u = U("Guard", hp, mgt, spd, df, res, 12, st, LANCE, role="tank")
    two, allp = survival(u)
    if two <= 0.10 and lo < allp <= 0.50:
        gbest.append((budget(u) + 2 * (st - 2), u, two, allp, offense(u)))
gbest.sort(key=lambda r: r[0])
print(f"\nGUARD candidates meeting the bar, outlived by both tanks ({len(gbest)}), plainest first (Stance 3 counted as 2 points):")
for b, u, two, allp, off in gbest[:6]:
    print(f"  HP {u.hp} MGT {u.mgt} SPD {u.spd} DEF {u.df} RES {u.res} CON 12 Stance {u.stance}: budget {b:.1f}, 2 atk {two:.0%}, pack {allp:.0%}, offense {off:.1f}")
print(f"  ({time.time()-T0:.0f}s)")
