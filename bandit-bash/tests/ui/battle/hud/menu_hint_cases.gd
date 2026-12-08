# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_hint_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The radial menu in a battle, and its hint stages, for the ui/input suite, on
## [code]hint_bar_cases.gd[/code]'s M1 rig: the menu stage's line "A U W V I S D Act at once"
## and its labels; fast-forward listed only in playback and WALK, and as Peek in the menu; the
## second move's stage (MOVE_AFTER) with its labels, and W waiting where the unit stands; the
## Pouch stages' labels; the ring centred on the unit; Peek over the board; the Battle Medic's
## Staff wedge; and the selected frame following the selection.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const HintBarCases = preload("res://tests/ui/battle/hud/hint_bar_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const STAFF: TurnInputModel.ActionKind = TurnInputModel.ActionKind.STAFF

# Each new stage's labels, as the bar shows them: "CONTEXT/action" to its label.
const LABELS: Dictionary[String, String] = {
	"ACTION/ui_up": "Point",
	"ACTION/ui_accept": "Choose",
	"ACTION/menu_attack": "Act at once",
	"ACTION/fast_forward": "Peek",
	"MOVE_AFTER/ui_accept": "Wait or move here",
	"MOVE_AFTER/menu_wait": "Wait",
	"POUCH_USE/ui_left": "Choose",
	"POUCH_SWAP/ui_right": "Choose",
	"POUCH_PASSIVE/ui_accept": "Back",
	"POUCH_TARGET/ui_accept": "Use on them",
	"POUCH_TARGET/ui_up": "Choose",
}

# How far the ring's centre may sit from the unit's tile centre on screen. Units: pixels.
const CENTRE_TOLERANCE: float = 1.0

var _check: Callable
var _root: Node = null
var _walk: HintBarCases = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the rig is added and input is pushed.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_walk = HintBarCases.new(check, root)


## Runs every case.
func run() -> void:
	_test_rows()
	_test_menu_line()
	_test_second_move()


# The labels of the new stages; fast_forward only in WALK and PLAYBACK, and as Peek in ACTION.
func _test_rows() -> void:
	var bar: ControlHintBar = HintBarCases.HINT_BAR_SCENE.instantiate()
	var wrong: PackedStringArray = []
	for key: String in LABELS:
		var parts: PackedStringArray = key.split("/")
		var shown: String = bar.label_for(StringName(parts[0]), StringName(parts[1]))
		if shown != LABELS[key]:
			wrong.append("%s '%s'" % [key, shown])
	bar.free()
	_check.call("menu hints: the new stages' labels", wrong.is_empty(), "; ".join(wrong))
	var with_forward: PackedStringArray = []
	for context: StringName in BattleController.LIVE_ACTIONS:
		if (BattleController.LIVE_ACTIONS[context] as Array).has(&"fast_forward"):
			with_forward.append(context)
	with_forward.sort()
	_check.call("menu hints: fast-forward is listed in WALK and PLAYBACK, and as Peek in ACTION", (
			with_forward == PackedStringArray(["ACTION", "PLAYBACK", "WALK"])
	), str(with_forward))


# The menu on a selected unit: the frame on its tile, the ring centred on it, the menu's line;
# Peek fades the ring and leaves the board's speed alone; the medic's menu has Staff on A.
func _test_menu_line() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var cursor: TileCursor = h.view.get_cursor()
	var idle_hidden: bool = not cursor.is_selected_shown()
	var unit_id: String = TurnInputModel.acting_units(h.session, 0)[0]
	var tile: Vector2i = h.session.state.tile_of(unit_id)
	h.controller.move_cursor(tile)
	h.controller.confirm_tile(tile)
	var frame_at: Vector2 = cursor.get_selected_frame().global_position
	var framed: bool = (
			cursor.is_selected_shown()
			and frame_at.is_equal_approx(h.view.to_global(h.view.tile_to_position(tile)))
	)
	h.controller.confirm_tile(tile)
	var menu: ActionMenu = h.host.top() as ActionMenu
	if menu == null:
		_check.call("menu hints: the unit's menu opens", false, str(h.controller.get_stage()))
		rig.close()
		return
	var on_screen: Vector2 = h.view.get_global_transform_with_canvas() * h.view.tile_to_position(
			tile
	)
	var centre: Vector2 = menu.get_ring().get_centre()
	rig.bar.refresh()
	var text: String = rig.bar.get_text()
	var letters: PackedStringArray = []
	for action: StringName in HintBarCases.MENU_LETTERS:
		if rig.bar.get_shown_actions().has(action):
			letters.append(String(action))
	_check.call("menu hints: the frame on the selected unit, the ring on it, the menu's line", (
			idle_hidden and framed
			and (centre.distance_to(on_screen) <= CENTRE_TOLERANCE or not _fits(menu, on_screen))
			and letters.size() == HintBarCases.MENU_LETTERS.size()
			and text.count("Act at once") == 1
	), "idle hidden %s, framed %s, ring %s vs %s, letters %s, line '%s'" % [
		idle_hidden, framed, centre, on_screen, letters, text,
	])

	_hold(&"fast_forward", true)
	var peeking: bool = menu.is_peeking() and not h.view.is_fast_forward()
	_hold(&"fast_forward", false)
	_check.call("menu hints: Peek in the menu fades the ring, the board stays at its speed", (
			peeking and not menu.is_peeking()
	))
	h.controller.step_back()
	h.controller.step_back()

	var medic: String = _unit_of_type(h.session, "Battle Medic")
	var medic_tile: Vector2i = h.session.state.tile_of(medic)
	h.controller.move_cursor(medic_tile)
	h.controller.confirm_tile(medic_tile)
	h.controller.confirm_tile(medic_tile)
	var medic_menu: ActionMenu = h.host.top() as ActionMenu
	_check.call("menu hints: the Battle Medic's heal staff puts Staff on A", (
			medic_menu != null and medic_menu.slot_of(STAFF) == ActionMenu.Slot.ATTACK
	))
	rig.close()


# A unit given a second move: no ring after its Wait, MOVE_AFTER's line, no Peek, then W waits
# where it stands, ending its turn.
func _test_second_move() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var unit_id: String = TurnInputModel.acting_units(h.session, 0)[0]
	_give_second_move(h.session, unit_id)
	var start: Vector2i = h.session.state.tile_of(unit_id)
	var step: Vector2i = _nearest_move_tile(h.session, unit_id)
	h.controller.move_cursor(start)
	h.controller.confirm_tile(start)
	h.controller.confirm_tile(step)
	BattleViewCases.arrive(h.view)
	_press(&"menu_wait")
	BattleViewCases.settle(h.view)
	var context: StringName = h.controller.get_hint_context()
	rig.bar.refresh()
	var shown: Array[StringName] = rig.bar.get_shown_actions()
	_check.call("second move: MOVE_AFTER, no ring, W and accept listed, no Peek", (
			context == &"MOVE_AFTER" and h.host.depth() == 0
			and shown.has(&"menu_wait") and shown.has(&"ui_accept")
			and not shown.has(&"fast_forward")
	), "context %s, panels %d, shown %s" % [context, h.host.depth(), shown])
	_press(&"menu_wait")
	BattleViewCases.settle(h.view)
	_check.call("second move: W waits where it stands, ending the unit's turn", (
			h.session.state.tile_of(unit_id) == step
			and not TurnInputModel.can_act(h.session, unit_id)
			and h.last_batch() != null and not h.last_batch().is_rejected()
	), "%s at %s; %s" % [unit_id, h.session.state.tile_of(unit_id), h.batch_labels()])
	rig.close()


# --- Helpers ---------------------------------------------------------------------------------


func _started_rig() -> HintBarCases.Rig:
	var rig: HintBarCases.Rig = _walk.rig()
	if rig == null:
		return null
	rig.h.controller.request_start()
	BattleViewCases.settle(rig.h.view)
	return rig


# Whether the ring, centred on point, would sit wholly inside the screen; if not, it is moved in.
func _fits(menu: ActionMenu, point: Vector2) -> bool:
	var half: Vector2 = menu.get_ring().size * 0.5
	var screen: Rect2 = Rect2(Vector2.ZERO, menu.get_viewport_rect().size)
	return screen.encloses(Rect2(point - half, half * 2.0))


# turn_input_cases.gd's Skirmisher effect: unit_id may move after acting.
func _give_second_move(session: CombatSession, unit_id: String) -> void:
	var skirmisher: SetPermission = SetPermission.new()
	skirmisher.permission = CombatValue.Permission.MAY_MOVE_AFTER_ACTING
	skirmisher.allow = true
	var definition: EffectDefinition = EffectDefinition.new()
	definition.trigger = EffectTerms.Trigger.ALWAYS
	definition.operations.assign([skirmisher])
	session.engine.register(EffectInstance.new(
			"effect:test_skirmisher", definition, EffectOwner.for_unit(unit_id, 0, PLAYER),
			Modifier.SourceKind.UNIT_TRAIT, "effect:test_skirmisher"
	))


static func _nearest_move_tile(session: CombatSession, unit_id: String) -> Vector2i:
	var own: Vector2i = session.state.tile_of(unit_id)
	var nearest: Vector2i = own
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		var distance: int = session.state.grid.distance(tile, own)
		if distance > 0 and (
				nearest == own or distance < session.state.grid.distance(nearest, own)
		):
			nearest = tile
	return nearest


static func _unit_of_type(session: CombatSession, label: String) -> String:
	for unit_id: String in session.state.units_of(PLAYER):
		if session.describe(unit_id).contains("(%s)" % [label]):
			return unit_id
	return ""


func _press(action: StringName) -> void:
	_hold(action, true)
	_hold(action, false)


func _hold(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = is_down
	_root.get_viewport().push_input(event, true)
