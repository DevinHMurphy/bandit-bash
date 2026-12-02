import sys, io, contextlib
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import ranged as R
from sim import *
from roster import STEP_LEVEL

P = dict(R.PQ)
P["fighter"] = replace(P["fighter"], con=18, hp=25, df=4)
P["berserker"] = replace(P["berserker"], stance=1, df=3, hp=60, con=15)
P["brawler"] = replace(P["brawler"], traits=frozenset({"breaker"}))
W = R.PW("", P, R.E0, packs=R.cap2)
STEP = 1
FOES = W.enemy_units(STEP)  # every fighter of the 12 capped standard packs at step 1, once per appearance
PARTNERS = [k for k in R.ROLE if k not in ("drengr", "berserker", "iron_viper", "battle_medic")]

def after(a, d, d_state):
    """Distribution of d's (hp, st, blk) after a attacks it from d_state; a starts fresh."""
    start = {"hp": {"A": a.hp, "D": d_state[0]}, "st": {"A": a.stance, "D": d_state[1]}, "blk": {"A": 0, "D": d_state[2]}}
    outs, _ = exchange(a, d, start)
    res = {}
    for q, s in outs:
        k = (s["hp"]["D"], s["st"]["D"], s["blk"]["D"])
        res[k] = res.get(k, 0.0) + q
    return res

def kill_after(dist, finisher, foe):
    total = 0.0
    for (hp, st, blk), p in dist.items():
        if hp <= 0:
            total += p
            continue
        for k, q in after(finisher, foe, (hp, st, blk)).items():
            if k[0] <= 0:
                total += p * q
    return total

viper = P["iron_viper"]
print("IRON VIPER (finisher): the partner attacks a step-1 foe first, then the Viper attacks it the same phase.")
print("P(foe dead): Viper alone, partner alone, partner then Viper; foe Exposed after the partner")
alone = sum(kill_after({(f.hp, f.stance, 0): 1.0}, viper, f) for f in FOES) / len(FOES)
rows = []
for pid in PARTNERS:
    x = P[pid]
    ka = kx = exp = 0.0
    for f in FOES:
        d = after(x, f, (f.hp, f.stance, 0))
        kx += sum(p for k, p in d.items() if k[0] <= 0)
        exp += sum(p for k, p in d.items() if k[0] > 0 and k[1] == 0)
        ka += kill_after(d, viper, f)
    n = len(FOES)
    rows.append((ka / n, x.name, kx / n, exp / n))
print(f"  Viper alone {alone:.0%}")
for ka, name, kx, exp in sorted(rows, reverse=True)[:8]:
    print(f"  {name:12} alone {kx:4.0%}, then Viper {ka:4.0%} (gain over the partner alone {ka-kx:+4.0%}); foe Exposed {exp:4.0%}")

print("\nBERSERKER (bruiser): it can't counter range-2 attackers. Partner's P(kill) on each in one attack at step 1, and damage dealt")
RANGED = ["crossbowman", "hexer", "cutthroat", "raider"]
rows = []
for pid in PARTNERS:
    x = P[pid]
    ks = [one_exchange(x, R.E0[c]) for c in RANGED]
    rows.append((sum(k["d_dead"] for k in ks) / 4, x.name, ks))
for avg, name, ks in sorted(rows, reverse=True, key=lambda r: (r[0], sum(k['dealt'] for k in r[2])))[:8]:
    print(f"  {name:12} " + " | ".join(f"{c[:5]} {k['dealt']:4.1f} {k['d_dead']:3.0%} took {k['taken']:3.1f}" for c, k in zip(RANGED, ks)))
b = P["berserker"]
print("  Berserker's enemy phase, whole pack at step 1 (avg over packs): dead, counter kills, Reckless turns")
STD = [p for p, v in R.cap2.items() if v[0] in ("basic", "hard")]
for label, blk in (("no Block", 0), ("Shelter 7 Block (Battle Medic)", 7)):
    rs = [enemy_phase(W.pack(p, 1), b, target_state={"hp": b.hp, "st": b.stance, "blk": blk}) for p in STD]
    n = len(rs)
    print(f"    {label:32} dead {sum(r['dead'] for r in rs)/n:3.0%}, kills {sum(r['counter_kills'] for r in rs)/n:.2f}, Reckless {sum(r['reckless_turns'] for r in rs)/n:.2f}, HP lost {sum(r['lost'] for r in rs)/n:.1f}")
ranged_packs = [p for p in STD if any(c in R.RANGED for c in R.cap2[p][2][0])]
for label, strip in (("ranged packs as they are", False), ("the same packs, their ranged unit killed first", True)):
    rs = []
    for p in ranged_packs:
        at = W.pack(p, 1)
        if strip:
            names = {R.E0[c].name for c in R.RANGED}
            idx = next(i for i, e in enumerate(at) if e.name in names)
            at = at[:idx] + at[idx + 1:]
        rs.append(enemy_phase(at, b))
    n = len(rs)
    print(f"    {label:46} dead {sum(r['dead'] for r in rs)/n:3.0%}, kills {sum(r['counter_kills'] for r in rs)/n:.2f}, HP lost {sum(r['lost'] for r in rs)/n:.1f}")

dr = P["drengr"]
print("\nDRENGR (anchor): a foe attacks the Drengr in the enemy phase (keeping its HP and Stance losses into your phase);")
print("then the partner attacks it. P(foe dead): fresh foe vs a foe that attacked the Drengr; foe Exposed after attacking it")
rows = []
exp_after = 0.0
for pid in PARTNERS:
    x = P[pid]
    kf = kd = 0.0
    for f in FOES:
        start = {"hp": {"A": f.hp, "D": dr.hp}, "st": {"A": f.stance, "D": dr.stance}, "blk": {"A": 0, "D": vanguard_block(dr)}}
        outs, _ = exchange(f, dr, start)
        dist = {}
        for q, s in outs:
            k = (s["hp"]["A"], s["st"]["A"], 0)
            dist[k] = dist.get(k, 0.0) + q
        if pid == PARTNERS[0]:
            exp_after += sum(p for k, p in dist.items() if k[0] > 0 and k[1] == 0)
        kf += kill_after({(f.hp, f.stance, 0): 1.0}, x, f)
        kd += kill_after(dist, x, f)
    n = len(FOES)
    rows.append((kd / n, x.name, kf / n))
print(f"  foes Exposed after attacking the Drengr: {exp_after/len(FOES):.0%}")
for kd, name, kf in sorted(rows, reverse=True)[:8]:
    print(f"  {name:12} fresh foe {kf:4.0%} -> after it hit the Drengr {kd:4.0%} ({kd-kf:+4.0%})")
