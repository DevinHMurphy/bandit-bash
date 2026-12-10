# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_mapping_cases.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## Combat options' Key mapping cases for the ui/input suite: the defaults clash-free; a rebind, a
## clash swapping within a context and not across one, a swap refused where it would clash
## elsewhere; the protected actions; the repair of a bad file and the 5 to 6 migration; overrides
## applied on load; a hint bar, the all-controls overlay, a menu wedge's letter and the heirloom
## chip following a rebind with no restart; the tab by keys, pad and mouse (listen, Esc or B
## cancelling, a swap flashing both rows, F1 reaching a listening row, Reset asking first).[br]
## Writes settings, so it runs only with a test user folder; it deletes [code]user://saves/[/code]
## before and after, and leaves the input map on its defaults.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes settings; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const COMBAT_OPTIONS_SCENE: PackedScene = preload("res://ui/battle/options/combat_options.tscn")
const ALL_CONTROLS_SCENE: PackedScene = preload("res://ui/battle/controls/all_controls.tscn")
const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")
const WEDGE_SCENE: PackedScene = preload("res://ui/battle/menus/action_wedge.tscn")
const HEIRLOOM_BAR_SCENE: PackedScene = preload("res://ui/common/heirlooms/heirloom_bar.tscn")

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 3

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const KEYBOARD: KeyBindings.Family = KeyBindings.Family.KEYBOARD
const CONTROLLER: KeyBindings.Family = KeyBindings.Family.CONTROLLER

# A pad button no action is bound to, so a rebind onto it neither swaps nor is refused.
const FREE_BUTTON: JoyButton = JOY_BUTTON_MISC1


var _check: Callable
var _root: Window = null
var _saves: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the scenes are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	_test_defaults_clash_free()
	_test_rebind_rules()
	_test_protected()
	_test_repair()
	_test_migration()
	_test_applied_on_load()
	_test_readers_follow()
	_test_tab_keys()
	_test_tab_pad()
	_test_tab_mouse()
	_test_f1_while_listening()
	_test_reset()
	_saves.call(&"save_settings", SettingsData.new())
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# No offered action shares a binding with another in a context they share, in either family.
func _test_defaults_clash_free() -> void:
	var clashes: PackedStringArray = []
	var empty: Dictionary[StringName, String] = {}
	for family: KeyBindings.Family in [KEYBOARD, CONTROLLER]:
		for action: StringName in KeyBindings.REBINDABLE:
			var clash: StringName = KeyBindings.clash_of(action, family, empty)
			if not clash.is_empty():
				clashes.append("%s/%s with %s" % [KeyBindings.FAMILY_KEYS[family], action, clash])
	var contexts: Dictionary[StringName, PackedStringArray] = KeyBindings.contexts()
	_check.call("key bindings: the defaults are clash-free; the contexts read from the scripts", (
			clashes.is_empty()
			and contexts.has(&"IDLE") and contexts.has(&"ACTION") and contexts.has(&"WAITING")
			and contexts[&"IDLE"].has("ally_maps") and contexts[&"ACTION"].has("all_controls")
			and contexts.has(&"OUT_OF_BATTLE")
	), "%s; %d contexts" % [", ".join(clashes), contexts.size()])


# A plain rebind; End Turn onto G swaps with Find objective (both in IDLE); Attack onto T doesn't
# touch End Turn (no shared context); a swap that would clash elsewhere is refused, unchanged.
func _test_rebind_rules() -> void:
	var plain: Dictionary[StringName, String] = {}
	var done: KeyBindings.Rebind = KeyBindings.rebind(plain, &"menu_attack", KEYBOARD, "key:B")
	_check.call("rebind: Attack onto B, an unused key, stands with no swap", (
			done.is_done and done.swapped.is_empty() and plain == {&"menu_attack": "key:B"}
	), str(plain))
	var same: Dictionary[StringName, String] = {}
	var swap: KeyBindings.Rebind = KeyBindings.rebind(same, &"end_turn", KEYBOARD, "key:G")
	_check.call("rebind: End Turn onto G swaps with Find objective, which shares IDLE", (
			swap.is_done and swap.swapped == [&"find_objective"]
			and same == {&"end_turn": "key:G", &"find_objective": "key:T"}
	), "%s, %s" % [swap.swapped, same])
	var across: Dictionary[StringName, String] = {}
	var apart: KeyBindings.Rebind = KeyBindings.rebind(across, &"menu_attack", KEYBOARD, "key:T")
	_check.call("rebind: Attack onto T leaves End Turn on T; they share no context", (
			apart.is_done and apart.swapped.is_empty()
			and not KeyBindings.shares_context(&"menu_attack", &"end_turn")
			and KeyBindings.bound_id(&"end_turn", KEYBOARD, across) == "key:T"
	), str(across))
	var blocked: Dictionary[StringName, String] = {&"end_turn": "key:A"}
	var before: Dictionary[StringName, String] = blocked.duplicate()
	var refused: KeyBindings.Rebind = KeyBindings.rebind(
			blocked, &"menu_attack", KEYBOARD, "key:R"
	)
	_check.call("rebind: a swap giving Danger zone A, End Turn's in IDLE, is refused", (
			not refused.is_done and refused.refused_by == &"end_turn" and blocked == before
	), "%s, %s" % [refused.refused_by, blocked])
	var pad: Dictionary[StringName, String] = {}
	var pad_swap: KeyBindings.Rebind = KeyBindings.rebind(
			pad, &"unit_detail", CONTROLLER, "button:8"
	)
	var held: Dictionary[StringName, String] = {}
	var held_swap: KeyBindings.Rebind = KeyBindings.rebind(
			held, &"find_objective", CONTROLLER, "button:8"
	)
	_check.call("rebind (pad): Unit info onto R3 swaps with Danger zone; Find objective can't, "
			+ "as Danger zone would take Details' Y in Forecast", (
			pad_swap.is_done and pad_swap.swapped == [&"toggle_danger_zone"]
			and pad == {&"unit_detail": "button:8", &"toggle_danger_zone": "button:7"}
			and not held_swap.is_done and held_swap.refused_by == &"forecast_details"
			and held.is_empty()
	), "%s; %s by %s" % [pad, held_swap.is_done, held_swap.refused_by])
	var back: Dictionary[StringName, String] = {&"end_turn": "key:Y"}
	KeyBindings.rebind(back, &"end_turn", KEYBOARD, "key:T")
	_check.call("rebind: back onto the default leaves no override", back.is_empty(), str(back))


# Select, Back, the arrows and Pause are never offered, and no rebind may take their keys or
# buttons where they are live; a key of the other family, or one with modifiers, is refused.
func _test_protected() -> void:
	var offered: PackedStringArray = []
	for action: StringName in [
		&"ui_accept", &"ui_cancel", &"ui_up", &"ui_down", &"ui_left", &"ui_right", &"open_menu",
		&"toggle_save_debug",
	]:
		for family: KeyBindings.Family in [KEYBOARD, CONTROLLER]:
			if KeyBindings.is_offered(action, family):
				offered.append(action)
	var rows: Array[Array] = [
		[&"menu_attack", KEYBOARD, "key:Enter", &"ui_accept"],
		[&"end_turn", KEYBOARD, "key:Escape", &"ui_cancel"],
		[&"end_turn", KEYBOARD, "key:Up", &"ui_up"],
		[&"fast_forward", CONTROLLER, "button:0", &"ui_accept"],
		[&"toggle_danger_zone", CONTROLLER, "button:1", &"ui_cancel"],
		[&"toggle_danger_zone", CONTROLLER, "button:6", &"open_menu"],
		[&"ui_accept", KEYBOARD, "key:B", &"ui_accept"],
		[&"end_turn", KEYBOARD, "button:15", &"end_turn"],
		[&"end_turn", KEYBOARD, "key:Ctrl+B", &"end_turn"],
	]
	var wrong: PackedStringArray = []
	for row: Array in rows:
		var overrides: Dictionary[StringName, String] = {}
		var action: StringName = row[0]
		var family: KeyBindings.Family = row[1]
		var id: String = row[2]
		var result: KeyBindings.Rebind = KeyBindings.rebind(overrides, action, family, id)
		if result.is_done or result.refused_by != row[3] or not overrides.is_empty():
			wrong.append("%s onto %s: %s by %s" % [
				row[0], row[2], result.is_done, result.refused_by,
			])
	_check.call("protected: Select, Back, arrows and Pause offered nowhere; their inputs refused", (
			offered.is_empty() and wrong.is_empty()
	), "offered %s; %s" % [offered, "; ".join(wrong)])


# A hand-edited file: unknown actions and ids, modifiers, wrong families, non-strings and
# defaults drop; a duplicate that would leave two actions on one key reverts the later action;
# a valid swap stays.
func _test_repair() -> void:
	var raw: Dictionary = {
		"menu_attack": "key:J",
		"not_an_action": "key:K",
		"ui_accept": "key:K",
		"menu_use": "key:Ctrl+X",
		"menu_wait": 5,
		"menu_rune": "button:2",
		"menu_item": "key:Nope",
		"menu_shove": "key:S",
		"find_objective": "key:T",
	}
	var kept: Dictionary[StringName, String] = KeyBindings.repaired(raw, KEYBOARD)
	var lone: Dictionary[StringName, String] = KeyBindings.repaired(
			{"end_turn": "key:G"}, KEYBOARD
	)
	var pair: Dictionary[StringName, String] = KeyBindings.repaired(
			{"end_turn": "key:G", "find_objective": "key:T"}, KEYBOARD
	)
	var pads: Dictionary[StringName, String] = KeyBindings.repaired(
			{"cycle_weapon": "axis:9+", "open_runes": "button:99", "unit_detail": "axis:2+"},
			CONTROLLER
	)
	var junk: Dictionary[StringName, String] = KeyBindings.repaired("not a dictionary", KEYBOARD)
	_check.call("repair: bad entries drop, a clashing one reverts, a valid swap stays", (
			kept == {&"menu_attack": "key:J"}
			and lone.is_empty()
			and pair == {&"end_turn": "key:G", &"find_objective": "key:T"}
			and pads == {&"unit_detail": "axis:2+"}
			and junk.is_empty()
	), "%s; %s; %s; %s" % [kept, lone, pair, pads])


# A schema 5 file gains empty bindings and loads; a schema 6 file's bad bindings are repaired as
# it loads, the rest kept; the step refuses a file with no core.
func _test_migration() -> void:
	var old: Dictionary = SaveFile.make_envelope(5, {SettingsData.TILE_HINTS_KEY: false})
	var migrated: SettingsData = SettingsData.new()
	migrated.keyboard_bindings = {&"end_turn": "key:Y"}
	var err: Error = migrated.load_envelope(old)
	var core: Dictionary = old[SaveFile.KEY_CORE]
	var bindings: Variant = core.get(SettingsData.KEY_BINDINGS_KEY)
	_check.call("migration: a schema 5 file reaches 6 with no overrides, its settings kept", (
			err == OK
			and SettingsData.SCHEMA_VERSION == 6
			and old[SaveFile.KEY_SCHEMA_VERSION] == 6
			and typeof(bindings) == TYPE_DICTIONARY
			and bindings == {"keyboard": {}, "controller": {}}
			and migrated.keyboard_bindings.is_empty()
			and migrated.controller_bindings.is_empty()
			and not migrated.are_tile_hints_shown
	), "%s, %s" % [error_string(err), bindings])
	var bad: Dictionary = SaveFile.make_envelope(6, {
		SettingsData.KEY_BINDINGS_KEY: {
			"keyboard": {"end_turn": "key:G", "bogus": "key:K", "menu_attack": "key:J"},
			"controller": "not a dictionary",
		},
	})
	var repaired: SettingsData = SettingsData.new()
	var bad_err: Error = repaired.load_envelope(bad)
	var written: SettingsData = SettingsData.new()
	written.keyboard_bindings = {&"menu_attack": "key:J"}
	var round_trip: SettingsData = SettingsData.new()
	var round_err: Error = round_trip.load_envelope(written.to_envelope())
	var broken: Dictionary = {SaveFile.KEY_SCHEMA_VERSION: 5, SaveFile.KEY_CORE: "no"}
	_check.call("migration: bad bindings repaired on load; a round trip keeps them", (
			bad_err == OK
			and repaired.keyboard_bindings == {&"menu_attack": "key:J"}
			and repaired.controller_bindings.is_empty()
			and round_err == OK
			and round_trip.keyboard_bindings == {&"menu_attack": "key:J"}
			and SettingsData._add_key_bindings(broken) == ERR_INVALID_DATA
	), "%s, %s" % [repaired.keyboard_bindings, round_trip.keyboard_bindings])


# A settings file with End Turn on Y and Danger zone on the pad's Y: opening the save file sets the
# input map so, raising the revision; saving the defaults puts every binding back.
func _test_applied_on_load() -> void:
	var settings: SettingsData = SettingsData.new()
	settings.keyboard_bindings = {&"end_turn": "key:Y"}
	settings.controller_bindings = {&"toggle_danger_zone": "button:15"}
	var folder: String = _saves.call(&"get_save_file_dir", SAVE_NUMBER)
	var path: String = folder + SettingsData.FILE_NAME
	_saves.call(&"close_save_file")
	var write_err: Error = SaveFile.write(path, settings.to_envelope())
	var revision: int = KeyBindings.revision()
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var end_turn: PackedStringArray = _ids_in_map(&"end_turn")
	var danger: PackedStringArray = _ids_in_map(&"toggle_danger_zone")
	_check.call("load: a file's overrides reach the input map as the save file opens", (
			write_err == OK
			and KeyBindings.revision() > revision
			and end_turn.has("key:Y") and not end_turn.has("key:T")
			and danger.has("button:15") and not danger.has("button:8") and danger.has("key:R")
	), "%s; %s" % [end_turn, danger])
	_saves.call(&"save_settings", SettingsData.new())
	var restored: PackedStringArray = _ids_in_map(&"end_turn")
	_check.call("load: saving the defaults puts End Turn back on T", (
			restored.has("key:T") and not restored.has("key:Y")
	), str(restored))


# With End Turn on Y, Attack on B and Heirlooms on J applied: the hint bar, the all-controls
# overlay, Attack's wedge and the heirloom bar's chip each show the new key on their next frame.
func _test_readers_follow() -> void:
	var source: LiveSource = LiveSource.new()
	_root.add_child(source)
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	bar.controller = source
	_root.add_child(bar)
	bar._process(0.0)
	var bar_before: String = bar.get_text()
	var wedge: Node = WEDGE_SCENE.instantiate()
	_root.add_child(wedge)
	wedge.call(&"set_key_action", &"menu_attack")
	var chip: ActionKeyChip = wedge.call(&"get_chip")
	chip.shown_family = ActionKeyChip.Shown.KEYBOARD_MOUSE
	var wedge_before: String = chip.get_key_text()
	var heirlooms: HeirloomBar = HEIRLOOM_BAR_SCENE.instantiate()
	heirlooms.key_action = &"heirloom_bar_focus"
	_root.add_child(heirlooms)
	var heirloom_chip: ActionKeyChip = heirlooms.get_node(^"%KeyChip")
	heirloom_chip.shown_family = ActionKeyChip.Shown.KEYBOARD_MOUSE
	var settings: SettingsData = SettingsData.new()
	settings.keyboard_bindings = {
		&"end_turn": "key:Y", &"menu_attack": "key:B", &"heirloom_bar_focus": "key:J",
	}
	_saves.call(&"save_settings", settings)
	bar._process(0.0)
	chip._process(0.0)
	heirloom_chip._process(0.0)
	var overlay: AllControls = ALL_CONTROLS_SCENE.instantiate()
	_root.add_child(overlay)
	overlay.open()
	var listed: String = _listed_key(overlay, &"end_turn")
	overlay.close()
	_root.get_tree().paused = false
	_check.call("readers: the hint bar, overlay, wedge and heirloom chip show the rebound keys", (
			bar_before.contains("T End turn")
			and bar.get_text().contains("Y End turn")
			and listed == "Y"
			and wedge_before == "A" and chip.get_key_text() == "B" and chip.visible
			and heirlooms.get_key_text() == "J"
	), "bar '%s' then '%s', overlay '%s', wedge '%s' then '%s', heirlooms '%s'" % [
		bar_before, bar.get_text(), listed, wedge_before, chip.get_key_text(),
		heirlooms.get_key_text(),
	])
	_saves.call(&"save_settings", SettingsData.new())
	bar._process(0.0)
	var bar_after: String = bar.get_text()
	_check.call("readers: the defaults saved, the hint bar shows T again", (
			bar_after.contains("T End turn")
	), bar_after)
	overlay.free()
	heirlooms.free()
	wedge.free()
	bar.free()
	source.free()


# Keys: E reaches Key mapping (its own scroll, Reset shown, focus on Attack); Enter listens, Esc
# cancels without Back; Enter then B rebinds Attack, unsaved until Apply; Enter on a listening row
# is refused for Select; End Turn onto G swaps and flashes both rows; Q returns to General.
func _test_tab_keys() -> void:
	var frame: Control = _frame()
	var options: CombatOptions = _options(frame)
	var backs: Array[int] = [0]
	options.back_pressed.connect(func() -> void: backs[0] += 1)
	var page: KeyMappingPage = options.get_key_page()
	_press_key(KEY_E)
	_lay_out(frame)
	var attack: KeyRebindRow = page.get_row(&"menu_attack")
	var on_tab: bool = (
			options.get_tab_strip().get_tab() == CombatOptions.TAB_KEYS
			and options.get_tab_strip().are_keys_shown()
			and page.is_visible_in_tree()
			and options.get_reset_button().visible
			and attack.has_focus()
			and options.get_hint_context() == CombatOptions.HINT_KEYS
			and attack.get_key_texts() == PackedStringArray(["A"])
	)
	_check.call("tab (keys): E shows Key mapping, Reset beside, focus on Attack", on_tab, (
			"tab %d, shown %s, focus %s, keys %s" % [
				options.get_tab_strip().get_tab(), page.is_visible_in_tree(),
				_root.gui_get_focus_owner(), attack.get_key_texts(),
			]
	))
	_press_key(KEY_ENTER)
	var listening: bool = page.get_listening_row() == attack and attack.is_listening()
	var listen_hint: StringName = options.get_hint_context()
	_press_key(KEY_ESCAPE)
	var cancelled: bool = not page.is_listening() and attack.has_focus() and backs[0] == 0
	_check.call("tab (keys): Enter listens, Esc cancels it without going back", (
			listening and listen_hint == CombatOptions.HINT_KEYS_LISTEN and cancelled
	), "listening %s, hint %s, cancelled %s, backs %d" % [
		listening, listen_hint, cancelled, backs[0],
	])
	_press_key(KEY_ENTER)
	_press_key(KEY_B)
	var rebound: bool = (
			options.get_edited().keyboard_bindings.get(&"menu_attack", "") == "key:B"
			and attack.get_key_texts() == PackedStringArray(["B"])
			and not _settings().keyboard_bindings.has(&"menu_attack")
			and options.is_changed()
			and options.get_status_text() == "Attack is now B. Press Apply to keep it."
	)
	_check.call("tab (keys): Enter then B rebinds Attack, unsaved", rebound, (
			"%s, '%s'" % [options.get_edited().keyboard_bindings, options.get_status_text()]
	))
	_press_key(KEY_ENTER)
	_press_key(KEY_ENTER)
	var refused: bool = (
			options.get_edited().keyboard_bindings.get(&"menu_attack", "") == "key:B"
			and options.get_status_text().contains("stays with Select.")
			and not page.is_listening()
	)
	_check.call("tab (keys): Enter while listening is Select's, refused", refused, (
			options.get_status_text()
	))
	var end_turn: KeyRebindRow = page.get_row(&"end_turn")
	var find: KeyRebindRow = page.get_row(&"find_objective")
	end_turn.grab_focus()
	_press_key(KEY_ENTER)
	_press_key(KEY_G)
	var swapped: bool = (
			end_turn.get_key_texts() == PackedStringArray(["G"])
			and find.get_key_texts() == PackedStringArray(["T"])
			and end_turn.is_flashing() and find.is_flashing()
			and options.get_status_text().begins_with("End turn is now G; Find objective took T.")
	)
	_check.call("tab (keys): End Turn onto G swaps with Find objective, both rows flashing",
			swapped, "'%s', %s %s" % [
				options.get_status_text(), end_turn.get_key_texts(), find.get_key_texts(),
			])
	options.get_apply_button().grab_focus()
	_press_key(KEY_ENTER)
	var applied: PackedStringArray = _ids_in_map(&"end_turn")
	_check.call("tab (keys): Apply saves the rebinding and the input map takes it", (
			_settings().keyboard_bindings.get(&"end_turn", "") == "key:G"
			and applied.has("key:G") and not applied.has("key:T")
	), str(applied))
	_press_key(KEY_Q)
	_check.call("tab (keys): Q returns to General, Reset hidden", (
			options.get_tab_strip().get_tab() == 0
			and not page.is_visible_in_tree()
			and not options.get_reset_button().visible
			and options.get_hint_context() == CombatOptions.HINT_GENERAL
	), str(options.get_tab_strip().get_tab()))
	frame.free()
	_saves.call(&"save_settings", SettingsData.new())


# Pad: RB reaches Key mapping; up reaches the switch, right and A choose Controller, down the first
# pad row (Peek at the map); A listens and A again is refused for Select; B cancels a listen
# without going back; A then an unused button rebinds it; no keyboard-only row shows; a swap that
# would clash elsewhere is refused with its reason.
func _test_tab_pad() -> void:
	var frame: Control = _frame()
	var options: CombatOptions = _options(frame)
	var backs: Array[int] = [0]
	options.back_pressed.connect(func() -> void: backs[0] += 1)
	var page: KeyMappingPage = options.get_key_page()
	_press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_lay_out(frame)
	_press_pad(JOY_BUTTON_DPAD_UP)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_A)
	_lay_out(frame)
	var on_controller: bool = page.get_family() == CONTROLLER
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	var peek: KeyRebindRow = page.get_row(&"fast_forward", "Action menu")
	var first: bool = peek != null and peek.has_focus()
	var hidden_keys_only: bool = (
			page.get_row(&"menu_attack") == null and page.get_row(&"end_turn") == null
			and page.get_row(&"ui_up", "Map").get_key_texts() == PackedStringArray(["D-pad"])
	)
	_check.call("tab (pad): RB, up, right, A reach Controller; down its first row; one D-pad cap", (
			on_controller and first and hidden_keys_only
	), "controller %s, focus %s, keys-only hidden %s" % [
		on_controller, _root.gui_get_focus_owner(), hidden_keys_only,
	])
	_press_pad(JOY_BUTTON_A)
	var listening: bool = page.get_listening_row() == peek
	_press_pad(JOY_BUTTON_A)
	var refused: bool = (
			not page.is_listening()
			and options.get_edited().controller_bindings.is_empty()
			and options.get_status_text().contains("Select")
	)
	_press_pad(JOY_BUTTON_A)
	_press_pad(JOY_BUTTON_B)
	var cancelled: bool = not page.is_listening() and peek.has_focus() and backs[0] == 0
	_check.call("tab (pad): A listens; A is refused for Select; B cancels without going back", (
			listening and refused and cancelled
	), "listening %s, refused %s '%s', cancelled %s, backs %d" % [
		listening, refused, options.get_status_text(), cancelled, backs[0],
	])
	_press_pad(JOY_BUTTON_A)
	_press_pad(FREE_BUTTON)
	var id: String = options.get_edited().controller_bindings.get(&"fast_forward", "")
	_check.call("tab (pad): A then an unused button rebinds Peek at the map", (
			id == "button:%d" % [FREE_BUTTON] and options.is_changed()
	), id)
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	var moved: bool = not peek.has_focus() and _root.gui_get_focus_owner() is KeyRebindRow
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	var crossed: Control = _root.gui_get_focus_owner()
	var is_right: bool = (
			crossed is KeyRebindRow
			and (crossed as KeyRebindRow).get_meta(&"group", "") == "Map"
	)
	_check.call("tab (pad): the d-pad walks a column and crosses to the Map column", (
			moved and is_right
	), "moved %s, crossed to %s" % [moved, crossed])
	page.start_listening(page.get_row(&"find_objective"))
	_press_pad(JOY_BUTTON_RIGHT_STICK)
	var blocked: String = options.get_status_text()
	_check.call("tab (pad): Find objective onto the right stick says why the swap is refused", (
			blocked.contains("can't swap:") and blocked.contains("would clash with Details.")
			and not options.get_edited().controller_bindings.has(&"find_objective")
	), blocked)
	frame.free()
	_saves.call(&"save_settings", SettingsData.new())


# Mouse: a click on the tab and a row listens; a click elsewhere cancels; the switch's segment
# shows the Controller rows.
func _test_tab_mouse() -> void:
	var frame: Control = _frame()
	var options: CombatOptions = _options(frame)
	var page: KeyMappingPage = options.get_key_page()
	options.get_tab_strip().step(1)
	_lay_out(frame)
	var attack: KeyRebindRow = page.get_row(&"menu_attack")
	_click(attack)
	var listening: bool = page.get_listening_row() == attack
	_click_at(options.get_global_rect().position + Vector2(4.0, 4.0))
	var cancelled: bool = not page.is_listening()
	_click(page.get_device_choice().get_segment(CONTROLLER))
	_lay_out(frame)
	_check.call("tab (mouse): a click listens, a click elsewhere cancels, a segment switches", (
			listening and cancelled and page.get_family() == CONTROLLER
			and page.get_row(&"menu_attack") == null
	), "listening %s, cancelled %s, family %d" % [listening, cancelled, page.get_family()])
	page.set_family(KEYBOARD)
	var choice: OptionChoice = page.get_device_choice()
	_check.call("tab (mouse): back on Keyboard from code, only its segment shows chosen", (
			choice.get_segment(KEYBOARD).button_pressed
			and not choice.get_segment(CONTROLLER).button_pressed
	), "keyboard %s, controller %s" % [
		choice.get_segment(KEYBOARD).button_pressed, choice.get_segment(CONTROLLER).button_pressed,
	])
	frame.free()


# The overlay sits after the panel, as in gameplay.tscn, so it reads F1 first: while End Turn's row
# listens, F1 reaches the row (a swap with All controls, unapplied) and the overlay stays shut;
# with no row listening F1 opens it, the input map unchanged until Apply.
func _test_f1_while_listening() -> void:
	var frame: Control = _frame()
	var options: CombatOptions = _options(frame)
	var overlay: AllControls = ALL_CONTROLS_SCENE.instantiate()
	_root.add_child(overlay)
	var page: KeyMappingPage = options.get_key_page()
	options.get_tab_strip().step(1)
	_lay_out(frame)
	page.start_listening(page.get_row(&"end_turn"))
	_press_key(KEY_F1)
	var shut: bool = not overlay.is_open()
	var told: String = options.get_status_text()
	_press_key(KEY_F1)
	var opened: bool = overlay.is_open()
	overlay.close()
	_root.get_tree().paused = false
	_check.call("F1 while a row listens reaches the row, not the overlay; then opens it", (
			shut and told.begins_with("End turn is now F1; All controls took T.") and opened
	), "shut %s, '%s', opened %s" % [shut, told, opened])
	overlay.free()
	frame.free()


# Reset asks first, focus on Cancel: Esc changes nothing and doesn't go back; Reset clears the
# tab's family only, unsaved until Apply.
func _test_reset() -> void:
	var settings: SettingsData = SettingsData.new()
	settings.keyboard_bindings = {&"end_turn": "key:Y"}
	settings.controller_bindings = {&"fast_forward": "button:15"}
	_saves.call(&"save_settings", settings)
	var frame: Control = _frame()
	var options: CombatOptions = _options(frame)
	var backs: Array[int] = [0]
	options.back_pressed.connect(func() -> void: backs[0] += 1)
	var page: KeyMappingPage = options.get_key_page()
	options.get_tab_strip().step(1)
	_lay_out(frame)
	var reset: Button = options.get_reset_button()
	reset.grab_focus()
	_press_key(KEY_ENTER)
	var dialog: MenuDialog = page.get_reset_dialog()
	var asked: bool = (
			page.is_asking()
			and dialog.get_cancel_button().has_focus()
			and options.get_hint_context() == CombatOptions.HINT_CONFIRM
			and dialog.get_question().contains("keyboard key")
	)
	_press_key(KEY_E)
	var stayed: bool = options.get_tab_strip().get_tab() == CombatOptions.TAB_KEYS
	_press_key(KEY_ESCAPE)
	var declined: bool = (
			not page.is_asking() and reset.has_focus() and backs[0] == 0
			and options.get_edited().keyboard_bindings.has(&"end_turn")
	)
	_check.call("reset: asks first, focus on Cancel; E and Esc neither leave nor go back", (
			asked and stayed and declined
	), "asked %s, stayed %s, declined %s, backs %d" % [asked, stayed, declined, backs[0]])
	_press_key(KEY_ENTER)
	dialog.get_confirm_button().grab_focus()
	_press_key(KEY_ENTER)
	var edited: SettingsData = options.get_edited()
	_check.call("reset: Reset clears the keyboard overrides only, unsaved until Apply", (
			not page.is_asking()
			and edited.keyboard_bindings.is_empty()
			and edited.controller_bindings == {&"fast_forward": "button:15"}
			and _settings().keyboard_bindings.has(&"end_turn")
			and options.get_status_text() == "Keyboard bindings reset. Press Apply to keep it."
			and page.get_row(&"end_turn").get_key_texts() == PackedStringArray(["T"])
	), "%s, '%s'" % [edited.keyboard_bindings, options.get_status_text()])
	frame.free()
	_saves.call(&"save_settings", SettingsData.new())


# A Combat options panel on frame, laid out and editing the settings in effect, on General.
func _options(frame: Control) -> CombatOptions:
	var options: CombatOptions = COMBAT_OPTIONS_SCENE.instantiate()
	frame.add_child(options)
	options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	options.reload()
	_lay_out(frame)
	options.focus_first()
	return options


func _listed_key(overlay: AllControls, action: StringName) -> String:
	for group: ControlsGroup in overlay.get_control_groups():
		for row: ControlsRow in group.get_rows():
			if row.action == action:
				return row.get_key_text()
	return ""


static func _ids_in_map(action: StringName) -> PackedStringArray:
	var ids: PackedStringArray = []
	for event: InputEvent in InputMap.action_get_events(action):
		ids.append(KeyBindings.id_of(event))
	return ids


func _settings() -> SettingsData:
	return _saves.get(&"settings") as SettingsData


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
	_click_at(control.get_global_rect().get_center())


func _click_at(point: Vector2) -> void:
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


## A hint source in IDLE with End Turn live, for the hint bar.
class LiveSource:
	extends HintSource

	func get_hint_context() -> StringName:
		return &"IDLE"

	func get_live_actions() -> Array[StringName]:
		return [&"end_turn"]
