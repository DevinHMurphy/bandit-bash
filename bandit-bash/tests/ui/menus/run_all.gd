# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_all.gd
# Author:
# Created:  November 19, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tests/ui/ui_suite.gd"
## Menu screens suite: the case files declaring it (one running over frames reports
## [code]is_done()[/code] and is waited for), then the real router and save service, walked once
## each by keyboard, mouse and pad: boot's first screen with no save (Save Select; New) to the
## Main Menu, back to Save Select and on to Main again (Esc, B or a click), Options (the first
## slider focused, outlined by the focus ring alone, a step heard, Apply, Back), the Lobby (Host
## refused without Steam, focus on Back, Back), then New Run, where the device changes the
## commander and starts the run with it, reaching Loading. On every screen: the title style, the
## main action primary with focus (on New Run, the carousel), the hints in the host's bar (the
## lobby's own), pad glyphs by pad.
##
## Run from the repo root:
## [code]godot --headless --path bandit-bash --script res://tests/ui/menus/run_all.gd[/code].
## Prints one PASS, FAIL or SKIP line per check and
## [code]--- N passed, M failed, K skipped ---[/code]; exits with code 1 on any failure. It needs
## a test user folder (see the base): the walk creates and deletes save files.

# The test report's line on this suite; tools/run_tests.sh reads it from this one line.
const SUITE_DESCRIPTION: String = "Menus by key, mouse, pad; commander select and lobby chips"

# SceneRouter.Screen values: a suite can't name the autoload (see the base).
const SCREEN_LOBBY: int = 1
const SCREEN_LOADING: int = 2
const SCREEN_MAIN_MENU: int = 5
const SCREEN_OPTIONS: int = 6
const SCREEN_SAVE_SELECT: int = 7
const SCREEN_NEW_RUN: int = 8

const DEVICES: PackedStringArray = ["keyboard", "mouse", "pad"]

# Frames left after an action for the router's scene change, layout and deferred focus.
const SETTLE_FRAMES: int = 4

# Most focus steps a walk to a button may take before it counts as unreachable.
const MAX_STEPS: int = 12

# The most frames a case file running over frames may take: far past its waits.
const MAX_CASE_FRAMES: int = 3000

# The Input Helper autoload, which tells the device adapters the pad family in use.
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The theme types the style guide names for titles and a screen's main action.
const TITLE_TYPE: StringName = &"TitleLabel"
const PRIMARY_TYPE: StringName = &"PrimaryButton"

# New Run's Start run, which the boards draw gold-filled.
const START_TYPE: StringName = &"AccentFillButton"

# The screens whose title the boards draw in another type, by the walk's name for them: Main's
# 64-unit title, Save Select's 40 and New Run's 28, each in text.
const TITLE_TYPES: Dictionary[String, StringName] = {
	"main menu": &"DisplayTitleLabel", "save select": &"ScreenTitleLabel",
	"new run": &"PageTitleLabel",
}

# The screens whose main action the boards draw in another style, by the walk's name for them:
# Main's list as menu items, Save Select's New and Options' Apply as plain buttons.
const MAIN_TYPES: Dictionary[String, StringName] = {
	"main menu": &"MenuItemButton", "save select": &"", "options": &"",
}

# The launch screen: its first_screen() picks Save Select or the Main Menu.
const BOOT_PATH: String = "res://ui/screens/boot.gd"

var _old_root_size: Vector2i = Vector2i.ZERO


func _process(_delta: float) -> bool:
	return false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_start("Menu screens tests")
	# Any case files declaring this suite, before the walk; those running over frames finish first.
	for cases: RefCounted in _run_case_files():
		if cases.has_method(&"is_done"):
			await _wait_for_cases(cases)
	if not _has_test_user_dir():
		_skip("menu screens", "the screens need a test user folder (see the class doc)")
		_finish()
		return
	_old_root_size = root.size
	root.size = BASE_SCREEN_SIZE
	for device: String in DEVICES:
		GroupClock.lap("menus by %s" % [device])
		_use_device(device)
		SaveFile.delete_folder("user://saves/")
		await _walk(device)
	_use_device("keyboard")
	root.get_node(^"SaveService").call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	if current_scene != null:
		current_scene.queue_free()
	root.size = _old_root_size
	_finish()


func _wait_for_cases(cases: RefCounted) -> void:
	var waited: int = 0
	while not cases.call(&"is_done") and waited < MAX_CASE_FRAMES:
		waited += 1
		await process_frame
	if waited >= MAX_CASE_FRAMES:
		var script: Script = cases.get_script() as Script
		_check("suite: every case file running over frames finished", false, (
				"%s still running after %d frames" % [script.resource_path, waited]
		))


# One device's walk through the menu screens; stops at the first screen that doesn't route on.
func _walk(device: String) -> void:
	var boot: GDScript = load(BOOT_PATH) as GDScript
	var first_screen: int = boot.call(&"first_screen")
	_check("launch (%s): with no save, boot opens Save Select" % [device], (
			first_screen == SCREEN_SAVE_SELECT
	), "screen %d" % [first_screen])
	await _goto(first_screen)
	var scene: Node = _screen_node()
	var open: Button = _first_open_button(scene)
	# No save is open yet, so cancel reads Quit: Save Select's NO_SAVE hints.
	if open == null or not await _press_main(
			device, "save select", scene, open, SCREEN_MAIN_MENU, &"NO_SAVE"
	):
		return
	scene = _screen_node()
	var new_run: Button = scene.get_node(^"%NewRunButton")
	_check_screen(device, "main menu", scene, new_run)
	var change_save: Button = scene.get_node(^"%ChangeSaveButton")
	if not await _back(device, scene, SCREEN_SAVE_SELECT, change_save):
		return
	scene = _screen_node()
	if not await _back(device, scene, SCREEN_MAIN_MENU, _first_open_button(scene)):
		return
	await _goto(SCREEN_OPTIONS)
	if not await _walk_options(device):
		return
	await _goto(SCREEN_LOBBY)
	if not await _walk_lobby(device):
		return
	scene = _screen_node()
	new_run = scene.get_node(^"%NewRunButton")
	if not await _press_main(device, "main menu", scene, new_run, SCREEN_NEW_RUN):
		return
	await _walk_new_run(device)
	root.get_node(^"SaveService").call(&"close_save_file")


# Options: the first slider has focus, outlined by the host's focus ring alone (the theme's slider
# focus style has no border); a step by the device moves it; Apply, a plain button, saves; Back.
func _walk_options(device: String) -> bool:
	var scene: Node = _screen_node()
	var apply: Button = scene.get_node(^"%OptionsPanel/%ApplyButton")
	var row: VolumeRow = scene.call(&"get_volume_row", SettingsData.Channel.MASTER)
	var slider: HSlider = row.get_slider()
	var style: StyleBoxFlat = row.get_theme_stylebox(&"focus", &"HSlider") as StyleBoxFlat
	_check("options (%s): the title is a title, Apply a plain button, MENU hints" % [device], (
			_is_title(scene)
			and apply.theme_type_variation == MAIN_TYPES["options"]
			and _hint_context(scene) == &"MENU"
			and (device != "pad" or _has_glyphs(scene))
	))
	# The host and its ring are named by call: their scripts use autoloads (see the base).
	var ring: Control = current_scene.call(&"get_focus_ring")
	var ring_target: Control = ring.call(&"get_target")
	_check("options (%s): the first slider has focus, outlined by the ring alone" % [device], (
			slider.has_focus()
			and row.is_showing_focus()
			and style != null
			and style.border_width_left == 0 and style.border_width_top == 0
			and ring.visible and ring_target == slider
	), "focus %s; ring on %s" % [slider.has_focus(), ring_target])
	var before: float = slider.value
	match device:
		"keyboard":
			_press_key(KEY_LEFT if before > slider.min_value else KEY_RIGHT)
		"pad":
			_press_pad(
					JOY_BUTTON_DPAD_LEFT if before > slider.min_value else JOY_BUTTON_DPAD_RIGHT
			)
		_:
			var rect: Rect2 = slider.get_global_rect()
			_click(Vector2(rect.position.x + rect.size.x * 0.25, rect.get_center().y))
	await _settle()
	_check("options (%s): the slider moves by %s" % [device, device], (
			slider.value != before
	), "%s -> %s" % [before, slider.value])
	if device != "mouse":
		var other: Control = await _step_focus_to(device, apply)
		_check("options (%s): leaving the slider drops its outline" % [device], (
				apply.has_focus() and not row.is_showing_focus()
		), str(other))
	await _accept(device, apply)
	var status: String = (scene.call(&"get_panel") as Node).call(&"get_status_text")
	_check("options (%s): Apply, the main action, saves" % [device], (
			status.begins_with("Applied.")
	), status)
	return await _back(device, scene, SCREEN_MAIN_MENU)


# Lobby without Steam: Host is the primary button but refused, the status says why, and focus
# rests on Back, which leaves.
func _walk_lobby(device: String) -> bool:
	var scene: Node = _screen_node()
	var host: Button = scene.get_node(^"%HostButton")
	var back: Button = scene.get_node(^"%BackButton")
	var status: Label = scene.get_node(^"%Status")
	var has_steam: bool = root.get_node(^"SteamManager").get(&"is_available")
	if has_steam:
		_skip("lobby (%s)" % [device], "Steam is running, so the lobby goes live")
		return await _back(device, scene, SCREEN_MAIN_MENU)
	_check("lobby (%s): title styled, Host primary but refused, focus on Back" % [device], (
			_is_title(scene)
			and host.theme_type_variation == PRIMARY_TYPE
			and host.disabled
			and not status.text.is_empty()
			and back.has_focus()
			and _hint_context(scene) == &"START"
			and (device != "pad" or _has_glyphs(scene))
	), "status '%s'; focus %s" % [status.text, scene.get_viewport().gui_get_focus_owner()])
	return await _back(device, scene, SCREEN_MAIN_MENU)


# New Run: the title, the MENU hints, the carousel focused on the Serjeant and Start run the primary
# button; the device changes the commander (keys and pad: next twice and back once; mouse: the
# right side card, then the next arrow) and confirms (Enter, A, a click on Start run), which
# reaches Loading with a run whose commander and army are the picked commander's.
func _walk_new_run(device: String) -> void:
	var scene: Node = _screen_node()
	var picker: Node = scene.call(&"get_picker")
	var carousel: Control = picker.call(&"get_carousel")
	var start: Button = picker.call(&"get_confirm_button")
	var opened: String = picker.call(&"get_selected_type_id")
	_check("new run (%s): title styled, carousel focused on the Serjeant, Start run gold" % [
		device,
	], (
			_is_title(scene, "new run")
			and carousel.has_focus()
			and opened == "serjeant"
			and start.theme_type_variation == START_TYPE
			and _hint_context(scene) == &"MENU"
			and (device != "pad" or _has_glyphs(scene))
	), "focus %s; opened %s" % [scene.get_viewport().gui_get_focus_owner(), opened])
	match device:
		"mouse":
			var cards: Array = carousel.call(&"get_cards")
			_click((cards[cards.size() - 1] as Control).get_global_rect().get_center())
			await _settle()
			var next: Button = carousel.call(&"get_next_button")
			_click(next.get_global_rect().get_center())
		"pad":
			for button: JoyButton in [
				JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT,
			]:
				_press_pad(button)
		_:
			for key: Key in [KEY_RIGHT, KEY_RIGHT, KEY_LEFT]:
				_press_key(key)
	await _settle()
	var picked: String = picker.call(&"get_selected_type_id")
	var expected: String = "berserker" if device == "mouse" else "iron_viper"
	_check("new run (%s): the device changes the commander" % [device], picked == expected, (
			picked
	))
	# A click hides the focus state, so only keys and pads show the ring. The host and its ring
	# are named by call: their scripts use autoloads (see the base).
	if device != "mouse":
		var ring: Control = current_scene.call(&"get_focus_ring")
		var card: Control = carousel.call(&"get_focus_outline_control")
		var ring_target: Control = ring.call(&"get_target")
		_check("new run (%s): the ring outlines the selected card, not the carousel" % [device], (
				ring.visible and card != null and ring_target == card
		), "ring on %s, shown %s" % [ring_target, ring.visible])
	match device:
		"mouse":
			_click(start.get_global_rect().get_center())
		"pad":
			_press_pad(JOY_BUTTON_A)
		_:
			_press_key(KEY_ENTER)
	await _settle()
	if not _check_routed(device, "new run", SCREEN_LOADING):
		return
	var session: CampaignSession = root.get_node(^"CampaignService").get(&"session")
	var seat_run: SeatRun = null
	if session != null and session.run != null:
		seat_run = session.run.seat_run(0)
	var army: PackedStringArray = []
	if seat_run != null:
		for unit: UnitInstance in seat_run.army:
			army.append(unit.unit_type_id)
	var definition: UnitTypeDefinition = EffectCatalog.index().unit_type(picked)
	var expected_army: PackedStringArray = [picked]
	expected_army.append_array(definition.starting_unit_type_ids)
	_check("new run (%s): Start run starts the run with the picked commander's army" % [device], (
			seat_run != null
			and seat_run.unit(seat_run.commander_id).unit_type_id == picked
			and army == expected_army
	), str(army))


# Checks screen's look (its hints in context), then presses its main action by device; returns
# whether the router reached next.
func _press_main(
		device: String, where: String, scene: Node, main: Button, next: int,
		context: StringName = &"MENU",
) -> bool:
	_check_screen(device, where, scene, main, context)
	await _accept(device, main)
	return _check_routed(device, where, next)


# The title in the title style, the main action in its screen's style (MAIN_TYPES, else primary)
# with focus, the hints in context (MENU unless given) and, by pad, glyphs on the hint bar.
func _check_screen(
		device: String, where: String, scene: Node, main: Button, context: StringName = &"MENU"
) -> void:
	var main_type: StringName = PRIMARY_TYPE
	if MAIN_TYPES.has(where):
		main_type = MAIN_TYPES[where]
	_check("%s (%s): title styled, main action in its style and focused, %s hints" % [
		where, device, context,
	], (
			_is_title(scene, where)
			and main.theme_type_variation == main_type
			and main.has_focus()
			and _hint_context(scene) == context
			and (device != "pad" or _has_glyphs(scene))
	), "title %s; %s %s focus %s; hints %s" % [
		_is_title(scene, where), main.text, main.theme_type_variation, main.has_focus(),
		_hint_context(scene),
	])


# Presses button by device: Enter or A on it once focused, or a click.
func _accept(device: String, button: Button) -> void:
	match device:
		"mouse":
			_click(button.get_global_rect().get_center())
		"pad":
			if not button.has_focus():
				await _step_focus_to(device, button)
			_press_pad(JOY_BUTTON_A)
		_:
			if not button.has_focus():
				await _step_focus_to(device, button)
			_press_key(KEY_ENTER)
	await _settle()


# Back by cancel (Esc, or B on the pad) or a click on mouse_back (by default the screen's Back);
# returns whether the router reached next.
func _back(device: String, scene: Node, next: int, mouse_back: Button = null) -> bool:
	var where: String = "back from %s" % [scene.name]
	match device:
		"mouse":
			# The Options screen's Back is its OptionsPanel's.
			var back: Button = mouse_back
			if back == null:
				back = scene.get_node_or_null(^"%BackButton") as Button
			if back == null:
				back = scene.get_node(^"%OptionsPanel/%BackButton") as Button
			_click(back.get_global_rect().get_center())
		"pad":
			_press_pad(JOY_BUTTON_B)
		_:
			_press_key(KEY_ESCAPE)
	await _settle()
	return _check_routed(device, where, next)


# Moves focus down (arrow or d-pad) until target has it; returns the control that had focus when
# it stopped.
func _step_focus_to(device: String, target: Control) -> Control:
	for _step: int in MAX_STEPS:
		if target.has_focus():
			break
		if device == "pad":
			_press_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_press_key(KEY_DOWN)
		await process_frame
	return target.get_viewport().gui_get_focus_owner()


func _check_routed(device: String, where: String, next: int) -> bool:
	var screen: int = _router().get(&"current_screen")
	_check("%s (%s): routes on to screen %d" % [where, device, next], screen == next, (
			"screen %d" % [screen]
	))
	return screen == next


func _goto(screen: int) -> void:
	_router().call(&"goto_screen", screen)
	await _settle()


func _settle() -> void:
	for _frame: int in SETTLE_FRAMES:
		await process_frame


# Whether scene's title is in its screen's title type: TITLE_TYPES' for where, else TITLE_TYPE.
func _is_title(scene: Node, where: String = "") -> bool:
	var title: Label = scene.get_node_or_null(^"%Title") as Label
	return title != null and title.theme_type_variation == TITLE_TYPES.get(where, TITLE_TYPE)


func _hint_context(scene: Node) -> StringName:
	var bar: ControlHintBar = _hint_bar(scene)
	bar.refresh()
	return bar.get_context()


func _has_glyphs(scene: Node) -> bool:
	var bar: ControlHintBar = _hint_bar(scene)
	bar.refresh()
	return bar.get_markup().contains("[img")


# The screen's own hint bar, if it keeps one, else the host's.
func _hint_bar(scene: Node) -> ControlHintBar:
	var own: ControlHintBar = scene.get_node_or_null(^"%ControlHintBar") as ControlHintBar
	if own != null:
		return own
	var slot: Node = current_scene.call(&"get_hint_bar")
	return slot.call(&"get_bar")


# Save Select's first card's open button (New while the save is empty).
func _first_open_button(scene: Node) -> Button:
	var cards: Array = scene.call(&"get_cards")
	if cards.is_empty():
		return null
	return (cards[0] as Node).call(&"get_open_button")


# Tells the adapters which device is in use, as the addon does when one is pressed.
func _use_device(device: String) -> void:
	var helper: Node = root.get_node_or_null(HELPER_PATH)
	if helper == null:
		return
	if device == "pad":
		helper.emit_signal(&"device_changed", "xbox", 0)
	else:
		helper.emit_signal(&"device_changed", "keyboard", -1)


# A press and release of joypad button.
func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		root.push_input(event, true)


func _router() -> Node:
	return root.get_node(^"SceneRouter")
