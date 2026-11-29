# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_detail_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## Unit detail during the opening swap, for the ui/input suite: in SWAP and SWAP_PICKED the same
## detail as in battle opens by the same inputs, for the player's units, the swap's candidates
## and enemies. Ctrl opens a unit's from SWAP, Esc and Ctrl close it; the pad's L3 opens a
## candidate's from SWAP_PICKED and B closes it, the pick and its partners' tiles kept; a right
## click on an enemy opens its detail, Close and a right click close it, and a right click on an
## empty tile is still Back; the unit panel's Details opens it too. Each time the stage, pick,
## cursor and focus are back as they were, the swap window hidden while the detail shows; the hint
## lists unit_detail only with a unit to show.[br]
## [b]The rig[/b] is unit_detail_cases.gd's (turn_input_cases.gd's harness with the HUD) before
## Start. Keys, pad buttons and clicks go through the root viewport. No autoload is named.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")
const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")

# turn_input_cases.gd's seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# The pad's L3 (unit_detail) and B (ui_cancel), as project.godot binds them.
const PAD_DETAIL: JoyButton = JOY_BUTTON_LEFT_STICK
const PAD_BACK: JoyButton = JOY_BUTTON_B

# A point on the screen's corner, clear of the board and the panels.
const CORNER: Vector2 = Vector2(4.0, 4.0)

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const SWAP: BattleController.Stage = BattleController.Stage.SWAP
const SWAP_PICKED: BattleController.Stage = BattleController.Stage.SWAP_PICKED
const DETAIL: BattleController.Stage = BattleController.Stage.DETAIL

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the rig is added and input is pushed.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("swap detail: the M1 map definition loads", false, M1_DEFINITION)
		return
	var rig: Rig = _rig()
	if rig == null:
		return
	var swapper: String = _swapper(rig.h.session)
	_check.call("swap detail: the M1 battle opens in SWAP with a unit that has a partner", (
			rig.h.controller.get_stage() == SWAP and not swapper.is_empty()
	), "stage %d" % [rig.h.controller.get_stage()])
	if swapper.is_empty():
		rig.close()
		return
	_test_keyboard(rig, swapper)
	_test_pad(rig, swapper)
	_test_mouse(rig, swapper)
	_test_details_button(rig)
	_test_hints(rig, swapper)
	rig.close()


# SWAP, the cursor on a player unit: Ctrl opens its detail, the battle's own, with Close focused
# and the swap window hidden; Esc closes it; Ctrl opens and Ctrl closes it; SWAP as it was.
func _test_keyboard(rig: Rig, swapper: String) -> void:
	var h: TurnInputCases.Harness = rig.h
	h.controller.move_cursor(h.session.state.tile_of(swapper))
	var before: String = _state_line(rig)
	_press_key(KEY_CTRL)
	var opened: String = _open_problem(rig, swapper)
	var same: String = _same_as_battle_problem(rig, swapper)
	var window_hidden: bool = not h.swap.visible
	_press_key(KEY_ESCAPE)
	var after_esc: String = _state_line(rig)
	var window_back: bool = h.swap.visible
	_press_key(KEY_CTRL)
	var reopened: String = _open_problem(rig, swapper)
	_press_key(KEY_CTRL)
	var after_ctrl: String = _state_line(rig)
	_check.call("swap detail (keys): Ctrl opens it in SWAP; Esc and Ctrl close it, as it was", (
			opened.is_empty() and reopened.is_empty() and same.is_empty()
			and window_hidden and window_back
			and after_esc == before and after_ctrl == before
	), "%s; %s; %s; window hidden %s, back %s; before %s, after Esc %s, after Ctrl %s" % [
		opened, reopened, same, window_hidden, window_back, before, after_esc, after_ctrl,
	])


# SWAP_PICKED on the swapper, the cursor on a candidate: L3 opens the candidate's detail with the
# partners' tiles still drawn; B closes it, back in SWAP_PICKED with the pick, cursor and tiles.
func _test_pad(rig: Rig, swapper: String) -> void:
	var h: TurnInputCases.Harness = rig.h
	var candidate: String = _candidate(h.session, swapper)
	h.controller.confirm_tile(h.session.state.tile_of(swapper))
	h.controller.move_cursor(h.session.state.tile_of(candidate))
	var picked: bool = h.controller.get_stage() == SWAP_PICKED
	var before: String = _state_line(rig)
	var partners: Array[Vector2i] = h.view.get_move_overlay().shown_tiles()
	_press_pad(PAD_DETAIL)
	var opened: String = _open_problem(rig, candidate)
	var drawn_in_detail: bool = h.view.get_move_overlay().shown_tiles() == partners
	_press_pad(PAD_BACK)
	var after: String = _state_line(rig)
	_check.call("swap detail (pad): L3 opens a candidate's in SWAP_PICKED; B closes it", (
			picked and opened.is_empty() and drawn_in_detail and not partners.is_empty()
			and after == before
			and h.controller.get_stage() == SWAP_PICKED
			and h.controller.get_selected_unit() == swapper
			and h.view.get_move_overlay().shown_tiles() == partners
	), "picked %s; %s; tiles kept %s; before %s, after %s" % [
		picked, opened, drawn_in_detail, before, after,
	])
	h.controller.step_back()


# SWAP: a right click on an enemy opens its detail; its Close closes it. SWAP_PICKED: a right click
# on a candidate opens its detail, the pick kept; a right click closes it; a right click on an
# empty tile is still Back, to SWAP.
func _test_mouse(rig: Rig, swapper: String) -> void:
	var h: TurnInputCases.Harness = rig.h
	var enemy: String = h.session.state.units_of(ENEMY)[0]
	var candidate: String = _candidate(h.session, swapper)
	h.controller.move_cursor(_empty_tile(h.session))
	var before: String = _state_line(rig)
	_click(_screen_point(h, h.session.state.tile_of(enemy)), MOUSE_BUTTON_RIGHT)
	var on_enemy: String = _open_problem(rig, enemy)
	var panel: UnitDetailPanel = h.controller.get_detail_panel()
	if panel != null:
		panel.get_close_button().pressed.emit()
	var after_close: String = _state_line(rig)
	h.controller.confirm_tile(h.session.state.tile_of(swapper))
	var picked_line: String = _state_line(rig)
	_click(_screen_point(h, h.session.state.tile_of(candidate)), MOUSE_BUTTON_RIGHT)
	var on_candidate: String = _open_problem(rig, candidate)
	var kept: bool = h.controller.get_selected_unit() == swapper
	_click(CORNER, MOUSE_BUTTON_RIGHT)
	var after_right: String = _state_line(rig)
	_click(_screen_point(h, _empty_tile(h.session)), MOUSE_BUTTON_RIGHT)
	var back_to_swap: bool = h.controller.get_stage() == SWAP
	_check.call("swap detail (mouse): a right click on a unit opens it; Close and a right click " +
			"close it; on an empty tile it is Back", (
			on_enemy.is_empty() and on_candidate.is_empty() and kept
			and after_close == before and after_right == picked_line and back_to_swap
	), "%s; %s; pick kept %s; before %s, after Close %s; picked %s, after right %s; SWAP %s" % [
		on_enemy, on_candidate, kept, before, after_close, picked_line, after_right, back_to_swap,
	])


# SWAP: the unit panel's Details opens the hovered unit's detail, as in battle.
func _test_details_button(rig: Rig) -> void:
	var h: TurnInputCases.Harness = rig.h
	var unit_id: String = h.session.state.units_of(PLAYER)[1]
	h.controller.move_cursor(h.session.state.tile_of(unit_id))
	rig.hud.refresh()
	var before: String = _state_line(rig)
	rig.hud.get_unit_panel().get_details_button().pressed.emit()
	var opened: String = _open_problem(rig, unit_id)
	var panel: UnitDetailPanel = h.controller.get_detail_panel()
	if panel != null:
		panel.get_close_button().pressed.emit()
	var after: String = _state_line(rig)
	_check.call("swap detail (mouse): Details opens it in SWAP; Close closes it, as it was", (
			opened.is_empty() and after == before
	), "%s; before %s, after %s" % [opened, before, after])


# unit_detail is listed in SWAP and SWAP_PICKED on a unit and not on an empty tile.
func _test_hints(rig: Rig, swapper: String) -> void:
	var c: BattleController = rig.h.controller
	var state: CombatState = rig.h.session.state
	c.move_cursor(state.tile_of(swapper))
	var on_unit: bool = c.get_live_actions().has(&"unit_detail")
	c.move_cursor(_empty_tile(rig.h.session))
	var on_empty: bool = c.get_live_actions().has(&"unit_detail")
	c.confirm_tile(state.tile_of(swapper))
	var picked_empty: bool = c.get_live_actions().has(&"unit_detail")
	c.step_back()
	_check.call("swap detail (hints): unit_detail listed in SWAP on a unit, not on an empty " +
			"tile; in SWAP_PICKED for the picked unit", (
			on_unit and not on_empty and picked_empty
	), "on unit %s, on empty %s, picked %s" % [on_unit, on_empty, picked_empty])


# --- Helpers -----------------------------------------------------------------------------------


# Why the detail isn't open on unit_id with Close focused and the swap window hidden; empty when
# it is.
func _open_problem(rig: Rig, unit_id: String) -> String:
	var h: TurnInputCases.Harness = rig.h
	var panel: UnitDetailPanel = h.controller.get_detail_panel()
	if h.controller.get_stage() != DETAIL or panel == null:
		return "not open (stage %d)" % [h.controller.get_stage()]
	if panel != h.host.top():
		return "not the top panel"
	if panel.get_view() == null or panel.get_view().unit_id != unit_id:
		return "shows %s, not %s" % [panel.get_view().unit_id if panel.get_view() else "-", unit_id]
	var focus: Control = _root.get_viewport().gui_get_focus_owner()
	if focus != panel.get_close_button():
		return "focus on %s, not Close" % [focus]
	if h.swap.visible:
		return "the swap window shows over it"
	return ""


# Why the open detail's lines differ from the battle's detail of unit_id; empty when they match.
func _same_as_battle_problem(rig: Rig, unit_id: String) -> String:
	var h: TurnInputCases.Harness = rig.h
	var panel: UnitDetailPanel = h.controller.get_detail_panel()
	if panel == null:
		return "no panel"
	var view: UnitDetailViewModel = UnitDetailViewModel.build(
			h.session, unit_id, null, not h.controller.are_intents_hidden()
	)
	var battle: UnitDetailPanel = DETAIL_SCENE.instantiate()
	rig.hud.add_child(battle)
	battle.open_with(view)
	var expected: PackedStringArray = battle.get_texts()
	battle.free()
	var shown: PackedStringArray = panel.get_texts()
	if shown != expected or shown.size() < 6:
		return "shows %s, battle's %s" % [" / ".join(shown), " / ".join(expected)]
	return ""


# The stage, selection, cursor, panels, focus and swap window, as one line.
func _state_line(rig: Rig) -> String:
	var h: TurnInputCases.Harness = rig.h
	var focus: Control = _root.get_viewport().gui_get_focus_owner()
	return "stage %d, unit %s, cursor %s, panels %d, focus %s, window %s" % [
		h.controller.get_stage(), h.controller.get_selected_unit(), h.controller.get_cursor_tile(),
		h.host.depth(), "-" if focus == null else String(focus.name), h.swap.visible,
	]


# The first player unit with a swap partner; empty for none.
func _swapper(session: CombatSession) -> String:
	for unit_id: String in session.state.units_of(PLAYER):
		if not TurnInputModel.swap_partners(session, unit_id).is_empty():
			return unit_id
	return ""


# The unit on swapper's first partner tile.
func _candidate(session: CombatSession, swapper: String) -> String:
	var partners: Array[TurnInputModel.TargetOption] = TurnInputModel.swap_partners(
			session, swapper
	)
	return session.state.occupant_at(partners[0].tile)


# A tile with nobody on it, inside the map's bounds.
func _empty_tile(session: CombatSession) -> Vector2i:
	var rect: Rect2i = session.layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var tile: Vector2i = Vector2i(x, y)
			if session.state.occupant_at(tile).is_empty():
				return tile
	return CombatFact.NO_TILE


# tile's centre on screen, through the board's camera.
func _screen_point(h: TurnInputCases.Harness, tile: Vector2i) -> Vector2:
	return h.view.get_global_transform_with_canvas() * h.view.tile_to_position(tile)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.get_viewport().push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = is_down
		_root.get_viewport().push_input(event, true)


func _click(point: Vector2, button: MouseButton) -> void:
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = button
		click.pressed = is_down
		_root.get_viewport().push_input(click, true)


# turn_input_cases.gd's harness before Start, with the HUD (its map area framing the board), the
# forecast and detail scenes, and the unit panel's Details wired as BattleScreen wires it.
func _rig() -> Rig:
	var h: TurnInputCases.Harness = TurnInputCases.Harness.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	h.battle = BattleViewCases.begin_m1(_catalog, _map, h.run)
	if h.battle == null:
		_check.call("swap detail: the M1 battle begins", false, "begin_battle gave no battle")
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	h.hud = CanvasLayer.new()
	_root.add_child(h.hud)
	var rig: Rig = Rig.new()
	rig.h = h
	rig.hud = HUD_SCENE.instantiate()
	h.hud.add_child(rig.hud)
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
	h.controller.unit_detail_scene = DETAIL_SCENE
	h.controller.view = h.view
	h.controller.panel_host = h.host
	h.controller.turn_bar = h.bar
	h.controller.swap_window = h.swap
	h.controller.message = h.message
	_root.add_child(h.controller)
	h.view.map_area = rig.hud.get_map_area()
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	rig.hud.bind(h.session, h.controller, h.view)
	rig.hud.get_unit_panel().details_pressed.connect(h.controller.request_unit_detail)
	h.session.batch_resolved.connect(h.record)
	BattleViewCases.settle(h.view)
	return rig


## The harness with the HUD on it.
class Rig:
	extends RefCounted

	## The board, widgets and controller (turn_input_cases.gd).
	var h: TurnInputCases.Harness = null
	## The HUD.
	var hud: BattleHud = null

	## Frees the nodes and closes the run.
	func close() -> void:
		hud.unbind()
		h.close()
