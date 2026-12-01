# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     stance_row_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The unit detail's max Stance row for the ui/board suite (RF-064): an Archer's row right after
## HP, its type's Stance with no sources; an upgraded Archer's naming "Archer+"; a Fighter with an
## Iron Greatshield and its army's Ancestral Mail naming both; every source line the session's
## [method StatSheet.explain]; an enemy (the Hound) showing its Stance; a powder keg showing none;
## and the [UnitDetailPanel] drawing the upgraded Archer's row as its view has it.[br]
## Each unit is loaded from the real catalog into its own small battle (upgrade_stance_cases.gd's
## form); the keg is tests/map/object_cases.gd's ObjectWorld. No autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

# A preloaded script used as a type (gdscript.md, Naming): the world has no class name.
const ObjectCases = preload("res://tests/map/object_cases.gd")

const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# unit-roster.md and enemy-roster.md: each type's Stance, and the upgrade's gain.
const ARCHER_STANCE: int = 1
const FIGHTER_STANCE: int = 3
const HOUND_STANCE: int = 1
const UPGRADE_GAIN: int = 1

# An equipment and an heirloom that each give +1 max Stance.
const SHIELD: String = "iron_greatshield"
const SHIELD_NAME: String = "Iron Greatshield"
const MAIL: String = "ancestral_mail"
const MAIL_NAME: String = "Ancestral Mail"

# The keg's board: the keg at (0, 0), a player unit at (2, 0).
const KEG_ROWS: Array[String] = ["plain plain plain"]

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the panel is added, so its nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_base()
	_test_upgraded()
	_test_gear_and_heirloom()
	_test_enemy()
	_test_object()


# A plain Archer: the row right after HP, its type's Stance, no sources (nothing changes it).
func _test_base() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "archer", PLAYER, false)
	var row: UnitDetailViewModel.ValueRow = _stance_row(session, id)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	var second: String = ""
	if view != null and view.stat_rows.size() > 1:
		second = view.stat_rows[1].label
	_check.call("stance row: an Archer's sits after HP, Stance 1 with no sources", (
			row != null and second == UnitDetailViewModel.STANCE_LABEL
			and row.value == ARCHER_STANCE and row.sources.is_empty()
			and row.value == view.stance_max and row.growth == -1
	), _describe(row) + "; second row " + second)


# An upgraded Archer: 2, its sources the session's breakdown with the upgrade named.
func _test_upgraded() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "archer", PLAYER, true)
	var row: UnitDetailViewModel.ValueRow = _stance_row(session, id)
	_check.call("stance row: an upgraded Archer's is 2, naming Archer+ +1", (
			row != null and row.value == ARCHER_STANCE + UPGRADE_GAIN
			and " ".join(row.sources).contains("+%d Archer+" % [UPGRADE_GAIN])
	), _describe(row))
	_check.call("stance row: an upgraded Archer's sources are the session's breakdown", (
			_sources_problem(session, id, row).is_empty()
	), _sources_problem(session, id, row))
	_test_panel(session, id)


# A Fighter holding an Iron Greatshield, its army carrying Ancestral Mail: 5, naming both.
func _test_gear_and_heirloom() -> void:
	var session: CombatSession = _battle()
	for instance: EffectInstance in Loadout.heirloom_effects(_catalog, MAIL, 0, session.ids):
		session.engine.register(instance)
	var shield_id: String = session.ids.next_item_id(SHIELD)
	var items: Dictionary[String, ItemInstance] = {shield_id: ItemInstance.new(shield_id, SHIELD)}
	var id: String = _place(session, "fighter", PLAYER, false, shield_id, items)
	var row: UnitDetailViewModel.ValueRow = _stance_row(session, id)
	var shown: String = "" if row == null else " ".join(row.sources)
	_check.call("stance row: a Fighter with an Iron Greatshield and Ancestral Mail names both", (
			row != null and row.value == FIGHTER_STANCE + 2
			and shown.contains(SHIELD_NAME) and shown.contains(MAIL_NAME)
			and _sources_problem(session, id, row).is_empty()
	), "%s; %s" % [_describe(row), _sources_problem(session, id, row)])


# The Hound shows its Stance, as a player unit does.
func _test_enemy() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "hound", ENEMY, false)
	var row: UnitDetailViewModel.ValueRow = _stance_row(session, id)
	_check.call("stance row: an enemy (the Hound) shows its Stance", (
			row != null and row.value == HOUND_STANCE
	), _describe(row))


# A powder keg (max Stance 0, nothing changing it) shows no Stance row; its HP row stays.
func _test_object() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(KEG_ROWS, [
		[Vector2i(0, 0), MapLayout.ObjectKind.POWDER_KEG, -1, -1, 1],
	])
	world.add_unit("p1", PLAYER, Vector2i(2, 0))
	world.open()
	var keg: String = "object:0"
	var view: UnitDetailViewModel = UnitDetailViewModel.build(world.session, keg)
	var labels: PackedStringArray = []
	if view != null:
		for row: UnitDetailViewModel.ValueRow in view.stat_rows:
			labels.append(row.label)
	_check.call("stance row: a powder keg shows none", (
			view != null and view.stance_max == 0 and labels.has("HP")
			and not labels.has(UnitDetailViewModel.STANCE_LABEL)
	), str(labels))


# The panel draws the row as the view has it: name, value, sources, no growth.
func _test_panel(session: CombatSession, unit_id: String) -> void:
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, unit_id)
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var panel: UnitDetailPanel = DETAIL_SCENE.instantiate()
	layer.add_child(panel)
	panel.show_detail(view)
	var cells: PackedStringArray = []
	for drawn: DetailStatRow in panel.get_value_rows():
		if drawn.get_row() != null and drawn.get_row().key == CombatValue.Key.STANCE_MAX:
			cells = drawn.get_texts()
	var row: UnitDetailViewModel.ValueRow = _stance_row(session, unit_id)
	_check.call("stance row: the panel draws it with its sources", (
			row != null and cells.size() == 4
			and cells[0] == UnitDetailViewModel.STANCE_LABEL
			and cells[1] == "%d" % [row.value]
			and cells[2] == " ".join(row.sources)
			and cells[3].is_empty()
	), str(cells))
	_root.remove_child(layer)
	layer.free()


# unit_id's Stance row in its detail; null when it has none.
func _stance_row(session: CombatSession, unit_id: String) -> UnitDetailViewModel.ValueRow:
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, unit_id)
	if view == null:
		return null
	for row: UnitDetailViewModel.ValueRow in view.stat_rows:
		if row.key == CombatValue.Key.STANCE_MAX:
			return row
	return null


# Empty when row's sources are the applied lines of the session's max Stance breakdown and its
# value the breakdown's; else what differs.
func _sources_problem(
		session: CombatSession, unit_id: String, row: UnitDetailViewModel.ValueRow
) -> String:
	if row == null:
		return "no row"
	var answer: ValueBreakdown = session.stats(unit_id).explain(CombatValue.Key.STANCE_MAX)
	var applied: PackedStringArray = []
	for line: ValueBreakdown.Line in answer.lines:
		if line.applied:
			applied.append(line.text)
	if row.value != answer.get_int() or row.sources != applied:
		return "row %s, explain %s" % [_describe(row), answer.to_text()]
	return ""


func _describe(row: UnitDetailViewModel.ValueRow) -> String:
	if row == null:
		return "no Stance row"
	return "%s %d [%s]" % [row.label, row.value, " | ".join(row.sources)]


func _battle() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "stance_row"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	layout.set_terrain(Vector2i.ZERO, plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForecastRolls.new(),
			InstanceIdAllocator.new()
	)


# Loads a new level-1 unit of type_id (upgraded when is_upgraded, with equipment_id from items in
# its Equipment slot) and places it at (0, 0); its id, or empty with a failed case.
func _place(
		session: CombatSession,
		type_id: String,
		side: CombatFact.CombatSide,
		is_upgraded: bool,
		equipment_id: String = "",
		items: Dictionary[String, ItemInstance] = {},
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = ids.next_enemy_id(type_id) if side == ENEMY else ids.next_unit_id(type_id)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	unit.is_upgraded = is_upgraded
	unit.equipment_id = equipment_id
	var seat: int = -1 if side == ENEMY else 0
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_check.call("stance row: %s loads" % [type_id], false, str(loaded.problems))
		return ""
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = Vector2i.ZERO
	if not session.add_unit(loaded.state, loaded.bases):
		_check.call("stance row: %s placed" % [type_id], false, "")
		return ""
	return unit_id
