import sys, io, contextlib
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import ranged as R
from sim import *
from roster import STEP_LEVEL

P = dict(R.PQ)
P["fighter"] = replace(P["fighter"], con=18, hp=25, df=4)
P["berserker"] = replace(P["berserker"], stance=1, df=3, hp=60, con=15)
W = R.PW("", P, R.E0, packs=R.cap2)
STD = [p for p, v in R.cap2.items() if v[0] in ("basic", "hard")]
FEEBLE = dict(mgt=-2, spd=-2); FRAIL = dict(hp=-4); SLUG = dict(spd=-2)

def prefixed(u, d):
    return replace(u, **{k: getattr(u, k) + v for k, v in d.items()})

def stats(u0, step):
    u = u0.at_level(STEP_LEVEL[step])
    two = sum(enemy_phase(W.pack(p, step)[:2], u)["dead"] for p in STD) / len(STD)
    allr = [enemy_phase(W.pack(p, step), u) for p in STD]
    allp = sum(r["dead"] for r in allr) / len(STD)
    ck = sum(r["counter_kills"] for r in allr) / len(STD)
    es = W.enemy_units(step)
    if u.w.staff:
        return two, allp, ck, None
    own = [one_exchange(u, e, a_state={"hp": u.hp, "st": u.stance, "blk": vanguard_block(u)}) for e in es]
    n = len(own)
    return two, allp, ck, (sum(o["dealt"] for o in own) / n, sum(o["d_dead"] for o in own) / n, sum(o["taken"] for o in own) / n)

print(f"{'unit':13}{'role':16}{'prof':8}| step 1: 2atk  pack  ctrK  own: dealt kill took | step 3: 2atk pack ctrK dealt kill | worst prefix at step 1 (2atk): Feeble / Frail / Sluggish")
for uid, role in R.ROLE.items():
    u = P[uid]
    a = stats(u, 1); b = stats(u, 3)
    own1 = f"{a[3][0]:5.1f} {a[3][1]:4.0%} {a[3][2]:4.1f}" if a[3] else "   (staff)     "
    own3 = f"{b[3][0]:5.1f} {b[3][1]:4.0%}" if b[3] else "  (staff) "
    worst = ""
    if not u.commander:
        ws = [stats(prefixed(u, d), 1)[0] for d in (FEEBLE, FRAIL, SLUG)]
        worst = " / ".join(f"{x:3.0%}" for x in ws)
    print(f"{u.name:13}{role:16}{u.w.profile:8}| {a[0]:9.0%} {a[1]:5.0%} {a[2]:4.2f}  {own1} | {b[0]:11.0%} {b[1]:4.0%} {b[2]:4.2f} {own3} | {worst}")
