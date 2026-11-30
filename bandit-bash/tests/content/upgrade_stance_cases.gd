# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     upgrade_stance_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The upgrade's Stance cases for tests/content/run_all.gd, over the real [code]res://data/[/code]
## (unit-roster.md, Upgrades): every roster type's max Stance in battle with and without the
## upgrade, Lance Armor+ at 5 with Bulwark+ on top, a type whose
## [member UnitTypeDefinition.upgrade_stance_gain] is 0 gaining none, the commander and an enemy
## unchanged, the "Name+" source listing the Stance, and an upgraded unit saved and restored keeping
## it. Reports each case through the check callable it is given.
##
## The expected values are transcribed from unit-roster.md, never read from the data.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# unit-roster.md's MVP traits and Stance table: every unit type.
const STANCE: Dictionary[String, int] = {
	"sellsword": 2,
	"fighter": 3,
	"lancer": 2,
	"archer": 1,
	"brawler": 2,
	"thief": 1,
	"battle_medic": 1,
	"hakkapel": 2,
	"freewing": 1,
	"lance_armor": 3,
	"ward": 3,
	"mage": 2,
	"shaman": 2,
	"suncaster": 1,
}

# unit-roster.md, Upgrades: Stance an upgrade adds, the same for every unit type.
const UPGRADE_GAIN: int = 1

# Lance Armor+: Stance 3, the upgrade's 1 and Bulwark+'s 1.
const LANCE_ARMOR_PLUS: int = 5

# The Drengr (unit-roster.md, Commander) and the Hound (enemy-roster.md).
const COMMANDER: String = "drengr"
const COMMANDER_STANCE: int = 3
const ENEMY_TYPE: String = "hound"
const ENEMY_STANCE: int = 1

# The type copied for the zero-gain case, and the id and path the copy is indexed under.
const ZERO_BASE: String = "archer"
const ZERO_ID: String = "upgrade_stance_zero"
const ZERO_PATH: String = "res://tests/content/upgrade_stance_zero.tres"

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_every_type_gains_one()
	_test_in_battle()
	_test_lance_armor_plus()
	_test_zero_gain()
	_test_commander_and_enemy()
	_test_source_lists_stance()
	_test_restored()


# The field is 1 on every roster type, so the Train card's "+1 Stance" holds.
func _test_every_type_gains_one() -> void:
	var wrong: PackedStringArray = []
	for type_id: String in STANCE:
		var unit_type: UnitTypeDefinition = _catalog.unit_type(type_id)
		if unit_type == null:
			wrong.append("%s missing" % [type_id])
		elif unit_type.upgrade_stance_gain != UPGRADE_GAIN:
			wrong.append("%s %d" % [type_id, unit_type.upgrade_stance_gain])
	_ok("upgrade stance: every roster type gains 1", wrong.is_empty(), str(wrong))


# Each type placed in a battle, plain and upgraded: its max Stance and its Stance at placement.
func _test_in_battle() -> void:
	var plain: PackedStringArray = []
	var plain_expected: PackedStringArray = []
	var upgraded: PackedStringArray = []
	var upgraded_expected: PackedStringArray = []
	for type_id: String in STANCE:
		if type_id == "lance_armor":
			continue
		plain.append("%s %s" % [type_id, _battle_stance(type_id, PLAYER, false)])
		plain_expected.append("%s %d/%d" % [type_id, STANCE[type_id], STANCE[type_id]])
		var gained: int = STANCE[type_id] + UPGRADE_GAIN
		upgraded.append("%s+ %s" % [type_id, _battle_stance(type_id, PLAYER, true)])
		upgraded_expected.append("%s+ %d/%d" % [type_id, gained, gained])
	_same("upgrade stance: an upgraded unit's max Stance in battle is its type's + 1", (
			"; ".join(upgraded)
	), "; ".join(upgraded_expected))
	_same("upgrade stance: a unit not upgraded keeps its type's Stance", "; ".join(plain), (
			"; ".join(plain_expected)
	))


# Bulwark+ stacks on the upgrade's Stance, each named in the breakdown.
func _test_lance_armor_plus() -> void:
	_same("upgrade stance: Lance Armor keeps 3", _battle_stance("lance_armor", PLAYER, false), (
			"3/3"
	))
	_same("upgrade stance: Lance Armor+ reaches 5", _battle_stance("lance_armor", PLAYER, true), (
			"%d/%d" % [LANCE_ARMOR_PLUS, LANCE_ARMOR_PLUS]
	))
	var session: CombatSession = _battle()
	var id: String = _place(session, _catalog, "lance_armor", PLAYER, true)
	if id.is_empty():
		return
	var text: String = session.engine.stats(id).explain(CombatValue.Key.STANCE_MAX).to_text()
	_ok("upgrade stance: Lance Armor+'s breakdown names the upgrade and Bulwark+", (
			text.contains("Lance Armor+") and text.contains("Bulwark+")
	), text)


# A copy of a real type with the field at 0: its upgrade still adds its stat gains, but no Stance.
func _test_zero_gain() -> void:
	var base: UnitTypeDefinition = _catalog.unit_type(ZERO_BASE)
	if base == null:
		_ok("upgrade stance zero: the base type is in the catalog", false)
		return
	var zero: UnitTypeDefinition = base.duplicate() as UnitTypeDefinition
	if zero == null:
		_ok("upgrade stance zero: the copy is a unit type", false)
		return
	zero.id = ZERO_ID
	zero.upgrade_stance_gain = 0
	var index: EffectCatalog.Index = EffectCatalog.Index.new()
	index.add(ZERO_PATH, zero)
	index.finish()
	var unit: UnitInstance = UnitInstance.new("unit:1", ZERO_ID)
	unit.is_upgraded = true
	var sheet: StatSheet = unit.stats(index)
	_ok("upgrade stance zero: out of battle, its type's Stance and the stat gains", (
			sheet.get_int(CombatValue.Key.STANCE_MAX) == STANCE[ZERO_BASE]
			and sheet.get_int(CombatValue.Key.MGT) > base.base_stats[CombatValue.Stat.MGT]
	), sheet.explain(CombatValue.Key.STANCE_MAX).to_text())
	var session: CombatSession = _battle()
	var id: String = _place(session, index, ZERO_ID, PLAYER, true)
	if id.is_empty():
		return
	_same("upgrade stance zero: in battle, its type's Stance", _stance_of(session, id), (
			"%d/%d" % [STANCE[ZERO_BASE], STANCE[ZERO_BASE]]
	))


# A commander marked upgraded (the loadout reports it) and an enemy keep their own Stance.
func _test_commander_and_enemy() -> void:
	var commander: UnitInstance = UnitInstance.new("unit:1", COMMANDER)
	commander.is_upgraded = true
	var labels: PackedStringArray = []
	for source: UnitInstance.StatSource in commander.stat_sources(_catalog):
		labels.append(source.label)
	_ok("upgrade stance: a commander marked upgraded keeps its Stance and has no Name+ source", (
			commander.stats(_catalog).get_int(CombatValue.Key.STANCE_MAX) == COMMANDER_STANCE
			and labels.is_empty()
	), str(labels))
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var unit: UnitInstance = UnitInstance.new(ids.next_unit_id(COMMANDER), COMMANDER)
	unit.is_upgraded = true
	var session: CombatSession = _battle()
	var placed: bool = _place_loaded(
			session, Loadout.load_unit(_catalog, unit, {}, PLAYER, 0, ids)
	)
	_same("upgrade stance: a commander marked upgraded keeps 3 in battle", (
			_stance_of(session, unit.instance_id) if placed else "not placed"
	), "%d/%d" % [COMMANDER_STANCE, COMMANDER_STANCE])
	_same("upgrade stance: an enemy keeps its class's Stance", (
			_battle_stance(ENEMY_TYPE, ENEMY, false)
	), "%d/%d" % [ENEMY_STANCE, ENEMY_STANCE])


# The upgrade's one source holds the Stance, so a breakdown names it.
func _test_source_lists_stance() -> void:
	var unit: UnitInstance = UnitInstance.new("unit:1", "archer")
	unit.is_upgraded = true
	var stance: PackedStringArray = []
	for source: UnitInstance.StatSource in unit.stat_sources(_catalog):
		for operation: EffectOperation in source.operations:
			var change: ModifyValue = operation as ModifyValue
			if change != null and change.key == CombatValue.Key.STANCE_MAX:
				stance.append("%s %+d" % [source.label, roundi(change.value)])
	_same("upgrade stance: the Archer+ source lists +1 Stance", ", ".join(stance), "Archer+ +1")
	var text: String = unit.stats(_catalog).explain(CombatValue.Key.STANCE_MAX).to_text()
	_ok("upgrade stance: the max Stance breakdown names Archer+", text.contains("Archer+"), text)


# A saved upgraded unit (capture, JSON, restore) has the +1 out of battle and in it.
func _test_restored() -> void:
	var unit: UnitInstance = UnitInstance.new("unit:1", "fighter")
	unit.is_upgraded = true
	var text: String = JSON.stringify(unit.capture())
	var back: UnitInstance = UnitInstance.restore(JSON.parse_string(text) as Dictionary)
	if back == null:
		_ok("upgrade stance: the saved unit restores", false, text)
		return
	var gained: int = STANCE["fighter"] + UPGRADE_GAIN
	_ok("upgrade stance: a restored Fighter+ has Stance 4 out of battle", (
			back.is_upgraded and back.stats(_catalog).get_int(CombatValue.Key.STANCE_MAX) == gained
	), text)
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var session: CombatSession = _battle()
	var placed: bool = _place_loaded(
			session, Loadout.load_unit(_catalog, back, {}, PLAYER, 0, ids)
	)
	_same("upgrade stance: a restored Fighter+ has Stance 4 in battle", (
			_stance_of(session, back.instance_id) if placed else "not placed"
	), "%d/%d" % [gained, gained])


# A new unit of type_id placed in its own battle, as "<max Stance>/<Stance at placement>".
func _battle_stance(type_id: String, side: CombatFact.CombatSide, is_upgraded: bool) -> String:
	var session: CombatSession = _battle()
	var id: String = _place(session, _catalog, type_id, side, is_upgraded)
	if id.is_empty():
		return "not placed"
	return _stance_of(session, id)


func _stance_of(session: CombatSession, unit_id: String) -> String:
	return "%d/%d" % [
		session.engine.stats(unit_id).get_int(CombatValue.Key.STANCE_MAX),
		session.state.unit(unit_id).stance,
	]


func _battle() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "upgrade_stance"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	layout.set_terrain(Vector2i.ZERO, plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForecastRolls.new(),
			InstanceIdAllocator.new()
	)


# Loads a new unit of type_id from catalog at level 1, unarmed, upgraded when is_upgraded, and
# places it at (0, 0); its id, or empty (with a failed case) when it didn't load cleanly.
func _place(
		session: CombatSession,
		catalog: EffectCatalog.Index,
		type_id: String,
		side: CombatFact.CombatSide,
		is_upgraded: bool
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = ids.next_enemy_id(type_id) if side == ENEMY else ids.next_unit_id(type_id)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	unit.is_upgraded = is_upgraded
	var seat: int = -1 if side == ENEMY else 0
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(catalog, unit, {}, side, seat, session.ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_ok("%s: loads for the battle" % [type_id], false, str(loaded.problems))
		return ""
	if not _place_loaded(session, loaded):
		_ok("%s: placed" % [type_id], false)
		return ""
	return unit_id


# Registers loaded's effects on session's engine and places it at (0, 0); whether it was placed.
# A load with problems still places (a commander marked upgraded reports one).
func _place_loaded(session: CombatSession, loaded: Loadout.LoadedUnit) -> bool:
	if not loaded.is_loaded():
		return false
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = Vector2i.ZERO
	return session.add_unit(loaded.state, loaded.bases)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
