import sys, io, contextlib
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import ranged as R
from sim import *
from roster import STEP_LEVEL, AXE

E = R.E0
W = R.PW("", R.PQ, E, packs=R.cap2)
packs_std = [p for p, v in R.cap2.items() if v[0] in ("basic", "hard")]
A70 = lambda name, dmg, wt, rmax=1, crit=0: W_(name, dmg, wt, rmax, crit)
def W_(name, dmg, wt, rmax, crit):
    from sim import W as Wp
    return Wp(name, dmg, 1, 70, crit, wt, "power", rmax=rmax)
AXES = {"Simple Axe": A70("simple", 10, 15), "Hand Axe": A70("hand", 9, 17, 2), "Headsman's Axe": A70("headsman", 17, 17),
        "Tomahawk": A70("tomahawk", 15, 19, 2, 5), "Bearded Axe": A70("bearded", 15, 20)}
FIGHTER = replace(R.PQ["fighter"], con=18, hp=25, df=4)
BERS = replace(R.PQ["berserker"], stance=1, df=3, hp=60, con=15)

def own(u, step):
    es = W.enemy_units(step)
    rs = [one_exchange(u, e, a_state={"hp": u.hp, "st": u.stance, "blk": 0}) for e in es]
    n = len(rs)
    return (sum(r["dealt"] for r in rs) / n, sum(r["d_dead"] for r in rs) / n, sum(r["taken"] for r in rs) / n,
            sum(r["a_exposed"] for r in rs) / n, sum(r["d_exposed"] for r in rs) / n)

def phase(u, step, n=0):
    dead = kills = rk = lost = 0.0
    for pid in packs_std:
        at = W.pack(pid, step)
        r = enemy_phase(at[:n] if n else at, u)
        dead += r["dead"]; kills += r["counter_kills"]; rk += r["reckless_turns"]; lost += r["lost"]
    k = len(packs_std)
    return dead / k, kills / k, rk / k, lost / k

print("PLAYER PHASE: its own attack on the step's enemies (avg over the 12 capped standard packs' units)")
print(f"{'unit + weapon':30} {'AS':>3} | step 1: dealt kill  took  self-Exp foe-Exp | step 3: dealt kill took")
for label, u in [("Fighter (CON 18)", FIGHTER), ("Berserker (CON 15)", BERS)]:
    for an, ax in AXES.items():
        uu = replace(u, w=ax)
        s1 = own(uu.at_level(1), 1); s3 = own(uu.at_level(5), 3)
        print(f"{label + ', ' + an:30} {uu.attack_speed():>3} | {s1[0]:12.1f} {s1[1]:4.0%} {s1[2]:5.1f} {s1[3]:7.0%} {s1[4]:7.0%} | {s3[0]:12.1f} {s3[1]:4.0%} {s3[2]:4.1f}")

print("\nENEMY PHASE (Simple Axe): dies | enemies killed on the counter | Reckless turns | HP lost")
for label, u in [("Fighter (CON 18, HP 25)", FIGHTER), ("Berserker (St1 DEF3 HP60 CON15)", BERS)]:
    for n, nl in ((1, "1 attacker"), (2, "2 attackers"), (0, "whole pack")):
        cells = []
        for s in (1, 2, 3):
            d, k, rk, l = phase(u.at_level(STEP_LEVEL[s]), s, n)
            cells.append(f"{d:3.0%} {k:4.2f} {rk:4.2f} {l:4.1f}")
        print(f"  {label:32} {nl:11} " + " | ".join(cells))

print("\nAGAINST SPECIFIC FOES at step 1 (Simple Axe): its attack (dealt / kill / took) | the foe attacks it (dealt to it / its counter kills)")
for cls in ("goblin_sword", "cutthroat", "brute", "hound", "armored_goblin", "stonelet", "crossbowman", "hexer", "raider"):
    e = E[cls]
    cells = []
    for u in (FIGHTER, BERS):
        a = one_exchange(u, e)
        b = one_exchange(e, u)
        cells.append(f"{a['dealt']:4.1f} {a['d_dead']:4.0%} {a['taken']:4.1f} | {b['dealt']:4.1f} {b['a_dead']:4.0%}")
    print(f"  {e.name:15} Fighter {cells[0]}    Berserker {cells[1]}")
print(f"\nBudget, no heals: Fighter {FIGHTER.hp/9:.1f} HP/map; Berserker {(BERS.hp+81)/9:.1f} HP/map (Blood Mead 9 per combat)")
