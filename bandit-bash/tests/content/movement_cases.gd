# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     movement_cases.gd
# Author:
# Created:  November 24, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## Movement by movement type for tests/content/run_all.gd, over the real [code]res://data/[/code]
## (rebalance-and-features.md, RF-054): every player unit type, every commander and every enemy
## class, elites and mini-bosses included, has the MOV its movement type sets, on its definition
## and on a unit's sheet, upgraded or not, at level 1 and a high level; an upgrade that changes the
## movement type lands on the new type's MOV (Lancer+); every Armored unit and the three units the
## user named are Heavy, at 2. Reports each case through the check callable it is given.
##
## The expected values are transcribed from RF-054, never read from the data.
##
## @tutorial(Unit roster): docs/design/unit-roster.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

# RF-054's table: Heavy and Armored 2, infantry (Default) 3, cavalry, fliers and Mobile 4.
const MOVEMENT_BY_TYPE: Dictionary[CombatGrid.MovementType, int] = {
	CombatGrid.MovementType.DEFAULT: 3,
	CombatGrid.MovementType.HEAVY: 2,
	CombatGrid.MovementType.MOBILE: 4,
	CombatGrid.MovementType.MOUNTED: 4,
	CombatGrid.MovementType.FLIER: 4,
}

# The Heavy units RF-054 names, by content id: the Lance Armor, the Ward and the Stonelet.
const NAMED_HEAVY: PackedStringArray = ["lance_armor", "ward", "stonelet"]
const HEAVY_MOVEMENT: int = 2

# The tag RF-054 sets at the Heavy value.
const ARMORED_TAG: String = "armored"

# unit-roster.md's 14 types and its 3 commanders, with the starting armies plan's 3 basics and
# the Serjeant; enemy-roster.md's 14 class files (the Goblin's three loadouts each one), their 4
# elites and mini-bosses, and the boss. Every one is checked, so a missing file fails here.
const UNIT_TYPE_COUNT: int = 21
const ENEMY_CLASS_COUNT: int = 19

# A level well past the first, so an enemy's level growths are counted: MOV never grows.
const HIGH_LEVEL: int = 10

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	var definitions: Array[UnitTypeDefinition] = _definitions()
	_test_counts(definitions)
	_test_definitions(definitions)
	_test_sheets(definitions)
	_test_heavy(definitions)


# Every unit type, commander and enemy class in the catalog.
func _definitions() -> Array[UnitTypeDefinition]:
	var found: Array[UnitTypeDefinition] = []
	for kind: EffectCatalog.Kind in [EffectCatalog.Kind.UNIT_TYPE, EffectCatalog.Kind.ENEMY_CLASS]:
		for resource: Resource in _catalog.all_of(kind):
			var definition: UnitTypeDefinition = resource as UnitTypeDefinition
			if definition != null:
				found.append(definition)
	return found


# The roster's unit types, the commanders and every enemy class are all there to check.
func _test_counts(definitions: Array[UnitTypeDefinition]) -> void:
	var units: int = 0
	var enemies: int = 0
	for definition: UnitTypeDefinition in definitions:
		if definition is EnemyClassDefinition:
			enemies += 1
		else:
			units += 1
	_check.call("movement: every unit type, the commanders and every enemy class are checked", (
			units == UNIT_TYPE_COUNT
			and enemies == ENEMY_CLASS_COUNT
			and _catalog.commander("drengr") != null
	), "%d unit types, %d enemy classes" % [units, enemies])


# Each definition's base MOV is its movement type's; an upgrade's MOV gain lands on the upgraded
# movement type's, and an upgrade that keeps the type gains no MOV.
func _test_definitions(definitions: Array[UnitTypeDefinition]) -> void:
	var wrong: PackedStringArray = []
	for definition: UnitTypeDefinition in definitions:
		var expected: int = MOVEMENT_BY_TYPE[definition.movement_type]
		var base: int = definition.base_stats.get(CombatValue.Stat.MOV, 0)
		if base != expected:
			wrong.append("%s %d, not %d" % [definition.id, base, expected])
		var upgraded_type: CombatGrid.MovementType = _upgraded_type(definition)
		var gain: int = definition.upgrade_stat_gains.get(CombatValue.Stat.MOV, 0)
		if base + gain != MOVEMENT_BY_TYPE[upgraded_type]:
			wrong.append("%s+ %d, not %d" % [
				definition.id, base + gain, MOVEMENT_BY_TYPE[upgraded_type],
			])
	_check.call("movement: every definition's MOV is its movement type's, upgraded or not", (
			wrong.is_empty()
	), ", ".join(wrong))


# A unit's sheet (the roster screen's and the loadout's bases) reads the same MOV: at level 1 and a
# high level, upgraded and not.
func _test_sheets(definitions: Array[UnitTypeDefinition]) -> void:
	var wrong: PackedStringArray = []
	for definition: UnitTypeDefinition in definitions:
		for is_upgraded: bool in [false, true]:
			if is_upgraded and definition.is_commander:
				continue
			var expected: int = MOVEMENT_BY_TYPE[
					_upgraded_type(definition) if is_upgraded else definition.movement_type
			]
			for level: int in [1, HIGH_LEVEL]:
				var unit: UnitInstance = UnitInstance.new("unit:1", definition.id)
				unit.level = level
				unit.is_upgraded = is_upgraded
				var movement: int = unit.stats(_catalog).get_int(CombatValue.Key.MOVEMENT)
				if movement != expected:
					wrong.append("%s%s level %d: %d, not %d" % [
						definition.id, "+" if is_upgraded else "", level, movement, expected,
					])
	_check.call("movement: every unit's sheet reads its movement type's MOV", (
			wrong.is_empty()
	), ", ".join(wrong))


# The units RF-054 names as Heavy, and every Armored unit, are Heavy at 2.
func _test_heavy(definitions: Array[UnitTypeDefinition]) -> void:
	var wrong: PackedStringArray = []
	for definition: UnitTypeDefinition in definitions:
		var is_named: bool = NAMED_HEAVY.has(definition.id)
		if not is_named and not definition.tags.has(ARMORED_TAG):
			continue
		var base: int = definition.base_stats.get(CombatValue.Stat.MOV, 0)
		if definition.movement_type != CombatGrid.MovementType.HEAVY or base != HEAVY_MOVEMENT:
			wrong.append("%s: type %d, MOV %d" % [definition.id, definition.movement_type, base])
	var named_found: int = 0
	for unit_id: String in NAMED_HEAVY:
		if _catalog.has(unit_id):
			named_found += 1
	_check.call("movement: the named Heavy units and every Armored unit are at 2", (
			wrong.is_empty() and named_found == NAMED_HEAVY.size()
	), "%s; %d of %d named found" % [", ".join(wrong), named_found, NAMED_HEAVY.size()])


# The movement type an upgraded unit of [param definition] has.
func _upgraded_type(definition: UnitTypeDefinition) -> CombatGrid.MovementType:
	if definition.upgrade_changes_movement():
		return definition.upgrade_movement_type as CombatGrid.MovementType
	return definition.movement_type
