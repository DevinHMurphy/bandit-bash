# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     victory_modal_hint_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The victory modals' hint bar against their real moves, for the ui/campaign suite: with the
## overlay scene's own hint actions and labels, a [ControlHintBar] over the key heirloom picker
## (HEIRLOOM) and the leave dialog (CONFIRM) shows exactly the directions that move focus between
## the modal's choices, pressed by key and by an Xbox pad's d-pad; the key picker's are up and down,
## never the item pick's left and right. The picker's card is filled as
## [method KeyHeirloomPicker.open] fills it, without the CampaignService run it reads; the overlay,
## whose script names autoloads, is read from its scene, never run.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const OVERLAY_SCENE: String = "res://ui/campaign/victory/victory_overlay.tscn"
const PICKER_SCENE: PackedScene = preload("res://ui/campaign/victory/key_heirloom_picker.tscn")
const DIALOG_SCENE: PackedScene = preload("res://ui/campaign/victory/leave_confirm_dialog.tscn")
const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")
const ADAPTER_SCENE: PackedScene = preload("res://ui/battle/input/input_device_adapter.tscn")
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# Each direction's key and d-pad button, by the ui_* action they press.
const KEYS: Dictionary[StringName, Key] = {
	&"ui_up": KEY_UP, &"ui_down": KEY_DOWN, &"ui_left": KEY_LEFT, &"ui_right": KEY_RIGHT,
}
const PAD_BUTTONS: Dictionary[StringName, JoyButton] = {
	&"ui_up": JOY_BUTTON_DPAD_UP,
	&"ui_down": JOY_BUTTON_DPAD_DOWN,
	&"ui_left": JOY_BUTTON_DPAD_LEFT,
	&"ui_right": JOY_BUTTON_DPAD_RIGHT,
}

var _check: Callable
var _root: Window = null
var _actions: Dictionary[StringName, PackedStringArray] = {}
var _labels: Dictionary[String, String] = {}


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the modals are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_read_overlay_hints()
	_check.call("modal hints: the overlay scene's hint actions and labels load", (
			not _actions.is_empty() and not _labels.is_empty()
	), "%d contexts, %d labels" % [_actions.size(), _labels.size()])
	if _actions.is_empty():
		return
	var heirloom: HeirloomDefinition = _key_heirloom()
	var picker: KeyHeirloomPicker = PICKER_SCENE.instantiate()
	_root.add_child(picker)
	picker.visible = true
	if heirloom != null:
		picker.get_card().visible = true
		picker.get_card().show_heirloom(heirloom, heirloom.id, "")
	_check.call("modal hints: the key heirloom picker has its own context, not the item pick's", (
			picker.get_hint_context() == &"HEIRLOOM" and _actions.has(&"HEIRLOOM")
	), str(picker.get_hint_context()))
	var dialog: LeaveConfirmDialog = DIALOG_SCENE.instantiate()
	_root.add_child(dialog)
	for is_pad: bool in [false, true]:
		var adapter: InputDeviceAdapter = _begin_family(is_pad)
		var family: String = "pad" if is_pad else "keyboard"
		dialog.visible = false
		picker.visible = true
		_test_modal("the key heirloom picker", picker.get_hint_context(), [
			picker.get_card(), picker.get_back_button(),
		], adapter, family, PackedStringArray(["ui_down", "ui_up"]))
		picker.visible = false
		dialog.open(PackedStringArray(["Item pick"]))
		_test_modal("the leave dialog", &"CONFIRM", [
			dialog.get_stay_button(), dialog.get_leave_button(),
		], adapter, family, PackedStringArray(["ui_left", "ui_right"]))
		_end_family(adapter)
	for node: Node in [picker, dialog]:
		_root.remove_child(node)
		node.free()


# The bar over context's hints, drawn for adapter's family, shows exactly the directions that move
# focus between choices, which are expected, each with its key.
func _test_modal(
		modal: String,
		context: StringName,
		choices: Array[Control],
		adapter: InputDeviceAdapter,
		family: String,
		expected: PackedStringArray,
) -> void:
	var hints: ScreenHints = ScreenHints.new()
	hints.actions.assign(_actions)
	hints.context = context
	_root.add_child(hints)
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	_root.add_child(bar)
	bar.labels.assign(_labels)
	bar.controller = hints
	bar.device = adapter
	bar.refresh()
	var shown: PackedStringArray = []
	var unkeyed: PackedStringArray = []
	for action: StringName in bar.get_shown_actions():
		if not KEYS.has(action):
			continue
		shown.append(String(action))
		if not bar.get_markup().contains(bar.key_markup(action)):
			unkeyed.append(String(action))
	shown.sort()
	var moved: PackedStringArray = _moves(choices, family == "pad")
	_check.call("modal hints (%s): %s's %s hints show the directions its focus moves, %s" % [
		family, modal, context, "/".join(expected),
	], (
			shown == moved and moved == expected and unkeyed.is_empty()
	), "hints %s, moves %s, keys missing %s; bar '%s'" % [
		shown, moved, unkeyed, bar.get_text(),
	])
	for node: Node in [bar, hints]:
		_root.remove_child(node)
		node.free()


# The directions, pressed by key or d-pad from each of choices in turn, that move focus off it;
# sorted.
func _moves(choices: Array[Control], is_pad: bool) -> PackedStringArray:
	var moved: PackedStringArray = []
	for action: StringName in KEYS:
		for choice: Control in choices:
			choice.grab_focus()
			if is_pad:
				_press_pad(PAD_BUTTONS[action])
			else:
				_press_key(KEYS[action])
			if _root.gui_get_focus_owner() != choice:
				moved.append(String(action))
				break
	moved.sort()
	return moved


# The overlay scene's ScreenHints actions and ControlHintBar labels, read from its scene state.
func _read_overlay_hints() -> void:
	var scene: PackedScene = load(OVERLAY_SCENE) as PackedScene
	if scene == null:
		return
	var state: SceneState = scene.get_state()
	for node: int in state.get_node_count():
		var node_name: StringName = state.get_node_name(node)
		for property: int in state.get_node_property_count(node):
			var property_name: StringName = state.get_node_property_name(node, property)
			var value: Variant = state.get_node_property_value(node, property)
			if not value is Dictionary:
				continue
			var found: Dictionary = value
			if node_name == &"ScreenHints" and property_name == &"actions":
				_actions.assign(found)
			elif node_name == &"ControlHintBar" and property_name == &"labels":
				_labels.assign(found)


# A heirloom a Key combat can draw, the first in catalog order; null when none.
func _key_heirloom() -> HeirloomDefinition:
	for resource: Resource in EffectCatalog.index().all_of(EffectCatalog.Kind.HEIRLOOM):
		var heirloom: HeirloomDefinition = resource as HeirloomDefinition
		if heirloom != null and not heirloom is CurseDefinition and HeirloomDraw.TIERS.has(
				heirloom.tier
		):
			return heirloom
	return null


# An adapter drawing for keyboard and mouse, or for an Xbox pad, as the addon reports it.
func _begin_family(is_pad: bool) -> InputDeviceAdapter:
	var adapter: InputDeviceAdapter = ADAPTER_SCENE.instantiate()
	_root.add_child(adapter)
	var helper: Node = _root.get_node_or_null(HELPER_PATH)
	if helper == null:
		_check.call("modal hints: the Input Helper autoload is loaded", false)
	elif is_pad:
		helper.emit_signal(&"device_changed", "xbox", 0)
	return adapter


func _end_family(adapter: InputDeviceAdapter) -> void:
	var helper: Node = _root.get_node_or_null(HELPER_PATH)
	if helper != null and adapter.is_pad():
		helper.emit_signal(&"device_changed", "keyboard", -1)
	_root.remove_child(adapter)
	adapter.free()


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)
