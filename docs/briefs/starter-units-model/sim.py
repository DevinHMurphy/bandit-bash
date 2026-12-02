"""Bandit Bash combat model for P21 (combat_rework, CR1 to CR8): exchanges, duels, enemy phases.

Exact: every hit, miss and crit branch is enumerated. Mirrors ExchangeResolver, DamagePipeline,
BonusTurns, RollSource.hit_2rn_probability and ExchangeTracker.limit_stance_loss, plus the traits
that change a fight between two units. Not modelled: Momentum, Flow, Charge, Phalanx, Breaker,
Pack and Flank (need allies; pass atk_bonus), Cleave, Trample, songs, heals, Field Dressing,
Radiance, Triage, Skirmisher, Shield Bash, terrain (avoid 0, no tile armor).
"""
from dataclasses import dataclass, field, replace
import math

PROFILE_NAMES = {0: "none", 1: "balance", 2: "power", 3: "nimble"}


def p2rn(hit: int) -> float:
    h = max(0, min(100, hit))
    top = 2 * h - 1
    return sum(max(0, min(100, top - f + 1)) for f in range(100)) / 10000.0


def rhu(x: float) -> int:
    return int(math.floor(x + 0.5))


def bonus_turns(gap: int) -> int:
    turns, step, threshold = 0, 4, 4
    while gap >= threshold:
        turns += 1
        step += 2
        threshold += step
    return turns


@dataclass(frozen=True)
class W:
    name: str
    dmg: int
    atkx: int = 1
    hit: int = 80
    crit: int = 0
    wt: int = 0
    profile: str = "none"
    magic: bool = False
    rmin: int = 1
    rmax: int = 1
    dagger: bool = False
    staff: bool = False


@dataclass(frozen=True)
class U:
    name: str
    hp: int
    mgt: int
    spd: int
    df: int
    res: int
    con: int
    stance: int
    w: W
    growths: tuple = (0, 0, 0, 0, 0)  # HP, MGT, SPD, DEF, RES
    level: int = 1
    traits: frozenset = frozenset()
    atk_bonus: int = 0  # situational flat Attack: Pack, Flank, War Song
    role: str = ""
    commander: bool = False
    phase_block_per_level: int = 0  # candidate: Block at its Phase Start = N x level

    def at_level(self, level: int) -> "U":
        g = self.growths
        up = level - 1
        return replace(
            self,
            level=level,
            hp=self.hp + g[0] * up // 100,
            mgt=self.mgt + g[1] * up // 100,
            spd=self.spd + g[2] * up // 100,
            df=self.df + g[3] * up // 100,
            res=self.res + g[4] * up // 100,
        )

    def has(self, t: str) -> bool:
        return t in self.traits

    def attack_speed(self) -> int:
        return self.spd - max(0, self.w.wt - self.con)

    def crit_chance(self) -> int:
        c = 25 + self.w.crit
        if self.has("opportunist"):
            c += 15
        if self.has("critical_precision"):
            c += 20
        return max(0, min(100, c))

    def hit_value(self) -> int:
        return self.w.hit + (10 if self.has("steady_aim") else 0)


@dataclass(frozen=True)
class Rules:
    """Rule switches. Defaults are the rules as built on combat_rework."""
    profiles: bool = True  # Smash, Slip and Steadfast
    armor_each_turn: bool = False  # the armor pool refills at the start of each turn
    armor_each_hit: bool = False  # armor meets every hit
    stance_cap_per_turn: int = 0  # a unit loses at most N Stance per opposing turn
    slip_plus: bool = False  # Slip's 1 Stance applies to the first landed hit even when it reaches HP
    triangle_hit: int = 0  # Hit +N for the favored profile, -N for the unfavored


BEATS = {("power", "balance"), ("balance", "nimble"), ("nimble", "power")}


def can_reach(u: U, dist: int) -> bool:
    return (not u.w.staff) and u.w.rmin <= dist <= u.w.rmax


def best_distance(a: U, d: U) -> int:
    """The distance an attacker picks: one where the defender can't counter, if its range allows."""
    options = [r for r in range(a.w.rmin, a.w.rmax + 1)]
    free = [r for r in options if not can_reach(d, r)]
    return (free or options)[0]


def turn_order(a: U, d: U, dist: int) -> list:
    order = ["A"]
    counters = can_reach(d, dist)
    if counters:
        order.append("D")
    gap = a.attack_speed() - d.attack_speed()
    faster = "A" if gap > 0 else "D"
    if faster == "D" and not counters:
        return order
    return order + [faster] * bonus_turns(abs(gap))


def _profile(u: U, rules: Rules) -> str:
    return u.w.profile if rules.profiles else "none"


def exchange(a: U, d: U, start, dist: int = 0, rules: Rules = Rules()):
    """Every outcome of a's exchange on d as (probability, state). start = dict with hp, st, blk
    for "A" and "D". Returns (outcomes, order)."""
    dist = dist or best_distance(a, d)
    order = turn_order(a, d, dist)
    units = {"A": a, "D": d}
    start = {k: dict(v) for k, v in start.items()}
    for key in ("A", "D"):
        if units[key].has("rally") and start["st"][key] == 0:
            start["st"][key] = 1
    other = {"A": "D", "D": "A"}

    def armor_of(t_key: str) -> int:
        t, u = units[t_key], units[other[t_key]]
        base = t.res if u.w.magic else t.df
        if t.has("shield_up") and t_key == "D":
            base += 3
        if t.has("bedrock"):
            base += 2 * start["st"][t_key]
        if t.has("level_armor"):  # Before Combat Block = level, which becomes armor (P19 question 16)
            base += t.level
        return base

    full_armor = {"A": armor_of("A"), "D": armor_of("D")}
    init = {
        "hp": dict(start["hp"]),
        "st": dict(start["st"]),
        "blk": dict(start["blk"]),
        "armor": dict(full_armor),
        "slip": {"A": False, "D": False},
        "lost": {"A": 0, "D": 0},
        "turn_lost": {"A": 0, "D": 0},
        "rk": {"A": 0, "D": 0},  # turns taken with Reckless Abandon active (Exposed)
        "kills": {"A": 0, "D": 0},
        "brk": {"A": False, "D": False},
        "crt": {"A": 0, "D": 0},  # crits taken
        "cxl": {"A": 0, "D": 0},  # turns Off-balance cancelled  # Breaker: the first landed hit costs the target 1 more Stance
    }
    outcomes = []

    def clone(s):
        return {k: dict(v) for k, v in s.items()}

    def run_turn(ti, s, p):
        if ti >= len(order) or s["hp"]["A"] <= 0 or s["hp"]["D"] <= 0:
            outcomes.append((p, s))
            return
        who = order[ti]
        tgt = other[who]
        u = units[who]
        if who == "D" and s["st"]["D"] == 0 and not u.has("reckless"):
            s2 = clone(s)
            s2["cxl"]["D"] += 1
            run_turn(ti + 1, s2, p)
            return
        count = u.w.atkx + (1 if u.has("reckless") and s["st"][who] == 0 else 0)
        s2 = clone(s)
        if u.has("reckless") and s["st"][who] == 0:
            s2["rk"][who] += 1
        s2["turn_lost"] = {"A": 0, "D": 0}
        if rules.armor_each_turn:
            s2["armor"][tgt] = full_armor[tgt]
        run_attack(ti, count, 0, s2, p)

    def run_attack(ti, count, i, s, p):
        who = order[ti]
        tgt = other[who]
        if i >= count or s["hp"][tgt] <= 0:
            run_turn(ti + 1, s, p)
            return
        u = units[who]
        hit = u.hit_value()
        if rules.triangle_hit and rules.profiles:
            pair = (u.w.profile, units[tgt].w.profile)
            if pair in BEATS:
                hit += rules.triangle_hit
            elif (pair[1], pair[0]) in BEATS:
                hit -= rules.triangle_hit
        ph = p2rn(hit)
        if ph < 1.0:
            run_attack(ti, count, i + 1, clone(s), p * (1 - ph))
        if ph <= 0.0:
            return
        exposed = s["st"][tgt] == 0
        branches = [(1.0, False)]
        if exposed:
            c = u.crit_chance() / 100.0
            branches = [(c, True), (1 - c, False)]
        for pc, crit in branches:
            if pc <= 0:
                continue
            s2 = clone(s)
            apply_hit(who, tgt, crit, exposed, s2)
            run_attack(ti, count, i + 1, s2, p * ph * pc)

    def absorb(layer, dmg, smashed):
        if layer <= 0 or dmg <= 0:
            return 0, 0
        if not smashed:
            t = min(layer, dmg)
            return t, t
        ab = min(layer // 2, dmg)
        return ab, ab * 2

    def apply_hit(who, tgt, crit, exposed, s):
        u, t = units[who], units[tgt]
        attack = u.w.dmg + u.mgt + u.atk_bonus
        if u.has("bedrock"):
            attack += s["st"][who]
        if u.has("backstab") and exposed:
            attack += 2
        if u.has("volley") and dist == u.w.rmax and u.w.rmax >= 2:
            attack += 2
        if u.has("overwhelm") and u.attack_speed() > t.attack_speed():
            attack += 2
        mult = 1.0
        if crit:
            s["crt"][tgt] += 1
            mult = 3.0 if u.w.dagger else 2.0
            if u.has("critical_precision"):
                attack += 2
        dmg = max(0, rhu(attack * mult))
        skip = u.has("critical_precision") and exposed
        armor_left = 0 if skip else (full_armor[tgt] if rules.armor_each_hit else s["armor"][tgt])
        block = 0 if skip else s["blk"][tgt]
        smash = (_profile(u, rules) == "power" and (armor_left > 0 or block > 0)
                 and not t.has("bulwark"))
        ab, spent = absorb(armor_left, dmg, smash)
        rest = dmg - ab
        if not rules.armor_each_hit and not skip:
            s["armor"][tgt] = max(0, armor_left - spent)
        bab, bspent = absorb(block, rest, smash)
        rest -= bab
        if not skip:
            s["blk"][tgt] = max(0, block - max(bab, bspent))
        hp_dmg = min(s["hp"][tgt], rest)
        s["hp"][tgt] -= hp_dmg
        if s["hp"][tgt] <= 0:
            return
        loss = 1 if hp_dmg > 0 else 0
        if (_profile(u, rules) == "nimble" and not s["slip"][who] and s["st"][tgt] > 0
                and (hp_dmg == 0 or rules.slip_plus)):
            loss += 1
            s["slip"][who] = True
        if u.has("breaker") and not s["brk"][who]:
            loss += 1
            s["brk"][who] = True
        lose(tgt, loss, s)
        if u.has("curse"):
            lose(tgt, 1, s)

    def lose(tgt, loss, s):
        t = units[tgt]
        if loss and _profile(t, rules) == "balance":
            loss = min(loss, max(1 - s["lost"][tgt], 0))
        if loss and rules.stance_cap_per_turn:
            loss = min(loss, max(rules.stance_cap_per_turn - s["turn_lost"][tgt], 0))
        loss = min(loss, s["st"][tgt])
        s["st"][tgt] -= loss
        s["lost"][tgt] += loss
        s["turn_lost"][tgt] += loss

    run_turn(0, init, 1.0)
    return outcomes, order


def fresh(u: U, block: int = 0) -> dict:
    return {"hp": u.hp, "st": u.stance, "blk": block}


def one_exchange(a: U, d: U, rules: Rules = Rules(), a_state=None, d_state=None, dist: int = 0):
    """Summary of a's exchange on d from full HP (or the given states)."""
    sa = a_state or fresh(a)
    sd = d_state or fresh(d)
    start = {"hp": {"A": sa["hp"], "D": sd["hp"]}, "st": {"A": sa["st"], "D": sd["st"]},
             "blk": {"A": sa["blk"], "D": sd["blk"]}}
    outs, order = exchange(a, d, start, dist, rules)
    r = {"order": "".join(order), "dealt": 0.0, "taken": 0.0, "d_exposed": 0.0, "a_exposed": 0.0,
         "d_dead": 0.0, "a_dead": 0.0}
    for p, s in outs:
        r["dealt"] += p * (sd["hp"] - s["hp"]["D"])
        r["taken"] += p * (sa["hp"] - s["hp"]["A"])
        if s["hp"]["D"] <= 0:
            r["d_dead"] += p
        elif s["st"]["D"] == 0:
            r["d_exposed"] += p
        if s["hp"]["A"] <= 0:
            r["a_dead"] += p
        elif s["st"]["A"] == 0:
            r["a_exposed"] += p
    return r


def vanguard_block(u: U) -> int:
    return (2 * u.level if u.has("vanguard") else 0) + u.phase_block_per_level * u.level


def enemy_phase(attackers: list, target: U, rules: Rules = Rules(), target_state=None):
    """Attackers take turns on target in one enemy phase. The target's HP, Stance and Block carry
    from one exchange to the next (Block from Vanguard at its Phase Start); each attacker starts
    fresh. Returns the target's distribution {(hp, st, blk): p} and the attackers' losses."""
    ts = target_state or {"hp": target.hp, "st": target.stance, "blk": vanguard_block(target)}
    states = {(ts["hp"], ts["st"], ts["blk"]): 1.0}
    kills = 0.0
    reckless = 0.0
    crits = 0.0
    cancelled = 0.0
    for a in attackers:
        nxt = {}
        for (hp, st, blk), p in states.items():
            if hp <= 0:
                nxt[(hp, st, blk)] = nxt.get((hp, st, blk), 0.0) + p
                continue
            start = {"hp": {"A": a.hp, "D": hp}, "st": {"A": a.stance, "D": st},
                     "blk": {"A": 0, "D": blk}}
            outs, _ = exchange(a, target, start, 0, rules)
            for q, s in outs:
                if s["hp"]["A"] <= 0:
                    kills += p * q
                reckless += p * q * s["rk"]["D"]
                crits += p * q * s["crt"]["D"]
                cancelled += p * q * s["cxl"]["D"]
                key = (s["hp"]["D"], s["st"]["D"], s["blk"]["D"])
                nxt[key] = nxt.get(key, 0.0) + p * q
        states = nxt
    lost = sum(p * (ts["hp"] - max(hp, 0)) for (hp, _, _), p in states.items())
    dead = sum(p for (hp, _, _), p in states.items() if hp <= 0)
    exposed = sum(p for (hp, st, _), p in states.items() if hp > 0 and st == 0)
    return {"lost": lost, "dead": dead, "exposed": exposed, "counter_kills": kills, "reckless_turns": reckless,
            "crits_taken": crits, "counters_cancelled": cancelled}


def duel(u1: U, u2: U, first: int = 1, rules: Rules = Rules(), max_phases: int = 30):
    """u1 and u2 fight with alternating phases until one falls. At its own Phase Start a unit's
    Stance refreshes to its maximum and its Block is cleared (Vanguard then grants its Block).
    Professional grants 3 Block after an exchange that left the foe Exposed.
    Returns P(u1 wins), P(u2 wins), P(neither), and the winner's expected HP share left."""
    states = {(u1.hp, u2.hp, u1.stance, u2.stance, 0, 0): 1.0}
    win1 = win2 = 0.0
    hp_left1 = hp_left2 = 0.0
    mover = first
    for _ in range(max_phases):
        nxt = {}
        for (h1, h2, s1, s2, b1, b2), p in states.items():
            if mover == 1:
                s1, b1 = u1.stance, vanguard_block(u1)
                a, d, ha, hd, sa, sd, ba, bd = u1, u2, h1, h2, s1, s2, b1, b2
            else:
                s2, b2 = u2.stance, vanguard_block(u2)
                a, d, ha, hd, sa, sd, ba, bd = u2, u1, h2, h1, s2, s1, b2, b1
            start = {"hp": {"A": ha, "D": hd}, "st": {"A": sa, "D": sd}, "blk": {"A": ba, "D": bd}}
            outs, _ = exchange(a, d, start, 0, rules)
            for q, s in outs:
                nha, nhd = s["hp"]["A"], s["hp"]["D"]
                nsa, nsd = s["st"]["A"], s["st"]["D"]
                nba, nbd = s["blk"]["A"], s["blk"]["D"]
                if a.has("professional") and nhd > 0 and nsd == 0:
                    nba += 3
                if d.has("professional") and nha > 0 and nsa == 0:
                    nbd += 3
                if mover == 1:
                    key = (nha, nhd, nsa, nsd, nba, nbd)
                else:
                    key = (nhd, nha, nsd, nsa, nbd, nba)
                pq = p * q
                if key[1] <= 0:
                    win1 += pq
                    hp_left1 += pq * key[0] / u1.hp
                elif key[0] <= 0:
                    win2 += pq
                    hp_left2 += pq * key[1] / u2.hp
                else:
                    nxt[key] = nxt.get(key, 0.0) + pq
        states = nxt
        mover = 2 if mover == 1 else 1
        if not states:
            break
    rest = sum(states.values())
    return {"win1": win1, "win2": win2, "draw": rest,
            "hp1": hp_left1 / win1 if win1 else 0.0, "hp2": hp_left2 / win2 if win2 else 0.0}


def duel_both(u1: U, u2: U, rules: Rules = Rules()):
    """The duel averaged over who moves first."""
    x = duel(u1, u2, 1, rules)
    y = duel(u1, u2, 2, rules)
    return {k: (x[k] + y[k]) / 2 for k in x}
