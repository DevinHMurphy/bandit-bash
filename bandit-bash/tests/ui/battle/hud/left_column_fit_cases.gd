# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     left_column_fit_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The battle HUD's left column inside the window at its tallest, for the ui/display suite: a Key
## combat on the Gatehouse (Seize) and the Hall (the boss), each with a reinforcement point and
## its key pack, at 1280×720, 1920×1080 and 1280×800. Every player unit gets Haunted's Block ban
## and every unit panel row (acted, a stowed weapon, a pouch item: the army's longest weapon name
## for both), and every unit is shown under the cursor; then each player unit, not acted, is
## selected with the cursor on an empty tile, which shows the tile info as well. Each time the
## column's top is at or below the window's, its bottom inside it and within its room (clear of
## the hint bar), it stays left of the map area, the turn counter and objective show, and the tile
## info hides only where the column can't hold it. Just bound, the column's first sort, which runs
## before its panels lay their lines out, keeps the tile info where the column holds it. The check
## is checked at 1280×720: the tallest column overflows with its tile info forced back, and runs
## over the map area unwrapped.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")
const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")

# The Key maps with a reinforcement point, where the column ran off the top (the Gatehouse at
# 1920×1080 too).
const MAPS: PackedStringArray = ["res://maps/key/gatehouse.tres", "res://maps/key/hall.tres"]

# The UI style guide's window sizes: the base, 1080p and the Steam Deck.
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800)]

# The size the check of the check runs at, where the column is shortest.
const BASE_SIZE: Vector2i = Vector2i(1280, 720)

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x0BF27

# The floor and node the battle stands on: the floor map_set_battle_cases.gd plays the key maps on,
# whose key pack has its mini-boss on the leader slot.
const KEY_FLOOR: int = 12
const NODE: int = 1

const FACTION: String = "mercenary"
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER

# The curse whose one effect gives a unit a timed Block ban, which the unit panel's Block and
# Stance line names: its widest line.
const HAUNTED: String = "haunted"

# Sort-and-measure rounds that lay the column out as frames would: a wrapped label is measured at
# the width the round before gave it, and the column's panels nest two containers deep.
const LAYOUT_ROUNDS: int = 3

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the harness is added and whose window is resized.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	var window: Window = _root.get_window()
	var old_size: Vector2i = window.size
	for path: String in MAPS:
		var map: CombatMapDefinition = load(path) as CombatMapDefinition
		if map == null:
			_check.call("left column fit: the map loads", false, path)
			continue
		_test_map(map)
	window.size = old_size


# The map at every size: under the cursor and selected, then the check of the check at the base.
func _test_map(map: CombatMapDefinition) -> void:
	_root.get_window().size = BASE_SIZE
	var h: TurnInputCases.Harness = _harness(map)
	if h == null:
		return
	var hud: BattleHud = h.hud.get_child(0) as BattleHud
	_test_first_sort(h, hud, map)
	var view: HudViewModel.ObjectiveView = HudViewModel.objective_view(h.session)
	_check.call("left column fit (%s): the Key map has a reinforcement point" % [map.id], (
			view != null and not view.points.is_empty()
	), "%d points" % [0 if view == null else view.points.size()])
	var banned: int = _haunt_players(h)
	_check.call("left column fit (%s): every player unit shows Haunted's Block ban" % [map.id], (
			banned == h.session.state.units_of(PLAYER).size()
	), "%d banned" % [banned])
	for size: Vector2i in SIZES:
		_root.get_window().size = size
		var tag: String = "left column fit (%s, %dx%d)" % [map.id, size.x, size.y]
		var tallest: Fit = _test_hovered(h, hud, tag)
		_test_selected(h, hud, tag)
		if size == BASE_SIZE and tallest != null:
			_test_check_fails(h, hud, tallest, tag)
	h.close()


# Just bound, a bare unit under the cursor: the column's first sort, which comes before its
# panels have laid their lines out at their widths, keeps the tile info where the column holds it,
# and the sort after lays the column out with it.
func _test_first_sort(h: TurnInputCases.Harness, hud: BattleHud, map: CombatMapDefinition) -> void:
	var state: CombatState = h.session.state
	h.controller.move_cursor(state.tile_of(state.units_of(PLAYER)[0]))
	hud.refresh()
	_sort_column(hud)
	var shown: bool = hud.get_tile_info().visible
	var fit: Fit = Fit.read(hud)
	_check.call("left column fit (%s): the first sort keeps the tile info the column holds" % [
		map.id,
	], shown and fit.full_height <= fit.room, "shown %s, %d needed in %d" % [
		shown, roundi(fit.full_height), roundi(fit.room),
	])


# Every unit under the cursor, each player unit with every row; returns the tallest column's fit.
func _test_hovered(h: TurnInputCases.Harness, hud: BattleHud, tag: String) -> Fit:
	var state: CombatState = h.session.state
	var gear: String = _longest_weapon(h.session)
	for unit_id: String in state.units_of(PLAYER):
		_give_rows(state.unit(unit_id), gear, true)
	var problems: PackedStringArray = []
	var tallest: Fit = null
	for unit_id: String in state.unit_ids():
		h.controller.move_cursor(state.tile_of(unit_id))
		var fit: Fit = _measure(hud)
		fit.label = BattleText.name_of(h.session, unit_id)
		fit.unit_id = unit_id
		var problem: String = fit.problem()
		if not problem.is_empty():
			problems.append("%s: %s" % [problem, fit.describe()])
		if tallest == null or fit.full_height > tallest.full_height:
			tallest = fit
	_check.call(tag + ": every unit under the cursor, players with every row, fits the window", (
			problems.is_empty() and tallest != null
	), "; ".join(problems))
	if tallest != null:
		print("      %s: tallest %s" % [tag, tallest.describe()])
	return tallest


# Each player unit, not acted, with its stowed weapon and pouch item, selected with the cursor on
# an empty tile it can move to: the unit panel shows it and the tile info the empty tile.
func _test_selected(h: TurnInputCases.Harness, hud: BattleHud, tag: String) -> void:
	var state: CombatState = h.session.state
	var gear: String = _longest_weapon(h.session)
	var problems: PackedStringArray = []
	var shown: int = 0
	for unit_id: String in state.units_of(PLAYER):
		_give_rows(state.unit(unit_id), gear, false)
		h.controller.confirm_tile(state.tile_of(unit_id))
		var empty: Vector2i = _empty_move_tile(h.session, unit_id)
		if empty == CombatFact.NO_TILE or not h.controller.move_cursor(empty):
			problems.append("%s: no empty tile to move to" % [unit_id])
			h.controller.step_back()
			continue
		var fit: Fit = _measure(hud)
		fit.label = "%s selected" % [BattleText.name_of(h.session, unit_id)]
		var panel_view: HudViewModel.UnitView = hud.get_unit_panel().get_view()
		if panel_view != null and panel_view.unit_id == unit_id:
			shown += 1
		var problem: String = fit.problem()
		if not problem.is_empty():
			problems.append("%s: %s" % [problem, fit.describe()])
		h.controller.step_back()
	_check.call(tag + ": a selected unit with the cursor on an empty tile fits the window", (
			problems.is_empty() and shown == state.units_of(PLAYER).size()
	), "%d shown; %s" % [shown, "; ".join(problems)])


# The tallest column with its tile info forced back on must overflow its room, or the fit cases
# couldn't see the bug: the column then grows down past the hint bar.
func _test_check_fails(
		h: TurnInputCases.Harness, hud: BattleHud, tallest: Fit, tag: String
) -> void:
	var state: CombatState = h.session.state
	_give_rows(state.unit(tallest.unit_id), _longest_weapon(h.session), true)
	h.controller.move_cursor(state.tile_of(tallest.unit_id))
	_measure(hud)
	var info: TileInfo = hud.get_tile_info()
	var was_hidden: bool = not info.visible
	info.visible = true
	_lay_out(hud)
	var forced: Fit = Fit.read(hud)
	_measure(hud)
	_check.call(tag + ": the tallest column overflows with its tile info forced back", (
			was_hidden and forced.problem().contains("room")
	), "tile info hidden %s; forced %s" % [was_hidden, forced.describe()])

	var guard: Label = hud.get_unit_panel().get_node(^"%Guard") as Label
	var wrap: TextServer.AutowrapMode = guard.autowrap_mode
	guard.autowrap_mode = TextServer.AUTOWRAP_OFF
	var unwrapped: Fit = _measure(hud)
	guard.autowrap_mode = wrap
	_measure(hud)
	_check.call(tag + ": an unwrapped Block line with Haunted's ban runs over the map area", (
			unwrapped.problem().contains("map area")
	), unwrapped.problem())


# The battle on map at KEY_FLOOR against its key pack, with the board, HUD and controller as the
# gameplay scene has them, after the opening swap window's Start; null with a FAIL line.
func _harness(map: CombatMapDefinition) -> TurnInputCases.Harness:
	var h: TurnInputCases.Harness = TurnInputCases.Harness.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	var army: StartingArmy = StartingArmy.build(_catalog, FACTION, "", h.run.ids)
	var request: CampaignSession.BattleRequest = CampaignSession.BattleRequest.new()
	request.floor_number = KEY_FLOOR
	request.node = NODE
	request.pool = [map]
	request.catalog = _catalog
	request.armies[0] = CampaignSession.Army.new()
	request.armies[0].unit_instances = army.units
	request.armies[0].item_instances = army.items
	request.armies[0].heirloom_ids = army.heirloom_ids
	h.battle = h.run.begin_battle(request)
	if h.battle == null:
		_check.call("left column fit (%s): the Key battle begins" % [map.id], false)
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	h.hud = CanvasLayer.new()
	_root.add_child(h.hud)
	var hud: BattleHud = HUD_SCENE.instantiate()
	h.hud.add_child(hud)
	h.bar = TURN_BAR_SCENE.instantiate()
	h.swap = SWAP_WINDOW_SCENE.instantiate()
	h.host = PANEL_HOST_SCENE.instantiate()
	h.message = MESSAGE_SCENE.instantiate()
	for widget: Control in [h.bar, h.swap, h.host, h.message]:
		h.hud.add_child(widget)
	h.controller = BattleController.new()
	h.controller.action_menu_scene = ACTION_MENU_SCENE
	h.controller.target_picker_scene = TARGET_PICKER_SCENE
	h.controller.confirm_dialog_scene = CONFIRM_SCENE
	h.controller.forecast_panel_scene = FORECAST_SCENE
	h.controller.view = h.view
	h.controller.panel_host = h.host
	h.controller.turn_bar = h.bar
	h.controller.swap_window = h.swap
	h.controller.message = h.message
	_root.add_child(h.controller)
	h.view.map_area = hud.get_map_area()
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	hud.bind(h.session, h.controller, h.view)
	h.controller.request_start()
	BattleViewCases.settle(h.view)
	return h


# The column as the HUD fits it once laid out: redrawn, laid out, sorted as a frame would sort it
# (the HUD fits on that sort), and laid out again.
func _measure(hud: BattleHud) -> Fit:
	hud.refresh()
	_lay_out(hud)
	_sort_column(hud)
	_lay_out(hud)
	return Fit.read(hud)


# The left column's sort as a frame runs it: its children placed, then its sort signal.
func _sort_column(hud: BattleHud) -> void:
	var left: Container = hud.get_node(^"LeftColumn") as Container
	left.notification(Container.NOTIFICATION_SORT_CHILDREN)
	left.sort_children.emit()


# Lays the left column out as frames would: sorts its containers, parents first, and re-measures
# each control at the width the sort gave it, LAYOUT_ROUNDS times; then nudges the window, as a
# resize gives the column the size its minimum needs at once rather than a frame later.
func _lay_out(hud: BattleHud) -> void:
	var left: Control = hud.get_node(^"LeftColumn")
	for _round: int in LAYOUT_ROUNDS:
		left.notification(Container.NOTIFICATION_SORT_CHILDREN)
		for node: Node in left.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if control is Container:
				control.notification(Container.NOTIFICATION_SORT_CHILDREN)
			control.update_minimum_size()
	var window: Window = _root.get_window()
	var size: Vector2i = window.size
	window.size = size + Vector2i(0, 1)
	window.size = size


# Gives every player unit Haunted's timed Block ban through the engine, its facts played on the
# board; the number of player units that then can't gain Block.
func _haunt_players(h: TurnInputCases.Harness) -> int:
	var session: CombatSession = h.session
	var curse: EffectInstance = null
	for instance: EffectInstance in Loadout.heirloom_effects(_catalog, HAUNTED, 0, session.ids):
		session.engine.register(instance)
		curse = instance
	var timed: AddTimedModifier = null
	if curse != null and curse.definition != null:
		for operation: EffectOperation in curse.definition.operations:
			if timed == null and operation is AddTimedModifier:
				timed = operation as AddTimedModifier
	if timed == null:
		return 0
	var mark: int = session.engine.fact_log.size()
	var banned: int = 0
	for unit_id: String in session.state.units_of(PLAYER):
		session.engine.add_timed_modifier(unit_id, Modifier.new(
				timed.key, timed.mode, timed.value, curse.source_kind, curse.instance_id,
				curse.label,
		), timed.end, timed.uses, curse.instance_id, curse.definition.operations.find(timed))
		if not HudViewModel.unit_view(session, unit_id).can_gain_block:
			banned += 1
	session.playback.enqueue(session.engine.fact_log.slice(mark))
	BattleViewCases.settle(h.view)
	return banned


# Gives unit a stowed weapon and a pouch item, both named gear (a weapon's instance id), and
# marks it acted or not.
static func _give_rows(unit: CombatUnitState, gear: String, has_acted: bool) -> void:
	unit.has_acted = has_acted
	unit.stowed_weapon_id = gear
	unit.pouch_item_id = gear
	if unit.equipped_weapon_id == gear:
		unit.stowed_weapon_id = ""


# The instance id of the player weapon with the longest name, so the gear line wraps most.
static func _longest_weapon(session: CombatSession) -> String:
	var found: String = ""
	var longest: int = -1
	for unit_id: String in session.state.units_of(PLAYER):
		var weapon_id: String = session.state.unit(unit_id).equipped_weapon_id
		var length: int = BattleText.name_of(session, weapon_id).length()
		if not weapon_id.is_empty() and length > longest:
			found = weapon_id
			longest = length
	return found


# A tile unit can move to with no unit on it; NO_TILE for none.
static func _empty_move_tile(session: CombatSession, unit_id: String) -> Vector2i:
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		if session.state.occupant_at(tile).is_empty():
			return tile
	return CombatFact.NO_TILE


## The left column as laid out: its rect against the window's, its room, and what shows.
class Fit:
	extends RefCounted

	## Who the column shows, for the detail text.
	var label: String = ""
	## The unit under the cursor; empty for a selected unit.
	var unit_id: String = ""
	## The column's rect.
	var column: Rect2 = Rect2()
	## The HUD's rect: the window, in base units.
	var window: Rect2 = Rect2()
	## The map area's rect, which the column must stay left of.
	var map_area: Rect2 = Rect2()
	## The column's height as its anchors place it, which it must not grow past.
	var room: float = 0.0
	## Its height with the tile info shown, whether or not it is.
	var full_height: float = 0.0
	## Whether the tile info shows.
	var is_tile_shown: bool = false
	## Whether the tile info has a tile on the map to show.
	var has_tile: bool = false
	## Whether the turn counter and objective show inside the window.
	var is_top_shown: bool = false
	## Each shown panel's height, for the detail text.
	var heights: PackedStringArray = []

	## Reads [param hud]'s left column as it stands.
	static func read(hud: BattleHud) -> Fit:
		var fit: Fit = Fit.new()
		var left: VBoxContainer = hud.get_node(^"LeftColumn") as VBoxContainer
		var info: TileInfo = hud.get_tile_info()
		fit.column = left.get_global_rect()
		fit.window = hud.get_global_rect()
		fit.map_area = hud.get_map_area().get_global_rect()
		fit.room = hud.size.y * (left.anchor_bottom - left.anchor_top)
		fit.room += left.offset_bottom - left.offset_top
		fit.is_tile_shown = info.visible
		fit.has_tile = info.get_view() != null and info.get_view().is_on_map
		fit.full_height = left.get_combined_minimum_size().y
		if not info.visible and fit.has_tile:
			fit.full_height += (
					info.get_combined_minimum_size().y + left.get_theme_constant(&"separation")
			)
		var top: Array[Control] = [hud.get_turn_counter(), hud.get_objective()]
		fit.is_top_shown = true
		for panel: Control in top:
			if not panel.is_visible_in_tree() or not fit.window.encloses(panel.get_global_rect()):
				fit.is_top_shown = false
		for child: Node in left.get_children():
			var panel: Control = child as Control
			if panel != null and panel.visible and panel.size.y > 0.0:
				fit.heights.append("%s %d" % [panel.name, roundi(panel.size.y)])
		return fit

	## What's wrong: the column out of the window, past its room or over the map area, the turn
	## counter or objective not shown, or the tile info hidden though the column holds it; empty
	## when nothing is.
	func problem() -> String:
		var problems: PackedStringArray = []
		if column.position.y < window.position.y or column.end.y > window.end.y:
			problems.append("outside the window")
		if column.end.x > map_area.position.x:
			problems.append("over the map area (right edge %d)" % [roundi(column.end.x)])
		if column.size.y > room + 0.5:
			problems.append("%d tall in a %d room" % [roundi(column.size.y), roundi(room)])
		if not is_top_shown:
			problems.append("turn counter or objective not shown")
		if has_tile and not is_tile_shown and full_height <= room:
			problems.append("tile info hidden though the column holds it")
		return ", ".join(problems)

	## The rects, room and panel heights, for the detail text.
	func describe() -> String:
		return "%s: top %.1f, bottom %.1f of %d, %d tall (%d with the tile info) in %d; %s" % [
			label, column.position.y, column.end.y, roundi(window.end.y), roundi(column.size.y),
			roundi(full_height), roundi(room), ", ".join(heights),
		]
