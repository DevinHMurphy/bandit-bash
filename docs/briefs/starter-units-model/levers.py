"""P21: the four Q12 levers, measured against the role yardsticks (Q10 proposal, assumed).

Baseline B0 = the playtest fixes as recommended (no rule change): every axe +5 Hit, weights kept;
Fighter and Berserker CON 15; Hound and Bloodhound MGT 5, Fangs None; Berserker Stance 2.
"""
import statistics
import sys
import time

sys.path.insert(0, sys.argv[1])
from sim import *  # noqa
from roster import *  # noqa

T0 = time.time()

# --- regression: the five engine cases (engine 2,000 runs) --------------------------------------
_FANG = W("fangs", 0, 2, 90, 0, 0, "nimble")
_DUMMY = W("bow", 0, 1, 0, 0, 0, "none", rmin=5, rmax=5)
_checks = [
    (U("h", 20, 7, 6, 1, 0, 10, 1, _FANG), U("d", 40, 7, 4, 5, 5, 12, 2, W("a", 10, 1, 65, 0, 15, "power")), 0, 25.74),
    (U("h", 20, 5, 6, 1, 0, 10, 1, _FANG), U("d", 40, 7, 4, 5, 5, 12, 2, W("a", 10, 1, 70, 0, 12, "power")), 0, 4.78),
    (U("a", 30, 5, 4, 0, 0, 10, 2, W("a", 10, 1, 65, 0, 15, "power")), U("d", 99, 0, 4, 3, 3, 10, 2, _DUMMY), 3, 9.71),
    (U("a", 30, 5, 8, 0, 0, 10, 2, W("g", 2, 2, 100, 0, 1, "none")), U("d", 99, 0, 4, 3, 3, 10, 2, _DUMMY), 0, 28.47),
    (U("a", 25, 6, 4, 1, 3, 7, 2, W("g", 2, 2, 100, 0, 1, "none")), U("d", 19, 3, 6, 3, 2, 8, 2, W("l", 7, 1, 80, 0, 12, "balance")), 0, 13.00),
]
for a, d, blk, eng in _checks:
    got = one_exchange(a, d, d_state={"hp": d.hp, "st": d.stance, "blk": blk}, dist=1)["dealt"]
    assert abs(got - eng) < 0.4, (a.name, got, eng)

ROLE = {
    "drengr": "front commander", "berserker": "front commander", "iron_viper": "finisher",
    "thief": "finisher", "sellsword": "front", "fighter": "front", "hakkapel": "front",
    "lancer": "front", "brawler": "front", "lance_armor": "tank", "ward": "tank",
    "archer": "back", "mage": "back", "shaman": "back", "suncaster": "back", "freewing": "back",
    "battle_medic": "support",
}
FRONT = [k for k, r in ROLE.items() if r in ("front", "tank", "front commander")]
BACK = [k for k, r in ROLE.items() if r in ("back", "finisher", "support")]
PACKS_STD = [p for p, v in PACKS.items() if v[0] in ("basic", "hard")]
NO_HEAL_MAPS = 9
BLOOD_MEAD_PER_MAP = 9

AXE70 = replace(AXE, hit=70)
WRENCH85 = replace(WRENCH, hit=85)


class World:
    def __init__(self, name, players, enemies, rules=Rules(), enemy_levels=(1, 3, 5), trim=False):
        self.name = name
        self.players = players
        self.enemies = enemies
        self.rules = rules
        self.enemy_levels = dict(zip((1, 2, 3), enemy_levels))
        self.trim = trim

    def pack(self, pid, step):
        pool, leader, steps = PACKS[pid]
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
        if self.trim and step > 1:
            out = out[:-1]
        return out

    def unit(self, uid, step):
        return self.players[uid].at_level(STEP_LEVEL[step])

    def mistake(self, uid, step, n):
        u = self.unit(uid, step)
        vals = [enemy_phase(self.pack(p, step)[:n] if n else self.pack(p, step), u, self.rules)["dead"]
                for p in PACKS_STD]
        return sum(vals) / len(vals)

    def mix(self, step):
        counts = {}
        for pid in PACKS_STD:
            for e in self.pack(pid, step):
                counts[e.name] = counts.get(e.name, 0) + 1
        return counts

    def enemy_units(self, step):
        """Every fighting enemy of the standard packs at a step, each once per appearance."""
        return [e for pid in PACKS_STD for e in self.pack(pid, step)]

    def attack_cost(self, uid, step):
        u = self.unit(uid, step)
        es = self.enemy_units(step)
        start = {"hp": u.hp, "st": u.stance, "blk": vanguard_block(u)}
        return sum(one_exchange(e, u, self.rules, d_state=start)["dealt"] for e in es) / len(es)

    def offense(self, step):
        """Player units' own attacks on the step's enemies: mean damage dealt, kill chance, HP lost."""
        es = self.enemy_units(step)
        dealt = kill = taken = 0.0
        n = 0
        for uid, p in self.players.items():
            if p.w.staff:
                continue
            u = self.unit(uid, step)
            for e in es:
                r = one_exchange(u, e, self.rules, a_state={"hp": u.hp, "st": u.stance, "blk": vanguard_block(u)})
                dealt += r["dealt"]; kill += r["d_dead"]; taken += r["taken"]
                n += 1
        return dealt / n, kill / n, taken / n


def baseline_players():
    p = {**COMMANDERS, **PLAYER}
    p["fighter"] = replace(p["fighter"], w=AXE70, con=15)
    p["berserker"] = replace(p["berserker"], w=AXE70, con=15, stance=2)
    return p


def baseline_enemies():
    e = dict(ENEMY)
    for k in ("brute", "goblin_axe", "brigand_captain"):
        e[k] = replace(e[k], w=AXE70)
    e["sapper"] = replace(e["sapper"], w=WRENCH85)
    for k in ("hound", "bloodhound"):
        e[k] = replace(e[k], mgt=5, w=replace(FANGS, profile="none"))
    return e


def with_hp(players, adds):
    return {k: replace(v, hp=v.hp + adds.get(k, 0)) for k, v in players.items()}


def with_phase_block(players, per_level, ids):
    return {k: (replace(v, phase_block_per_level=per_level) if k in ids else v) for k, v in players.items()}


def scorecard(w: World, show=True):
    fails = []
    rows = {}
    for uid, role in ROLE.items():
        two = [w.mistake(uid, s, 2) for s in (1, 2, 3)]
        allp = [w.mistake(uid, s, 0) for s in (1, 2, 3)]
        rows[uid] = (two, allp)
        if role == "front commander":
            cost = [w.attack_cost(uid, s) for s in (1, 2, 3)]
            u = w.players[uid]
            budget = (u.hp + (BLOOD_MEAD_PER_MAP * NO_HEAL_MAPS if u.has("reckless") else 0)) / NO_HEAL_MAPS
            per_map = [budget / max(c, 0.01) for c in cost]
            ok = max(allp) <= 0.10 and min(per_map) >= 2.0
            note = f"whole pack {fmt(allp)}, attacks/map {' / '.join(f'{x:.1f}' for x in per_map)}"
        elif role in ("front", "tank"):
            ok = max(two) <= 0.10 and max(allp) <= 0.50
            note = f"2 attackers {fmt(two)}, whole pack {fmt(allp)}"
        else:
            ok = max(two) <= 0.25
            note = f"2 attackers {fmt(two)}"
        if not ok:
            fails.append((w.players[uid].name, note))
    if show:
        print(f"  passes {len(ROLE) - len(fails)}/{len(ROLE)}; fails:")
        for name, note in fails:
            print(f"    {name:13} {note}")
    return rows, fails


def fmt(vals):
    return " / ".join(f"{v:3.0%}" for v in vals)


def triangle_equal(rules):
    body = lambda wpn: U("x", 22, 5, 5, 3, 2, 10, 2, wpn)
    return (duel_both(body(AXE70), body(LANCE), rules)["win1"],
            duel_both(body(LANCE), body(SWORD), rules)["win1"],
            duel_both(body(SWORD), body(AXE70), rules)["win1"])


GROUPS = {
    "power": ["fighter", "shaman", "berserker", "brute", "goblin_axe", "hexer", "sapper"],
    "balance": ["lancer", "hakkapel", "lance_armor", "ward", "mage", "goblin_lance", "raider"],
    "nimble": ["sellsword", "thief", "freewing", "suncaster", "drengr", "iron_viper",
               "goblin_sword", "cutthroat", "armored_goblin", "warcaller", "hound"],
}


def triangle_real(w: World, level):
    out = {}
    for fav, unf in (("power", "balance"), ("balance", "nimble"), ("nimble", "power")):
        wins = []
        for fi in GROUPS[fav]:
            for ui in GROUPS[unf]:
                f_is_p, u_is_p = fi in w.players, ui in w.players
                if f_is_p == u_is_p:
                    continue  # player against enemy only
                f = (w.players if f_is_p else w.enemies)[fi].at_level(level)
                u = (w.players if u_is_p else w.enemies)[ui].at_level(level)
                wins.append(duel_both(f, u, w.rules)["win1"])
        out[f"{fav}>{unf}"] = (statistics.median(wins), sum(x > 0.9 for x in wins), sum(x < 0.5 for x in wins), len(wins))
    return out


def report(w: World, triangle=False):
    print(f"\n### {w.name}")
    rows, fails = scorecard(w)
    off = [w.offense(s) for s in (1, 3)]
    print(f"  player offense per own attack, step 1 / 3: dealt {off[0][0]:.1f} / {off[1][0]:.1f}, "
          f"kill {off[0][1]:.0%} / {off[1][1]:.0%}, counter damage taken {off[0][2]:.1f} / {off[1][2]:.1f}")
    eq = triangle_equal(w.rules)
    print(f"  triangle, equal bodies: Power>Balance {eq[0]:.0%}, Balance>Nimble {eq[1]:.0%}, Nimble>Power {eq[2]:.0%}")
    if triangle:
        for lvl in (1, 5):
            t = triangle_real(w, lvl)
            print(f"  triangle, real units L{lvl}: " + "; ".join(
                f"{k} median {v[0]:.0%} ({v[1]}/{v[3]} >90%, {v[2]}/{v[3]} <50%)" for k, v in t.items()))
    return rows, fails


if __name__ == "__main__":
    which = sys.argv[2] if len(sys.argv) > 2 else "all"
    P0, E0 = baseline_players(), baseline_enemies()
    worlds = {
        "B0": World("B0 baseline: playtest fixes, rules as built", P0, E0),
        "b1": World("b1 armor refills each turn (rule)", P0, E0, Rules(armor_each_turn=True)),
        "b2": World("b2 front line Block at Phase Start = 1 x level (front units, tanks, Berserker)", with_phase_block(P0, 1, set(FRONT) - {"drengr"}), E0),
        "b3": World("b3 front line Block at Phase Start = 2 x level (Vanguard's rate)", with_phase_block(P0, 2, set(FRONT) - {"drengr"}), E0),
        "b4": World("b4 = b1 + b2", with_phase_block(P0, 1, set(FRONT) - {"drengr"}), E0, Rules(armor_each_turn=True)),
        "c1": World("c1 enemy levels 1 / 2 / 4 (players stay 1 / 3 / 5)", P0, E0, enemy_levels=(1, 2, 4)),
        "c2": World("c2 enemy levels 1 / 2 / 3", P0, E0, enemy_levels=(1, 2, 3)),
        "c3": World("c3 steps 2 and 3 field one enemy fewer (last in setup order; a proxy)", P0, E0, trim=True),
        "d1": World("d1 Slip+: a Nimble unit's first landed hit each exchange costs +1 Stance (Steadfast caps)", P0, E0, Rules(slip_plus=True)),
        "d2": World("d2 soft triangle: favored profile +10 Hit, unfavored -10", P0, E0, Rules(triangle_hit=10)),
        "d3": World("d3 = d1 + d2", P0, E0, Rules(slip_plus=True, triangle_hit=10)),
    }
    keys = list(worlds) if which == "all" else which.split(",")
    for k in keys:
        report(worlds[k], triangle=k in ("B0", "d1", "d2", "d3"))
        print(f"  ({time.time() - T0:.0f}s)")
