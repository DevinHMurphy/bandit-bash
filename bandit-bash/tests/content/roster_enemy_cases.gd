# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     roster_enemy_cases.gd
# Author:
# Created:  November 13, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The roster's enemy cases for tests/content/run_all.gd, over the real [code]res://data/[/code]:
## the classes after M1 against enemy-roster.md (behavior, target rule, weapon, gear, stats and
## growths), their traits' text, the shared Javelin (Common) and the enemy-only weapons (Basic,
## never carried by a player unit), every pack against enemy-packs.md's lists and the ranged cap,
## every class loaded through the loadout, and each trait in a battle: Backstab, Shield Up, Bedrock
## (DEF and Attack from current Stance, the Stone Fists' profile None, a crit at CritX 3), Curse,
## Trample and Pack, the Hound's two bites, and a killing blow still splashing and cursing as its
## forecast showed. Reports each case through the check callable it is given.
##
## The expected values are transcribed from the design docs, never read from the data, so a
## changed .tres fails here until the docs and this file agree. Battles roll with
## [ForecastRolls]: every hit lands, every crit fails.
##
## @tutorial(Enemy roster): docs/design/enemy-roster.md
## @tutorial(Enemy packs): docs/design/enemy-packs.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

# A preloaded script used as a type: its give_rune() registers catalog runes.
const CombatWorld = preload("res://tests/combat/combat_world.gd")

# enemy-roster.md's Classes table. Columns: HP, MGT, SPD, DEF, RES, MOV, CON, Stance, then growths
# HP, MGT, SPD, DEF, RES.
const ROSTER: Dictionary[String, Array] = {
	"cutthroat": [21, 5, 5, 3, 2, 4, 8, 1, 90, 40, 45, 22, 20],
	"goblin_axe": [18, 6, 3, 2, 1, 3, 8, 1, 80, 40, 35, 18, 15],
	"goblin_sword": [18, 4, 6, 2, 1, 3, 8, 1, 80, 40, 35, 18, 15],
	"goblin_lance": [18, 5, 4, 3, 1, 3, 8, 1, 80, 40, 35, 18, 15],
	"armored_goblin": [22, 5, 2, 6, 1, 2, 12, 2, 80, 40, 20, 35, 15],
	"sapper": [16, 3, 5, 2, 2, 3, 7, 1, 75, 30, 40, 15, 15],
	"stonelet": [25, 5, 2, 3, 1, 2, 14, 3, 70, 25, 28, 45, 10],
	"hexer": [17, 8, 3, 3, 4, 3, 12, 1, 75, 65, 22, 18, 30],
	"warcaller": [24, 6, 5, 4, 3, 3, 10, 2, 80, 45, 35, 25, 20],
	"raider": [21, 6, 4, 5, 1, 4, 12, 2, 85, 40, 27, 25, 10],
	"hound": [20, 5, 6, 1, 0, 4, 10, 1, 70, 30, 45, 5, 8],
}

# The stat value keys in ROSTER's order.
const STAT_KEYS: Array[int] = [
	CombatValue.Key.HP,
	CombatValue.Key.MGT,
	CombatValue.Key.SPD,
	CombatValue.Key.DEF,
	CombatValue.Key.RES,
	CombatValue.Key.MOVEMENT,
	CombatValue.Key.CON,
]

# The growth stats in ROSTER's order.
const GROWTH_STATS: Array[int] = [
	CombatValue.Stat.HP,
	CombatValue.Stat.MGT,
	CombatValue.Stat.SPD,
	CombatValue.Stat.DEF,
	CombatValue.Stat.RES,
]

# The Goblins' shared trait, Flank, as the generator words it.
const FLANK_TEXT: String = (
		"While the opponent is adjacent to another ally of this unit, +2 Attack."
)

# Reviewed effect text of each class's trait, one line per effect. The three Goblin loadouts share
# Flank; the Sapper's Sabotage is written text, since a permission reads as "works objects".
const TEXT: Dictionary[String, Array] = {
	"cutthroat": ["While the opponent is Exposed, +2 Attack."],
	"goblin_axe": [FLANK_TEXT],
	"goblin_sword": [FLANK_TEXT],
	"goblin_lance": [FLANK_TEXT],
	"armored_goblin": ["While it is the defender, +3 armor."],
	"sapper": [
		"This unit can use an object once a turn, using an object does not take its action.",
	],
	"stonelet": [
		"+2 DEF × this unit's current Stance and +1 Attack × this unit's current Stance.",
	],
	"hexer": [
		"Whenever this unit lands a hit, remove 1 Stance from the other unit and adjacent units of"
		+ " the other unit, friend or foe, except this unit.",
	],
	"warcaller": [
		"Whenever this unit lands a hit, on odd turns, give adjacent allies +3 Attack on their next"
		+ " attack.",
		"Whenever this unit lands a hit, on even turns, give adjacent allies 4 Block.",
	],
	"raider": [
		"Whenever this unit lands a hit, while this unit moved 3+ tiles this turn, deal 3 splash"
		+ " damage to adjacent units of the other unit, friend or foe, except this unit.",
	],
	"hound": ["+2 Attack × the number of adjacent allies."],
}

# The Raider's, the Hound's, the Stonelet's, the Warcaller's and the Sapper's weapons. Columns:
# Dmg, AtkX, profile, range min, range max, Hit, Crit, Crit × (the type's), Weight, weapon type,
# rarity. The Javelin is weapons.md's Pilum, renamed and shared; the Fangs and the Stone Fists are
# enemy-roster.md's Monster weapons, Dmg 0; the War Lute (the Simple Sword's numbers) and the
# Sapper's Wrench are its enemy-only humanoid weapons.
const NEW_WEAPONS: Dictionary[String, Array] = {
	"javelin": [
		5, 1, WeaponProfile.Profile.BALANCE, 1, 2, 80, 0, 2.0, 9, "lance",
		ItemDefinition.Rarity.COMMON,
	],
	"fangs": [
		0, 2, WeaponProfile.Profile.NONE, 1, 1, 90, 0, 2.0, 0, "monster",
		ItemDefinition.Rarity.BASIC,
	],
	"stone_fists": [
		0, 1, WeaponProfile.Profile.NONE, 1, 1, 75, 0, 2.0, 0, "monster",
		ItemDefinition.Rarity.BASIC,
	],
	"war_lute": [
		5, 1, WeaponProfile.Profile.NIMBLE, 1, 1, 80, 0, 2.0, 8, "sword",
		ItemDefinition.Rarity.BASIC,
	],
	"sappers_wrench": [
		7, 1, WeaponProfile.Profile.POWER, 1, 1, 85, 0, 2.0, 10, "axe",
		ItemDefinition.Rarity.BASIC,
	],
}

# The enemy-only weapons: Basic, and carried by no player unit type or starting army.
const ENEMY_ONLY: Array[String] = ["fangs", "stone_fists", "war_lute", "sappers_wrench"]

# The enemy-only weapons of the Monster type, a creature's natural attack.
const MONSTER_WEAPONS: Array[String] = ["fangs", "stone_fists"]

# Bedrock's DEF on the Stonelet at Stance 3, 2, 1 and 0: base 3 and +2 per point of current Stance
# (enemy-roster.md).
const BEDROCK_DEF: String = "9, 7, 5, 3"

# Bedrock's Attack on the Stonelet at Stance 3, 2, 1 and 0: Might 5 (the Stone Fists deal 0) and +1
# per point of current Stance.
const BEDROCK_ATTACK: String = "8, 7, 6, 5"

# The Hound's attack per bite: Might 5 and the Fangs' Dmg 0 (enemy-roster.md).
const HOUND_ATTACK: int = 5

const BASIC: PackDefinition.Pool = PackDefinition.Pool.BASIC
const HARD: PackDefinition.Pool = PackDefinition.Pool.HARD
const KEY: PackDefinition.Pool = PackDefinition.Pool.KEY
const NONE: PackDefinition.Pool = PackDefinition.Pool.NONE

# The boss map's fixed garrison and the Baron, in slot order (P05 question 46): the same at every
# step, since only the keep fields it.
const GARRISON: String = (
		"stonelet, stonelet, crossbowman, crossbowman, hedge_healer, brute, cutthroat, "
		+ "cutthroat, powder_baron"
)

# enemy-packs.md's Pack lists, every pack in the catalog: pool, the units at steps 1, 2 and 3 in
# setup order, the leader class and the mini-boss. The M1 Pack is from M1 (enemy-roster.md); the
# Powder Keep Garrison is the boss map's.
const PACKS: Dictionary[String, Array] = {
	"shield_and_bolt": [BASIC,
		"stonelet, stonelet, crossbowman",
		"stonelet, stonelet, stonelet, crossbowman",
		"stonelet, stonelet, stonelet, stonelet, crossbowman",
		"stonelet", ""],
	"hex_and_knife": [BASIC,
		"hexer, cutthroat, cutthroat",
		"hexer, cutthroat, cutthroat, cutthroat",
		"hexer, cutthroat, cutthroat, cutthroat, cutthroat",
		"hexer", ""],
	"field_hospital": [BASIC,
		"hedge_healer, brute, stonelet",
		"hedge_healer, brute, brute, stonelet",
		"hedge_healer, brute, brute, stonelet, crossbowman",
		"brute", ""],
	"war_band": [BASIC,
		"warcaller, brute, hound",
		"warcaller, brute, hound, hound",
		"warcaller, brute, brute, hound, hound",
		"warcaller", ""],
	"hunting_party": [BASIC,
		"raider, hound, hound",
		"raider, hound, hound, hound",
		"raider, raider, hound, hound, hound",
		"raider", ""],
	"goblin_mob": [BASIC,
		"goblin_axe, goblin_sword, goblin_lance",
		"goblin_axe, goblin_sword, goblin_lance, armored_goblin",
		"goblin_axe, goblin_sword, goblin_lance, armored_goblin, sapper",
		"goblin_axe", ""],
	"shield_and_bolt_hard": [HARD,
		"stonelet, crossbowman, hedge_healer",
		"stonelet, crossbowman, hedge_healer, sapper",
		"stonelet, stonelet, crossbowman, hedge_healer, sapper",
		"stonelet", ""],
	"hex_and_knife_hard": [HARD,
		"hexer, cutthroat, armored_goblin",
		"hexer, cutthroat, cutthroat, armored_goblin",
		"hexer, cutthroat, cutthroat, armored_goblin, raider",
		"hexer", ""],
	"field_hospital_hard": [HARD,
		"hedge_healer, brute, brute",
		"hedge_healer, brute, brute, stonelet",
		"hedge_healer, hedge_healer, brute, brute, stonelet",
		"brute", ""],
	"war_band_hard": [HARD,
		"warcaller, raider, hound",
		"warcaller, brute, raider, hound",
		"warcaller, brute, brute, raider, hound",
		"warcaller", ""],
	"hunting_party_hard": [HARD,
		"raider, warcaller, hound",
		"raider, warcaller, hound, hound",
		"raider, raider, warcaller, hound, hound",
		"raider", ""],
	"sellswords": [HARD,
		"armored_goblin, crossbowman, hedge_healer",
		"armored_goblin, crossbowman, crossbowman, hedge_healer",
		"armored_goblin, armored_goblin, crossbowman, crossbowman, hedge_healer",
		"armored_goblin", ""],
	"brigand_captain_escort": [KEY,
		"brute, hedge_healer, armored_goblin",
		"brute, hedge_healer, armored_goblin, stonelet",
		"brute, hedge_healer, armored_goblin, stonelet, crossbowman",
		"", "brigand_captain"],
	"bloodhound_escort": [KEY,
		"hound, hound, raider",
		"hound, hound, hound, raider",
		"hound, hound, hound, raider, warcaller",
		"", "bloodhound"],
	"hex_matron_escort": [KEY,
		"cutthroat, cutthroat, armored_goblin",
		"cutthroat, cutthroat, cutthroat, armored_goblin",
		"cutthroat, cutthroat, cutthroat, armored_goblin, crossbowman",
		"", "hex_matron"],
	"stone_golem_escort": [KEY,
		"crossbowman, crossbowman, armored_goblin",
		"crossbowman, crossbowman, armored_goblin, hedge_healer",
		"crossbowman, crossbowman, armored_goblin, armored_goblin, hedge_healer",
		"", "stone_golem"],
	"m1_pack": [NONE,
		"brute, crossbowman, hedge_healer",
		"brute, crossbowman, hedge_healer",
		"brute, crossbowman, hedge_healer",
		"", ""],
	"powder_keep_garrison": [NONE,
		GARRISON,
		GARRISON,
		GARRISON,
		"powder_baron", ""],
}

# Units a drawn pack fields at steps 1, 2 and 3 (game-vision.md, Run structure).
const STEP_SIZES: Array[int] = [3, 4, 5]

# The ranged cap's classes (the combat tuning plan, change 7): Crossbowmen, Hexers and Hex
# Matrons. Healers don't count.
const RANGED_CLASSES: Array[String] = ["crossbowman", "hexer", "hex_matron"]

# The most ranged enemies a drawn pack fields at any step, by pool: basic 1, hard and key 2.
const RANGED_CAP: Dictionary[int, int] = {
	BASIC: 1,
	HARD: 2,
	KEY: 2,
}

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_classes()
	_test_stats()
	_test_text_snapshots()
	_test_new_weapons()
	_test_packs()
	_test_ranged_cap()
	_test_classes_load()
	_test_backstab()
	_test_shield_up()
	_test_bedrock_forecast()
	_test_bedrock_mitigated_hit()
	_test_bedrock_stance_loss()
	_test_bedrock_attack()
	_test_bedrock_crit()
	_test_bedrock_estimates_agree()
	_test_stone_fists_profile()
	_test_stone_golem_base()
	_test_curse()
	_test_trample()
	_test_pack_trait()
	_test_hound_bites()
	_test_monster_shape()
	_test_retired_ids()
	_test_killing_blow_splash()


# enemy-roster.md's Classes and Traits tables, with the player's simple weapons (P05 question 13),
# the shared Javelin, the enemy-only Fangs, and the first clause of each target rule.
func _test_classes() -> void:
	var never_unit_types: bool = true
	for class_id: String in ROSTER:
		never_unit_types = never_unit_types and _catalog.unit_type(class_id) == null
	_ok("roster enemies: enemy classes, never unit types", never_unit_types)
	_same("roster enemies: weapons, movement, tags, gear, trait, behavior", _describe(), "; ".join([
		"cutthroat dagger MOBILE [] simple_dagger - Backstab AGGRESSIVE",
		"goblin_axe axe DEFAULT [] simple_axe - Flank AGGRESSIVE",
		"goblin_sword sword DEFAULT [] simple_sword - Flank AGGRESSIVE",
		"goblin_lance lance DEFAULT [] simple_lance - Flank AGGRESSIVE",
		"armored_goblin sword HEAVY [armored] simple_sword - Shield Up GUARD",
		"sapper axe DEFAULT [] sappers_wrench - Sabotage SABOTEUR",
		"stonelet monster HEAVY [armored] stone_fists - Bedrock GUARD",
		"hexer dark DEFAULT [] simple_dark - Curse SKIRMISHER",
		"warcaller sword DEFAULT [] war_lute - Battle Songs AGGRESSIVE",
		"raider lance MOUNTED [mounted] javelin - Trample SKIRMISHER",
		"hound monster MOBILE [] fangs - Pack AGGRESSIVE",
	]))
	_same("roster enemies: target rules and their text", _describe_rules(), "; ".join([
		"cutthroat exposed_then_lowest_hp \"Exposed foes first, then lowest HP\"",
		"goblin_axe nearest_foe \"Nearest foe it can hit\"",
		"goblin_sword nearest_foe \"Nearest foe it can hit\"",
		"goblin_lance nearest_foe \"Nearest foe it can hit\"",
		"armored_goblin holds_ground \"Holds its ground\"",
		"sapper objects_first \"Objects that catch the most foes first, then the nearest foe\"",
		"stonelet back_line_ally \"Stays next to its pack's back-line ally\"",
		"hexer most_cursed \"The foe whose curse catches the most player units\"",
		"warcaller most_allies_near \"Fights beside the most allies\"",
		"raider back_line_foes \"Any foe it can defeat this turn, splash included\"",
		"hound pack_lowest_hp \"Lowest HP\"",
	]))


func _test_stats() -> void:
	for class_id: String in ROSTER:
		var unit: UnitInstance = UnitInstance.new("enemy:1", class_id)
		var row: Array = ROSTER[class_id]
		var sheet: StatSheet = unit.stats(_catalog)
		var stats: PackedStringArray = []
		var expected: PackedStringArray = []
		for column: int in STAT_KEYS.size():
			stats.append(str(sheet.get_int(STAT_KEYS[column])))
			expected.append(str(row[column]))
		stats.append(str(sheet.get_int(CombatValue.Key.STANCE_MAX)))
		expected.append(str(row[7]))
		_same("%s: base stats and Stance (enemy-roster.md)" % [class_id], "/".join(stats), (
				"/".join(expected)
		))
		var growths: PackedStringArray = []
		var expected_growths: PackedStringArray = []
		for column: int in GROWTH_STATS.size():
			growths.append(str(unit.growth(_catalog, GROWTH_STATS[column])))
			expected_growths.append(str(row[8 + column]))
		_same("%s: growths" % [class_id], "/".join(growths), "/".join(expected_growths))


# Generated text is canonical (content catalog plan, Approach); these are its reviewed snapshots.
func _test_text_snapshots() -> void:
	for class_id: String in TEXT:
		var enemy_class: EnemyClassDefinition = _catalog.enemy_class(class_id)
		if enemy_class == null:
			_ok("text %s: in the catalog" % [class_id], false)
			continue
		var expected: PackedStringArray = PackedStringArray(TEXT[class_id])
		_same("text %s" % [class_id], " | ".join(enemy_class.describe()), " | ".join(expected))


# The Javelin (a lance), and the Fangs and the Stone Fists (Monster, outside the triangle) with
# their sources' numbers, all physical. The Javelin is Common, so it is sold and
# found like any lance; the enemy-only weapons are Basic, so no pool, shop or reward ever offers
# them, and no player unit type or starting army carries them.
func _test_new_weapons() -> void:
	for weapon_id: String in NEW_WEAPONS:
		var weapon: WeaponDefinition = _catalog.weapon(weapon_id)
		if weapon == null:
			_ok("%s: in the catalog" % [weapon_id], false)
			continue
		var row: Array = NEW_WEAPONS[weapon_id]
		var actual: Array = [
			weapon.damage, weapon.atk_x, weapon.profile, weapon.range_min, weapon.range_max,
			weapon.hit, weapon.crit, DamagePipeline.crit_base(weapon.weapon_type), weapon.weight,
			weapon.weapon_type,
			weapon.rarity,
		]
		_same("%s: its source's numbers and rarity" % [weapon_id], str(actual), str(row))
		var is_enemy_only: bool = ENEMY_ONLY.has(weapon_id)
		_ok("%s: %s, physical" % [weapon_id, "never sold" if is_enemy_only else "sold"], (
				Prices.is_sellable(weapon.rarity) != is_enemy_only
				and weapon.damage_type == CombatFact.DamageType.PHYSICAL
		))
	var carriers: PackedStringArray = []
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.UNIT_TYPE):
		var unit_type: UnitTypeDefinition = resource
		if ENEMY_ONLY.has(unit_type.starting_weapon_id):
			carriers.append(unit_type.id)
	# A starting army carries its units' types' starting weapons, the commander's included.
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.COMMANDER):
		var commander: UnitTypeDefinition = resource
		if ENEMY_ONLY.has(commander.starting_weapon_id):
			carriers.append(commander.id)
	_ok("enemy-only weapons: no player unit type or starting army carries one", (
			carriers.is_empty()
	), str(carriers))


# Every pack against enemy-packs.md's lists: its pool, its units at each step, its leader and its
# mini-boss; every drawn pack at its step's size; and no pack in the catalog the lists lack.
func _test_packs() -> void:
	for pack_id: String in PACKS:
		var expected: Array = PACKS[pack_id]
		var pack: PackDefinition = _catalog.pack(pack_id)
		if pack == null:
			_ok("pack %s: in the catalog" % [pack_id], false)
			continue
		_same("pack %s: its pool" % [pack_id], str(PackDefinition.Pool.find_key(pack.pool)), (
				str(PackDefinition.Pool.find_key(expected[0]))
		))
		var sizes_ok: bool = true
		for step: int in range(1, 4):
			var units: PackedStringArray = pack.units(step)
			_same("pack %s: its units at step %d, in order" % [pack_id, step], (
					", ".join(units)
			), str(expected[step]))
			sizes_ok = sizes_ok and (not pack.is_drawn() or units.size() == STEP_SIZES[step - 1])
		_ok("pack %s: fields 3, 4 and 5 by step" % [pack_id], sizes_ok)
		_same("pack %s: its leader and mini-boss" % [pack_id], "%s / %s" % [
			pack.leader_class_id, pack.mini_boss_id,
		], "%s / %s" % [expected[4], expected[5]])
	var unlisted: PackedStringArray = []
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.PACK):
		var pack: PackDefinition = resource as PackDefinition
		if pack != null and not PACKS.has(pack.id):
			unlisted.append(pack.id)
	_ok("packs: the catalog holds exactly the listed packs", (
			unlisted.is_empty() and _catalog.all_of(EffectCatalog.Kind.PACK).size() == PACKS.size()
	), str(unlisted))


# The ranged cap: no drawn pack fields more [constant RANGED_CLASSES] at any step than its pool's
# [constant RANGED_CAP]. A key pack's mini-boss counts with its escorts, since the Hex Matron only
# comes as one. Never-drawn packs (the M1 Pack, the keep's garrison) are outside the cap.
func _test_ranged_cap() -> void:
	var over: PackedStringArray = []
	var checked: int = 0
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.PACK):
		var pack: PackDefinition = resource as PackDefinition
		if pack == null or not pack.is_drawn():
			continue
		checked += 1
		var cap: int = RANGED_CAP.get(pack.pool, 0)
		for step: int in range(1, PackDefinition.STEPS + 1):
			var ranged: int = 1 if RANGED_CLASSES.has(pack.mini_boss_id) else 0
			for class_id: String in pack.units(step):
				ranged += 1 if RANGED_CLASSES.has(class_id) else 0
			if ranged > cap:
				over.append("%s step %d: %d of %d" % [pack.id, step, ranged, cap])
	_ok("packs: every drawn pack within its pool's ranged cap", (
			checked > 0 and over.is_empty()
	), "%d checked; %s" % [checked, over])


# Every new class through the loadout as setup builds it: no problems, its weapon, no use limit,
# and the Stonelet's full-Stance DEF in battle: its own 3 and Bedrock's +6.
func _test_classes_load() -> void:
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var problems: PackedStringArray = []
	var weapons: PackedStringArray = []
	var limited: PackedStringArray = []
	for class_id: String in ROSTER:
		var loaded: Loadout.LoadedUnit = _load(class_id, ENEMY, -1, ids)
		problems.append_array(loaded.problems)
		if not loaded.is_loaded():
			problems.append("%s didn't load" % [class_id])
			continue
		var labels: PackedStringArray = []
		for weapon: CombatState.WeaponStats in loaded.weapons:
			labels.append(weapon.label)
		weapons.append("%s: %s" % [class_id, ", ".join(labels)])
		for instance: EffectInstance in loaded.effects:
			if instance.owner.kind == EffectOwner.Kind.ITEM and instance.definition.charges > 0:
				limited.append("%s %s" % [class_id, instance.definition.id])
	_ok("roster enemies: every class loads at level 1 without problems", problems.is_empty(), (
			str(problems)
	))
	_same("roster enemies: each unit's weapon records", "; ".join(weapons), "; ".join([
		"cutthroat: Simple Dagger", "goblin_axe: Simple Axe", "goblin_sword: Simple Sword",
		"goblin_lance: Simple Lance", "armored_goblin: Simple Sword", "sapper: Sapper's Wrench",
		"stonelet: Stone Fists", "hexer: Shade", "warcaller: War Lute", "raider: Javelin",
		"hound: Fangs",
	]))
	_ok("roster enemies: no weapon use is limited", limited.is_empty(), str(limited))

	var session: CombatSession = _battle(_plain(2, 1), ids)
	var bearer: String = _place(session, "stonelet", ENEMY, -1, Vector2i(0, 0))
	_same("stonelet: 9 DEF at full Stance in battle", (
			"" if bearer.is_empty() else str(session.stats(bearer).get_int(CombatValue.Key.DEF))
	), "9")


# The Cutthroat's hit on an Archer deals 2 more once the Archer is Exposed.
func _test_backstab() -> void:
	var dealt: PackedStringArray = []
	for stance: int in [2, 0]:
		var session: CombatSession = _battle(_plain(3, 1), InstanceIdAllocator.new())
		var cutthroat: String = _place(session, "cutthroat", ENEMY, -1, Vector2i(0, 0))
		var archer: String = _place(session, "archer", PLAYER, 0, Vector2i(1, 0))
		var facts: Array[CombatFact] = _enemy_attack(
				session, cutthroat, archer, [], func(at: CombatSession) -> void:
					at.state.set_stance(archer, stance)
		)
		dealt.append(str(_first_hit(facts, archer)))
	var gap: int = dealt[1].to_int() - dealt[0].to_int()
	_same("backstab: +2 damage against an Exposed foe", str(gap), "2")


# The Armored Goblin's Shield Up (while it defends: +3 armor): against the same Hakkapel lance, its
# armor defending is 3 more than attacking, the breakdown names Shield Up, no Block granted at
# Before Combat becomes it, and no lasting Block is gained.
func _test_shield_up() -> void:
	var session: CombatSession = _battle(_plain(3, 1), InstanceIdAllocator.new())
	var guard: String = _place(session, "armored_goblin", ENEMY, -1, Vector2i(0, 0))
	var hakkapel: String = _place(session, "hakkapel", PLAYER, 0, Vector2i(1, 0))
	session.open_battle()
	var defending: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			session.engine, UnitTurnCommand.new(0, hakkapel, ATTACK, guard)
	)
	session.submit(UnitTurnCommand.new(0, hakkapel, ATTACK, guard))
	var defended: CombatSession.FactBatch = session.resolve_next()
	var as_defender: int = _block_from(session, defended.facts, "shield_up")

	var other: CombatSession = _battle(_plain(3, 1), InstanceIdAllocator.new())
	var attacker: String = _place(other, "armored_goblin", ENEMY, -1, Vector2i(0, 0))
	var target: String = _place(other, "hakkapel", PLAYER, 0, Vector2i(1, 0))
	other.open_battle()
	var attacking: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			other.engine, UnitTurnCommand.new(-1, attacker, ATTACK, target)
	)
	_same("shield up: +3 armor defending, none from Block, no Block gained", "%d, %d, %d" % [
		defending.defender.armor - attacking.attacker.armor,
		defending.defender.armor_from_block,
		as_defender,
	], "3, 0, 0")
	var read: ValueBreakdown = defending.defender.armor_read
	_ok("shield up: the armor breakdown names it", (
			read != null and read.to_text().contains("Shield Up")
	), "" if read == null else read.to_text())


# A Hakkapel's forecast against the Stonelet shows Bedrock's DEF falling 2 per Stance lost: the
# Stonelet's armor against the Hakkapel's physical hit at Stance 3, 2, 1 and 0.
func _test_bedrock_forecast() -> void:
	var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
	var hakkapel: String = _place(session, "hakkapel", PLAYER, 0, Vector2i(0, 0))
	var bearer: String = _place(session, "stonelet", ENEMY, -1, Vector2i(1, 0))
	if hakkapel.is_empty() or bearer.is_empty():
		return
	session.open_battle()
	var shown: PackedStringArray = []
	for stance: int in [3, 2, 1, 0]:
		session.state.set_stance(bearer, stance)
		var command: UnitTurnCommand = UnitTurnCommand.new(0, hakkapel, ATTACK, bearer)
		var found: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, command, ForecastRolls.new()
		)
		var side: CombatForecast.SideForecast = null if found == null else found.defender
		shown.append(str(side.armor) if side != null and side.armor_read != null else "-")
	_same("bedrock: the forecast shows its DEF at Stance 3, 2, 1 and 0", ", ".join(shown), (
			BEDROCK_DEF
	))


# At full Stance a hit Bedrock's DEF fully mitigates costs no Stance (game-vision.md, Stance and
# Exposure): the Simple Lance's 7 plus 2 Might meets 9 DEF. With 4 Might the first hit deals 2 and
# takes a Stance, and the DEF after the exchange follows the Stance left.
func _test_bedrock_mitigated_hit() -> void:
	var results: PackedStringArray = []
	var follows: bool = false
	for might: float in [2.0, 4.0]:
		var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
		var hakkapel: String = _place(session, "hakkapel", PLAYER, 0, Vector2i(0, 0))
		var bearer: String = _place(session, "stonelet", ENEMY, -1, Vector2i(1, 0))
		if hakkapel.is_empty() or bearer.is_empty():
			return
		session.engine.set_base(hakkapel, CombatValue.Key.MGT, might)
		session.open_battle()
		session.submit(UnitTurnCommand.new(0, hakkapel, ATTACK, bearer))
		var batch: CombatSession.FactBatch = session.resolve_next()
		var facts: Array[CombatFact] = []
		if batch != null:
			facts.assign(batch.facts)
		var stance: int = session.state.get_stance(bearer)
		var first: int = maxi(_first_hit(facts, bearer), 0)
		var def: int = session.stats(bearer).get_int(CombatValue.Key.DEF)
		results.append("first hit %d, Stance %d, DEF %d" % [first, stance, def])
		follows = first == 2 and stance < 3 and def == 3 + 2 * stance
	_same("bedrock: a fully mitigated hit at full Stance costs no Stance", results[0], (
			"first hit 0, Stance 3, DEF 9"
	))
	_ok("bedrock: a hit that lands takes Stance, and DEF follows it", follows, results[1])


# Stance lost without damage strips the DEF too: the Shatter rune takes 2 Stance (DEF 9 to 5), and
# the enemy Phase Start refresh brings both back. The Hexer's Curse on a foe beside its own
# Stonelet takes 1 from it (DEF 7).
func _test_bedrock_stance_loss() -> void:
	var session: CombatSession = _battle(_plain(4, 1), InstanceIdAllocator.new())
	var bearer: String = _place(session, "stonelet", ENEMY, -1, Vector2i(3, 0))
	_place(session, "archer", PLAYER, 0, Vector2i(0, 0))
	if bearer.is_empty():
		return
	CombatWorld.give_rune(session.engine, 0, "rune:shatter", "shatter")
	session.hooks.add(CombatHooks.Hook.ENEMY_COMMANDS, func(_at: CombatSession) -> Command:
		return null
	)
	session.open_battle()
	var steps: PackedStringArray = [_stance_and_def(session, bearer)]
	session.submit(CastRuneCommand.new(0, "rune:shatter", bearer))
	session.resolve_next()
	steps.append(_stance_and_def(session, bearer))
	session.submit(EndTurnCommand.new(0))
	session.resolve_next()
	steps.append(_stance_and_def(session, bearer))
	_same("bedrock: Shatter takes 2 Stance and 4 DEF; the refresh brings both back", (
			" > ".join(steps)
	), "Stance 3 DEF 9 > Stance 1 DEF 5 > Stance 3 DEF 9")

	var hex: CombatSession = _battle(_plain(5, 3), InstanceIdAllocator.new())
	var hexer: String = _place(hex, "hexer", ENEMY, -1, Vector2i(0, 1))
	var target: String = _place(hex, "hakkapel", PLAYER, 0, Vector2i(2, 1))
	var cursed: String = _place(hex, "stonelet", ENEMY, -1, Vector2i(3, 1))
	if cursed.is_empty():
		return
	_enemy_attack(hex, hexer, target, [])
	_same("bedrock: its own Hexer's Curse takes 1 Stance and 2 DEF", (
			_stance_and_def(hex, cursed)
	), "Stance 2 DEF 7")


# The Stonelet's hit on an Archer at Stance 3, 2, 1 and 0: the forecast's Attack stage shows its
# Might 5 plus 1 per Stance, and the hit deals 3, 2, 1 and 0 more than at Stance 0.
func _test_bedrock_attack() -> void:
	var shown: PackedStringArray = []
	var dealt: Array[int] = []
	var no_walk: Array[Vector2i] = []
	for stance: int in [3, 2, 1, 0]:
		var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
		var stonelet: String = _place(session, "stonelet", ENEMY, -1, Vector2i(0, 0))
		var archer: String = _place(session, "archer", PLAYER, 0, Vector2i(1, 0))
		if stonelet.is_empty() or archer.is_empty():
			return
		var foreseen: Array[CombatForecast.ExchangeForecast] = []
		var prepare: Callable = func(at: CombatSession) -> void:
			at.state.set_stance(stonelet, stance)
			var command: UnitTurnCommand = UnitTurnCommand.new(
					-1, stonelet, ATTACK, archer, no_walk
			)
			foreseen.append(CombatForecast.exchange(at.engine, command, ForecastRolls.new()))
		var facts: Array[CombatFact] = _enemy_attack(session, stonelet, archer, no_walk, prepare)
		dealt.append(_first_hit(facts, archer))
		var side: CombatForecast.SideForecast = (
				null if foreseen.is_empty() or foreseen[0] == null else foreseen[0].attacker
		)
		var is_shown: bool = (
				side != null and side.breakdown != null and side.breakdown.attack != null
		)
		shown.append(
				str(roundi(side.breakdown.might + side.breakdown.attack.total)) if is_shown else "-"
		)
	_same("bedrock: the forecast shows its Attack at Stance 3, 2, 1 and 0", ", ".join(shown), (
			BEDROCK_ATTACK
	))
	var over: PackedStringArray = []
	for amount: int in dealt:
		over.append("+%d" % [amount - dealt[dealt.size() - 1]])
	_same("bedrock: its hit deals +1 per Stance over its Might", ", ".join(over), "+3, +2, +1, +0")


# A crit on an Exposed foe doubles the Monster weapons' attack, as every weapon type's but the
# dagger's: the Stonelet at full Stance (Attack 8) and the Hound (Attack 5, one bite) against an
# Exposed Archer, every roll forced to land; armor comes after.
func _test_bedrock_crit() -> void:
	var rows: PackedStringArray = []
	var no_walk: Array[Vector2i] = []
	for class_id: String in ["stonelet", "hound"]:
		var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
		var attacker: String = _place(session, class_id, ENEMY, -1, Vector2i(0, 0))
		var archer: String = _place(session, "archer", PLAYER, 0, Vector2i(1, 0))
		if attacker.is_empty() or archer.is_empty():
			return
		var foreseen: Array[CombatForecast.ExchangeForecast] = []
		var prepare: Callable = func(at: CombatSession) -> void:
			at.state.set_stance(archer, 0)
			var command: UnitTurnCommand = UnitTurnCommand.new(
					-1, attacker, ATTACK, archer, no_walk
			)
			foreseen.append(CombatForecast.exchange(
					at.engine, command, ForcedRolls.new(PackedInt32Array([1, 1]))
			))
		_enemy_attack(session, attacker, archer, no_walk, prepare)
		var first: CombatForecast.AttackForecast = null
		if not foreseen.is_empty() and foreseen[0] != null and not foreseen[0].attacks.is_empty():
			first = foreseen[0].attacks[0]
		rows.append("-" if first == null else "%s crit %s, %s" % [
			class_id, first.is_crit, "x2" if first.damage == 2 * (
					8 if class_id == "stonelet" else HOUND_ATTACK
			) else "dealt %d" % [first.damage],
		])
	_same("monster weapons: a crit on an Exposed foe deals ×2", "; ".join(rows), (
			"stonelet crit true, x2; hound crit true, x2"
	))


# What the player sees and what the AI weighs agree with what lands: the Stonelet's hit on an
# Archer left with just that much HP is a kill in its intent, in the AI's plan and its forecast,
# in the forecast panel and on the board; at Stance 2 the AI's and the panel's damage are the
# hit's, 1 less.
func _test_bedrock_estimates_agree() -> void:
	for stance: int in [3, 2]:
		var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
		var stonelet: String = _place(session, "stonelet", ENEMY, -1, Vector2i(0, 0))
		var archer: String = _place(session, "archer", PLAYER, 0, Vector2i(1, 0))
		if stonelet.is_empty() or archer.is_empty():
			return
		var def: int = session.stats(archer).get_int(CombatValue.Key.DEF)
		var lethal: int = 5 + 3 - def
		session.state.set_hp(archer, lethal)
		var estimates: PackedStringArray = []
		var no_walk: Array[Vector2i] = []
		session.hooks.add(CombatHooks.Hook.ENEMY_COMMANDS, func(at: CombatSession) -> Command:
			if at.state.unit(stonelet).has_acted:
				return null
			at.state.set_stance(stonelet, stance)
			var plan: EnemyPlan = EnemyAI.decide(at.engine, _catalog, stonelet)
			var planned: CombatForecast.ExchangeForecast = (
					null if plan == null else plan.forecast as CombatForecast.ExchangeForecast
			)
			var panel: CombatForecast.ExchangeForecast = _forecast(at, stonelet, archer, no_walk)
			var has_attack: bool = planned != null and not planned.attacks.is_empty()
			estimates.append("ai %s %s" % [
				str(planned.attacks[0].damage) if has_attack else "-",
				"kill" if plan != null and plan.is_kill else "no kill",
			])
			estimates.append("panel %s" % [
				"-" if panel == null or panel.attacks.is_empty() else str(panel.attacks[0].damage),
			])
			return UnitTurnCommand.new(-1, stonelet, ATTACK, archer, no_walk)
		)
		session.open_battle()
		var shown: Intents = Intents.compute(session, _catalog)
		var intent: EnemyIntent = null if shown == null else shown.intent_of(stonelet)
		session.submit(EndTurnCommand.new(0))
		var turn: CombatSession.FactBatch = session.resolve_next()
		var facts: Array[CombatFact] = []
		if turn != null:
			facts.assign(turn.facts)
		var hit: int = 5 + stance - def
		var expected: String = "ai %d %s; panel %d; dealt %d" % [
			hit, "kill" if stance == 3 else "no kill", hit, hit,
		]
		_same("bedrock estimates at Stance %d: the AI, the panel and the hit agree" % [stance], (
				"%s; dealt %d" % ["; ".join(estimates), _first_hit(facts, archer)]
		), expected)
		if stance == 3:
			_ok("bedrock estimates: the intent shows the kill, and the board has it", (
					intent != null and intent.is_kill and intent.target_id == archer
					and not session.state.has_unit(archer)
			))


# The Stone Fists have profile None, so they carry no profile rule against a sword (Nimble), a
# lance (Balance) or an axe (Power). The triangle is retired: no Hit or damage changes for it.
func _test_stone_fists_profile() -> void:
	var fists: WeaponDefinition = _catalog.weapon("stone_fists")
	if fists == null:
		_ok("stone fists: in the catalog", false)
		return
	var rows: PackedStringArray = []
	for attacker_type: String in ["sellsword", "hakkapel", "fighter"]:
		var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
		var attacker: String = _place(session, attacker_type, PLAYER, 0, Vector2i(0, 0))
		var stonelet: String = _place(session, "stonelet", ENEMY, -1, Vector2i(1, 0))
		if attacker.is_empty() or stonelet.is_empty():
			return
		session.open_battle()
		var held: CombatState.WeaponStats = session.state.weapon(
				session.state.equipped_weapon_id(attacker)
		)
		if held == null:
			rows.append("%s unarmed" % [attacker_type])
			continue
		rows.append("%s against %s" % [
			WeaponProfile.Profile.find_key(held.profile),
			WeaponProfile.Profile.find_key(fists.profile),
		])
	_same("stone fists: profile None against Nimble, Balance and Power", (
			"; ".join(rows)
	), "; ".join([
		"NIMBLE against NONE",
		"BALANCE against NONE",
		"POWER against NONE",
	]))


# The Stone Golem is the Stonelet plus Fortify: the same base, weapon and Bedrock, so its DEF and
# its Attack bonus fall the same way.
func _test_stone_golem_base() -> void:
	var golem: EnemyClassDefinition = _catalog.enemy_class("stone_golem")
	var base: EnemyClassDefinition = _catalog.enemy_class("stonelet")
	if golem == null or base == null:
		_ok("stone golem: it and its base class in the catalog", false)
		return
	_same("stone golem: the Stonelet's base, weapon and Bedrock", _base_of(golem), _base_of(base))
	var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
	var stone_golem: String = _place(session, "stone_golem", ENEMY, -1, Vector2i(0, 0))
	if stone_golem.is_empty():
		return
	var defs: PackedStringArray = []
	var bonuses: PackedStringArray = []
	for stance: int in [3, 2, 1, 0]:
		session.state.set_stance(stone_golem, stance)
		defs.append(_def_of(session, stone_golem))
		bonuses.append(str(session.stats(stone_golem).get_int(DamageStage.Key.ATTACK)))
	_same("stone golem: its DEF at Stance 3, 2, 1 and 0", ", ".join(defs), BEDROCK_DEF)
	_same("stone golem: its Attack bonus at Stance 3, 2, 1 and 0", ", ".join(bonuses), "3, 2, 1, 0")


# From 2 tiles, the Hexer's hit on a Hakkapel (which can't answer at that range) costs 1 Stance to
# the Archer beside it and the Hexer's own Cutthroat beside it; the Hakkapel holds a Balance lance,
# so Steadfast lets it lose only the hit's 1 in the exchange, and the curse takes none from it.
# From beside a Battle Medic (whose staff never counters), the Hexer is spared its own curse; of
# the Medic's 2 Stance the hit takes 1 and the curse the other. The curse resolves at
# the exchange's After Combat; on a target the hit defeats it catches nobody (reported with EN6).
func _test_curse() -> void:
	var lost: PackedStringArray = []
	var boards: Array = [
		[Vector2i(0, 1), "hakkapel", "archer"],
		[Vector2i(1, 1), "battle_medic", "hakkapel"],
	]
	for board: Array in boards:
		var hexer_tile: Vector2i = board[0]
		var session: CombatSession = _battle(_plain(5, 4), InstanceIdAllocator.new())
		var hexer: String = _place(session, "hexer", ENEMY, -1, hexer_tile)
		var target: String = _place(session, str(board[1]), PLAYER, 0, Vector2i(2, 1))
		_place(session, str(board[2]), PLAYER, 0, Vector2i(3, 1))
		_place(session, "cutthroat", ENEMY, -1, Vector2i(2, 0))
		var facts: Array[CombatFact] = _enemy_attack(session, hexer, target, [])
		lost.append(_gained(session, facts, "curse", CombatFact.Kind.STANCE_CHANGED))
	_same("curse: every unit beside the target loses 1 Stance, friend or foe", lost[0], (
			"archer -1, cutthroat -1"
	))
	_same("curse: never the Hexer, though it strikes from beside the target", lost[1], (
			"battle_medic -1, cutthroat -1, hakkapel -1"
	))


# The Raider's Javelin hit on a Hakkapel after riding 3 tiles splashes 3 on the Archer and its own
# Hound beside the target; after 2 tiles, nothing; riding in beside the target, never itself.
func _test_trample() -> void:
	var rides: Array = [
		[Vector2i(0, 0), [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]],
		[Vector2i(1, 0), [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]],
		[Vector2i(0, 0), [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0),
		]],
	]
	var splashed: PackedStringArray = []
	for ride: Array in rides:
		var start: Vector2i = ride[0]
		var path: Array[Vector2i] = []
		path.assign(ride[1] as Array)
		var session: CombatSession = _battle(_plain(8, 3), InstanceIdAllocator.new())
		var raider: String = _place(session, "raider", ENEMY, -1, start)
		var hakkapel: String = _place(session, "hakkapel", PLAYER, 0, Vector2i(5, 0))
		_place(session, "archer", PLAYER, 0, Vector2i(6, 0))
		_place(session, "hound", ENEMY, -1, Vector2i(5, 1))
		var facts: Array[CombatFact] = _enemy_attack(session, raider, hakkapel, path)
		var hits: PackedStringArray = []
		for fact: CombatFact in facts:
			var is_splash: bool = (
					fact.kind == CombatFact.Kind.DAMAGE_TAKEN
					and fact.source == CombatFact.Source.SPLASH
			)
			if is_splash:
				hits.append("%s %d" % [session.state.unit_type_of(fact.actor_id), fact.amount])
		hits.sort()
		splashed.append(", ".join(hits))
	_same("trample: 3 splash beside the target after riding 3 tiles", splashed[0], (
			"archer 3, hound 3"
	))
	_same("trample: none after riding 2", splashed[1], "")
	_same("trample: never the Raider, though it strikes from beside its target", splashed[2], (
			"archer 3, hound 3"
	))


# The Hound's Attack rises by 2 for each ally beside it, read live: its hit on an Archer deals 2
# more with each, and moving an ally away takes the bonus off at once.
func _test_pack_trait() -> void:
	var dealt: PackedStringArray = []
	for allies: int in [0, 2]:
		var session: CombatSession = _battle(_plain(4, 3), InstanceIdAllocator.new())
		var hound: String = _place(session, "hound", ENEMY, -1, Vector2i(1, 1))
		var archer: String = _place(session, "archer", PLAYER, 0, Vector2i(2, 1))
		if allies > 0:
			_place(session, "hound", ENEMY, -1, Vector2i(1, 0))
			_place(session, "hound", ENEMY, -1, Vector2i(0, 1))
		var facts: Array[CombatFact] = _enemy_attack(session, hound, archer, [])
		dealt.append(str(_first_hit(facts, archer)))
	var gap: int = dealt[1].to_int() - dealt[0].to_int()
	_same("pack: +2 damage per adjacent ally", str(gap), "4")

	var board: CombatSession = _battle(_plain(4, 3), InstanceIdAllocator.new())
	var leader: String = _place(board, "hound", ENEMY, -1, Vector2i(1, 1))
	var beside: String = _place(board, "hound", ENEMY, -1, Vector2i(1, 0))
	var attack: Array[int] = [board.stats(leader).get_int(DamageStage.Key.ATTACK)]
	board.state.move_unit(beside, Vector2i(3, 2))
	attack.append(board.stats(leader).get_int(DamageStage.Key.ATTACK))
	_same("pack: read live, the bonus leaves with the ally", str(attack[0] - attack[1]), "2")


# The Hound bites twice a turn, each bite at [constant HOUND_ATTACK] (profile None), against an
# Archer, a Fighter and a Hakkapel: the first bite meets the target's armor, the second what is
# left of it.
func _test_hound_bites() -> void:
	var rows: PackedStringArray = []
	var expected: PackedStringArray = []
	var no_walk: Array[Vector2i] = []
	for target_type: String in ["archer", "fighter", "hakkapel"]:
		var session: CombatSession = _battle(_plain(2, 1), InstanceIdAllocator.new())
		var hound: String = _place(session, "hound", ENEMY, -1, Vector2i(0, 0))
		var target: String = _place(session, target_type, PLAYER, 0, Vector2i(1, 0))
		if hound.is_empty() or target.is_empty():
			return
		var def: int = session.stats(target).get_int(CombatValue.Key.DEF)
		var foreseen: Array[CombatForecast.ExchangeForecast] = []
		var prepare: Callable = func(at: CombatSession) -> void:
			foreseen.append(_forecast(at, hound, target, no_walk))
		var facts: Array[CombatFact] = _enemy_attack(session, hound, target, no_walk, prepare)
		var bites: PackedStringArray = []
		for fact: CombatFact in facts:
			var is_bite: bool = (
					fact.kind == CombatFact.Kind.DAMAGE_TAKEN
					and fact.actor_id == target
					and fact.source != CombatFact.Source.SPLASH
			)
			if is_bite and bites.size() < 2:
				bites.append(str(fact.amount))
		var per_turn: int = (
				-1 if foreseen.is_empty() or foreseen[0] == null
				else foreseen[0].attacker.attacks_per_turn
		)
		rows.append("%s: %d a turn, %s" % [target_type, per_turn, ", ".join(bites)])
		# The target's DEF is its armor for the exchange: the first bite meets it, the second
		# meets what is left. A bite armor stops whole records no damage.
		var attack: int = HOUND_ATTACK
		var shown: PackedStringArray = []
		for bite: int in [attack - mini(def, attack), attack - maxi(def - attack, 0)]:
			if bite > 0:
				shown.append(str(bite))
		expected.append("%s: 2 a turn, %s" % [target_type, ", ".join(shown)])
	_same("hound: two bites a turn at its attack, through armor", "; ".join(rows), (
			"; ".join(expected)
	))


# Every Monster weapon in the data has the type's shape (enemy-roster.md, Non-humanoid enemies),
# and a player unit can't wield one: the loadout reports an Archer's Fangs as a problem, as it
# does any weapon outside a unit's types.
func _test_monster_shape() -> void:
	var broken: PackedStringArray = []
	var count: int = 0
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		if weapon == null or weapon.weapon_type != ContentIds.WEAPON_MONSTER:
			continue
		count += 1
		var is_simple: bool = (
				weapon.damage == 0 and weapon.weight == 0 and weapon.effects.is_empty()
				and weapon.effective_against.is_empty()
				and weapon.rarity == ItemDefinition.Rarity.BASIC
				and weapon.scaling_stat == CombatValue.Stat.MGT
				and is_equal_approx(weapon.scaling_modifier, 1.0)
		)
		if not is_simple:
			broken.append(weapon.id)
	_ok("monster weapons: Dmg 0, no weight, effects or effectiveness, Basic, Might 1:1 (%d)" % [
		count,
	], count == MONSTER_WEAPONS.size() and broken.is_empty(), str(broken))

	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var unit: UnitInstance = UnitInstance.new(ids.next_unit_id("archer"), "archer")
	var fangs: ItemInstance = ItemInstance.new(ids.next_item_id("fangs"), "fangs")
	unit.weapon_id = fangs.instance_id
	var items: Dictionary[String, ItemInstance] = {fangs.instance_id: fangs}
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, PLAYER, 0, ids)
	_ok("monster weapons: a player unit's loadout reports it can't wield one", (
			"\n".join(loaded.problems).contains("is a monster, which it can't wield")
	), str(loaded.problems))


# The Shieldbearer, the Iron Wall, the Shieldmace, the Duelist and its Riposte, and the
# Warcaller's War Horn are gone: no data file names them (in any case), the catalog lacks them,
# and an old save's unit of a gone class fails to load with a problem, never a crash.
func _test_retired_ids() -> void:
	var retired: PackedStringArray = [
		"shieldbearer", "iron_wall", "shieldmace", "duelist", "riposte", "war_horn", "war horn",
	]
	var naming: PackedStringArray = []
	for path: String in _data_files("res://data/"):
		var text: String = FileAccess.get_file_as_string(path).to_lower()
		for id: String in retired:
			if text.contains(id):
				naming.append("%s names %s" % [path, id])
	_ok("retired ids: no data file names the Shieldbearer, Iron Wall, Shieldmace, Duelist, "
			+ "Riposte or War Horn", naming.is_empty(), str(naming))
	var found: PackedStringArray = []
	for id: String in retired:
		if _catalog.has(id):
			found.append(id)
	_ok("retired ids: the catalog holds none of them", found.is_empty(), str(found))
	for class_id: String in ["shieldbearer", "duelist"]:
		var ids: InstanceIdAllocator = InstanceIdAllocator.new()
		var old: UnitInstance = UnitInstance.new(ids.next_enemy_id(class_id), class_id)
		var empty: Dictionary[String, ItemInstance] = {}
		var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, old, empty, ENEMY, -1, ids)
		_ok("retired ids: a saved %s doesn't load, and the loadout says why" % [class_id], (
				not loaded.is_loaded()
				and "\n".join(loaded.problems).contains("\"%s\" is not in the catalog" % [class_id])
		), str(loaded.problems))


# Every .tres under folder, recursively, in path order.
static func _data_files(folder: String) -> PackedStringArray:
	var files: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			files.append(folder + file)
	for child: String in DirAccess.get_directories_at(folder):
		files.append_array(_data_files(folder + child + "/"))
	files.sort()
	return files


# A hit that defeats its target still splashes or curses around the tile it stood on, and the
# forecast taken just before shows the same: the Raider's Trample on a 1 HP Hakkapel hits the Archer
# and the Hound beside it for 3; the Hexer's Curse on it takes 1 Stance from the Archer and the
# Cutthroat beside it.
func _test_killing_blow_splash() -> void:
	var raid: CombatSession = _battle(_plain(8, 3), InstanceIdAllocator.new())
	var raider: String = _place(raid, "raider", ENEMY, -1, Vector2i(0, 0))
	var fallen: String = _place(raid, "hakkapel", PLAYER, 0, Vector2i(5, 0))
	var archer: String = _place(raid, "archer", PLAYER, 0, Vector2i(6, 0))
	var hound: String = _place(raid, "hound", ENEMY, -1, Vector2i(5, 1))
	raid.state.set_hp(fallen, 1)
	var ride: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var foreseen: Array[CombatForecast.ExchangeForecast] = []
	var foresee_raid: Callable = func(at: CombatSession) -> void:
		foreseen.append(_forecast(at, raider, fallen, ride))
	var facts: Array[CombatFact] = _enemy_attack(raid, raider, fallen, ride, foresee_raid)
	var splash: PackedStringArray = []
	for fact: CombatFact in facts:
		var is_splash: bool = (
				fact.kind == CombatFact.Kind.DAMAGE_TAKEN
				and fact.source == CombatFact.Source.SPLASH
		)
		if is_splash:
			splash.append("%s %d" % [raid.state.unit_type_of(fact.actor_id), fact.amount])
	splash.sort()
	_same("killing blow: Trample still splashes around the defeated target", (
			"%s; target on the map: %s" % [", ".join(splash), raid.state.has_unit(fallen)]
	), "archer 3, hound 3; target on the map: false")
	var hp_foreseen: bool = not foreseen.is_empty()
	for unit_id: String in [archer, hound]:
		var outcome: CombatForecast.UnitOutcome = _outcome(foreseen, unit_id)
		hp_foreseen = (
				hp_foreseen and outcome != null
				and outcome.hp_after == raid.state.get_hp(unit_id)
		)
	var target_outcome: CombatForecast.UnitOutcome = _outcome(foreseen, fallen)
	_ok("killing blow: the forecast showed the Trample and the kill", (
			hp_foreseen and target_outcome != null and target_outcome.is_defeated
	))

	var hex: CombatSession = _battle(_plain(5, 4), InstanceIdAllocator.new())
	var hexer: String = _place(hex, "hexer", ENEMY, -1, Vector2i(0, 1))
	var cursed: String = _place(hex, "hakkapel", PLAYER, 0, Vector2i(2, 1))
	var beside: String = _place(hex, "archer", PLAYER, 0, Vector2i(3, 1))
	var ally: String = _place(hex, "cutthroat", ENEMY, -1, Vector2i(2, 0))
	hex.state.set_hp(cursed, 1)
	var no_walk: Array[Vector2i] = []
	var hexed: Array[CombatForecast.ExchangeForecast] = []
	var foresee_hex: Callable = func(at: CombatSession) -> void:
		hexed.append(_forecast(at, hexer, cursed, no_walk))
	var hex_facts: Array[CombatFact] = _enemy_attack(hex, hexer, cursed, no_walk, foresee_hex)
	_same("killing blow: Curse still takes Stance around the defeated target", (
			"%s; target on the map: %s" % [
				_gained(hex, hex_facts, "curse", CombatFact.Kind.STANCE_CHANGED),
				hex.state.has_unit(cursed),
			]
	), "archer -1, cutthroat -1; target on the map: false")
	var stance_foreseen: bool = not hexed.is_empty()
	for unit_id: String in [beside, ally]:
		var outcome: CombatForecast.UnitOutcome = _outcome(hexed, unit_id)
		stance_foreseen = (
				stance_foreseen and outcome != null
				and outcome.stance_after == outcome.stance_before - 1
		)
	_ok("killing blow: the forecast showed the Curse", stance_foreseen)


# attacker's attack on target along path on session's board as the forecast panel previews it.
static func _forecast(
		session: CombatSession, attacker: String, target: String, path: Array[Vector2i]
) -> CombatForecast.ExchangeForecast:
	var command: UnitTurnCommand = UnitTurnCommand.new(-1, attacker, ATTACK, target, path)
	return CombatForecast.exchange(session.engine, command, ForecastRolls.new(), false)


# unit_id's outcome in the first forecast of foreseen; null when there is none.
static func _outcome(
		foreseen: Array[CombatForecast.ExchangeForecast], unit_id: String
) -> CombatForecast.UnitOutcome:
	if foreseen.is_empty() or foreseen[0] == null:
		return null
	for outcome: CombatForecast.UnitOutcome in foreseen[0].units:
		if outcome.unit_id == unit_id:
			return outcome
	return null


# The facts of the enemy phase in which attacker attacks target along path (its own tile first;
# empty to stay), after prepare runs on the session as that phase asks for its command.
func _enemy_attack(
		session: CombatSession,
		attacker: String,
		target: String,
		path: Array[Vector2i],
		prepare: Callable = Callable()
) -> Array[CombatFact]:
	session.hooks.add(CombatHooks.Hook.ENEMY_COMMANDS, func(at: CombatSession) -> Command:
		if at.state.unit(attacker).has_acted:
			return null
		if prepare.is_valid():
			prepare.call(at)
		return UnitTurnCommand.new(-1, attacker, ATTACK, target, path)
	)
	session.open_battle()
	session.submit(EndTurnCommand.new(0))
	var turn: CombatSession.FactBatch = session.resolve_next()
	var facts: Array[CombatFact] = []
	if turn != null:
		facts.assign(turn.facts)
	return facts


# The damage of the first non-splash hit target took in facts; -1 for none.
static func _first_hit(facts: Array[CombatFact], target: String) -> int:
	for fact: CombatFact in facts:
		var is_hit: bool = (
				fact.kind == CombatFact.Kind.DAMAGE_TAKEN
				and fact.actor_id == target
				and fact.source != CombatFact.Source.SPLASH
		)
		if is_hit:
			return fact.amount
	return -1


# unit_id's DEF as the stat read API gives it now.
static func _def_of(session: CombatSession, unit_id: String) -> String:
	return str(session.stats(unit_id).get_int(CombatValue.Key.DEF))


# unit_id's current Stance and DEF, as "Stance S DEF D".
static func _stance_and_def(session: CombatSession, unit_id: String) -> String:
	return "Stance %d DEF %s" % [session.state.get_stance(unit_id), _def_of(session, unit_id)]


# What an enemy class shares with the class it is built on: base stats, growths, Stance, trait,
# weapon, gear, weapon types and its first effect's text.
static func _base_of(enemy_class: EnemyClassDefinition) -> String:
	var lines: PackedStringArray = enemy_class.describe()
	return "%s %s %d %s %s %s %s %s" % [
		str(enemy_class.base_stats), str(enemy_class.growths), enemy_class.stance,
		enemy_class.trait_name, enemy_class.starting_weapon_id,
		enemy_class.starting_equipment_id, "/".join(enemy_class.weapon_types),
		"" if lines.is_empty() else lines[0],
	]


# The Block the effect named effect_id gave in facts, summed.
static func _block_from(session: CombatSession, facts: Array[CombatFact], effect_id: String) -> int:
	var total: int = 0
	for fact: CombatFact in facts:
		if fact.kind == CombatFact.Kind.BLOCK_GAINED and _from(session, fact, effect_id):
			total += fact.amount
	return total


# Each unit's change of kind from the effect named effect_id in facts, as "type amount", sorted.
static func _gained(
		session: CombatSession, facts: Array[CombatFact], effect_id: String, kind: CombatFact.Kind
) -> String:
	var parts: PackedStringArray = []
	for fact: CombatFact in facts:
		if fact.kind == kind and _from(session, fact, effect_id):
			parts.append("%s %d" % [session.state.unit_type_of(fact.actor_id), fact.amount])
	parts.sort()
	return ", ".join(parts)


# Whether fact came from an instance of the effect named effect_id.
static func _from(session: CombatSession, fact: CombatFact, effect_id: String) -> bool:
	var instance: EffectInstance = session.engine.get_instance(fact.source_effect_id)
	return instance != null and instance.definition.id == effect_id


func _battle(grid: MapGrid, ids: InstanceIdAllocator) -> CombatSession:
	return CombatSession.new(0, PackedInt32Array([0]), grid, ForecastRolls.new(), ids)


# Loads a new unit of type_id (an enemy class or a unit type) at level 1 with its starting weapon
# and, for an enemy class, its starting equipment.
func _load(
		type_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		ids: InstanceIdAllocator
) -> Loadout.LoadedUnit:
	var unit_id: String = (
			ids.next_enemy_id(type_id) if side == ENEMY else ids.next_unit_id(type_id)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	var items: Dictionary[String, ItemInstance] = {}
	var definition: UnitTypeDefinition = unit.definition(_catalog)
	if definition != null and not definition.starting_weapon_id.is_empty():
		var weapon: ItemInstance = ItemInstance.new(
				ids.next_item_id(definition.starting_weapon_id), definition.starting_weapon_id
		)
		items[weapon.instance_id] = weapon
		unit.weapon_id = weapon.instance_id
	var enemy_class: EnemyClassDefinition = definition as EnemyClassDefinition
	if enemy_class != null and not enemy_class.starting_equipment_id.is_empty():
		var gear: ItemInstance = ItemInstance.new(
				ids.next_item_id(enemy_class.starting_equipment_id),
				enemy_class.starting_equipment_id
		)
		items[gear.instance_id] = gear
		unit.equipment_id = gear.instance_id
	return Loadout.load_unit(_catalog, unit, items, side, seat, ids)


# Loads and places a unit of type_id on tile; its id, or empty when it didn't load cleanly or
# wasn't placed.
func _place(
		session: CombatSession,
		type_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i
) -> String:
	var loaded: Loadout.LoadedUnit = _load(type_id, side, seat, session.ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_ok("%s: loads for the battle" % [type_id], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	return loaded.state.id if session.add_unit(loaded.state, loaded.bases) else ""


func _plain(width: int, height: int) -> MapGrid:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "roster_enemies"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for y: int in height:
		for x: int in width:
			layout.set_terrain(Vector2i(x, y), plain)
	return MapGrid.new(layout)


func _describe() -> String:
	var parts: PackedStringArray = []
	for class_id: String in ROSTER:
		var enemy_class: EnemyClassDefinition = _catalog.enemy_class(class_id)
		if enemy_class == null:
			parts.append("%s missing" % [class_id])
			continue
		parts.append("%s %s %s [%s] %s %s %s %s" % [
			class_id,
			"/".join(enemy_class.weapon_types),
			CombatGrid.MovementType.find_key(enemy_class.movement_type),
			", ".join(enemy_class.tags),
			enemy_class.starting_weapon_id,
			"-" if enemy_class.starting_equipment_id.is_empty()
					else enemy_class.starting_equipment_id,
			enemy_class.trait_name,
			EnemyClassDefinition.Behavior.find_key(enemy_class.behavior),
		])
	return "; ".join(parts)


func _describe_rules() -> String:
	var parts: PackedStringArray = []
	for class_id: String in ROSTER:
		var enemy_class: EnemyClassDefinition = _catalog.enemy_class(class_id)
		if enemy_class == null:
			parts.append("%s missing" % [class_id])
			continue
		parts.append("%s %s \"%s\"" % [
			class_id, enemy_class.target_rule_id, enemy_class.target_rule_text,
		])
	return "; ".join(parts)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
