"""Bandit Bash roster on combat_rework (data/units, data/enemies, data/items/weapons), for sim.py.

Roles are a DRAFT for the user to confirm: the docs give player units only a weapon role, so
each is read from its trait's identity line in unit-roster.md and its stats.
"""
from sim import U, W, replace

F = frozenset

# Weapons (data/items/weapons/*.tres)
SWORD = W("simple sword", 5, 1, 80, 0, 8, "nimble")
AXE = W("simple axe", 10, 1, 65, 0, 15, "power")
LANCE = W("simple lance", 7, 1, 80, 0, 12, "balance")
BOW = W("simple bow", 6, 1, 100, 0, 5, "none", rmin=2, rmax=2)
GAUNT = W("simple gauntlets", 2, 2, 100, 0, 1, "none")
DAGGER = W("simple dagger", 2, 1, 100, 0, 3, "nimble", rmax=2, dagger=True)
ANIMA = W("simple anima", 5, 1, 80, 0, 1, "balance", magic=True, rmax=2)
DARK = W("simple dark", 7, 1, 80, 0, 8, "power", magic=True, rmax=2)
HOLY = W("simple holy", 4, 1, 100, 0, 6, "nimble", magic=True, rmax=2)
STAFF = W("shelter", 0, 1, 0, 0, 0, "none", rmin=1, rmax=1, staff=True)
HEAL = W("minor heal", 0, 1, 0, 0, 0, "none", staff=True)
FANGS = W("fangs", 0, 2, 90, 0, 0, "nimble")
FISTS = W("stone fists", 0, 1, 75, 0, 0, "none")
LUTE = W("war lute", 5, 1, 80, 0, 8, "nimble")
JAVELIN = W("javelin", 5, 1, 80, 0, 9, "balance", rmax=2)
WRENCH = W("sappers wrench", 7, 1, 80, 0, 10, "power")

# Player unit types (data/units/*.tres; growths from unit-roster.md)
PLAYER = {
    "sellsword": U("Sellsword", 22, 5, 7, 4, 1, 11, 2, SWORD, (110, 42, 34, 18, 20), traits=F({"professional"}), role="frontliner"),
    "fighter": U("Fighter", 22, 6, 4, 3, 2, 12, 3, AXE, (85, 55, 35, 32, 15), role="heavy hitter"),
    "lancer": U("Lancer", 19, 3, 6, 3, 2, 8, 2, LANCE, (85, 42, 55, 15, 17), role="line holder"),
    "archer": U("Archer", 21, 5, 8, 0, 0, 6, 2, BOW, (55, 38, 58, 8, 17), traits=F({"volley"}), role="ranged damage"),
    "brawler": U("Brawler", 25, 6, 4, 1, 3, 7, 2, GAUNT, (65, 50, 22, 22, 15), role="stance breaker"),
    "thief": U("Thief", 14, 3, 9, 2, 1, 6, 2, DAGGER, (65, 30, 65, 25, 20), traits=F({"opportunist"}), role="finisher"),
    "battle_medic": U("Battle Medic", 16, 4, 5, 1, 1, 7, 2, STAFF, (65, 35, 35, 18, 18), role="support"),
    "hakkapel": U("Hakkapel", 36, 4, 5, 4, 0, 10, 2, LANCE, (70, 30, 40, 20, 12), role="mounted striker"),
    "freewing": U("Freewing", 17, 3, 7, 2, 2, 5, 2, SWORD, (60, 40, 48, 9, 27), role="skirmisher"),
    "lance_armor": U("Lance Armor", 23, 7, 2, 7, 1, 14, 3, LANCE, (75, 47, 15, 48, 20), traits=F({"bulwark"}), role="tank"),
    "ward": U("Ward", 25, 2, 2, 7, 1, 14, 3, LANCE, (70, 25, 28, 45, 10), role="control tank"),
    "mage": U("Mage", 16, 3, 7, 1, 3, 5, 2, ANIMA, (55, 45, 45, 8, 30), role="caster"),
    "shaman": U("Shaman", 17, 8, 3, 3, 4, 12, 2, DARK, (75, 65, 22, 18, 30), traits=F({"overwhelm"}), role="glass cannon"),
    "suncaster": U("Suncaster", 18, 1, 7, 1, 4, 6, 2, HOLY, (55, 37, 55, 10, 35), role="support caster"),
}
COMMANDERS = {
    "drengr": U("Drengr", 40, 5, 6, 3, 2, 13, 3, SWORD, (85, 55, 40, 35, 15), traits=F({"vanguard"}), role="commander: anchor", commander=True),
    "iron_viper": U("Iron Viper", 40, 5, 7, 4, 1, 11, 2, DAGGER, (110, 42, 34, 18, 20), traits=F({"critical_precision"}), role="commander: finisher", commander=True),
    "berserker": U("Berserker", 40, 7, 4, 5, 5, 12, 1, AXE, (90, 50, 20, 25, 20), traits=F({"reckless"}), role="commander: bruiser", commander=True),
}
# Enemy classes (data/enemies/*.tres; growths from enemy-roster.md)
ENEMY = {
    "cutthroat": U("Cutthroat", 21, 5, 5, 3, 2, 8, 1, DAGGER, (90, 40, 45, 22, 20), traits=F({"backstab"}), role="striker"),
    "brute": U("Brute", 23, 7, 4, 2, 2, 12, 2, AXE, (115, 60, 35, 20, 15), role="heavy hitter"),
    "goblin_axe": U("Goblin (axe)", 18, 6, 3, 2, 1, 8, 1, AXE, (80, 40, 35, 18, 15), role="flanker"),
    "goblin_sword": U("Goblin (sword)", 18, 4, 6, 2, 1, 8, 1, SWORD, (80, 40, 35, 18, 15), role="flanker"),
    "goblin_lance": U("Goblin (lance)", 18, 5, 4, 3, 1, 8, 1, LANCE, (80, 40, 35, 18, 15), role="flanker"),
    "armored_goblin": U("Armored Goblin", 22, 5, 2, 6, 1, 12, 2, SWORD, (80, 40, 20, 35, 15), traits=F({"shield_up"}), role="counter-guard"),
    "sapper": U("Sapper", 16, 3, 5, 2, 2, 7, 1, WRENCH, (75, 30, 40, 15, 15), role="saboteur"),
    "crossbowman": U("Crossbowman", 19, 6, 5, 4, 1, 10, 1, BOW, (75, 40, 35, 22, 18), traits=F({"steady_aim"}), role="ranged"),
    "stonelet": U("Stonelet", 25, 5, 2, 3, 1, 14, 3, FISTS, (70, 25, 28, 45, 10), traits=F({"bedrock"}), role="tank"),
    "hedge_healer": U("Hedge Healer", 12, 8, 5, 1, 7, 5, 1, HEAL, (50, 40, 30, 8, 35), role="healer"),
    "hexer": U("Hexer", 17, 8, 3, 3, 4, 12, 1, DARK, (75, 65, 22, 18, 30), traits=F({"curse"}), role="debuffer"),
    "warcaller": U("Warcaller", 24, 6, 5, 4, 3, 10, 2, LUTE, (80, 45, 35, 25, 20), role="battle bard"),
    "raider": U("Raider", 21, 6, 4, 5, 1, 12, 2, JAVELIN, (85, 40, 27, 25, 10), role="trampler"),
    "hound": U("Hound", 20, 7, 6, 1, 0, 10, 1, FANGS, (70, 30, 45, 5, 8), role="pack beast"),
}
ENEMY["brigand_captain"] = replace(ENEMY["brute"], name="Brigand Captain")
ENEMY["bloodhound"] = replace(ENEMY["hound"], name="Bloodhound")
ENEMY["hex_matron"] = replace(ENEMY["hexer"], name="Hex Matron")
ENEMY["stone_golem"] = replace(ENEMY["stonelet"], name="Stone Golem")

# Packs (data/enemies/packs/*.tres): pool, leader, counts per step, in setup order.
PACKS = {
    "shield_and_bolt": ("basic", "stonelet", [{"stonelet": 1, "crossbowman": 2}, {"stonelet": 1, "crossbowman": 3}, {"stonelet": 2, "crossbowman": 3}]),
    "hex_and_knife": ("basic", "hexer", [{"hexer": 1, "cutthroat": 2}, {"hexer": 1, "cutthroat": 3}, {"hexer": 1, "cutthroat": 3, "crossbowman": 1}]),
    "field_hospital": ("basic", "brute", [{"hedge_healer": 1, "brute": 1, "stonelet": 1}, {"hedge_healer": 1, "brute": 2, "stonelet": 1}, {"hedge_healer": 1, "brute": 2, "stonelet": 1, "crossbowman": 1}]),
    "war_band": ("basic", "warcaller", [{"warcaller": 1, "brute": 1, "hound": 1}, {"warcaller": 1, "brute": 1, "hound": 2}, {"warcaller": 1, "brute": 2, "hound": 2}]),
    "hunting_party": ("basic", "raider", [{"raider": 1, "hound": 2}, {"raider": 1, "hound": 3}, {"raider": 2, "hound": 3}]),
    "goblin_mob": ("basic", "goblin_axe", [{"goblin_axe": 1, "goblin_sword": 1, "goblin_lance": 1}, {"goblin_axe": 1, "goblin_sword": 1, "goblin_lance": 1, "armored_goblin": 1}, {"goblin_axe": 1, "goblin_sword": 1, "goblin_lance": 1, "armored_goblin": 1, "sapper": 1}]),
    "shield_and_bolt_hard": ("hard", "stonelet", [{"stonelet": 1, "crossbowman": 1, "hedge_healer": 1}, {"stonelet": 1, "crossbowman": 1, "hedge_healer": 1, "sapper": 1}, {"stonelet": 2, "crossbowman": 1, "hedge_healer": 1, "sapper": 1}]),
    "hex_and_knife_hard": ("hard", "hexer", [{"hexer": 1, "cutthroat": 1, "armored_goblin": 1}, {"hexer": 1, "cutthroat": 2, "armored_goblin": 1}, {"hexer": 1, "cutthroat": 2, "armored_goblin": 1, "raider": 1}]),
    "field_hospital_hard": ("hard", "brute", [{"hedge_healer": 1, "brute": 2}, {"hedge_healer": 1, "brute": 2, "stonelet": 1}, {"hedge_healer": 2, "brute": 2, "stonelet": 1}]),
    "war_band_hard": ("hard", "warcaller", [{"warcaller": 1, "raider": 1, "hound": 1}, {"warcaller": 1, "brute": 1, "raider": 1, "hound": 1}, {"warcaller": 1, "brute": 2, "raider": 1, "hound": 1}]),
    "hunting_party_hard": ("hard", "raider", [{"raider": 1, "warcaller": 1, "hound": 1}, {"raider": 1, "warcaller": 1, "hound": 2}, {"raider": 2, "warcaller": 1, "hound": 2}]),
    "goblin_guard": ("hard", "armored_goblin", [{"armored_goblin": 1, "crossbowman": 1, "hedge_healer": 1}, {"armored_goblin": 1, "crossbowman": 2, "hedge_healer": 1}, {"armored_goblin": 2, "crossbowman": 2, "hedge_healer": 1}]),
    "brigand_captain_escort": ("key", "brigand_captain", [{"brute": 1, "hedge_healer": 1, "armored_goblin": 1}, {"brute": 1, "hedge_healer": 1, "armored_goblin": 1, "stonelet": 1}, {"brute": 1, "hedge_healer": 1, "armored_goblin": 1, "stonelet": 1, "crossbowman": 1}]),
    "bloodhound_escort": ("key", "bloodhound", [{"hound": 2, "raider": 1}, {"hound": 3, "raider": 1}, {"hound": 3, "raider": 1, "warcaller": 1}]),
    "hex_matron_escort": ("key", "hex_matron", [{"cutthroat": 2, "armored_goblin": 1}, {"cutthroat": 3, "armored_goblin": 1}, {"cutthroat": 3, "armored_goblin": 1, "crossbowman": 1}]),
    "stone_golem_escort": ("key", "stone_golem", [{"crossbowman": 2, "armored_goblin": 1}, {"crossbowman": 2, "armored_goblin": 1, "hedge_healer": 1}, {"crossbowman": 3, "armored_goblin": 1, "hedge_healer": 1}]),
}
STEP_LEVEL = {1: 1, 2: 3, 3: 5}


def pack_units(pack_id: str, step: int, table=None) -> list:
    """The pack's fighting units at a step, in setup order (healers left out: they never attack).
    The leader (standard packs) is one unit of its class at +2 levels; a key pack's escorts are
    at the key level (+1) and its mini-boss at +2, fielded first."""
    table = table or ENEMY
    pool, leader, steps = PACKS[pack_id]
    level = STEP_LEVEL[step] + (1 if pool == "key" else 0)
    out = []
    if pool == "key":
        out.append(table[leader].at_level(STEP_LEVEL[step] + 2))
    leader_done = pool == "key"
    for cls, n in steps[step - 1].items():
        for _ in range(n):
            u = table[cls]
            if u.w.staff:
                continue
            if not leader_done and cls == leader:
                out.append(u.at_level(level + 2))
                leader_done = True
            else:
                out.append(u.at_level(level))
    return out
