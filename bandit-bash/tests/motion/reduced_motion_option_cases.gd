# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reduced_motion_option_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The Reduced motion row's cases for tests/motion/run_all.gd, through the real
## [code]SaveService[/code]: the Options row shows off, last of the toggles, and flips by keyboard
## (arrows and Enter), pad (A) and mouse, but Motion changes only on Apply, which writes it to
## [code]settings.json[/code], sets [code]Motion.reduced[/code] at once and emits
## [code]reduced_changed[/code] once; a restart reads it back and Motion follows the opened file at
## its next frame. The pause menu's panel shows the same row. Writes save files, so it runs only
## with a test user folder; it deletes [code]user://saves/[/code] before and after.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "motion"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const OPTIONS_SCENE: String = "res://ui/screens/options_screen.tscn"
const PAUSE_SCENE: String = "res://ui/common/pause_menu.tscn"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 3

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const LABEL: String = "Reduced motion"

var _check: Callable
var _root: Window = null
var _saves: Node = null
# Each reduced_changed value heard, in order.
var _heard: Array[bool] = []


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	Motion.follow_settings()
	Motion.reduced_changed.connect(_on_motion_reduced_changed)
	_test_keys_and_apply()
	_test_restart()
	_test_pad_and_mouse()
	_test_pause_menu_row()
	Motion.reduced_changed.disconnect(_on_motion_reduced_changed)
	_saves.call(&"save_settings", SettingsData.new())
	Motion.follow_settings()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The row shows off, after the unit inventory row with the Display heading between; down reaches
# it and Enter turns it on, but Motion waits for Apply; Apply (Enter) saves it, sets Motion at once
# and is heard once.
func _test_keys_and_apply() -> void:
	var options: Control = _add(OPTIONS_SCENE)
	var panel: OptionsPanel = options.get_node(^"%OptionsPanel") as OptionsPanel
	var above: SettingToggle = panel.get_node(^"%UnitInventoryToggle") as SettingToggle
	var toggle: SettingToggle = panel.get_node(^"%ReducedMotionToggle") as SettingToggle
	var shown_off: bool = not toggle.is_on() and toggle.get_button().text == LABEL
	var heading: Node = above.get_parent().get_child(above.get_index() + 1)
	var below: bool = (
			toggle.get_index() == above.get_index() + 2 and heading.name == "DisplayHeading"
	)
	above.get_button().grab_focus()
	_press_key(KEY_DOWN)
	var reached: bool = toggle.get_button().has_focus()
	_press_key(KEY_ENTER)
	var waits: bool = toggle.is_on() and not Motion.reduced and _heard.is_empty()
	(panel.get_node(^"%ApplyButton") as Button).grab_focus()
	_press_key(KEY_ENTER)
	var saved: bool = is_same(_saved_core().get(SettingsData.REDUCED_MOTION_KEY), true)
	_check.call("reduced motion option (keys): off, under the unit inventory; Enter flips it", (
			shown_off and below and reached and waits
	), "off %s, below %s, reached %s, waits for Apply %s" % [shown_off, below, reached, waits])
	_check.call("reduced motion option: Apply saves it, sets Motion at once, signals once", (
			saved and Motion.reduced and _heard == [true]
	), "saved %s, reduced %s, heard %s" % [saved, Motion.reduced, _heard])
	_remove(options)


# Closed and opened again, the file reads back on; Motion, set off by hand, takes it at its next
# frame.
func _test_restart() -> void:
	_saves.call(&"close_save_file")
	Motion.reduced = false
	_heard.clear()
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var settings: SettingsData = _saves.get(&"settings")
	Motion.notification(Node.NOTIFICATION_PROCESS)
	_check.call("reduced motion option: on reloads after a restart, and Motion follows it", (
			settings.is_reduced_motion_on and Motion.reduced and _heard == [true]
	), "loaded %s, reduced %s, heard %s" % [settings.is_reduced_motion_on, Motion.reduced, _heard])


# A pad's A on the row turns it off and A on Apply applies it; a click turns it on and a click on
# Apply applies that.
func _test_pad_and_mouse() -> void:
	_heard.clear()
	var options: Control = _add(OPTIONS_SCENE)
	var panel: OptionsPanel = options.get_node(^"%OptionsPanel") as OptionsPanel
	var toggle: SettingToggle = panel.get_node(^"%ReducedMotionToggle") as SettingToggle
	var apply: Button = panel.get_node(^"%ApplyButton") as Button
	var shown_on: bool = toggle.is_on()
	toggle.get_button().grab_focus()
	_press_pad(JOY_BUTTON_A)
	var pad_off: bool = not toggle.is_on() and Motion.reduced
	apply.grab_focus()
	_press_pad(JOY_BUTTON_A)
	_check.call("reduced motion option (pad): A flips it off; A on Apply turns Motion's off", (
			shown_on and pad_off and not Motion.reduced and _heard == [false]
	), "on %s, off %s, heard %s" % [shown_on, pad_off, _heard])
	_click(toggle.get_button())
	var mouse_on: bool = toggle.is_on()
	_click(apply)
	_check.call("reduced motion option (mouse): a click flips it on, Apply's click applies it", (
			mouse_on and Motion.reduced and _heard == [false, true]
	), "on %s, heard %s" % [mouse_on, _heard])
	_remove(options)


# The pause menu's Options shows the same row, with the same words and state.
func _test_pause_menu_row() -> void:
	var options: Control = _add(OPTIONS_SCENE)
	var screen_panel: OptionsPanel = options.get_node(^"%OptionsPanel") as OptionsPanel
	var screen_row: SettingToggle = screen_panel.get_node(^"%ReducedMotionToggle") as SettingToggle
	var scene: PackedScene = load(PAUSE_SCENE)
	var menu: PauseMenu = scene.instantiate() as PauseMenu
	_root.add_child(menu)
	menu.open_as(PauseMenu.Role.HOST)
	menu.open_options()
	var pause_row: SettingToggle = menu.get_options_panel().get_node(
			^"%ReducedMotionToggle"
	) as SettingToggle
	_check.call("reduced motion option: the pause menu's panel shows the same row", (
			pause_row != null
			and pause_row.get_button().text == screen_row.get_button().text
			and pause_row.hint_text == screen_row.hint_text
			and pause_row.is_on() == screen_row.is_on()
			and pause_row.is_visible_in_tree()
	))
	menu.close()
	_remove(menu)
	_remove(options)


func _saved_core() -> Dictionary:
	var folder: String = _saves.call(&"get_save_file_dir", SAVE_NUMBER)
	var envelope: Dictionary = SaveFile.read(folder + SettingsData.FILE_NAME).envelope
	var core: Dictionary = envelope.get(SaveFile.KEY_CORE, {})
	return core


func _add(path: String) -> Control:
	var scene: PackedScene = load(path)
	var screen: Control = scene.instantiate()
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	_lay_out(screen)
	return screen


func _remove(screen: Node) -> void:
	_root.remove_child(screen)
	screen.free()


# Sorts the containers under node twice, parents first, as a frame's deferred sort would.
func _lay_out(node: Node) -> void:
	for _pass: int in 2:
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)


func _click(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.push_input(click, true)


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


func _on_motion_reduced_changed(is_reduced: bool) -> void:
	_heard.append(is_reduced)
