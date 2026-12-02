"""Abstract battles for the starter-unit question: an army against a pack, phase by phase.

No map: every unit reaches every other (focus fire is free for both sides). Each exchange is drawn
from sim.exchange's exact outcome distribution. Player units pick the target with the best kill
chance, then the best expected damage; enemies do the same (ruthless AI: kills first). A Hedge
Healer heals the most wounded ally 13 HP (Minor Heal 5 + MGT 8, 3 uses) and gives it 1 Stance.
A Battle Medic gives the most wounded ally 7 Block (Shelter 3 + MGT 4). Stance refreshes and Block
clears at each side's Phase Start (Vanguard then grants its Block). The run is lost when the
commander falls; a battle not won by MAX_ROUNDS counts as a stall.
"""
import random
import sys

sys.path.insert(0, sys.argv[1] if len(sys.argv) > 1 else ".")
from sim import exchange, vanguard_block, replace  # noqa

MAX_ROUNDS = 12
_CACHE = {}


def outcomes(a, d, ha, hd, sa, sd, ba, bd):
    key = (a, d, ha, hd, sa, sd, ba, bd)
    if key not in _CACHE:
        start = {"hp": {"A": ha, "D": hd}, "st": {"A": sa, "D": sd}, "blk": {"A": ba, "D": bd}}
        outs, _ = exchange(a, d, start)
        merged = {}
        for p, s in outs:
            k = (s["hp"]["A"], s["hp"]["D"], s["st"]["A"], s["st"]["D"], s["blk"]["A"], s["blk"]["D"])
            merged[k] = merged.get(k, 0.0) + p
        items = list(merged.items())
        kill = sum(p for k, p in items if k[1] <= 0)
        dealt = sum(p * (hd - max(k[1], 0)) for k, p in items)
        taken = sum(p * (ha - max(k[0], 0)) for k, p in items)
        _CACHE[key] = (items, kill, dealt, taken)
    return _CACHE[key]


class Fighter:
    def __init__(self, u, side, commander=False):
        self.u, self.side, self.commander = u, side, commander
        self.hp, self.st, self.blk = u.hp, u.stance, 0
        self.uses = 3

    @property
    def alive(self):
        return self.hp > 0


def _attack(rng, a, d):
    items, _, _, _ = outcomes(a.u, d.u, a.hp, d.hp, a.st, d.st, a.blk, d.blk)
    r = rng.random()
    acc = 0.0
    for k, p in items:
        acc += p
        if r <= acc:
            break
    a.hp, d.hp, a.st, d.st, a.blk, d.blk = k


def _phase(rng, actors, foes):
    for x in actors:
        x.st = x.u.stance
        x.blk = vanguard_block(x.u)
    for x in sorted(actors, key=lambda f: f.u.w.staff):
        if not x.alive or not any(f.alive for f in foes):
            continue
        if x.u.w.staff:
            hurt = [f for f in actors if f.alive and f.hp < f.u.hp]
            if not hurt:
                continue
            t = min(hurt, key=lambda f: f.hp / f.u.hp)
            if x.u.name == "Hedge Healer":
                if x.uses > 0:
                    x.uses -= 1
                    t.hp = min(t.u.hp, t.hp + 13)
                    t.st += 1
            else:
                t.blk += 7
            continue
        best = None
        for f in foes:
            if not f.alive:
                continue
            _, kill, dealt, taken = outcomes(x.u, f.u, x.hp, f.hp, x.st, f.st, x.blk, f.blk)
            score = (kill, dealt - 0.5 * taken)
            if best is None or score > best[0]:
                best = (score, f)
        _attack(rng, x, best[1])


def battle(rng, army, pack):
    """army: list of (U, is_commander); pack: list of U. Returns a result dict."""
    side_p = [Fighter(u, "P", c) for u, c in army]
    side_e = [Fighter(u, "E") for u in pack]
    for rnd in range(1, MAX_ROUNDS + 1):
        _phase(rng, side_p, side_e)
        if not any(f.alive for f in side_e):
            return _result("win", rnd, side_p)
        _phase(rng, side_e, side_p)
        if not next(f for f in side_p if f.commander).alive:
            return _result("loss", rnd, side_p)
    return _result("stall", MAX_ROUNDS, side_p)


def _result(outcome, rounds, side_p):
    return {"outcome": outcome, "rounds": rounds,
            "lost": [f.u.name for f in side_p if not f.alive],
            "hp_left": {f.u.name: max(f.hp, 0) / f.u.hp for f in side_p}}
