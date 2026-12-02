# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The commanders' content cases for tests/content/run_all.gd, over the real
## [code]res://data/[/code] (commanders plan, CT19 Cases): each commander's stats, Stance, growths,
## weapons, movement, trait and Commander Heirloom; each army as [method StartingArmy.build] makes
## it, every unit on its type's starting weapon as its default, holding no item; a commander the
## faction doesn't list; [method RunStart.build] giving each seat its pick; Viper Clan Training and
## Blood Mead as defined; and the generated text of the four effects. Reports through the check
## callable.
##
## The expected values are transcribed from the commanders plan, never read from the data.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const MERCENARY: String = "mercenary"
const RUN_SEED: int = 0xC7_0019

# The plan's commander table. Columns: weapons, movement, Stance, HP, MGT, SPD, DEF, RES, MOV, CON,
# growths HP, MGT, SPD, DEF, RES, trait, Commander Heirloom, starting weapon.
const COMMANDERS: Dictionary[String, Array] = {
	"drengr": [
		"axe/sword", "DEFAULT", 3, 40, 5, 6, 3, 2, 3, 13, 85, 55, 40, 35, 15,
		"Vanguard", "iron_heart", "simple_sword",
	],
	"iron_viper": [
		"dagger", "DEFAULT", 2, 40, 5, 7, 4, 1, 3, 11, 110, 42, 34, 18, 20,
		"Critical Precision", "viper_clan_training", "simple_dagger",
	],
	"berserker": [
		"axe", "DEFAULT", 1, 60, 7, 4, 3, 5, 3, 15, 90, 50, 20, 25, 20,
		"Reckless Abandon", "blood_mead", "simple_axe",
	],
}

# The plan's starting armies, as "type [weapon, equipment, pouch]", the commander first; "(id)" is
# a Weapon slot showing its default.
const ARMIES: Dictionary[String, String] = {
	"drengr": (
			"drengr [(simple_sword), -, -]; hakkapel [(simple_lance), -, -]; "
			+ "archer [(simple_bow), -, -]; battle_medic [(shelter), -, -]"
	),
	"iron_viper": (
			"iron_viper [(simple_dagger), -, -]; brawler [(simple_gauntlets), -, -]; "
			+ "lancer [(simple_lance), -, -]; suncaster [(simple_holy), -, -]"
	),
	"berserker": (
			"berserker [(simple_axe), -, -]; fighter [(simple_axe), -, -]; "
			+ "ward [(simple_lance), -, -]; mage [(simple_anima), -, -]"
	),
}

# Reviewed effect text, one line per effect, in each list's order.
const TEXT: Dictionary[String, Array] = {
	"iron_viper": [
		"+20 Crit.",
		(
			"Whenever this unit lands a hit, while the opponent is Exposed, that hit ignores"
			+ " armor and Block."
		),
		"Whenever this unit lands a crit, +2 Attack for that hit.",
	],
	"berserker": ["While Exposed, +1 AtkX and can counter while Exposed."],
	"viper_clan_training": ["While at full Stance, +10 Avoid."],
	"blood_mead": ["At the end of each combat, heal your units for 9 HP."],
}

# The stat value keys in COMMANDERS' order, from HP.
const STAT_KEYS: Array[int] = [
	CombatValue.Key.HP,
	CombatValue.Key.MGT,
	CombatValue.Key.SPD,
	CombatValue.Key.DEF,
	CombatValue.Key.RES,
	CombatValue.Key.MOVEMENT,
	CombatValue.Key.CON,
]

# The growth stats in COMMANDERS' order.
const GROWTH_STATS: Array[int] = [
	CombatValue.Stat.HP,
	CombatValue.Stat.MGT,
	CombatValue.Stat.SPD,
	CombatValue.Stat.DEF,
	CombatValue.Stat.RES,
]

# Blood Mead's heal (P03 53).
const BLOOD_MEAD_HP: float = 9.0

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_commanders()
	_test_armies()
	_test_unlisted_commander()
	_test_run_start_picks()
	_test_viper_clan_training()
	_test_blood_mead()
	_test_text()


# Each commander's numbers, weapons, movement, trait, heirloom and starting weapon; never upgraded.
func _test_commanders() -> void:
	for commander_id: String in COMMANDERS:
		var commander: UnitTypeDefinition = _catalog.commander(commander_id)
		if commander == null:
			_ok("%s: a commander in the catalog" % [commander_id], false)
			continue
		var unit: UnitInstance = UnitInstance.new("unit:1", commander_id)
		var sheet: StatSheet = unit.stats(_catalog)
		var actual: Array = [
			"/".join(commander.weapon_types),
			CombatGrid.MovementType.find_key(commander.movement_type),
			sheet.get_int(CombatValue.Key.STANCE_MAX),
		]
		for key: int in STAT_KEYS:
			actual.append(sheet.get_int(key))
		for stat: int in GROWTH_STATS:
			actual.append(unit.growth(_catalog, stat))
		actual.append_array([
			commander.trait_name, commander.commander_heirloom_id, commander.starting_weapon_id,
		])
		_same("%s: the plan's numbers, weapons, trait and heirloom" % [commander_id], (
				str(actual)
		), str(COMMANDERS[commander_id]))
		_ok("%s: a commander, never upgraded, no tags, no Sidearm" % [commander_id], (
				commander.is_commander
				and commander.upgraded_effects.is_empty()
				and commander.upgrade_stat_gains.is_empty()
				and commander.tags.is_empty()
				and not commander.grants_sidearm()
		))


# Each commander's army: the commander first, its units in order, each on its type's starting
# weapon as its default with no items, and the Commander Heirloom; every unit loads cleanly.
func _test_armies() -> void:
	for commander_id: String in ARMIES:
		var ids: InstanceIdAllocator = InstanceIdAllocator.new()
		var army: StartingArmy = StartingArmy.build(_catalog, MERCENARY, commander_id, ids)
		_ok("%s's army: no problems" % [commander_id], army.problems.is_empty(), (
				str(army.problems)
		))
		_same("%s's army: on defaults, no items" % [commander_id], _describe(army), (
				ARMIES[commander_id]
		))
		_ok("%s's army: the commander's id and heirloom" % [commander_id], (
				not army.units.is_empty()
				and army.commander_id == army.units[0].instance_id
				and army.heirloom_ids == PackedStringArray([COMMANDERS[commander_id][16]])
				and army.items.is_empty()
		), "%s %s" % [army.commander_id, army.heirloom_ids])
		var problems: PackedStringArray = []
		for unit: UnitInstance in army.units:
			var loaded: Loadout.LoadedUnit = Loadout.load_unit(
					_catalog, unit, army.items, CombatFact.CombatSide.PLAYER, 0, ids
			)
			problems.append_array(loaded.problems)
		_ok("%s's army: every unit loads" % [commander_id], problems.is_empty(), str(problems))


# A commander the faction doesn't list builds nothing and says so; the empty pick is the Drengr.
func _test_unlisted_commander() -> void:
	var army: StartingArmy = StartingArmy.build(
			_catalog, MERCENARY, "sellsword", InstanceIdAllocator.new()
	)
	_ok("starting army: a commander the faction doesn't list builds nothing", (
			army.units.is_empty() and army.problems.size() == 1
	), str(army.problems))
	var fallback: StartingArmy = StartingArmy.build(
			_catalog, MERCENARY, "", InstanceIdAllocator.new()
	)
	_same("starting army: no pick is the faction's first commander", _describe(fallback), (
			ARMIES["drengr"]
	))


# Two seats, one picking the Berserker and one with no pick: each seat's roster and heirloom.
func _test_run_start_picks() -> void:
	var rules: CampaignMapRules = load(RULES_PATH) as CampaignMapRules
	if rules == null:
		_ok("run start: the map rules load", false)
		return
	var factions: Dictionary[int, String] = {0: MERCENARY, 1: MERCENARY}
	var commanders: Dictionary[int, String] = {0: "berserker"}
	var start: RunStart = RunStart.build(
			rules, RngStream.new(RUN_SEED), _catalog, factions, InstanceIdAllocator.new(), {},
			commanders
	)
	if start.run == null:
		_ok("run start: builds", false, str(start.problems))
		return
	var seats: PackedStringArray = []
	for seat: int in [0, 1]:
		var seat_run: SeatRun = start.run.seat_run(seat)
		var types: PackedStringArray = []
		for unit: UnitInstance in seat_run.army:
			types.append(unit.unit_type_id)
		seats.append("%s %s %s" % [
			", ".join(types),
			seat_run.unit(seat_run.commander_id).unit_type_id,
			", ".join(seat_run.heirloom_ids()),
		])
	_same("run start: each seat's commander, its army and its heirloom", " | ".join(seats), (
			"berserker, fighter, ward, mage berserker blood_mead"
			+ " | drengr, hakkapel, archer, battle_medic drengr iron_heart"
	))
	_ok("run start: no problems", start.problems.is_empty(), str(start.problems))


# A Commander Heirloom whose one Always effect, scoped Your Unit, gives +10 Avoid at full Stance.
func _test_viper_clan_training() -> void:
	var heirloom: HeirloomDefinition = _catalog.heirloom("viper_clan_training")
	var effect: EffectDefinition = _only_effect(heirloom)
	var condition: WhileStateCondition = (
			null if effect == null or effect.conditions.size() != 1
			else effect.conditions[0] as WhileStateCondition
	)
	var change: ModifyValue = (
			null if effect == null or effect.operations.size() != 1
			else effect.operations[0] as ModifyValue
	)
	_ok("viper clan training: Commander tier, Always, Your Unit", (
			heirloom != null
			and heirloom.tier == ContentIds.HEIRLOOM_COMMANDER
			and effect != null
			and effect.trigger == EffectTerms.Trigger.ALWAYS
			and effect.scope == EffectTerms.Scope.YOUR_UNIT
	))
	_ok("viper clan training: while this unit is at full Stance, +10 Avoid on itself", (
			condition != null
			and condition.state == WhileStateCondition.State.FULL_STANCE
			and condition.subject == WhileStateCondition.Subject.THIS_UNIT
			and change != null
			and change.key == CombatValue.Key.AVOID
			and change.mode == Modifier.Mode.ADD
			and is_equal_approx(change.value, 10.0)
			and change.holder == ModifyValue.Holder.UNIT
	))


# A Commander Heirloom whose one effect, at Combat ended and scoped Your Unit, heals your units 9.
func _test_blood_mead() -> void:
	var heirloom: HeirloomDefinition = _catalog.heirloom("blood_mead")
	var effect: EffectDefinition = _only_effect(heirloom)
	var heal: GainResource = (
			null if effect == null or effect.operations.size() != 1
			else effect.operations[0] as GainResource
	)
	var target: AllOfScope = null if heal == null else heal.target as AllOfScope
	var amount: Constant = null if heal == null else heal.amount as Constant
	_ok("blood mead: Commander tier, Combat ended, Your Unit, no conditions", (
			heirloom != null
			and heirloom.tier == ContentIds.HEIRLOOM_COMMANDER
			and effect != null
			and effect.trigger == EffectTerms.Trigger.COMBAT_ENDED
			and effect.scope == EffectTerms.Scope.YOUR_UNIT
			and effect.conditions.is_empty()
			and effect.charges == 0
	))
	_ok("blood mead: GainResource HP 9 on your units", (
			heal != null
			and heal.pool == GainResource.Pool.HP
			and target != null
			and target.scope == EffectTerms.Scope.YOUR_UNIT
			and target.where == null
			and amount != null
			and is_equal_approx(amount.value, BLOOD_MEAD_HP)
	))


# The generated text of the two traits and the two heirlooms, keyword-tagged and well formed.
func _test_text() -> void:
	for key: String in TEXT:
		var carrier: EffectCarrierDefinition = _catalog.definition(key) as EffectCarrierDefinition
		if carrier == null:
			_ok("text %s: in the catalog" % [key], false)
			continue
		var texts: PackedStringArray = carrier.describe()
		_same("text %s" % [key], " | ".join(texts), " | ".join(PackedStringArray(TEXT[key])))
		var problems: PackedStringArray = []
		for effect: EffectDefinition in carrier.effects:
			problems.append_array(EffectTerms.markup_problems(effect.describe_marked()))
		_ok("text %s: its keyword tags are well formed" % [key], problems.is_empty(), (
				str(problems)
		))
	var clan: EffectDefinition = _only_effect(_catalog.heirloom("viper_clan_training"))
	_same("text viper_clan_training: Stance and Avoid are keywords", (
			"" if clan == null else clan.describe_marked()
	), "While at full [kw=stance]Stance[/kw], +10 [kw=avoid]Avoid[/kw].")


func _only_effect(carrier: EffectCarrierDefinition) -> EffectDefinition:
	if carrier == null or carrier.effects.size() != 1:
		return null
	return carrier.effects[0]


# Each unit as "type [weapon, equipment, pouch]" by item definition, "-" for an empty slot.
func _describe(army: StartingArmy) -> String:
	var parts: PackedStringArray = []
	for unit: UnitInstance in army.units:
		var slots: PackedStringArray = []
		for item_id: String in [unit.weapon_id, unit.equipment_id, unit.pouch_id]:
			var item: ItemInstance = army.items.get(item_id, null)
			slots.append("-" if item == null else item.definition_id)
		var default: WeaponDefinition = unit.default_weapon(_catalog)
		if unit.weapon_id.is_empty() and default != null:
			slots[0] = "(%s)" % [default.id]
		parts.append("%s [%s]" % [unit.unit_type_id, ", ".join(slots)])
	return "; ".join(parts)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
