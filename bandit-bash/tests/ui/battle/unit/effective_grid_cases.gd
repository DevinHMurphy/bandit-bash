# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     effective_grid_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The unit panel's effective grid (HudScreen2, P24 196), for the ui/board suite: on the
## Mercenary's starting army, unswapped, on the M1 map, the Serjeant's and the Militia's DMG, HIT,
## CRIT, AS, DEF, RES and MOV match the exchange's formulas read from their stat sheets (DMG the
## weapon's damage plus MGT, CRIT 25 plus the sheet's, AS SPD less the weight past CON) and the
## numbers their data gives, and the panel draws them in that order; on the M1 army the Battle
## Medic, holding a staff, dashes DMG, HIT and CRIT and keeps the rest. No autoload is named.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const PackCatalog = preload("res://tests/enemies/pack_catalog.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")
const SEED: int = 0x0C0FFEE

# Each unit's grid from its data: the Serjeant (MGT 5, SPD 6, DEF 5, RES 4, CON 13, MOV 3) with
# the Simple Lance (damage 7, hit 80, crit 0, weight 12); the Militia (MGT 5, SPD 5, DEF 4, RES 0,
# CON 10, MOV 3) with the Simple Sword (damage 5, hit 80, crit 0, weight 8). Neither is slowed.
const EXPECTED: Dictionary[String, Array] = {
	"serjeant": [12, 80, 25, 6, 5, 4, 3],
	"militia": [10, 80, 25, 5, 4, 0, 3],
}

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the panel is added, so its nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	if map == null:
		_check.call("effective grid: the M1 map definition loads", false, M1_DEFINITION)
		return
	_test_starting_army(map)
	_test_staff(map)


# The Serjeant and the Militia, against the formulas and their data, and on the panel.
func _test_starting_army(map: CombatMapDefinition) -> void:
	var run: CampaignSession = _new_run()
	var battle: CombatEncounter = _begin(map, run)
	if battle == null:
		_check.call("effective grid: the starting army's battle begins", false, "")
		run.close()
		return
	var session: CombatSession = battle.get_session(0)
	var panel: UnitPanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	for type_id: String in EXPECTED:
		var unit_id: String = _unit_of(session, type_id)
		if unit_id.is_empty():
			_check.call("effective grid: the army holds a %s" % [type_id], false, "")
			continue
		var values: PackedInt32Array = HudViewModel.effective_values(session, unit_id)
		var formula: PackedInt32Array = _formula(session, unit_id)
		var data: Array = EXPECTED[type_id]
		var expected: PackedInt32Array = PackedInt32Array(data)
		panel.show_unit(HudViewModel.unit_view(session, unit_id))
		var grid: String = panel.get_texts()[4]
		_check.call("effective grid: the %s's values match the formulas and its data" % [type_id], (
				values == formula and values == expected
		), "shown %s, formulas %s, data %s" % [values, formula, expected])
		_check.call("effective grid: the panel draws the %s's grid in order" % [type_id], (
				grid == _grid_text(expected)
		), "'%s'" % [grid])
	panel.free()
	run.close()


# A staff can't strike: the Battle Medic dashes DMG, HIT and CRIT and shows AS, DEF, RES, MOV.
func _test_staff(map: CombatMapDefinition) -> void:
	var run: CampaignSession = _new_run()
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run)
	if battle == null:
		_check.call("effective grid: the M1 battle begins", false, "")
		run.close()
		return
	var session: CombatSession = battle.get_session(0)
	var unit_id: String = _unit_of(session, "battle_medic")
	var panel: UnitPanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var view: HudViewModel.UnitView = HudViewModel.unit_view(session, unit_id)
	panel.show_unit(view)
	var grid: String = panel.get_texts()[4]
	var values: PackedInt32Array = HudViewModel.effective_values(session, unit_id)
	var expected: String = "DMG —  HIT —  CRIT —  AS %d  DEF %d  RES %d  MOV %d" % [
		values[3], values[4], values[5], values[6],
	]
	_check.call("effective grid: a staff dashes DMG, HIT and CRIT and keeps the rest", (
			view != null and not view.can_strike and grid == expected
	), "'%s'" % [grid])
	panel.free()
	run.close()


# The grid by the exchange's own formulas, read from unit_id's sheet.
func _formula(session: CombatSession, unit_id: String) -> PackedInt32Array:
	var sheet: StatSheet = session.stats(unit_id)
	var weight: int = maxi(
			sheet.get_int(CombatValue.Key.NET_WEIGHT) - sheet.get_int(CombatValue.Key.CON), 0
	)
	return PackedInt32Array([
		sheet.get_int(DamageStage.Key.ATTACK) + sheet.get_int(CombatValue.Key.MGT),
		sheet.get_int(CombatValue.Key.HIT),
		ExchangeResolver.CRIT_BASE + sheet.get_int(CombatValue.Key.CRIT_CHANCE),
		sheet.get_int(CombatValue.Key.SPD) - weight,
		sheet.get_int(CombatValue.Key.DEF),
		sheet.get_int(CombatValue.Key.RES),
		sheet.get_int(CombatValue.Key.MOVEMENT),
	])


func _grid_text(values: PackedInt32Array) -> String:
	var cells: PackedStringArray = []
	for i: int in values.size():
		cells.append("%s %d" % [HudViewModel.EFFECTIVE_NAMES[i], values[i]])
	return "  ".join(cells)


# The first player unit of type_id; empty with none.
func _unit_of(session: CombatSession, type_id: String) -> String:
	for unit_id: String in session.state.units_of(PLAYER):
		if session.state.unit_type_of(unit_id) == type_id:
			return unit_id
	return ""


# The M1 battle on the Mercenary's starting army as it is (the Serjeant, a Fighter, a Militia and
# a Chopper), the M1 pack its only pack; null when it can't begin.
func _begin(map: CombatMapDefinition, run: CampaignSession) -> CombatEncounter:
	var mercenary: StartingArmy = StartingArmy.build(_catalog, "mercenary", "", run.ids)
	var army: CampaignSession.Army = CampaignSession.Army.new()
	army.unit_instances = mercenary.units
	army.item_instances = mercenary.items
	army.heirloom_ids = mercenary.heirloom_ids.duplicate()
	var request: CampaignSession.BattleRequest = CampaignSession.BattleRequest.new()
	request.floor_number = BattleViewCases.FLOOR
	request.node = BattleViewCases.NODE
	request.pool = [map]
	request.catalog = PackCatalog.with_only(_catalog, "m1_pack")
	request.armies[0] = army
	return run.begin_battle(request)


func _new_run() -> CampaignSession:
	return CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
