import sys, io, contextlib
sys.path.insert(0, sys.argv[1])
with contextlib.redirect_stdout(io.StringIO()):
    import basics as B
from sim import *
from roster import SWORD, LANCE, AXE, STEP_LEVEL
P = B.P
MILITIA = U("Militia", 23, 5, 5, 4, 0, 10, 2, SWORD, growths=(55, 21, 17, 9, 10))
LEVY = U("Levy", 22, 2, 3, 5, 0, 12, 2, LANCE, growths=(35, 12, 14, 22, 5))
CHOPPER = U("Chopper", 23, 2, 3, 4, 0, 15, 2, replace(AXE, hit=70), growths=(42, 27, 17, 16, 7))
STRIKERS = {"sellsword", "fighter", "brawler", "hakkapel"}
HOLDERS = {"lancer", "lance_armor", "ward"}
ROLE = {k: v for k, v in B.R.ROLE.items() if k not in ("drengr", "berserker", "iron_viper")}
cache = {}
def m(u, step):
    key = (u, step)
    if key not in cache:
        uu = u.at_level(STEP_LEVEL[step])
        two, allp = B.survival(uu, step)
        cache[key] = (B.offense(uu, step) if not uu.w.staff else 0.0, two, allp)
    return cache[key]
basics = {b.name: [m(b, s) for s in (1, 2, 3)] for b in (MILITIA, LEVY, CHOPPER)}
print("BASICS (level 1 / 3 / 5): offense | 2 attackers | whole pack")
for name, v in basics.items():
    print(f"  {name:8} " + " | ".join(f"{x[0]:4.1f} {x[1]:3.0%} {x[2]:3.0%}" for x in v))
print("\nUNITS with their Simple weapon (no prefix, average growths), level 1 / 3 / 5")
for uid, role in ROLE.items():
    u = P[uid]
    v = [m(u, s) for s in (1, 2, 3)]
    ok_bar = (v[0][1] <= 0.10 and v[0][2] <= 0.50) if role in ("front", "tank") else v[0][1] <= 0.25
    if uid in STRIKERS:
        ref = "Militia"
        s2 = [v[i][0] > basics["Militia"][i][0] for i in range(3)]
        extra = ""
        if u.w.profile == "power":
            s2 = [s2[i] and v[i][0] > basics["Chopper"][i][0] for i in range(3)]
            ref = "Militia, Chopper"
        test = f"damage vs {ref}"
    elif uid in HOLDERS:
        s2 = [v[i][2] < basics["Levy"][i][2] for i in range(3)]
        test = "whole pack vs Levy"
    else:
        s2 = None
        test = "(no basic of its role)"
    s2txt = "/".join("yes" if x else "NO" for x in s2) if s2 else "-"
    print(f"  {u.name:12} {role:9} {u.w.profile:8} AS {u.attack_speed():2} | " + " | ".join(f"{x[0]:4.1f} {x[1]:3.0%} {x[2]:3.0%}" for x in v)
          + f" | step-1 bar {'met' if ok_bar else 'NO'} | beats its basic ({test}): {s2txt}")
