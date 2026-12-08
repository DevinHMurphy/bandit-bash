# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     action_menu_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The radial action menu's cases for the ui/input suite ([ActionMenu], CActionMenu6), on a menu
## opened alone from a hand-built [ActionMenu.Request]: each wedge legal or greyed with its
## reason, shown when pointed; each letter key, Cancel, mouse pointing and clicks, the pad's
## stick, d-pad and A; Peek (fast_forward) fading the ring to 15% and holding the letters; the
## Staff wedge in Attack's slot; the Item wedge's stand-in; the key chips beside the wedges; and
## the opening and peek motion under normal, reduced and instant motion, stepped by hand as the
## cases run inside one frame.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")

const ATTACK: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ATTACK
const STAFF: TurnInputModel.ActionKind = TurnInputModel.ActionKind.STAFF
const WAIT: TurnInputModel.ActionKind = TurnInputModel.ActionKind.WAIT
const USE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.USE
const RUNE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.RUNE
const ITEM: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ITEM
const SHOVE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.SHOVE
const DEMOLISH: TurnInputModel.ActionKind = TurnInputModel.ActionKind.DEMOLISH

# The request's greyed wedges and their reasons: drafts and the game's own, as the menu shows them.
const REFUSALS: Dictionary[TurnInputModel.ActionKind, String] = {
	USE: TurnInputModel.NO_USE_REASON,
	RUNE: TurnInputModel.NO_RUNE_REASON,
	ITEM: TurnInputModel.EMPTY_POUCH_REASON,
	SHOVE: "A foe must be Exposed.",
	DEMOLISH: TurnInputModel.NO_BREAKABLE_REASON,
}

# The Motion autoload.
const MOTION_PATH: NodePath = ^"/root/Motion"

# A step long enough to end every menu tween at normal speed, and one too short to end any but an
# instant one. Units: seconds.
const LONG_STEP: float = 1.0
const SHORT_STEP: float = 0.001

# A wedge scale this small counts as popped in from nothing.
const NEAR_ZERO: float = 0.01

var _check: Callable
var _root: Node = null
var _layer: CanvasLayer = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the menu is added and input is pushed.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_layer = CanvasLayer.new()
	_root.add_child(_layer)
	_test_wedges()
	_test_letters()
	_test_mouse()
	_test_pad()
	_test_peek()
	_test_staff_and_item()
	_test_motion()
	_layer.free()


# Attack and Wait legal, the rest greyed with the request's reasons; pointing a greyed wedge shows
# its reason beside it, a legal one none; the chips sit outside the wedges with their letters.
func _test_wedges() -> void:
	var menu: ActionMenu = _open(_request())
	var wrong: PackedStringArray = []
	for slot: int in ActionWedge.SLOT_COUNT:
		var wedge: ActionWedge = menu.get_wedges()[slot]
		var kind: int = ActionMenu.SLOT_KINDS[slot]
		var legal: bool = slot == ActionMenu.Slot.CANCEL or kind in [ATTACK, WAIT]
		var reason: String = "" if legal else REFUSALS.get(kind, "")
		if menu.is_legal(slot) != legal or wedge.is_greyed != (not legal):
			wrong.append("slot %d legal %s" % [slot, menu.is_legal(slot)])
		if menu.reason_of(slot) != reason:
			wrong.append("slot %d reason '%s'" % [slot, menu.reason_of(slot)])
		menu.point(slot)
		if menu.get_shown_reason() != reason:
			wrong.append("slot %d shows '%s'" % [slot, menu.get_shown_reason()])
	_check.call("action menu: each wedge legal or greyed, a greyed one's reason shown pointed", (
			wrong.is_empty()
	), "; ".join(wrong))

	var chips: PackedStringArray = []
	for slot: int in ActionWedge.SLOT_COUNT:
		var wedge: ActionWedge = menu.get_wedges()[slot]
		var chip: ActionKeyChip = wedge.get_chip()
		var distance: float = (chip.position + chip.size * 0.5).distance_to(wedge.get_centre())
		if chip.action != ActionMenu.KEY_ACTIONS[slot] or distance <= wedge.outer_radius:
			chips.append("slot %d: %s at %.1f" % [slot, chip.action, distance])
	var letters: PackedStringArray = []
	for slot: int in ActionWedge.SLOT_COUNT:
		if slot != ActionMenu.Slot.CANCEL:
			letters.append(menu.get_wedges()[slot].get_chip().get_key_text())
	_check.call("action menu: each wedge's key chip sits beside it, outside the ring", (
			chips.is_empty() and "".join(letters) == "AUWVISD"
	), "%s; letters %s" % ["; ".join(chips), letters])
	menu.free()


# Each letter acts at once: a legal wedge's confirms its option, a greyed one's points at it and
# shows why, confirming nothing; Cancel's wedge cancels; with no wedge pointed accept does nothing.
func _test_letters() -> void:
	var wrong: PackedStringArray = []
	for slot: int in ActionWedge.SLOT_COUNT:
		if slot == ActionMenu.Slot.CANCEL:
			continue
		var menu: ActionMenu = _open(_request())
		var seen: Array = []
		menu.confirmed.connect(func(result: Variant) -> void: seen.append(result))
		_press(ActionMenu.KEY_ACTIONS[slot])
		var kind: int = ActionMenu.SLOT_KINDS[slot]
		if menu.is_legal(slot):
			var option: TurnInputModel.ActionOption = null
			if seen.size() == 1:
				option = seen[0] as TurnInputModel.ActionOption
			if option == null or option.kind != kind:
				wrong.append("%s confirmed %s" % [ActionMenu.KEY_ACTIONS[slot], seen])
		elif not seen.is_empty() or menu.get_pointed() != slot or (
				menu.get_shown_reason().is_empty()
		):
			wrong.append("%s on a greyed wedge: confirmed %s, pointed %d" % [
				ActionMenu.KEY_ACTIONS[slot], seen, menu.get_pointed(),
			])
		menu.free()
	_check.call("action menu: each letter acts at once, or shows a greyed wedge's reason", (
			wrong.is_empty()
	), "; ".join(wrong))

	var menu: ActionMenu = _open(_request())
	var cancels: Array[bool] = []
	var confirms: Array = []
	menu.cancelled.connect(func() -> void: cancels.append(true))
	menu.confirmed.connect(func(result: Variant) -> void: confirms.append(result))
	_press(&"ui_accept")
	var idle_accept: bool = confirms.is_empty() and cancels.is_empty()
	menu.choose(ActionMenu.Slot.CANCEL)
	_check.call("action menu: accept with nothing pointed does nothing; Cancel's wedge cancels", (
			idle_accept and cancels.size() == 1 and confirms.is_empty()
	), "accept idle %s, cancels %d" % [idle_accept, cancels.size()])
	menu.free()


# The mouse over a wedge points at it (a greyed one's reason shows); a click on a legal one
# confirms, on Cancel cancels.
func _test_mouse() -> void:
	var menu: ActionMenu = _open(_request())
	var confirms: Array = []
	var cancels: Array[bool] = []
	menu.confirmed.connect(func(result: Variant) -> void: confirms.append(result))
	menu.cancelled.connect(func() -> void: cancels.append(true))
	var shove: int = ActionMenu.Slot.SHOVE
	_hover(_middle_of(menu, shove))
	var greyed_shown: bool = menu.get_pointed() == shove and not menu.get_shown_reason().is_empty()
	_click(_middle_of(menu, shove))
	var greyed_inert: bool = confirms.is_empty()
	_hover(_middle_of(menu, ActionMenu.Slot.WAIT))
	var pointed_wait: bool = menu.get_pointed() == ActionMenu.Slot.WAIT
	_click(_middle_of(menu, ActionMenu.Slot.WAIT))
	var option: TurnInputModel.ActionOption = null
	if confirms.size() == 1:
		option = confirms[0] as TurnInputModel.ActionOption
	_check.call("action menu: the mouse points wedges, a click on a legal one confirms", (
			greyed_shown and greyed_inert and pointed_wait
			and option != null and option.kind == WAIT
	), "greyed %s %s, Wait pointed %s, confirmed %s" % [
		greyed_shown, greyed_inert, pointed_wait, confirms,
	])
	menu.free()
	menu = _open(_request())
	menu.cancelled.connect(func() -> void: cancels.append(true))
	_click(_middle_of(menu, ActionMenu.Slot.CANCEL))
	_check.call("action menu: a click on Cancel's wedge cancels", cancels.size() == 1)
	menu.free()


# The left stick points at the wedge it leans toward (a push under the deadzone points nothing);
# two d-pad arrows held together point at a diagonal; A chooses the pointed wedge.
func _test_pad() -> void:
	var menu: ActionMenu = _open(_request())
	var confirms: Array = []
	menu.confirmed.connect(func(result: Variant) -> void: confirms.append(result))
	_stick(Vector2(0.3, 0.0))
	var under: int = menu.get_pointed()
	_stick(Vector2(1.0, 0.0))
	var right: int = menu.get_pointed()
	_stick(Vector2(-0.8, -0.8))
	var up_left: int = menu.get_pointed()
	_stick(Vector2.ZERO)
	_pad_dpad(JOY_BUTTON_DPAD_DOWN, true)
	_pad_dpad(JOY_BUTTON_DPAD_RIGHT, true)
	var down_right: int = menu.get_pointed()
	_pad_dpad(JOY_BUTTON_DPAD_DOWN, false)
	_pad_dpad(JOY_BUTTON_DPAD_RIGHT, false)
	_pad_dpad(JOY_BUTTON_DPAD_UP, true)
	_pad_dpad(JOY_BUTTON_DPAD_UP, false)
	var up: int = menu.get_pointed()
	_pad_button(JOY_BUTTON_A)
	var option: TurnInputModel.ActionOption = null
	if confirms.size() == 1:
		option = confirms[0] as TurnInputModel.ActionOption
	_check.call("action menu: the stick and d-pad point wedges, A chooses the pointed one", (
			under == -1
			and right == ActionMenu.Slot.WAIT
			and up_left == ActionMenu.Slot.DEMOLISH
			and down_right == ActionMenu.Slot.RUNE
			and up == ActionMenu.Slot.ATTACK
			and option != null and option.kind == ATTACK
	), "under %d, right %d, up-left %d, down-right %d, up %d, confirmed %s" % [
		under, right, up_left, down_right, up, confirms,
	])
	menu.free()


# fast_forward held fades the ring to peek_alpha (15%) and the letters do nothing; let go, the ring
# comes back and the letters act again.
func _test_peek() -> void:
	var menu: ActionMenu = _open(_request())
	_finish_tweens(LONG_STEP)
	var confirms: Array = []
	menu.confirmed.connect(func(result: Variant) -> void: confirms.append(result))
	_hold(&"fast_forward", true)
	_finish_tweens(LONG_STEP)
	var peeking: bool = menu.is_peeking()
	var faded: float = menu.get_ring().modulate.a
	_press(&"menu_wait")
	var held_back: bool = confirms.is_empty()
	_hold(&"fast_forward", false)
	_finish_tweens(LONG_STEP)
	var back: float = menu.get_ring().modulate.a
	_press(&"menu_wait")
	_check.call("action menu: Peek fades the ring to 15% and holds the letters until let go", (
			peeking and is_equal_approx(faded, menu.peek_alpha) and is_equal_approx(faded, 0.15)
			and held_back and not menu.is_peeking() and is_equal_approx(back, 1.0)
			and confirms.size() == 1
	), "peeking %s, alpha %.2f then %.2f, held %s, confirms %d" % [
		peeking, faded, back, held_back, confirms.size(),
	])
	menu.free()


# A held Block or heal staff puts Staff in Attack's slot, on A; a Pouch with nothing usable now
# still opens from a legal Item wedge (a stand-in option, its panel says why).
func _test_staff_and_item() -> void:
	var request: ActionMenu.Request = _request()
	request.options.assign([TurnInputModel.ActionOption.new(STAFF), _option(WAIT)])
	request.refusals.erase(ITEM)
	request.is_staff_held = true
	request.is_pouch_filled = true
	var menu: ActionMenu = _open(request)
	var confirms: Array = []
	menu.confirmed.connect(func(result: Variant) -> void: confirms.append(result))
	var label: String = menu.get_wedges()[ActionMenu.Slot.ATTACK].label_text
	var staff_slot: int = menu.slot_of(STAFF)
	var attack_slot: int = menu.slot_of(ATTACK)
	_press(&"menu_attack")
	var option: TurnInputModel.ActionOption = null
	if confirms.size() == 1:
		option = confirms[0] as TurnInputModel.ActionOption
	_check.call("action menu: with a staff held, Staff takes Attack's slot and A", (
			staff_slot == ActionMenu.Slot.ATTACK and attack_slot == -1
			and label == TurnInputModel.ACTION_LABELS[STAFF]
			and option != null and option.kind == STAFF
	), "staff %d, attack %d, label %s, confirmed %s" % [staff_slot, attack_slot, label, confirms])
	var item_legal: bool = menu.is_legal(ActionMenu.Slot.ITEM)
	menu.free()
	_check.call("action menu: a filled Pouch's Item wedge is legal", item_legal)


# The opening: normal grows the plate from 60% and pops the wedges from nothing; reduced only
# fades (no scale); instant ends both in the first step. Peek under reduced fades the ring.
func _test_motion() -> void:
	var motion: Node = _root.get_node_or_null(MOTION_PATH)
	if motion == null:
		_check.call("action menu motion: the Motion autoload is loaded", false)
		return
	var was_instant: bool = motion.get(&"instant")
	var was_reduced: bool = motion.get(&"reduced")
	var rows: PackedStringArray = []
	for mode: String in ["normal", "reduced", "instant"]:
		motion.set(&"instant", mode == "instant")
		motion.set(&"reduced", mode == "reduced")
		var menu: ActionMenu = _open(_request())
		var ring: ActionRing = menu.get_ring()
		var wedge: ActionWedge = menu.get_wedges()[ActionMenu.Slot.WAIT]
		# Godot keeps a scale of zero at a hair above it.
		var grows: bool = is_equal_approx(ring.plate_scale, 0.6) and wedge.scale.x < NEAR_ZERO
		var fades: bool = (
				is_equal_approx(ring.plate_scale, 1.0) and is_equal_approx(wedge.scale.x, 1.0)
		)
		_finish_tweens(SHORT_STEP)
		var ended_early: bool = is_equal_approx(ring.modulate.a, 1.0)
		_finish_tweens(LONG_STEP)
		var done: bool = (
				is_equal_approx(ring.modulate.a, 1.0) and is_equal_approx(ring.plate_scale, 1.0)
				and wedge.scale.is_equal_approx(Vector2.ONE)
		)
		rows.append("%s: grows %s, fades only %s, ends early %s, done %s" % [
			mode, grows, fades, ended_early, done,
		])
		menu.free()
	motion.set(&"instant", was_instant)
	motion.set(&"reduced", was_reduced)
	var expected: PackedStringArray = [
		"normal: grows true, fades only false, ends early false, done true",
		"reduced: grows false, fades only true, ends early false, done true",
		"instant: grows true, fades only false, ends early true, done true",
	]
	_check.call("action menu motion: normal grows and pops, reduced fades, instant ends at once", (
			rows == expected
	), " | ".join(rows))


# --- Helpers ---------------------------------------------------------------------------------


# Attack and Wait legal; Use, Rune, Item, Shove and Demolish greyed with REFUSALS.
func _request() -> ActionMenu.Request:
	var request: ActionMenu.Request = ActionMenu.Request.new()
	request.options.assign([_option(ATTACK), _option(WAIT)])
	request.refusals = REFUSALS.duplicate()
	return request


func _option(kind: TurnInputModel.ActionKind) -> TurnInputModel.ActionOption:
	var option: TurnInputModel.ActionOption = TurnInputModel.ActionOption.new(kind)
	option.label = TurnInputModel.ACTION_LABELS[kind]
	return option


# A menu on the layer, opened on request and focused, as the panel host opens one.
func _open(request: ActionMenu.Request) -> ActionMenu:
	var menu: ActionMenu = MENU_SCENE.instantiate()
	_layer.add_child(menu)
	menu.open_with(request)
	menu.focus_first()
	return menu


# Where the middle of slot's wedge is on screen.
func _middle_of(menu: ActionMenu, slot: int) -> Vector2:
	var wedge: ActionWedge = menu.get_wedges()[slot]
	var middle: float = (wedge.inner_radius + wedge.outer_radius) * 0.5
	return wedge.get_global_transform() * (wedge.get_centre() + wedge.get_direction() * middle)


# Steps every running tween by seconds, as frames would.
func _finish_tweens(seconds: float) -> void:
	for tween: Tween in _root.get_tree().get_processed_tweens():
		if tween.is_valid():
			tween.custom_step(seconds)


func _press(action: StringName) -> void:
	_hold(action, true)
	_hold(action, false)


func _hold(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = is_down
	_root.get_viewport().push_input(event, true)


func _stick(value: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var push: InputEventJoypadMotion = InputEventJoypadMotion.new()
		push.axis = axis
		push.axis_value = value.x if axis == JOY_AXIS_LEFT_X else value.y
		_root.get_viewport().push_input(push, true)


func _pad_dpad(button: JoyButton, is_down: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = is_down
	_root.get_viewport().push_input(event, true)


func _pad_button(button: JoyButton) -> void:
	_pad_dpad(button, true)
	_pad_dpad(button, false)


func _hover(point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	_root.get_viewport().push_input(motion, true)


func _click(point: Vector2) -> void:
	_hover(point)
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.get_viewport().push_input(click, true)
