import sys, io, contextlib, itertools
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import ranged as R
from sim import *
from roster import STEP_LEVEL

E = R.E0
packs_std = [p for p, v in R.cap2.items() if v[0] in ("basic", "hard")]
W = R.PW("", R.PQ, E, packs=R.cap2)

def profile(u0):
    out = {}
    for step in (1, 2, 3):
        u = u0.at_level(STEP_LEVEL[step])
        dead = kills = rk = lost = 0.0
        for pid in packs_std:
            r = enemy_phase(W.pack(pid, step), u)
            dead += r["dead"]; kills += r["counter_kills"]; rk += r["reckless_turns"]; lost += r["lost"]
        n = len(packs_std)
        es = W.enemy_units(step)
        cost = sum(one_exchange(e, u, d_state={"hp": u.hp, "st": u.stance, "blk": vanguard_block(u)})["dealt"] for e in es) / len(es)
        own = [one_exchange(u, e, a_state={"hp": u.hp, "st": u.stance, "blk": vanguard_block(u)}) for e in es]
        out[step] = dict(dead=dead / n, kills=kills / n, rk=rk / n, lost=lost / n, cost=cost,
                         own_kill=sum(o["d_dead"] for o in own) / len(own),
                         own_exposed=sum(o["a_exposed"] for o in own) / len(own),
                         own_taken=sum(o["taken"] for o in own) / len(own))
    return out

def line(name, u0, mead):
    pr = profile(u0)
    budget = (u0.hp + (81 if mead else 0)) / 9
    cells = []
    for s in (1, 2, 3):
        x = pr[s]
        cells.append(f"{x['dead']:3.0%} {x['kills']:4.2f} {x['rk']:4.2f} {budget / x['cost']:3.1f}")
    own = pr[1]
    return pr, f"{name:34}" + " | ".join(cells) + f" | own atk s1: kill {own['own_kill']:3.0%}, ends Exposed {own['own_exposed']:3.0%}"

print("WHOLE PACK attacks it in one enemy phase (12 standard packs, capped, proposed enemy side). Per step: dead%, enemies it kills")
print("on the counter, counter turns with Reckless active, enemy attacks it can afford per map (no heals; Blood Mead for the Berserker)")
print(f"{'':34}{'step 1':^25}|{'step 2':^25}|{'step 3':^25}")
B = R.PQ["berserker"]
rows = []
for st, df, hp, con in itertools.product((1, 2), (5, 3, 1), (40, 50, 60), (12, 15)):
    u = replace(B, stance=st, df=df, hp=hp, con=con)
    pr, txt = line(f"Bers St{st} DEF{df} HP{hp} CON{con}", u, True)
    rows.append((st, df, hp, con, pr, txt))
for r in rows:
    print(r[5])
print()
F = replace(R.PQ["fighter"])
print(line("REF Fighter (CON 15, HP 25, St 3)", F, False)[1])
print(line("REF Drengr", R.PQ["drengr"], False)[1])
print(line("REF Berserker today (St1 DEF5 HP40 CON12)", replace(B, stance=1, con=12), True)[1])
