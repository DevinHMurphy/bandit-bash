# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_inventory_option_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 3, 2026
# ==============================================================================

extends RefCounted
## The "Show inventory on units" setting's screen cases (RF-074) for the ui/display suite, through
## the real [code]SaveService[/code]: the Options row shows off by default, sits under the opening
## swap, and flips by keyboard (arrows and Enter), by pad (d-pad and A) and by mouse; Apply writes
## it to [code]settings.json[/code] and a restart reads it back. In a battle, the pause menu's copy
## of Options flips it: opened as the host, the tokens show their slots at the layer's next frame
## and hide them when it is turned off; opened solo, the tree paused, they show once it closes.[br]
## Writes save files, so it runs only with a test user folder; it deletes
## [code]user://saves/[/code] before and after. Autoloads are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const OPTIONS_SCENE: String = "res://ui/screens/options_screen.tscn"
const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 2

# Any fixed run seed.
const RUN_SEED: int = 0x1A27

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null
var _saves: Node = null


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
	_test_keys()
	_test_pad_and_mouse()
	_test_pause_menu_in_battle()
	_saves.call(&"save_settings", SettingsData.new())
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# Options shows the row off, under the opening swap: down from the opening swap reaches it, Enter
# turns it on, and Apply (Enter) writes it; a restart reads it back on.
func _test_keys() -> void:
	var options: Control = _add(OPTIONS_SCENE)
	var panel: OptionsPanel = options.get_node(^"%OptionsPanel") as OptionsPanel
	var swap: SettingToggle = panel.get_node(^"%OpeningSwapToggle") as SettingToggle
	var toggle: SettingToggle = panel.get_node(^"%UnitInventoryToggle") as SettingToggle
	var label: String = toggle.get_button().text
	var shown_off: bool = not toggle.is_on() and label == "Show inventory on units"
	var below: bool = toggle.get_index() == swap.get_index() + 1
	swap.get_button().grab_focus()
	_press_key(KEY_DOWN)
	var reached: bool = toggle.get_button().has_focus()
	_press_key(KEY_ENTER)
	var flipped: bool = toggle.is_on()
	(panel.get_node(^"%ApplyButton") as Button).grab_focus()
	_press_key(KEY_ENTER)
	_remove(options)
	var saved: bool = is_same(_saved_core().get(SettingsData.UNIT_INVENTORY_KEY), true)
	_saves.call(&"close_save_file")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var settings: SettingsData = _saves.get(&"settings")
	_check.call("unit inventory option (keys): off, under the opening swap; Enter, Apply saves", (
			shown_off and below and reached and flipped and saved
	), "off %s, below %s, reached %s, flipped %s, saved %s" % [
		shown_off, below, reached, flipped, saved,
	])
	_check.call("unit inventory option: on reloads after a restart", (
			settings.is_unit_inventory_shown
	))


# A pad's A on the focused row turns it off, down twice passes the Reduced motion row to Apply and
# A there saves it; a mouse click turns it on and a click on Apply saves that.
func _test_pad_and_mouse() -> void:
	var options: Control = _add(OPTIONS_SCENE)
	var panel: OptionsPanel = options.get_node(^"%OptionsPanel") as OptionsPanel
	var toggle: SettingToggle = panel.get_node(^"%UnitInventoryToggle") as SettingToggle
	var apply: Button = panel.get_node(^"%ApplyButton") as Button
	var shown_on: bool = toggle.is_on()
	toggle.get_button().grab_focus()
	_press_pad(JOY_BUTTON_A)
	var pad_off: bool = not toggle.is_on()
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	var pad_to_apply: bool = apply.has_focus()
	apply.grab_focus()
	_press_pad(JOY_BUTTON_A)
	var pad_saved: bool = is_same(_saved_core().get(SettingsData.UNIT_INVENTORY_KEY), false)
	_check.call("unit inventory option (pad): A flips it off, down twice reaches Apply, A saves", (
			shown_on and pad_off and pad_to_apply and pad_saved
	), "on %s, off %s, to Apply %s, saved %s" % [shown_on, pad_off, pad_to_apply, pad_saved])
	_click(toggle.get_button())
	var mouse_on: bool = toggle.is_on()
	_click(apply)
	var mouse_saved: bool = is_same(_saved_core().get(SettingsData.UNIT_INVENTORY_KEY), true)
	var settings: SettingsData = _saves.get(&"settings")
	_check.call("unit inventory option (mouse): a click flips it on, a click on Apply saves it", (
			mouse_on and mouse_saved and settings.is_unit_inventory_shown
	), "on %s, saved %s" % [mouse_on, mouse_saved])
	_saves.call(&"save_settings", SettingsData.new())
	_remove(options)


# A new solo run's battle, the setting off: its tokens show no slots. The pause menu opened as the
# host shows Options in its place; accept on the row and Apply turn it on, and at the layer's next
# frame every token shows its slots; turned off the same way, they hide.
func _test_pause_menu_in_battle() -> void:
	var screen: Node = _open_battle()
	if screen == null:
		return
	var view: BattleView = screen.call(&"get_view")
	var layer: UnitInfoLayer = view.get_info_layer()
	var menu: PauseMenu = screen.get_node(^"PauseMenu") as PauseMenu
	var first_off: bool = not layer.is_items_shown() and not _any_slots_shown(view)
	menu.open_as(PauseMenu.Role.HOST)
	menu.open_options()
	var panel: OptionsPanel = menu.get_options_panel()
	var toggle: SettingToggle = panel.get_node(^"%UnitInventoryToggle") as SettingToggle
	toggle.get_button().grab_focus()
	_press_key(KEY_ENTER)
	var before_apply: bool = not layer.is_items_shown()
	(panel.get_node(^"%ApplyButton") as Button).grab_focus()
	_press_key(KEY_ENTER)
	layer.notification(Node.NOTIFICATION_PROCESS)
	var shown: bool = layer.is_items_shown() and _all_slots_shown(view)
	_check.call("unit inventory option (pause menu): Apply shows the slots on the open battle", (
			first_off and toggle.is_on() and before_apply and shown
	), "off at first %s, waits for Apply %s, shown %s" % [first_off, before_apply, shown])
	toggle.get_button().grab_focus()
	_press_key(KEY_ENTER)
	(panel.get_node(^"%ApplyButton") as Button).grab_focus()
	_press_key(KEY_ENTER)
	layer.notification(Node.NOTIFICATION_PROCESS)
	_check.call("unit inventory option (pause menu): off again, the tokens are as they were", (
			not layer.is_items_shown() and not _any_slots_shown(view)
	))
	menu.close()
	_test_solo_menu_in_battle(menu, layer, view)
	screen.free()


# The solo pause menu over the same battle, the tree paused beneath: its Options turn the setting
# on and Apply saves it, but the board, paused with the tree, shows no slots until the menu closes;
# then, at the layer's first frame, every token shows them.
func _test_solo_menu_in_battle(menu: PauseMenu, layer: UnitInfoLayer, view: BattleView) -> void:
	menu.open_as(PauseMenu.Role.SOLO)
	menu.open_options()
	var panel: OptionsPanel = menu.get_options_panel()
	var toggle: SettingToggle = panel.get_node(^"%UnitInventoryToggle") as SettingToggle
	toggle.get_button().grab_focus()
	_press_key(KEY_ENTER)
	(panel.get_node(^"%ApplyButton") as Button).grab_focus()
	_press_key(KEY_ENTER)
	var applied: bool = (_saves.get(&"settings") as SettingsData).is_unit_inventory_shown
	var waits: bool = (
			_root.get_tree().paused and not layer.can_process() and not layer.is_items_shown()
	)
	menu.close()
	var runs: bool = not _root.get_tree().paused and layer.can_process()
	layer.notification(Node.NOTIFICATION_PROCESS)
	_check.call("unit inventory option (solo pause menu): applied while paused, shown on close", (
			applied and waits and runs and layer.is_items_shown() and _all_slots_shown(view)
	), "applied %s, waits while paused %s, runs after %s" % [applied, waits, runs])
	_saves.call(&"save_settings", SettingsData.new())
	layer.notification(Node.NOTIFICATION_PROCESS)


func _any_slots_shown(view: BattleView) -> bool:
	for unit_id: String in view.token_ids():
		var info: UnitInfo = view.get_info_layer().info_of(unit_id)
		if info != null and info.get_item_slots().visible:
			return true
	return false


# Every unit's slots show, and every player unit's three read from the session.
func _all_slots_shown(view: BattleView) -> bool:
	var layer: UnitInfoLayer = view.get_info_layer()
	var ids: PackedStringArray = view.token_ids()
	for unit_id: String in ids:
		var info: UnitInfo = layer.info_of(unit_id)
		if info == null or not info.get_item_slots().visible:
			return false
		var side: CombatFact.CombatSide = view.get_session().state.side_of(unit_id)
		if side == CombatFact.CombatSide.PLAYER and layer.items_of(unit_id).size() != 3:
			return false
	return not ids.is_empty()


# A new solo run's gameplay screen, its battle begun; null, with the failure checked, if not.
func _open_battle() -> Node:
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	if err != OK:
		_check.call("unit inventory option: a new solo run starts", false, error_string(err))
		return null
	var service: Node = _root.get_node(^"CampaignService")
	var run: CampaignSession = service.get(&"session")
	run.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	service.call(&"submit_command", ChooseNodeCommand.new(0, run.run.graph.nodes_on_floor(1)[0]))
	var scene: PackedScene = load(GAMEPLAY_SCENE)
	var screen: Node = scene.instantiate()
	_root.add_child(screen)
	return screen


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
