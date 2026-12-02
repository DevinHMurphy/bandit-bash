import sys, io, contextlib, random, time
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import combos as C
import battle as BT
from sim import *
from roster import SWORD, LANCE, AXE, STEP_LEVEL, ENEMY
R, P = C.R, C.P
N = int(sys.argv[2]) if len(sys.argv) > 2 else 40
STEPS = [int(x) for x in (sys.argv[3] if len(sys.argv) > 3 else "1").split(",")]
F = frozenset
AX70 = replace(AXE, hit=70)
MILITIA = U("Militia", 23, 5, 5, 4, 0, 10, 2, SWORD, growths=(55, 21, 17, 9, 10))
LEVY = U("Levy", 22, 2, 3, 5, 0, 12, 2, LANCE, growths=(35, 12, 14, 22, 5))
AXEMAN = U("Axeman", 23, 2, 3, 4, 0, 15, 2, AX70, growths=(42, 27, 17, 16, 7))
SERJEANT = U("Serjeant", 40, 5, 6, 5, 4, 13, 3, LANCE, (85, 55, 40, 35, 15), traits=F({"level_armor"}), commander=True)
E = dict(R.E0)

def rally(units):
    return [replace(u, traits=u.traits | {"rally"}) for u in units]

ARMIES = {
    "Serjeant + Fighter + Militia + Levy": rally([SERJEANT, P["fighter"], MILITIA, LEVY]),
    "Berserker + Archer + Militia + Levy": [P["berserker"], P["archer"], MILITIA, LEVY],
    "Iron Viper + Brawler + Militia + Levy": [P["iron_viper"], P["brawler"], MILITIA, LEVY],
    "Serjeant + Fighter + Sellsword + Lance Armor": rally([SERJEANT, P["fighter"], P["sellsword"], P["lance_armor"]]),
    "Berserker + Archer + Sellsword + Lance Armor": [P["berserker"], P["archer"], P["sellsword"], P["lance_armor"]],
    "Iron Viper + Brawler + Sellsword + Lance Armor": [P["iron_viper"], P["brawler"], P["sellsword"], P["lance_armor"]],
    "TODAY Drengr + Hakkapel + Archer + Battle Medic": [P["drengr"], P["hakkapel"], P["archer"], P["battle_medic"]],
    "TODAY Iron Viper + Brawler + Lancer + Suncaster": [P["iron_viper"], P["brawler"], P["lancer"], P["suncaster"]],
    "TODAY Berserker + Fighter + Ward + Mage": [P["berserker"], P["fighter"], P["ward"], P["mage"]],
}
if len(sys.argv) > 4:
    keep = sys.argv[4].split(";")
    ARMIES = {k: v for k, v in ARMIES.items() if any(s in k for s in keep)}

def pack(pid, step):
    pool, leader, steps = R.cap2[pid]
    level = STEP_LEVEL[step]
    out, done = [], False
    for cls, n in steps[step - 1].items():
        for _ in range(n):
            u = E[cls]
            if not done and cls == leader:
                out.append(u.at_level(level + 2)); done = True
            else:
                out.append(u.at_level(level))
    return out

STD = [p for p, v in R.cap2.items() if v[0] in ("basic", "hard")]
rng = random.Random(21)
t0 = time.time()
for step in STEPS:
    L = STEP_LEVEL[step]
    print(f"\nSTEP {step} (everyone at level {L}); {N} battles per pack x {len(STD)} standard packs")
    print(f"{'army':48} {'win':>5} {'loss':>5} {'stall':>6} {'rounds':>7} {'any unit lost':>14}   unit lost (share of battles) | HP left when won")
    for name, units in ARMIES.items():
        army = [(u.at_level(L), i == 0) for i, u in enumerate(units)]
        res = [BT.battle(rng, army, pack(p, step)) for p in STD for _ in range(N)]
        n = len(res)
        win = sum(r["outcome"] == "win" for r in res) / n
        loss = sum(r["outcome"] == "loss" for r in res) / n
        stall = 1 - win - loss
        rounds = sum(r["rounds"] for r in res if r["outcome"] == "win") / max(1, sum(r["outcome"] == "win" for r in res))
        anyl = sum(bool(r["lost"]) for r in res) / n
        lost = {u.name: sum(u.name in r["lost"] for r in res) / n for u, _ in army}
        wins = [r for r in res if r["outcome"] == "win"]
        hpl = {u.name: sum(r["hp_left"][u.name] for r in wins) / max(1, len(wins)) for u, _ in army}
        print(f"{name:48} {win:5.0%} {loss:5.0%} {stall:6.0%} {rounds:7.1f} {anyl:14.0%}   "
              + ", ".join(f"{k} {v:.0%}" for k, v in lost.items()) + " | " + ", ".join(f"{k} {v:.0%}" for k, v in hpl.items()))
    print(f"  ({time.time()-t0:.0f}s, cache {len(BT._CACHE)})")
