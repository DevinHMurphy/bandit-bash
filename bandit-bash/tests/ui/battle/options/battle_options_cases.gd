# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     battle_options_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The battle's pause and options cases for the ui/display suite, through the real autoloads:
## Combat options by keyboard, pad and mouse, a change written only by Apply and Back leaving; the
## pause menu's battle look (its notes clear of their labels, the questions 520 wide with 24
## padding) and its Controls; the all-controls overlay on F1, listing the input map's bindings as
## they are now; the heirloom bar's key chip in battle and in the run header; the phase banners
## under normal, reduced and instant motion, a press skipping one; Tile hints, the log's start
## and Playback mode read where they act; and capture 497's staged description shown.[br]
## Writes settings, so it runs only with a test user folder; it deletes [code]user://saves/[/code]
## before and after.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"
# Runs only with a test user folder, as it writes settings; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const Capture497 = preload("res://tools/captures/497_hover_and_key_tags.gd")

const COMBAT_OPTIONS_SCENE: PackedScene = preload("res://ui/battle/options/combat_options.tscn")
const PAUSE_SCENE: PackedScene = preload("res://ui/common/pause_menu.tscn")
const BOARD_KEY_SCENE: PackedScene = preload("res://ui/battle/key/board_key.tscn")
const ALL_CONTROLS_SCENE: PackedScene = preload("res://ui/battle/controls/all_controls.tscn")
const HEIRLOOM_BAR_SCENE: PackedScene = preload("res://ui/common/heirlooms/heirloom_bar.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const RUN_BAR_SCENE: PackedScene = preload("res://ui/host/run_bar.tscn")
const BANNER_SCENE: PackedScene = preload("res://ui/battle/hud/phase_banner.tscn")
const TERRAIN_CARD_SCENE: PackedScene = preload("res://ui/battle/board/terrain_card.tscn")
const EVENT_LOG_SCENE: PackedScene = preload("res://ui/battle/hud/event_log/event_log.tscn")
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const DISPLAY_SCENE: PackedScene = preload("res://ui/battle/intents/intent_display.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")
const BATTLE_THEME: Theme = preload("res://ui/theme/battle_theme.tres")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 2

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x0B20

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# The battle's question size: its width and its padding on each side.
const QUESTION_WIDTH: float = 520.0
const QUESTION_PADDING: float = 24.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY


var _check: Callable
var _root: Window = null
var _saves: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the scenes are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_catalog = EffectCatalog.index()
	_map = load(M1_DEFINITION) as CombatMapDefinition
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	_test_combat_options()
	_test_pause_battle_look()
	_test_all_controls()
	_test_heirloom_key_chip()
	_test_banners()
	_test_settings_read()
	_test_playback_modes()
	_test_capture_497()
	_saves.call(&"save_settings", SettingsData.new())
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# Keys: Enter flips the focused card, down moves on, Apply (Enter on it) writes, Esc goes back.
# Pad: A flips, the d-pad moves, ☰ applies, B goes back. Mouse: a segment and a row clicked, then
# Apply. E steps to Key mapping and Q back, their chips shown. Nothing is written before Apply.
func _test_combat_options() -> void:
	var frame: Control = _frame()
	var options: CombatOptions = COMBAT_OPTIONS_SCENE.instantiate()
	frame.add_child(options)
	options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	options.reload()
	_lay_out(frame)
	var backs: Array[int] = [0]
	options.back_pressed.connect(func() -> void: backs[0] += 1)
	var page: CombatGeneralPage = options.get_general_page()
	var combat: LogKindCard = page.get_log_card("combat")
	options.focus_first()
	var first: bool = combat.has_focus()
	_press_key(KEY_ENTER)
	var flipped: bool = not combat.is_checked()
	var unwritten: bool = (
			_settings().is_log_kind_shown("combat")
			and options.get_status_text() == options.unapplied_text
	)
	_press_key(KEY_DOWN)
	var moved: bool = not combat.has_focus()
	options.get_apply_button().grab_focus()
	_press_key(KEY_ENTER)
	var written: bool = not _settings().is_log_kind_shown("combat")
	_press_key(KEY_ESCAPE)
	_check.call("combat options (keys): Enter flips, down moves, Apply writes, Esc goes back", (
			first and flipped and unwritten and moved and written and backs[0] == 1
	), "first %s, flipped %s, unwritten %s, moved %s, written %s, backs %d" % [
		first, flipped, unwritten, moved, written, backs[0],
	])
	options.reload()
	options.focus_first()
	_press_pad(JOY_BUTTON_A)
	var pad_flipped: bool = combat.is_checked()
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	var pad_moved: bool = not combat.has_focus()
	var pad_unwritten: bool = not _settings().is_log_kind_shown("combat")
	_press_pad(JOY_BUTTON_START)
	var pad_written: bool = _settings().is_log_kind_shown("combat")
	_press_pad(JOY_BUTTON_B)
	_check.call("combat options (pad): A flips, the d-pad moves, ☰ applies, B goes back", (
			pad_flipped and pad_moved and pad_unwritten and pad_written and backs[0] == 2
	), "flipped %s, moved %s, unwritten %s, written %s, backs %d" % [
		pad_flipped, pad_moved, pad_unwritten, pad_written, backs[0],
	])
	var strip: OptionsTabStrip = options.get_tab_strip()
	_press_key(KEY_E)
	var stepped: int = strip.get_tab()
	_press_key(KEY_Q)
	_check.call("combat options (tabs): E steps to Key mapping, Q back to General, chips shown", (
			stepped == CombatOptions.TAB_KEYS and strip.get_tab() == 0 and strip.are_keys_shown()
	), "stepped %d, tab %d, keys %s" % [stepped, strip.get_tab(), strip.are_keys_shown()])
	options.reload()
	_lay_out(frame)
	var hints_row: OptionToggleRow = page.get_tile_hints_row()
	var hints_before: bool = hints_row.is_on()
	_click(page.get_playback_choice().get_segment(SettingsData.PlaybackMode.FAST))
	_click(hints_row)
	var clicked: bool = (
			page.get_playback_choice().get_chosen() == SettingsData.PlaybackMode.FAST
			and hints_row.is_on() != hints_before
			and _settings().playback_mode == SettingsData.PlaybackMode.NORMAL
	)
	_click(options.get_apply_button())
	var mouse_written: bool = (
			_settings().playback_mode == SettingsData.PlaybackMode.FAST
			and _settings().are_tile_hints_shown != hints_before
	)
	_click(options.get_back_button())
	_check.call("combat options (mouse): Fast and Tile hints clicked, Apply writes, Back backs", (
			clicked and mouse_written and backs[0] == 3
	), "clicked %s, written %s, backs %d" % [clicked, mouse_written, backs[0]])
	frame.free()
	_saves.call(&"save_settings", SettingsData.new())


# The battle's pause: the battle theme on its buttons, every note clear of its label, Combat
# options and Controls offered, the questions 520 wide with 24 padding; Controls opens the
# all-controls overlay.
func _test_pause_battle_look() -> void:
	var overlay: AllControls = ALL_CONTROLS_SCENE.instantiate()
	_root.add_child(overlay)
	var menu: PauseMenu = PAUSE_SCENE.instantiate()
	menu.board_key_scene = BOARD_KEY_SCENE
	menu.combat_options_scene = COMBAT_OPTIONS_SCENE
	menu.all_controls = overlay
	_root.add_child(menu)
	menu.open()
	_lay_out(menu)
	var problems: PackedStringArray = []
	for found: Node in menu.find_children("*", "Button", true, false):
		var item: PauseMenuItem = found as PauseMenuItem
		if item == null or not item.is_visible_in_tree() or item.get_note_text().is_empty():
			continue
		var note: Control = item.get_node(^"%Note")
		var label_end: float = item.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT) + (
				item.get_theme_font(&"font").get_string_size(
						item.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
						item.get_theme_font_size(&"font_size")
				).x
		)
		if note.position.x < label_end:
			problems.append("%s: note at %.0f, label to %.0f" % [
				item.text, note.position.x, label_end,
			])
	var panel: Control = menu.get_node(^"%Panel")
	var dialog_panel: Control = menu.get_node(^"%DialogPanel")
	var box: StyleBox = dialog_panel.get_theme_stylebox(&"panel")
	var confirm: MenuConfirm = menu.get_save_quit_confirm()
	var shown: PackedStringArray = []
	for found: Node in menu.find_children("*", "Button", true, false):
		var button: Button = found as Button
		if button is PauseMenuItem and button.is_visible_in_tree():
			shown.append(button.text)
	_check.call("pause (battle): its theme, Combat options and Controls, notes clear of labels", (
			panel.theme == BATTLE_THEME
			and shown.has("Combat options")
			and shown.has("Controls")
			and problems.is_empty()
	), "%s; %s" % [shown, "; ".join(problems)])
	_check.call("pause (battle): questions %d wide with %d padding" % [
		int(QUESTION_WIDTH), int(QUESTION_PADDING),
	], (
			is_equal_approx(dialog_panel.custom_minimum_size.x, QUESTION_WIDTH)
			and is_equal_approx(box.get_margin(SIDE_LEFT), QUESTION_PADDING)
			and is_equal_approx(box.get_margin(SIDE_TOP), QUESTION_PADDING)
			and is_equal_approx(
					confirm.custom_minimum_size.x, QUESTION_WIDTH - 2.0 * QUESTION_PADDING
			)
	), "panel %s, margins %.0f / %.0f, question %s" % [
		dialog_panel.custom_minimum_size, box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP),
		confirm.custom_minimum_size,
	])
	var controls_button: Button = menu.get_node(^"%ControlsButton")
	_click(controls_button)
	_check.call("pause (battle): Controls opens the all-controls overlay", overlay.is_open())
	overlay.close()
	menu.close()
	_root.get_tree().paused = false
	menu.free()
	overlay.free()


# F1 opens the overlay and again closes it; its rows are the input map's, so a binding changed at
# runtime lists its new key the next time it opens; it pauses the solo tree while open.
func _test_all_controls() -> void:
	var overlay: AllControls = ALL_CONTROLS_SCENE.instantiate()
	_root.add_child(overlay)
	_press_key(KEY_F1)
	var opened: bool = overlay.is_open() and _root.get_tree().paused
	var end_turn_key: String = _listed_key(overlay, &"end_turn")
	_press_key(KEY_F1)
	var closed: bool = not overlay.is_open() and not _root.get_tree().paused
	_check.call("all controls: F1 opens it, pausing the solo tree, and closes it", (
			opened and closed and end_turn_key == ControlHintBar.key_name(&"end_turn")
	), "opened %s, closed %s, End Turn '%s'" % [opened, closed, end_turn_key])
	var kept: Array[InputEvent] = InputMap.action_get_events(&"end_turn")
	InputMap.action_erase_events(&"end_turn")
	var moved: InputEventKey = InputEventKey.new()
	moved.physical_keycode = KEY_Y
	InputMap.action_add_event(&"end_turn", moved)
	overlay.open()
	var rebound_key: String = _listed_key(overlay, &"end_turn")
	overlay.close()
	InputMap.action_erase_events(&"end_turn")
	for event: InputEvent in kept:
		InputMap.action_add_event(&"end_turn", event)
	_check.call("all controls: a binding changed at runtime lists its new key", (
			rebound_key == "Y" and rebound_key != end_turn_key
	), "'%s', was '%s'" % [rebound_key, end_turn_key])
	overlay.free()
	_root.get_tree().paused = false


# The chip names heirloom_bar_focus in battle ("RS ←" on an Xbox pad) and open_heirlooms in the
# run header ("R3" on a PlayStation pad, "RS" on an Xbox one), H on keys; the scenes set each.
func _test_heirloom_key_chip() -> void:
	var rows: Array[Array] = [
		[&"heirloom_bar_focus", ActionKeyChip.Shown.XBOX, "RS ←"],
		[&"heirloom_bar_focus", ActionKeyChip.Shown.KEYBOARD_MOUSE, "H"],
		[&"open_heirlooms", ActionKeyChip.Shown.PLAYSTATION, "R3"],
		[&"open_heirlooms", ActionKeyChip.Shown.XBOX, "RS"],
		[&"open_heirlooms", ActionKeyChip.Shown.KEYBOARD_MOUSE, "H"],
		[&"", ActionKeyChip.Shown.XBOX, ""],
	]
	var problems: PackedStringArray = []
	for row: Array in rows:
		var bar: HeirloomBar = HEIRLOOM_BAR_SCENE.instantiate()
		bar.key_action = row[0]
		_root.add_child(bar)
		var chip: ActionKeyChip = bar.get_node(^"%KeyChip")
		chip.shown_family = row[1]
		chip.refresh()
		var text: String = bar.get_key_text()
		if text != row[2] or chip.visible == (row[2] as String).is_empty():
			problems.append("%s on %s: '%s', shown %s" % [
				row[0], ActionKeyChip.Shown.find_key(row[1]), text, chip.visible,
			])
		bar.free()
	var hud: BattleHud = HUD_SCENE.instantiate()
	var run_bar: Node = RUN_BAR_SCENE.instantiate()
	var in_battle: StringName = hud.get_node(^"%HeirloomBar").get(&"key_action")
	var in_header: StringName = run_bar.get_node(^"%HeirloomBar").get(&"key_action")
	hud.free()
	run_bar.free()
	_check.call("heirloom bar: the key chip names RS ← in battle, R3 or RS in the run header", (
			problems.is_empty()
			and in_battle == &"heirloom_bar_focus"
			and in_header == &"open_heirlooms"
	), "%s; battle %s, header %s" % ["; ".join(problems), in_battle, in_header])


# Normal motion: 250 ms rise of 16 in, 900 ms hold, 250 ms out, from transparent; reduced: 100 ms
# fades, no rise; instant: built to end in its first frame. A press skips a phase's banner to
# hidden and a result's to fully shown.
func _test_banners() -> void:
	var motion: Node = _root.get_node(^"Motion")
	var kept_reduced: bool = motion.get(&"reduced")
	var kept_instant: bool = motion.get(&"instant")
	motion.set(&"reduced", false)
	motion.set(&"instant", false)
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	banner.show_phase(PLAYER, 2)
	var normal: bool = (
			banner.get_timing() == PackedFloat32Array([0.25, 0.9, 0.25])
			and is_equal_approx(banner.get_rise(), 16.0)
			and is_zero_approx(banner.modulate.a)
			and banner.is_moving()
			and not banner.is_instant()
	)
	_press_key(KEY_A)
	var skipped: bool = not banner.visible
	_check.call("banners (normal): 250 ms rise of 16, 900 ms hold, 250 ms out; a press hides it", (
			normal and skipped
	), "%s, rise %.0f, skipped %s" % [banner.get_timing(), banner.get_rise(), skipped])
	motion.set(&"reduced", true)
	banner.show_darkness()
	var reduced: bool = (
			banner.get_timing() == PackedFloat32Array([0.1, 0.9, 0.1])
			and is_zero_approx(banner.get_rise())
	)
	banner.skip()
	_check.call("banners (reduced): 100 ms fades with the hold, no rise", (
			reduced and not banner.visible
	), "%s, rise %.0f" % [banner.get_timing(), banner.get_rise()])
	motion.set(&"reduced", false)
	motion.set(&"instant", true)
	banner.show_result(true)
	var instant: bool = banner.is_instant() and banner.get_kind() == PhaseBanner.Kind.VICTORY
	motion.set(&"instant", false)
	banner.show_result(false)
	_press_key(KEY_A)
	var stays: bool = banner.visible and is_equal_approx(banner.modulate.a, 1.0)
	_check.call("banners (instant): built to end at once; a result skipped stays fully shown", (
			instant and stays
	), "instant %s, stays %s" % [instant, stays])
	banner.free()
	motion.set(&"reduced", kept_reduced)
	motion.set(&"instant", kept_instant)


# Tile hints and the log's start-open come from the settings in effect: at ready, and again the
# frame after Apply replaces them.
func _test_settings_read() -> void:
	_save_settings(func(settings: SettingsData) -> void:
		settings.are_tile_hints_shown = false
		settings.is_log_open_at_start = true
	)
	var card: TerrainCard = TERRAIN_CARD_SCENE.instantiate()
	_root.add_child(card)
	var event_log: EventLog = EVENT_LOG_SCENE.instantiate()
	_root.add_child(event_log)
	var at_ready: bool = (
			not card.are_hints_shown and event_log.is_open_at_start and event_log.is_open()
	)
	_save_settings(func(settings: SettingsData) -> void:
		settings.are_tile_hints_shown = true
		settings.is_log_open_at_start = false
	)
	card.notification(Node.NOTIFICATION_PROCESS)
	event_log.notification(Node.NOTIFICATION_PROCESS)
	var after_apply: bool = card.are_hints_shown and not event_log.is_open_at_start
	_check.call("settings read: Tile hints and the log's start-open, at ready and after Apply", (
			at_ready and after_apply
	), "at ready %s, after Apply %s" % [at_ready, after_apply])
	card.free()
	event_log.free()
	_saves.call(&"save_settings", SettingsData.new())


# Playback mode, read as each phase starts: Normal leaves the enemy phase at the board's pace;
# Fast plays it fast forward and lets go at the player's phase; Skip skips it.
func _test_playback_modes() -> void:
	var seen: Dictionary[SettingsData.PlaybackMode, PackedStringArray] = {}
	for mode: SettingsData.PlaybackMode in SettingsData.PlaybackMode.values():
		_save_settings(func(settings: SettingsData) -> void: settings.playback_mode = mode)
		var h: Battle = _battle()
		if h == null:
			return
		var marks: Array[String] = []
		var view: BattleView = h.view
		h.session.bus.flow.phase_started.connect(func(fact: CombatFact) -> void:
			marks.append("%s %s %s" % [
				"enemy" if fact.side == ENEMY else "player",
				"fast" if view.is_fast_forward() else "-",
				"skip" if view.is_skipping() else "-",
			])
		)
		h.send(EndTurnCommand.new(0))
		seen[mode] = PackedStringArray(marks)
		h.close()
	_saves.call(&"save_settings", SettingsData.new())
	var normal: PackedStringArray = seen.get(SettingsData.PlaybackMode.NORMAL, PackedStringArray())
	var fast: PackedStringArray = seen.get(SettingsData.PlaybackMode.FAST, PackedStringArray())
	var skip: PackedStringArray = seen.get(SettingsData.PlaybackMode.SKIP, PackedStringArray())
	_check.call("playback mode: Normal as is, Fast until the player's phase, Skip skips", (
			normal.has("enemy - -") and fast.has("enemy fast -") and fast.has("player - -")
			and skip.has("enemy - skip")
	), "normal %s; fast %s; skip %s" % [normal, fast, skip])


# Capture 497's staged intent: pointed at, its description heads with the enemy's name, its two
# long lines and the board's own target rule.
func _test_capture_497() -> void:
	var h: Battle = _battle()
	if h == null:
		return
	var actor: String = h.session.state.units_of(ENEMY)[0]
	var shown: IntentViewModel = h.display.get_model()
	var base: IntentViewModel.Entry = null if shown == null else shown.entry_of(actor)
	var model: IntentViewModel = Capture497.staged_model(
			h.session, actor, h.session.state.tile_of(actor), base
	)
	var entry: IntentViewModel.Entry = model.entry_of(actor)
	h.display.show_intents(model, h.view.tile_to_position)
	h.display.point_at(actor)
	var text: String = h.display.get_tooltip().get_text()
	var rule: String = "" if base == null else base.rule_text
	_check.call("capture 497: the staged description shows its name, lines and rule", (
			not entry.enemy_name.is_empty()
			and text.begins_with(entry.enemy_name)
			and text.contains(entry.action_line)
			and text.contains(entry.defeat_line)
			and (rule.is_empty() or text.contains(rule))
	), text.replace("\n", " | "))
	h.close()


# A begun M1 battle under its controller, the swap window closed; null, reported, when it can't.
func _battle() -> Battle:
	var h: Battle = Battle.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	h.battle = BattleViewCases.begin_m1(_catalog, _map, h.run)
	if h.battle == null:
		_check.call("battle options: the M1 battle begins", false, "begin_battle gave no battle")
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	h.display = DISPLAY_SCENE.instantiate()
	h.view.add_child(h.display)
	h.hud = CanvasLayer.new()
	_root.add_child(h.hud)
	var bar: TurnBar = TURN_BAR_SCENE.instantiate()
	var swap: SwapWindow = SWAP_WINDOW_SCENE.instantiate()
	var host: PanelHost = PANEL_HOST_SCENE.instantiate()
	var message: BattleMessage = MESSAGE_SCENE.instantiate()
	for widget: Control in [bar, swap, host, message]:
		h.hud.add_child(widget)
	h.controller = BattleController.new()
	h.controller.action_menu_scene = ACTION_MENU_SCENE
	h.controller.target_picker_scene = TARGET_PICKER_SCENE
	h.controller.confirm_dialog_scene = CONFIRM_SCENE
	h.controller.view = h.view
	h.controller.panel_host = host
	h.controller.turn_bar = bar
	h.controller.swap_window = swap
	h.controller.message = message
	h.controller.intent_display = h.display
	_root.add_child(h.controller)
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	h.controller.request_start()
	BattleViewCases.settle(h.view)
	return h


# The keyboard text the overlay lists for action, empty when it lists none.
func _listed_key(overlay: AllControls, action: StringName) -> String:
	for group: ControlsGroup in overlay.get_control_groups():
		for row: ControlsRow in group.get_rows():
			if row.action == action:
				return row.get_key_text()
	return ""


func _settings() -> SettingsData:
	return _saves.get(&"settings") as SettingsData


# Applies a copy of the settings in effect changed by change, as Apply does.
func _save_settings(change: Callable) -> void:
	var settings: SettingsData = _settings().copy()
	change.call(settings)
	_saves.call(&"save_settings", settings)


# A screen-sized frame on the root, for scenes laid out as on screen.
func _frame() -> Control:
	var frame: Control = Control.new()
	frame.size = SCREEN_SIZE
	_root.add_child(frame)
	return frame


# Sorts every container twice, refreshing least sizes between passes as a frame would.
func _lay_out(node: Node) -> void:
	for _pass: int in 2:
		for found: Node in node.find_children("*", "Control", true, false):
			(found as Control).update_minimum_size()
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
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)


## A begun M1 battle with the turn-input pieces and an intent display, as door_mark_cases.gd
## builds one.
class Battle:
	extends RefCounted
	var run: CampaignSession = null
	var battle: CombatEncounter = null
	var session: CombatSession = null
	var view: BattleView = null
	var hud: CanvasLayer = null
	var controller: BattleController = null
	var display: IntentDisplay = null

	## Sends [param command] straight to the encounter and lets it play.
	func send(command: Command) -> void:
		battle.submit(command, session.session_id)
		battle.resolve_queued()
		BattleViewCases.settle(view)

	## Frees the nodes and closes the run.
	func close() -> void:
		controller.free()
		hud.free()
		view.free()
		run.close()
