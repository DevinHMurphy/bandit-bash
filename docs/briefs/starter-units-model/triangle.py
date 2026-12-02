import sys, time, statistics
sys.path.insert(0, sys.argv[1])
from sim import *
from roster import *

OFF = Rules(profiles=False)
body = lambda w, name: U(name, 22, 5, 5, 3, 2, 10, 2, w)
t0 = time.time()
print("CONTROLLED: same body (HP 22 MGT 5 SPD 5 DEF 3 RES 2 CON 10 Stance 2); duel to the death, initiative averaged")
print("Attack Speed with the weapon: sword 5, lance 3, axe 0 (axe at wt 12: 3)")
for label, w1, w2 in [("Power (axe) vs Balance (lance)", AXE, LANCE),
                      ("Balance (lance) vs Nimble (sword)", LANCE, SWORD),
                      ("Nimble (sword) vs Power (axe)", SWORD, AXE),
                      ("Power (axe wt12 Hit70) vs Balance", replace(AXE, wt=12, hit=70), LANCE),
                      ("Nimble (sword) vs Power (axe wt12 Hit70)", SWORD, replace(AXE, wt=12, hit=70))]:
    on = duel_both(body(w1, "x"), body(w2, "y"))
    off = duel_both(body(w1, "x"), body(w2, "y"), OFF)
    print(f"  {label:42} first wins {on['win1']:5.1%} (rules off {off['win1']:5.1%}, triangle {on['win1']-off['win1']:+5.1%})  winner HP left {on['hp1']:.0%}")
print(f"  ({time.time()-t0:.1f}s)")

POWER = {"p": ["fighter", "shaman"], "c": ["berserker"], "e": ["brute", "goblin_axe", "hexer", "sapper"]}
BAL = {"p": ["lancer", "hakkapel", "lance_armor", "ward", "mage"], "c": [], "e": ["goblin_lance", "raider"]}
NIM = {"p": ["sellsword", "thief", "freewing", "suncaster"], "c": ["drengr", "iron_viper"], "e": ["goblin_sword", "cutthroat", "armored_goblin", "warcaller", "hound"]}
ALLP = {**PLAYER, **COMMANDERS}

def side_units(group, side, level):
    ids = group["p"] + group["c"] if side == "player" else group["e"]
    table = ALLP if side == "player" else ENEMY
    return [(i, table[i].at_level(level)) for i in ids]

def edge(name, fav, unf, level):
    rows = []
    for fav_side, unf_side in (("player", "enemy"), ("enemy", "player")):
        for fi, f in side_units(fav, fav_side, level):
            for ui, u in side_units(unf, unf_side, level):
                on = duel_both(f, u)
                off = duel_both(f, u, OFF)
                rows.append((f.name, u.name, on["win1"], off["win1"], on["hp1"]))
    wins = [r[2] for r in rows]
    deltas = [r[2] - r[3] for r in rows]
    print(f"\n{name} at level {level}: favored side wins median {statistics.median(wins):.0%} "
          f"(range {min(wins):.0%}-{max(wins):.0%}); triangle's share median {statistics.median(deltas):+.0%} "
          f"(range {min(deltas):+.0%} to {max(deltas):+.0%}); {sum(w > 0.9 for w in wins)}/{len(wins)} pairs above 90%, {sum(w < 0.5 for w in wins)}/{len(wins)} below 50%")
    for r in sorted(rows, key=lambda r: -r[2]):
        print(f"    {r[0]:15} vs {r[1]:15} {r[2]:5.0%}  (off {r[3]:4.0%}, {r[2]-r[3]:+4.0%})")

for level in (1, 5):
    edge("POWER beats BALANCE", POWER, BAL, level)
    edge("BALANCE beats NIMBLE", BAL, NIM, level)
    edge("NIMBLE beats POWER", NIM, POWER, level)
print(f"\n({time.time()-t0:.1f}s)")
