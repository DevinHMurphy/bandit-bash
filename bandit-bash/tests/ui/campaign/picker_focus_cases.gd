# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     picker_focus_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The shared pickers' focus order (PickerFocus), by arrow keys and by d-pad, and by Tab: a
## UnitPicker of two columns with one greyed unit steps along a line and stops at its ends, steps
## to the nearest pickable row above or below, skips the greyed one, reaches Back from the last
## line and returns to that line's first row; Enter or A picks the focused unit. A WeaponPicker's
## column keeps a showing default a stop and skips a refused weapon; A picks the default.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const UNIT_PICKER_SCENE: String = "res://ui/campaign/pickers/unit_picker.tscn"
const WEAPON_PICKER_SCENE: String = "res://ui/campaign/pickers/weapon_picker.tscn"
const DEVICES: PackedStringArray = ["key", "pad"]
# What Back reads as in a walk's list of stops.
const BACK: String = "Back"

var _check: Callable
var _root: Window = null
var _picked: String = ""


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the pickers are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	for device: String in DEVICES:
		_test_unit_grid(device)
		_test_weapon_column(device)
	_test_tab_order()


# Rows a, b / c (greyed), d / e, then Back.
func _test_unit_grid(device: String) -> void:
	var picker: UnitPicker = _unit_picker()
	var walk: PackedStringArray = [_focused(picker)]
	for way: String in ["left", "up", "right", "right", "down", "left", "down", "down", "up"]:
		_press(device, way)
		walk.append(_focused(picker))
	_check.call("pickers %s: the unit grid steps along lines and across them, skipping the greyed" % [
		device,
	], (
			walk == PackedStringArray(["a", "a", "a", "b", "b", "d", "d", "e", BACK, "e"])
	), " → ".join(walk))
	_press(device, "up")
	_press(device, "left")
	_press(device, "accept")
	_check.call("pickers %s: accept picks the focused unit" % [device], (
			_focused(picker) == "d" and _picked == "d"
	), "%s, picked '%s'" % [_focused(picker), _picked])
	_remove(picker)


# Rows: a showing default, a weapon, a refused one; then Back.
func _test_weapon_column(device: String) -> void:
	var picker: WeaponPicker = _weapon_picker()
	var walk: PackedStringArray = [_focused(picker)]
	for way: String in ["down", "down", "down", "up", "up", "up"]:
		_press(device, way)
		walk.append(_focused(picker))
	_press(device, "accept")
	_check.call("pickers %s: the weapon column stops on the default, skips the refused one" % [
		device,
	], (
			walk == PackedStringArray(["default", "sword", BACK, BACK, "sword", "default", "default"])
			and _picked == "default"
	), "%s; picked '%s'" % [" → ".join(walk), _picked])
	_remove(picker)


func _test_tab_order() -> void:
	var picker: UnitPicker = _unit_picker()
	var walk: PackedStringArray = [_focused(picker)]
	for _step: int in 5:
		_press_key(KEY_TAB)
		walk.append(_focused(picker))
	_check.call("pickers: Tab follows the reading order, the greyed unit skipped, Back last", (
			walk == PackedStringArray(["a", "b", "d", "e", BACK, BACK])
	), " → ".join(walk))
	_remove(picker)


# --- Helpers -----------------------------------------------------------------------------------


func _unit_picker() -> UnitPicker:
	var picker: UnitPicker = (load(UNIT_PICKER_SCENE) as PackedScene).instantiate() as UnitPicker
	picker.columns = 2
	_root.add_child(picker)
	var entries: Array[UnitPickEntry] = []
	for id: String in ["a", "b", "c", "d", "e"]:
		var refusal: String = "the commander never leaves the army" if id == "c" else ""
		entries.append(UnitPickEntry.new(id, "", id.to_upper(), "Lv 1", refusal))
	picker.show_units(entries)
	picker.unit_picked.connect(_on_picked)
	_picked = ""
	picker.focus_first()
	return picker


func _weapon_picker() -> WeaponPicker:
	var picker: WeaponPicker = (
			load(WEAPON_PICKER_SCENE) as PackedScene
	).instantiate() as WeaponPicker
	_root.add_child(picker)
	var shown: WeaponPickEntry = WeaponPickEntry.new("default", "Simple Sword", "Mt 5")
	shown.is_default = true
	var entries: Array[WeaponPickEntry] = [
		shown,
		WeaponPickEntry.new("sword", "Arming Sword", "Mt 7"),
		WeaponPickEntry.new("lance", "Lance", "Mt 9", "it can't take this"),
	]
	picker.show_weapons(entries)
	picker.weapon_picked.connect(_on_picked)
	_picked = ""
	picker.focus_first()
	return picker


# The focused row's entry id in picker, "Back" for its Back button, else the focus's name.
func _focused(picker: Control) -> String:
	var focused: Control = _root.gui_get_focus_owner()
	if focused == null:
		return "none"
	if focused == picker.call(&"get_back_button"):
		return BACK
	if focused is UnitPickRow:
		return (focused as UnitPickRow).entry.id
	if focused is WeaponPickRow:
		return (focused as WeaponPickRow).entry.id
	return focused.name


func _press(device: String, way: String) -> void:
	var keys: Dictionary[String, Key] = {
		"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT,
		"accept": KEY_ENTER,
	}
	var pads: Dictionary[String, JoyButton] = {
		"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
		"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
		"accept": JOY_BUTTON_A,
	}
	if device == "key":
		_press_key(keys[way])
	else:
		_press_pad(pads[way])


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


func _remove(picker: Control) -> void:
	_root.remove_child(picker)
	picker.free()


func _on_picked(id: String) -> void:
	_picked = id
