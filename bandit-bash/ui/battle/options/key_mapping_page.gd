# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_mapping_page.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name KeyMappingPage
extends VBoxContainer
## Combat options' Key mapping tab: a Keyboard / Controller switch, then the Action menu, Forecast
## and Map groups, one [KeyRebindRow] per action, and the note on clashes.
##
## Edits the [SettingsData] given to [method show_settings] in place, emitting [signal changed];
## the [CombatOptions] panel applies it. A row pressed listens: the next key or button (by the tab)
## rebinds its action through [method KeyBindings.rebind], a clash in a shared context swapping the
## two rows, which flash; Esc or B cancels. Reset to defaults asks first ([MenuDialog]) and clears
## the tab's family. Keys, pads and the mouse reach every row.
##
## @tutorial(Save system, Settings): docs/design/save-system.md

# ============================================================
# INPUT MAP SETUP:
#   (any key, button, stick or trigger)  (_input while a row listens: the tab's family's press
#                                         rebinds it, the other family's is taken and ignored)
#   "ui_cancel" -> Escape; pad B         (_input while a row listens: cancels, whichever tab;
#                                         read before any rebind, so neither can be bound)
#   Mouse button                         (_input while a row listens: cancels)
#   "ui_up" / "ui_down" / "ui_left" /    (not read here: the GUI moves focus through the rows'
#   "ui_right" / "ui_accept"              neighbours (_link_focus) and presses the focused one)
# While a row listens every key, button and axis event is taken in _input, so Combat options, the
# pause menu and the battle beneath read none; mouse motion passes. AllControls reads F1 first and
# lets it through while the page is in LISTENING_GROUP.
# ============================================================

## A rebinding or Reset changed the settings being edited; [signal told] follows.
signal changed()

## A line for the status: what a rebinding or Reset did, or why a key was refused.
signal told(text: String)

# ASSUMPTION: (P24 542) the rows and their words: the board's three groups, one row per action
# (Q and E split), the fixed rows the board shows kept muted, the actions it leaves out added to
# Map. A row lists [label, actions, is_fixed]; the same action may stand in two groups.
## The groups, top to bottom in their column: title, column (0 left, 1 right) and rows.
const GROUPS: Array[Dictionary] = [
	{"title": "Action menu", "column": 0, "rows": [
		["Attack", [&"menu_attack"], false],
		["Use", [&"menu_use"], false],
		["Wait", [&"menu_wait"], false],
		["Rune", [&"menu_rune"], false],
		["Item (Pouch)", [&"menu_item"], false],
		["Shove", [&"menu_shove"], false],
		["Demolish", [&"menu_demolish"], false],
		["Peek at the map", [&"fast_forward"], false],
		["Point", [&"ui_up", &"ui_down", &"ui_left", &"ui_right"], true],
		["Choose pointed", [&"ui_accept"], true],
		["Cancel move", [&"ui_cancel"], true],
	]},
	{"title": "Forecast", "column": 0, "rows": [
		["Confirm", [&"ui_accept"], true],
		["Change weapon", [&"cycle_weapon"], false],
		["Previous target", [&"target_prev"], false],
		["Next target", [&"target_next"], false],
		["Details", [&"forecast_details"], false],
		["Back", [&"ui_cancel"], true],
	]},
	{"title": "Map", "column": 1, "rows": [
		["Move cursor", [&"ui_up", &"ui_down", &"ui_left", &"ui_right"], true],
		["Select", [&"ui_accept"], true],
		["Previous unit", [&"target_prev"], false],
		["Next unit", [&"target_next"], false],
		["End turn", [&"end_turn"], false],
		["Pause", [&"ui_cancel", &"open_menu"], true],
		["Runes", [&"open_runes"], false],
		["Unit info", [&"unit_detail"], false],
		["Danger zone", [&"toggle_danger_zone"], false],
		["Enemy intent", [&"intent_info"], false],
		["Event log", [&"event_log_focus"], false],
		["Scroll the log up", [&"event_log_scroll_up"], false],
		["Scroll the log down", [&"event_log_scroll_down"], false],
		["Heirlooms", [&"heirloom_bar_focus"], false],
		["Find objective", [&"find_objective"], false],
		["Co-op maps", [&"ally_maps"], false],
		["Fast playback", [&"fast_forward"], false],
		["Skip playback", [&"skip_playback"], false],
		["All controls", [&"all_controls"], false],
	]},
]

## The group the page is in while a row listens: [AllControls], which reads F1 before the page
## does, leaves the press to it then.
const LISTENING_GROUP: StringName = &"key_mapping_listening"

const _HEADING_SCENE: PackedScene = preload("res://ui/battle/options/key_group_heading.tscn")
const _ROW_SCENE: PackedScene = preload("res://ui/battle/options/key_rebind_row.tscn")

## The hint beside the switch on the Keyboard tab.
@export var key_hint_text: String = "Select a row, then press the new key"

## The hint beside the switch on the Controller tab.
@export var button_hint_text: String = "Select a row, then press the new button"

## The status after a rebinding: [code]%s[/code] the row's label, then the new key.
@export var rebound_format: String = "%s is now %s."

## The status after a swap: the row's label and new key, then the other row's and the old key.
@export var swapped_format: String = "%s is now %s; %s took %s."

## The status when a key is refused: [code]%s[/code] the key, then the action keeping it.
@export var refused_format: String = "%s stays with %s."

## The status when a swap is refused, the row's old key clashing where the other action is live:
## the key pressed, the old key, then the action it would clash with.
@export var blocked_format: String = "%s can't swap: %s would clash with %s."

## The Reset question's heading.
@export var reset_title: String = "Reset to defaults"

## The Reset question: [code]%s[/code] the tab's bindings ([member key_family_text] or
## [member button_family_text]).
@export var reset_question_format: String = (
		"Every %s goes back to the game's default. Nothing changes until you press Apply."
)

## What the Reset question calls the Keyboard tab's bindings.
@export var key_family_text: String = "keyboard key"

## What the Reset question calls the Controller tab's bindings.
@export var button_family_text: String = "controller button"

## The Reset question's button that changes nothing.
@export var reset_cancel_text: String = "Cancel"

## The Reset question's button that resets.
@export var reset_confirm_text: String = "Reset"

## The status after Reset: [code]%s[/code] the tab's name.
@export var reset_done_format: String = "%s bindings reset."

# ASSUMPTION: (P24 545) what a refusal calls an action no row offers.
## What a refusal names an action that has no row of its own: the fixed and out-of-battle ones.
## [b]Missing:[/b] the action's name, capitalised.
@export var other_names: Dictionary[StringName, String] = {
	&"ui_accept": "Select",
	&"ui_cancel": "Back",
	&"ui_up": "Move",
	&"ui_down": "Move",
	&"ui_left": "Move",
	&"ui_right": "Move",
	&"open_menu": "Pause",
	&"toggle_save_debug": "the save debug panel",
	&"carousel_prev": "Previous, outside battle",
	&"carousel_next": "Next, outside battle",
	&"ready_toggle": "Ready, outside battle",
	&"team_panel": "Team, outside battle",
	&"compare_item": "Compare, outside battle",
	&"open_army": "Army, outside battle",
	&"open_heirlooms": "Heirlooms, outside battle",
}

# ASSUMPTION: (P24 556) a pad row of the four d-pad buttons shows one cap, as the board's one
# "Arrows" cap for the keys; four would widen the panel over the HUD at 720p.
## The one cap of a row whose inputs are the four d-pad buttons (Point, Move cursor).[br]
## [b]Empty:[/b] each button its own cap.
@export var pad_arrows_text: String = "D-pad"

## The pad labels the status line names buttons with, as the rows' caps do.[br]
## [b]Unset:[/b] a button is named by its id ("button:8").
@export var glyphs: ControlGlyphTable = null

## The control below the last rows, which down reaches from them: the panel's Reset button.[br]
## [b]Unset:[/b] down stops at the last row.
var below: Control = null:
	set(value):
		below = value
		if is_node_ready():
			_link_focus()

var _settings: SettingsData = SettingsData.new()
var _family: KeyBindings.Family = KeyBindings.Family.KEYBOARD
var _rows: Array[KeyRebindRow] = []
var _listening: KeyRebindRow = null
var _focus_after_ask: Control = null

@onready var _device_choice: OptionChoice = %DeviceChoice
@onready var _hint: Label = %Hint
@onready var _left: VBoxContainer = %Left
@onready var _right: VBoxContainer = %Right
@onready var _note: Control = %Note
@onready var _dialog: MenuDialog = %ResetDialog
@onready var _device: InputDeviceAdapter = %InputDeviceAdapter


func _ready() -> void:
	_build()
	_device_choice.chosen.connect(_on_device_choice_chosen)
	_dialog.confirmed.connect(_on_reset_dialog_confirmed)
	_dialog.cancelled.connect(_on_reset_dialog_cancelled)
	_device.family_changed.connect(_on_device_family_changed)
	visibility_changed.connect(_on_visibility_changed)
	show_settings(_settings)


func _input(event: InputEvent) -> void:
	if _listening == null:
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	# ASSUMPTION: (P24 552) a click cancels a listen; no mouse button can be bound.
	if click != null:
		if click.pressed:
			get_viewport().set_input_as_handled()
			cancel_listening()
		return
	if not (
			event is InputEventKey
			or event is InputEventJoypadButton
			or event is InputEventJoypadMotion
	):
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		cancel_listening()
		return
	var id: String = KeyBindings.id_of_press(event, _family)
	if not id.is_empty():
		_rebind(id)


## Shows [param settings]' bindings and edits them from now on.
func show_settings(settings: SettingsData) -> void:
	_settings = settings
	if is_node_ready():
		cancel_listening()
		refresh()


## Shows [param family]'s tab, as the switch does.
func set_family(family: KeyBindings.Family) -> void:
	cancel_listening()
	_family = family
	if is_node_ready():
		_device_choice.choose(family)
		refresh()


## The tab shown.
func get_family() -> KeyBindings.Family:
	return _family


## Shows every row's binding for the tab, hiding the rows it has none for, and links focus.
func refresh() -> void:
	_hint.text = key_hint_text if _family == KeyBindings.Family.KEYBOARD else button_hint_text
	var shown: InputDeviceAdapter.Family = _shown_family()
	var overrides: Dictionary[StringName, String] = _settings.bindings_of(_family)
	for row: KeyRebindRow in _rows:
		var ids: PackedStringArray = []
		for action: StringName in row.actions:
			var found: PackedStringArray = KeyBindings.ids_of(action, _family, overrides)
			if not found.is_empty() and not ids.has(found[0]):
				ids.append(found[0])
		row.show_ids(ids, shown, pad_arrows_text if _is_dpad(ids) else "")
		if row.is_fixed:
			row.visible = not ids.is_empty()
		else:
			row.visible = KeyBindings.is_offered(row.get_action(), _family)
	for group: Node in _left.get_children() + _right.get_children():
		var box: VBoxContainer = group as VBoxContainer
		if box != null:
			box.visible = _has_shown_row(box)
	_link_focus()
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused is KeyRebindRow and not focused.visible:
		focus_first()


## Focuses the first row that can be rebound.
func focus_first() -> void:
	for row: KeyRebindRow in _focusable_rows(0) + _focusable_rows(1):
		row.grab_focus()
		return


## Every row, shown or not, top to bottom, left column first.
func get_rows() -> Array[KeyRebindRow]:
	return _rows.duplicate()


## The first row shown for [param action] in the group titled [param group] (any group when
## empty); null for none.
func get_row(action: StringName, group: String = "") -> KeyRebindRow:
	for row: KeyRebindRow in _rows:
		if row.visible and row.actions.has(action):
			if group.is_empty() or row.get_meta(&"group", "") == group:
				return row
	return null


## The Keyboard / Controller switch.
func get_device_choice() -> OptionChoice:
	return _device_choice


## The hint beside the switch.
func get_hint_text() -> String:
	return _hint.text


## The Reset question.
func get_reset_dialog() -> MenuDialog:
	return _dialog


## Starts listening on [param row] for its action's new binding, as pressing it does; a fixed or
## hidden row is ignored.
func start_listening(row: KeyRebindRow) -> void:
	if row == null or row.is_fixed or not row.visible:
		return
	cancel_listening()
	_listening = row
	add_to_group(LISTENING_GROUP)
	row.set_listening(true, _family, _shown_chip())


## Stops listening with nothing changed; focus stays on the row.
func cancel_listening() -> void:
	if _listening == null:
		return
	var row: KeyRebindRow = _listening
	_listening = null
	remove_from_group(LISTENING_GROUP)
	row.set_listening(false, _family, _shown_chip())
	if row.is_visible_in_tree():
		row.grab_focus()


## The row listening; null for none.
func get_listening_row() -> KeyRebindRow:
	return _listening


## Whether a row listens.
func is_listening() -> bool:
	return _listening != null


## Asks whether to reset the tab's bindings; Reset clears them, Cancel changes nothing. Focus
## returns to the control that had it.
func ask_reset() -> void:
	cancel_listening()
	_focus_after_ask = get_viewport().gui_get_focus_owner()
	var what: String = key_family_text if _family == KeyBindings.Family.KEYBOARD else (
			button_family_text
	)
	_dialog.ask(
			reset_title, reset_question_format % [what], reset_cancel_text, reset_confirm_text,
			MenuDialog.WIDE_WIDTH
	)


## Whether the Reset question is open.
func is_asking() -> bool:
	return _dialog.is_open()


## What [param action] is called in messages: its first row's label, else [member other_names]'.
func name_of(action: StringName) -> String:
	for row: KeyRebindRow in _rows:
		if not row.is_fixed and row.get_action() == action:
			return row.label_text
	if other_names.has(action):
		return other_names[action]
	return String(action).capitalize()


func _build() -> void:
	for spec: Dictionary in GROUPS:
		var column: VBoxContainer = _left if spec["column"] == 0 else _right
		var group: VBoxContainer = VBoxContainer.new()
		group.add_theme_constant_override(&"separation", 1)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(group)
		var heading: KeyGroupHeading = _HEADING_SCENE.instantiate()
		heading.title_text = spec["title"]
		group.add_child(heading)
		for line: Array in spec["rows"]:
			var row: KeyRebindRow = _ROW_SCENE.instantiate()
			row.label_text = line[0]
			var actions: Array[StringName] = []
			for action: StringName in line[1]:
				actions.append(action)
			row.actions = actions
			row.is_fixed = line[2]
			row.set_meta(&"group", spec["title"])
			group.add_child(row)
			row.pressed.connect(start_listening.bind(row))
			_rows.append(row)
	_right.move_child(_note, -1)


func _rebind(id: String) -> void:
	var row: KeyRebindRow = _listening
	cancel_listening()
	var action: StringName = row.get_action()
	var overrides: Dictionary[StringName, String] = _settings.bindings_of(_family)
	var old: String = KeyBindings.bound_id(action, _family, overrides)
	var result: KeyBindings.Rebind = KeyBindings.rebind(overrides, action, _family, id)
	var shown: InputDeviceAdapter.Family = _shown_family()
	if not result.is_done:
		var pressed: String = KeyCap.text_of(id, shown, glyphs)
		var refuser: String = name_of(result.refused_by)
		if KeyBindings.ids_of(result.refused_by, _family, overrides).has(id):
			told.emit(refused_format % [pressed, refuser])
		else:
			told.emit(blocked_format % [pressed, KeyCap.text_of(old, shown, glyphs), refuser])
		return
	if id == old:
		return
	refresh()
	var flashed: Array[StringName] = [action]
	flashed.append_array(result.swapped)
	for shown_row: KeyRebindRow in _rows:
		if shown_row.visible and not shown_row.is_fixed and flashed.has(shown_row.get_action()):
			shown_row.flash()
	changed.emit()
	var key: String = KeyCap.text_of(id, shown, glyphs)
	if result.swapped.is_empty():
		told.emit(rebound_format % [row.label_text, key])
	else:
		told.emit(swapped_format % [
			row.label_text, key, name_of(result.swapped[0]), KeyCap.text_of(old, shown, glyphs),
		])


# The pad family the Controller tab names its buttons for: the pad in use, else an Xbox pad's, as
# the all-controls overlay does; keyboard and mouse on the Keyboard tab.
func _shown_family() -> InputDeviceAdapter.Family:
	# ASSUMPTION: (P24 553) the Controller tab names buttons for the pad in use, else an Xbox pad.
	if _family == KeyBindings.Family.KEYBOARD:
		return InputDeviceAdapter.Family.KEYBOARD_MOUSE
	if _device.is_pad():
		return _device.get_family()
	return InputDeviceAdapter.Family.XBOX


func _shown_chip() -> ActionKeyChip.Shown:
	return _shown_family() as int as ActionKeyChip.Shown


func _focusable_rows(column: int) -> Array[KeyRebindRow]:
	var found: Array[KeyRebindRow] = []
	var box: VBoxContainer = _left if column == 0 else _right
	for row: KeyRebindRow in _rows:
		if row.visible and not row.is_fixed and box.is_ancestor_of(row):
			if (row.get_parent() as Control).visible:
				found.append(row)
	return found


# Up and down walk a column, from the switch above its first row to below under its last; left and
# right cross to the other column's row at the same place, or its last; Tab walks them all.
func _link_focus() -> void:
	var columns: Array[Array] = [_focusable_rows(0), _focusable_rows(1)]
	var above: Control = _device_choice.get_segment(_device_choice.get_chosen())
	var walk: Array[KeyRebindRow] = []
	for side: int in 2:
		var rows: Array = columns[side]
		var other: Array = columns[1 - side]
		for index: int in rows.size():
			var row: KeyRebindRow = rows[index]
			walk.append(row)
			var up: Control = above if index == 0 else rows[index - 1]
			var down: Control = row if index == rows.size() - 1 else rows[index + 1]
			if index == rows.size() - 1 and is_instance_valid(below):
				down = below
			var across: Control = row
			if not other.is_empty():
				across = other[mini(index, other.size() - 1)]
			row.focus_neighbor_top = row.get_path_to(up) if up != null else NodePath()
			row.focus_neighbor_bottom = row.get_path_to(down)
			row.focus_neighbor_left = row.get_path_to(across)
			row.focus_neighbor_right = row.get_path_to(across)
	for index: int in walk.size():
		var row: KeyRebindRow = walk[index]
		row.focus_next = row.get_path_to(walk[(index + 1) % walk.size()])
		row.focus_previous = row.get_path_to(walk[(index - 1 + walk.size()) % walk.size()])
	if not columns[0].is_empty():
		for choice: int in 2:
			var segment: Button = _device_choice.get_segment(choice)
			if segment != null:
				segment.focus_neighbor_bottom = segment.get_path_to(columns[0][0] as Control)


func _on_device_choice_chosen(index: int) -> void:
	set_family(index as KeyBindings.Family)


func _on_device_family_changed(_family_now: InputDeviceAdapter.Family) -> void:
	if _family == KeyBindings.Family.CONTROLLER:
		refresh()


func _on_reset_dialog_confirmed() -> void:
	# ASSUMPTION: (P24 546) Reset clears the tab's family only; the other tab's keys stay.
	_settings.bindings_of(_family).clear()
	refresh()
	changed.emit()
	told.emit(reset_done_format % [_device_choice.choices[_family]])
	_restore_focus()


func _on_reset_dialog_cancelled() -> void:
	_restore_focus()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		cancel_listening()


func _restore_focus() -> void:
	if is_instance_valid(_focus_after_ask) and _focus_after_ask.is_visible_in_tree():
		_focus_after_ask.grab_focus()
	_focus_after_ask = null


static func _has_shown_row(group: VBoxContainer) -> bool:
	for child: Node in group.get_children():
		if child is KeyRebindRow and (child as KeyRebindRow).visible:
			return true
	return false


# Whether ids are the four d-pad buttons, which a row shows as one cap.
static func _is_dpad(ids: PackedStringArray) -> bool:
	var dpad: PackedStringArray = []
	for button: JoyButton in [
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	]:
		dpad.append("button:%d" % [button])
	if ids.size() != dpad.size():
		return false
	for id: String in ids:
		if not dpad.has(id):
			return false
	return true
