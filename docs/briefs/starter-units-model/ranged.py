import sys, copy
sys.path.insert(0, sys.argv[1])
from levers import *
import roster

RANGED = {"crossbowman", "hexer", "hex_matron"}
MELEE_STANDIN = {"shield_and_bolt": "stonelet", "hex_and_knife": "cutthroat", "stone_golem_escort": "armored_goblin",
                 "hex_matron_escort": "cutthroat", "sellswords": "armored_goblin", "goblin_guard": "armored_goblin",
                 "field_hospital": "brute", "brigand_captain_escort": "brute", "shield_and_bolt_hard": "stonelet"}
Q14_HP = {"thief": 24, "mage": 25, "shaman": 22, "suncaster": 25, "freewing": 23, "battle_medic": 25,
          "archer": 26, "sellsword": 23, "fighter": 25, "brawler": 30, "lancer": 31}

def capped_packs(key_cap):
    packs = copy.deepcopy(PACKS)
    changed = []
    for pid, (pool, leader, steps) in packs.items():
        cap = {"basic": 1, "hard": 2, "key": key_cap}[pool]
        for i, counts in enumerate(steps):
            boss_ranged = 1 if pool == "key" and leader in RANGED else 0
            n = boss_ranged + sum(v for k, v in counts.items() if k in RANGED)
            over = n - cap
            if over <= 0:
                continue
            new = dict(counts)
            for cls in ("crossbowman", "hexer"):  # Crossbowmen go first; a pack's signature Hexer stays
                while over > 0 and new.get(cls, 0) > 0 and not (cls == leader and new[cls] == 1):
                    new[cls] -= 1
                    over -= 1
                    standin = MELEE_STANDIN[pid]
                    new[standin] = new.get(standin, 0) + 1
                if new.get(cls) == 0:
                    del new[cls]
            steps[i] = new
            changed.append(f"{pid} step {i+1}: {counts} -> {new}")
    return packs, changed

class PW(World):
    def __init__(self, *a, packs=None, **k):
        super().__init__(*a, **k)
        self.packs = copy.deepcopy(packs if packs is not None else PACKS)

    def pack(self, pid, step):
        pool, leader, steps = self.packs[pid]
        level = self.enemy_levels[step] + (1 if pool == "key" else 0)
        out, done = [], pool == "key"
        if pool == "key":
            out.append(self.enemies[leader].at_level(self.enemy_levels[step] + 2))
        for cls, n in steps[step - 1].items():
            for _ in range(n):
                e = self.enemies[cls]
                if e.w.staff:
                    continue
                if not done and cls == leader:
                    out.append(e.at_level(level + 2))
                    done = True
                else:
                    out.append(e.at_level(level))
        return out


P0, E0 = baseline_players(), baseline_enemies()
PQ = {k: (replace(v, hp=Q14_HP[k]) if k in Q14_HP else v) for k, v in P0.items()}
cap2, ch2 = capped_packs(2)
cap1, ch1 = capped_packs(1)
print("Packs the cap changes (key cap 2):"); [print("  " + c) for c in ch2]
print("Extra with key cap 1:"); [print("  " + c) for c in ch1 if c not in ch2]

E_hit = dict(E0); E_hit["crossbowman"] = replace(E0["crossbowman"], w=replace(E0["crossbowman"].w, hit=80))
E_dmg = dict(E0); E_dmg["crossbowman"] = replace(E0["crossbowman"], mgt=4)

for hp_label, P in (("TODAY'S HP", P0), ("Q14 HP", PQ)):
    worlds = {
        "no cap": PW("", P, E0),
        "cap (key 2)": PW("", P, E0, packs=cap2),
        "cap (key 1)": PW("", P, E0, packs=cap1),
        "Xbow Hit 80": PW("", P, E_hit),
        "Xbow MGT 4": PW("", P, E_dmg),
    }
    print(f"\n{hp_label}: STEP 1 P(dead), 2 attackers | whole pack, averaged over the 12 standard packs; key packs (all steps, whole pack)")
    print(f"{'unit':13}" + "".join(f"{k:>24}" for k in worlds))
    for uid in ROLE:
        cells = []
        for w in worlds.values():
            two, allp = w.mistake(uid, 1, 2), w.mistake(uid, 1, 0)
            key = []
            for step in (1, 2, 3):
                u = w.unit(uid, step)
                for pid, v in w.packs.items():
                    if v[0] == "key":
                        key.append(enemy_phase(w.pack(pid, step), u, w.rules)["dead"])
            cells.append(f"{two:3.0%} | {allp:3.0%} | k {sum(key)/len(key):3.0%}")
        print(f"{P[uid].name:13}" + "".join(f"{c:>24}" for c in cells))
    for name, w in worlds.items():
        o = w.offense(1)
        print(f"  {name:12} player offense at step 1: dealt {o[0]:.1f}, kill {o[1]:.0%}, counter damage taken {o[2]:.1f}")
