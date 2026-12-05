# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     screen_actions_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The out-of-battle screens' actions, for tests/ui/input: project.godot binds ready_toggle (R,
## pad Y), team_panel (Tab, pad X), open_army (U, pad L3) and open_heirlooms (H, pad R3), each by
## physical key; and [ScreenHints] answers the paused tree with its paused actions, the pause
## menu's Menu tap (open_menu) among them.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

# Each action's physical key and pad button, as project.godot binds them.
const BINDINGS: Dictionary[StringName, Array] = {
	&"ready_toggle": [KEY_R, JOY_BUTTON_Y],
	&"team_panel": [KEY_TAB, JOY_BUTTON_X],
	&"open_army": [KEY_U, JOY_BUTTON_LEFT_STICK],
	&"open_heirlooms": [KEY_H, JOY_BUTTON_RIGHT_STICK],
}

const PAUSED_ACTIONS: Array[StringName] = [
	&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"open_menu",
]

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_test_bindings()
	_test_paused_actions()


func _test_bindings() -> void:
	for action: StringName in BINDINGS:
		var key: Key = BINDINGS[action][0]
		var button: JoyButton = BINDINGS[action][1]
		var has_key: bool = false
		var has_button: bool = false
		var events: Array[InputEvent] = []
		if InputMap.has_action(action):
			events = InputMap.action_get_events(action)
		for event: InputEvent in events:
			var key_event: InputEventKey = event as InputEventKey
			if key_event != null and key_event.physical_keycode == key:
				has_key = true
			var pad_event: InputEventJoypadButton = event as InputEventJoypadButton
			if pad_event != null and pad_event.button_index == button:
				has_button = true
		_check.call("input map: %s is bound to %s and pad button %d" % [
			action, OS.get_keycode_string(key), button,
		], (
				has_key and has_button and events.size() == 2
				and ProjectSettings.has_setting("input/%s" % [action])
		), "%d events" % [events.size()])


# A ScreenHints in the tree, its context set: while the tree is paused it reads PAUSED and lists
# the paused actions, open_menu last.
func _test_paused_actions() -> void:
	var hints: ScreenHints = ScreenHints.new()
	hints.actions = {&"MAP": PackedStringArray(["ui_accept"])}
	hints.context = &"MAP"
	_root.add_child(hints)
	var tree: SceneTree = _root.get_tree()
	var was_paused: bool = tree.paused
	tree.paused = true
	var paused_context: StringName = hints.get_hint_context()
	var live: Array[StringName] = hints.get_live_actions()
	tree.paused = was_paused
	var unpaused: Array[StringName] = [&"ui_accept"]
	_check.call("screen hints: the paused tree reads PAUSED, its actions ending with open_menu", (
			paused_context == ScreenHints.PAUSED_CONTEXT and live == PAUSED_ACTIONS
			and hints.get_live_actions() == unpaused
	), "%s %s" % [paused_context, live])
	_root.remove_child(hints)
	hints.free()
