# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     door_mark_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The danger zone's door marks, for the ui/board suite: on the Watch Post map (a lever door
## group) with a Sapper standing on a lever, R outlines exactly [member DangerZone.doors] on the
## board's door overlay, beside the zone's red tiles, and a second R clears it. Each such door's
## tile panel says "A Sapper can close this door" (open) or "A Sapper can open this door" (closed),
## from the session's current intents, whether or not the zone is drawn; another tile says nothing.
## The same battle without a Sapper outlines no door and warns on none.
##
## [b]The harness[/b] is intent_cases.gd's (the board, the HUD widgets and a [BattleController]),
## begun on the Watch Post map with the M1 pack; the Sapper is added before the board binds.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")

const MAP_DEFINITION: String = "res://maps/standard/watch_post.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")
const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")
const DISPLAY_SCENE: PackedScene = preload("res://ui/battle/intents/intent_display.tscn")
const MARKS_SCENE: PackedScene = preload("res://ui/battle/board/move_preview_marks.tscn")
const TERRAIN_CARD_SCENE: PackedScene = preload("res://ui/battle/board/terrain_card.tscn")

# intent_cases.gd's seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# The Sapper added to the battle; a test id, not one the run mints.
const SAPPER_ID: String = "test_sapper"
const SAPPER_CLASS: String = "sapper"

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the harness is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(MAP_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("door marks: the Watch Post map definition loads", false, MAP_DEFINITION)
		return
	_test_sapper_doors()
	_test_no_sapper()


# With a Sapper on a lever: R outlines its doors, each door's panel warns, a second R clears them.
func _test_sapper_doors() -> void:
	var h: TurnInputCases.Harness = _harness(true)
	if h == null:
		return
	var doors: TileOverlay = h.view.get_door_overlay()
	var expected: Array[Vector2i] = _zone_doors(h.session)
	var hidden_first: bool = doors.shown_tiles().is_empty()
	var shown: bool = h.controller.toggle_danger_zone()
	var zone: Array[Vector2i] = []
	zone.assign(DangerZone.compute(h.session.engine).combined.keys())
	zone.sort_custom(MapLayout.is_before)
	_check.call("door marks: R outlines exactly the doors the Sapper's lever moves", (
			hidden_first
			and shown
			and not expected.is_empty()
			and doors.shown_tiles() == expected
			and h.view.get_danger_overlay().shown_tiles() == zone
	), "outlined %s, zone doors %s" % [doors.shown_tiles(), expected])
	_test_warnings(h, expected)
	h.controller.toggle_danger_zone()
	_check.call("door marks: a second R clears the outline", doors.shown_tiles().is_empty(), (
			str(doors.shown_tiles())
	))
	_test_warnings(h, expected)
	h.close()


# Without a Sapper nobody works a lever: R outlines no door, and no door warns.
func _test_no_sapper() -> void:
	var h: TurnInputCases.Harness = _harness(false)
	if h == null:
		return
	h.controller.toggle_danger_zone()
	var warned: PackedStringArray = []
	for door: MapState.ObjectState in h.session.state.map.objects_of(MapLayout.ObjectKind.DOOR):
		var view: HudViewModel.TileView = HudViewModel.tile_view(h.session, door.tile)
		if not view.door_warning.is_empty():
			warned.append(str(door.tile))
	_check.call("door marks: without a Sapper no door is outlined or warns", (
			h.view.get_door_overlay().shown_tiles().is_empty() and warned.is_empty()
	), "outlined %s, warned %s" % [h.view.get_door_overlay().shown_tiles(), warned])
	h.close()


# Each of doors' tile panels warns by the door's state, drawn by the TerrainCard scene; a tile
# with no door says nothing.
func _test_warnings(h: TurnInputCases.Harness, doors: Array[Vector2i]) -> void:
	var info: TerrainCard = TERRAIN_CARD_SCENE.instantiate()
	_root.add_child(info)
	var wrong: PackedStringArray = []
	for tile: Vector2i in doors:
		var door: MapState.ObjectState = _door_at(h.session, tile)
		var expected: String = HudViewModel.DOOR_CLOSE_WARNING
		if door != null and not door.is_open:
			expected = HudViewModel.DOOR_OPEN_WARNING
		info.show_tile(HudViewModel.tile_view(h.session, tile))
		if door == null or info.get_warning_text() != expected:
			wrong.append("%s shows '%s'" % [tile, info.get_warning_text()])
	var other: Vector2i = h.session.state.tile_of(SAPPER_ID)
	info.show_tile(HudViewModel.tile_view(h.session, other))
	var other_text: String = info.get_warning_text()
	var label: String = "shown" if h.controller.is_danger_zone_shown() else "hidden"
	_check.call("door marks: zone %s, each door's panel says a Sapper can close or open it" % [
		label,
	], not doors.is_empty() and wrong.is_empty() and other_text.is_empty(), (
			"; ".join(wrong) + (" | the Sapper's tile says '%s'" % [other_text])
	))
	_root.remove_child(info)
	info.free()


# intent_cases.gd's harness on the Watch Post map, started; with_sapper: a Sapper stands on the
# first lever of a door group before the board and the controller bind. Null when it can't begin.
func _harness(with_sapper: bool) -> TurnInputCases.Harness:
	var h: TurnInputCases.Harness = TurnInputCases.Harness.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	h.battle = BattleViewCases.begin_m1(_catalog, _map, h.run)
	if h.battle == null:
		_check.call("door marks: the Watch Post battle begins", false, "begin_battle gave none")
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	if with_sapper and not _add_sapper(h.session):
		h.run.close()
		return null
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	var display: IntentDisplay = DISPLAY_SCENE.instantiate()
	h.view.add_child(display)
	var marks: MovePreviewMarks = MARKS_SCENE.instantiate()
	h.view.add_child(marks)
	h.hud = CanvasLayer.new()
	_root.add_child(h.hud)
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
	h.controller.move_preview_marks = marks
	h.controller.intent_display = display
	_root.add_child(h.controller)
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	h.session.batch_resolved.connect(h.record)
	h.controller.request_start()
	BattleViewCases.settle(h.view)
	return h


# Loads a Sapper with its class's gear onto the first free lever of a door group on session's map,
# and plans the intents again. False, failing a check, when it can't.
func _add_sapper(session: CombatSession) -> bool:
	var lever_tile: Vector2i = CombatFact.NO_TILE
	for lever: MapState.ObjectState in session.state.map.objects_of(MapLayout.ObjectKind.LEVER):
		if lever.group_id >= 0 and session.state.occupant_at(lever.tile).is_empty():
			lever_tile = lever.tile
			break
	var definition: EnemyClassDefinition = _catalog.enemy_class(SAPPER_CLASS)
	if lever_tile == CombatFact.NO_TILE or definition == null:
		_check.call("door marks: a Sapper stands on a free lever", false, (
				"lever %s, class %s" % [lever_tile, definition != null]
		))
		return false
	var weapon_id: String = "item:%s" % [SAPPER_ID]
	var unit: UnitInstance = UnitInstance.new(SAPPER_ID, SAPPER_CLASS)
	unit.weapon_id = weapon_id
	var items: Dictionary[String, ItemInstance] = {
		weapon_id: ItemInstance.new(weapon_id, definition.starting_weapon_id),
	}
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(
			_catalog, unit, items, CombatFact.CombatSide.ENEMY, -1, session.ids
	)
	for weapon: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(weapon)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = lever_tile
	session.add_unit(loaded.state, loaded.bases)
	Intents.refresh(session, _catalog)
	_check.call("door marks: the Sapper loads onto the lever", (
			loaded.problems.is_empty() and session.state.tile_of(SAPPER_ID) == lever_tile
	), "; ".join(loaded.problems))
	return loaded.problems.is_empty()


# The door tiles of the session's danger zone, in the overlay's order.
static func _zone_doors(session: CombatSession) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	tiles.assign(DangerZone.compute(session.engine).doors.keys())
	tiles.sort_custom(MapLayout.is_before)
	return tiles


static func _door_at(session: CombatSession, tile: Vector2i) -> MapState.ObjectState:
	for door: MapState.ObjectState in session.state.map.objects_of(MapLayout.ObjectKind.DOOR):
		if door.tile == tile:
			return door
	return null
