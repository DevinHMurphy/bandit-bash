# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     send_panel.gd
# Author:
# Created:  November 23, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SendPanel
extends PanelContainer
## A co-op winner's send ([SendUnitsCommand]), as the CCoopSend boards lay it out over a dimmed
## screen: on the left the units it could send ([SendUnitRow]s, none picked at first) under "Your
## units · N picked · N away", and the units it already sent ([SentUnitRow]s) under "Already sent";
## on the right every other map ([MapStatusRow]s, one picked as the target) and the game's rule for
## where units may go; Close, Send none and Send. While any map is frozen its [FrozenBanner] states
## the rule, Send none hides and only frozen maps can be picked. Send and Send none each ask first,
## since both are final ([method CoopViewModel.arrival_turn]). [CoopBattle] opens it and sends what
## it confirms; the encounter checks it again. Picking a unit on another won map drops picks from
## any other map.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions, read through the GUI unless noted):
#   "ui_up" / "ui_down"     -> arrows; d-pad, left  (focus down the left column: units, then the
#                              stick                   units already sent, then the buttons; and
#                                                      down the right column: the maps, then the
#                                                      buttons)
#   "ui_left" / "ui_right"  -> arrows; d-pad, left  (across the columns, a row to the row level
#                              stick                   with it; along the buttons)
#   "ui_accept"             -> Enter, Space; pad A   (a unit row: pick or drop it; a map: pick it;
#                              [Cross]                 a button: press it; a sent row: nothing)
#   "ui_cancel"             -> Esc; pad B [Circle]   (read in _input while shown, before the pause
#                                                      menu: from the question, back to the picks;
#                                                      from the picks, close, as Close does)
#   Mouse: a click on a row or button; the wheel scrolls the unit list.
# Hint contexts: SEND, SEND_CONFIRM ([CoopBattle.LIVE_ACTIONS]).
# ============================================================

## The seat confirmed a send: [param unit_ids] from the won map [param source_id] to the map
## [param target_id]; no units and [constant SendUnitsCommand.NO_TARGET] for Send none.
signal send_confirmed(unit_ids: PackedStringArray, source_id: int, target_id: int)

## Close, or Back from the picks, was pressed.
signal closed()

# ASSUMPTION: the panel's wordings; no design doc words them.
const _PICK_HINT: String = "Pick units, then one map"
const _NONE_QUESTION: String = "Send no units? You can't send later, unless a map freezes."
const _SENDING: String = "Sending…"
# ASSUMPTION: P24 527, the rule note in the game's words, never the board's "Only a frozen map".
const _RULE_OPEN: String = "Any map still being fought can take units. You send once."
const _RULE_FROZEN: String = "While a map is frozen, only a frozen map can take units."
# ASSUMPTION: P24 525, the heading and the primary button's words.
const _UNITS_HEADING: String = "Your units · %d picked · %d away"
const _SEND_TEXT: String = "Send %s to %s"
const _SEND_IDLE: String = "Send"

## The unit row scene ([SendUnitRow]).[br]
## [b]Unset:[/b] no unit rows show and an error is reported.
@export var unit_row_scene: PackedScene = preload("res://ui/battle/coop/send_unit_row.tscn")

## The row scene of a unit already sent ([SentUnitRow]).[br]
## [b]Unset:[/b] no sent rows show and an error is reported.
@export var sent_row_scene: PackedScene = preload("res://ui/battle/coop/sent_unit_row.tscn")

## The map row scene ([MapStatusRow]).[br]
## [b]Unset:[/b] no map rows show and an error is reported.
@export var map_row_scene: PackedScene = preload("res://ui/battle/coop/map_status_row.tscn")

## The tallest the left column's list grows before it scrolls, so the panel fits at 1280×720.[br]
## [b]Units:[/b] base units. [b]0:[/b] the list never shows a row.
@export_range(0.0, 600.0, 1.0) var max_unit_list_height: float = 330.0

## How opaque the dim laid over the screen under the panel is, the bottom row left clear.[br]
## [b]0.0:[/b] no dim. [b]1.0:[/b] the battle screen's colour, opaque.
@export_range(0.0, 1.0, 0.05) var dim_alpha: float = UiTokens.DIM_PAUSE_ALPHA

var _encounter: CombatEncounter = null
var _seat: int = -1
var _picked: PackedStringArray = []
var _source_id: int = -1
var _target_id: int = SendUnitsCommand.NO_TARGET
# The send asked about on the question page: units, source, target.
var _asked_units: PackedStringArray = []
var _asked_source: int = -1
var _asked_target: int = SendUnitsCommand.NO_TARGET
var _is_sending: bool = false
var _away: int = 0

@onready var _dim: ColorRect = %Dim
@onready var _rule: FrozenBanner = %Rule
@onready var _pick_page: Control = %PickPage
@onready var _units_swatch: SeatSwatch = %UnitsSwatch
@onready var _units_label: Label = %UnitsLabel
@onready var _unit_scroll: ScrollContainer = %UnitScroll
@onready var _list: VBoxContainer = %List
@onready var _unit_rows: VBoxContainer = %UnitRows
@onready var _sent_label: Label = %SentLabel
@onready var _sent_rows: VBoxContainer = %SentRows
@onready var _map_rows: VBoxContainer = %MapRows
@onready var _rule_note: Label = %RuleNote
@onready var _status: Label = %Status
@onready var _send_button: Button = %SendButton
@onready var _none_button: Button = %SendNoneButton
@onready var _close_button: Button = %CloseButton
@onready var _confirm_page: Control = %ConfirmPage
@onready var _question: Label = %Question
@onready var _confirm_button: Button = %ConfirmButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	visible = false
	_dim.color = UiTokens.combat_with_alpha(UiTokens.COMBAT_SCREEN, dim_alpha)
	_send_button.pressed.connect(_on_send_button_pressed)
	_none_button.pressed.connect(_on_send_none_button_pressed)
	_close_button.pressed.connect(_on_close_button_pressed)
	_confirm_button.pressed.connect(_on_confirm_button_pressed)
	_back_button.pressed.connect(_on_back_button_pressed)
	_list.resized.connect(_fit_list)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _confirm_page.visible:
		_show_picks()
	else:
		closed.emit()


## Opens on [param seat]'s send in [param encounter], nothing picked, focus on the first row.
func open(encounter: CombatEncounter, seat: int) -> void:
	_encounter = encounter
	_seat = seat
	_picked = []
	_source_id = -1
	_target_id = SendUnitsCommand.NO_TARGET
	_is_sending = false
	_status.text = _PICK_HINT
	_units_swatch.seat = seat
	visible = true
	refresh()
	_show_picks()


## Reads the encounter again, keeping each pick that is still allowed; called as the battle moves.
func refresh() -> void:
	if _encounter == null or not visible:
		return
	var units: Array[CoopViewModel.SendableUnit] = CoopViewModel.sendable(_encounter, _seat)
	var kept: PackedStringArray = []
	for unit: CoopViewModel.SendableUnit in units:
		if _picked.has(unit.unit_id) and unit.source_session_id == _source_id:
			kept.append(unit.unit_id)
	_picked = kept
	if _picked.is_empty():
		_source_id = CoopViewModel.send_source(_encounter, _seat)
	if not CoopViewModel.target_reason(_encounter, _target_id, _source_id).is_empty():
		_target_id = SendUnitsCommand.NO_TARGET
	_show_units(units)
	_show_sent(CoopViewModel.sent(_encounter, _seat))
	_show_maps()
	_units_label.text = _UNITS_HEADING % [_picked.size(), _away]
	var frozen: Array[CombatSession] = []
	for map: CombatSession in _encounter.get_sessions():
		if _encounter.is_frozen(map.session_id):
			frozen.append(map)
	_rule.visible = not frozen.is_empty()
	if not frozen.is_empty():
		_rule.show_rule(
				CoopViewModel.map_title(frozen[0], _seat) if frozen.size() == 1 else ""
		)
	_rule_note.text = _RULE_OPEN if frozen.is_empty() else _RULE_FROZEN
	_none_button.visible = CoopViewModel.can_send_none(_encounter, _seat)
	_none_button.disabled = _is_sending
	_send_button.disabled = _is_sending or _picked.is_empty() or _target_id < 0
	_send_button.text = _send_text()
	_link_focus()
	_fit_list()


## Shows [param reason], a refusal of the send, and lets the seat pick again.
func show_refusal(reason: String) -> void:
	_is_sending = false
	_status.text = "Can't send: %s." % [CampaignLink.name_seats(reason)]
	refresh()
	_show_picks()


## Hides the panel and gives up focus.
func close() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	visible = false
	_encounter = null


## Whether the question before a send is showing.
func is_confirming() -> bool:
	return visible and _confirm_page.visible


## The units picked, in the order picked.
func get_picked() -> PackedStringArray:
	return _picked.duplicate()


## The target picked; [constant SendUnitsCommand.NO_TARGET] for none.
func get_target() -> int:
	return _target_id


## How many of the seat's units are away, as the heading counts them.
func get_away_count() -> int:
	return _away


## Every unit row, for tests.
func get_unit_rows() -> Array[SendUnitRow]:
	var found: Array[SendUnitRow] = []
	for child: Node in _unit_rows.get_children():
		if child is SendUnitRow and not child.is_queued_for_deletion():
			found.append(child as SendUnitRow)
	return found


## Every row of a unit already sent, for tests.
func get_sent_rows() -> Array[SentUnitRow]:
	var found: Array[SentUnitRow] = []
	for child: Node in _sent_rows.get_children():
		if child is SentUnitRow and not child.is_queued_for_deletion():
			found.append(child as SentUnitRow)
	return found


## Every map row, for tests.
func get_map_rows() -> Array[MapStatusRow]:
	var found: Array[MapStatusRow] = []
	for child: Node in _map_rows.get_children():
		if child is MapStatusRow and not child.is_queued_for_deletion():
			found.append(child as MapStatusRow)
	return found


## Send, for tests.
func get_send_button() -> Button:
	return _send_button


## Send none, for tests.
func get_send_none_button() -> Button:
	return _none_button


## Close, for tests.
func get_close_button() -> Button:
	return _close_button


## The question's Confirm, for tests.
func get_confirm_button() -> Button:
	return _confirm_button


## The question's Back, for tests.
func get_back_button() -> Button:
	return _back_button


## The status line, for tests.
func get_status_text() -> String:
	return _status.text


## The unit list's heading ("Your units · 1 picked · 2 away"), for tests.
func get_units_heading() -> Label:
	return _units_label


## The unit list heading's swatch, for tests.
func get_units_swatch() -> SeatSwatch:
	return _units_swatch


## The "Already sent" heading, for tests.
func get_sent_heading() -> Label:
	return _sent_label


## The rule under the maps, for tests.
func get_rule_note() -> String:
	return _rule_note.text


## The question, for tests.
func get_question() -> String:
	return _question.text


## The frozen rule's banner, for tests.
func get_rule() -> FrozenBanner:
	return _rule


## The question for a send of [param names] from [param source_id] to [param target_id] in
## [param encounter], as [param seat] sees the maps.
static func question_for(
		encounter: CombatEncounter,
		seat: int,
		names: PackedStringArray,
		source_id: int,
		target_id: int
) -> String:
	var target: CombatSession = encounter.get_session(target_id)
	var title: String = CoopViewModel.map_title(target, seat) if target != null else "?"
	var turn: int = CoopViewModel.arrival_turn(encounter, source_id, target_id)
	var when: String = "at once" if turn == CoopViewModel.AT_ONCE else (
			"at the start of its turn %d" % [turn]
	)
	var they: String = "They arrive" if names.size() > 1 else "It arrives"
	return "Send %s to %s? %s %s." % [list_names(names), title, they, when]


## [param names] as a sentence lists them: "Serjeant", "Serjeant and Chopper", "A, B and C".
static func list_names(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return ", ".join(names)
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


func _show_units(units: Array[CoopViewModel.SendableUnit]) -> void:
	if unit_row_scene == null:
		push_error("SendPanel: no unit row scene")
		return
	var rows: Array[SendUnitRow] = get_unit_rows()
	var is_same: bool = rows.size() == units.size()
	for i: int in mini(rows.size(), units.size()):
		is_same = is_same and rows[i].unit_id == units[i].unit_id
	if not is_same:
		for row: SendUnitRow in rows:
			_unit_rows.remove_child(row)
			row.queue_free()
		for unit: CoopViewModel.SendableUnit in units:
			var row: SendUnitRow = unit_row_scene.instantiate() as SendUnitRow
			_unit_rows.add_child(row)
			row.picked.connect(_on_unit_row_picked)
	rows = get_unit_rows()
	var own: CombatSession = _encounter.session_of_seat(_seat)
	for i: int in units.size():
		var source_title: String = ""
		if own == null or units[i].source_session_id != own.session_id:
			source_title = CoopViewModel.map_title(
					_encounter.get_session(units[i].source_session_id), _seat
			)
		rows[i].show_unit(units[i], source_title, _seat)
		rows[i].set_picked(_picked.has(units[i].unit_id))
		rows[i].disabled = _is_sending
	_unit_rows.visible = not units.is_empty()


# The units already sent, under their heading; both hide when there are none.
func _show_sent(units: Array[CoopViewModel.SentUnit]) -> void:
	_away = units.size()
	if sent_row_scene == null:
		push_error("SendPanel: no sent row scene")
		return
	while _sent_rows.get_child_count() > units.size():
		var last: Node = _sent_rows.get_child(_sent_rows.get_child_count() - 1)
		_sent_rows.remove_child(last)
		last.queue_free()
	while _sent_rows.get_child_count() < units.size():
		_sent_rows.add_child(sent_row_scene.instantiate())
	var rows: Array[SentUnitRow] = get_sent_rows()
	for i: int in units.size():
		var map: CombatSession = _encounter.get_session(units[i].session_id)
		var title: String = CoopViewModel.map_title(map, _seat) if map != null else "?"
		var map_seat: int = CoopViewModel.owner_of(map) if map != null else -1
		rows[i].show_unit(units[i], title, map_seat)
	_sent_label.visible = not units.is_empty()
	_sent_rows.visible = not units.is_empty()


func _show_maps() -> void:
	if map_row_scene == null:
		push_error("SendPanel: no map row scene")
		return
	var maps: Array[CoopViewModel.MapStatus] = []
	for shown: CoopViewModel.MapStatus in CoopViewModel.maps(_encounter, _seat):
		if shown.session_id != _source_id:
			maps.append(shown)
	while _map_rows.get_child_count() > maps.size():
		var last: Node = _map_rows.get_child(_map_rows.get_child_count() - 1)
		_map_rows.remove_child(last)
		last.queue_free()
	while _map_rows.get_child_count() < maps.size():
		var row: MapStatusRow = map_row_scene.instantiate() as MapStatusRow
		row.is_pickable = true
		_map_rows.add_child(row)
		row.pressed.connect(_on_map_row_pressed)
	var rows: Array[MapStatusRow] = get_map_rows()
	# The rule note under the maps says why the others can't be picked.
	for i: int in maps.size():
		var reason: String = CoopViewModel.target_reason(
				_encounter, maps[i].session_id, _source_id
		)
		var is_rule: bool = CoopViewModel.is_any_frozen(_encounter) and not maps[i].is_frozen
		rows[i].show_status(
				maps[i], false, reason, maps[i].session_id == _target_id, not is_rule
		)
		if _is_sending:
			rows[i].get_button().disabled = true


# The primary button names the send: "Send Serjeant to Player 3's map"; "Send" until both a unit
# and a map are picked.
func _send_text() -> String:
	var target: CombatSession = _encounter.get_session(_target_id)
	if _picked.is_empty() or target == null:
		return _SEND_IDLE
	var names: PackedStringArray = []
	for unit_id: String in _picked:
		names.append(_name_of(unit_id))
	return _SEND_TEXT % [list_names(names), CoopViewModel.map_title(target, _seat)]


# The left column's list is as tall as its rows, up to max_unit_list_height, then scrolls.
func _fit_list() -> void:
	var tall: float = _list.get_combined_minimum_size().y
	_unit_scroll.custom_minimum_size.y = minf(max_unit_list_height, tall)


# Links focus in a fixed order, past anything disabled. The left column runs down the unit rows
# and the sent rows, the right column down the map cards; both end at the buttons, which sit side
# by side. Left and right cross to the row at the same place in the other column. Geometry alone
# could skip one. Close is always shown and enabled, so a button is always there.
func _link_focus() -> void:
	var left: Array[Control] = []
	for row: SendUnitRow in get_unit_rows():
		if not row.disabled:
			left.append(row)
	for row: SentUnitRow in get_sent_rows():
		left.append(row)
	var right: Array[Control] = []
	for row: MapStatusRow in get_map_rows():
		if not row.get_button().disabled:
			right.append(row.get_button())
	var buttons: Array[Button] = []
	for button: Button in [_close_button, _none_button, _send_button]:
		if button.visible and not button.disabled:
			buttons.append(button)
	_link_column(left, right, buttons[buttons.size() - 1])
	_link_column(right, left, buttons[buttons.size() - 1])
	var last: Control = null
	if not right.is_empty():
		last = right[right.size() - 1]
	elif not left.is_empty():
		last = left[left.size() - 1]
	for i: int in buttons.size():
		var button: Button = buttons[i]
		button.focus_neighbor_left = button.get_path_to(buttons[i - 1] if i > 0 else button)
		button.focus_neighbor_right = button.get_path_to(
				buttons[i + 1] if i + 1 < buttons.size() else button
		)
		button.focus_neighbor_bottom = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(last if last != null else button)
		button.focus_previous = button.focus_neighbor_left
		button.focus_next = button.focus_neighbor_right


# Links one column down to below, and across to the other column's row at the same index (its
# last when shorter; none: stays put).
func _link_column(column: Array[Control], other: Array[Control], below: Control) -> void:
	for i: int in column.size():
		var control: Control = column[i]
		var down: Control = column[i + 1] if i + 1 < column.size() else below
		var up: Control = column[i - 1] if i > 0 else control
		var across: Control = control
		if not other.is_empty():
			across = other[mini(i, other.size() - 1)]
		control.focus_neighbor_bottom = control.get_path_to(down)
		control.focus_neighbor_top = control.get_path_to(up)
		control.focus_neighbor_left = control.get_path_to(across)
		control.focus_neighbor_right = control.get_path_to(across)
		control.focus_next = control.focus_neighbor_bottom
		control.focus_previous = control.focus_neighbor_top


func _show_picks() -> void:
	_confirm_page.visible = false
	_pick_page.visible = true
	_focus_first_pick()


func _focus_first_pick() -> void:
	if not is_visible_in_tree() or _confirm_page.visible:
		return
	var rows: Array[SendUnitRow] = get_unit_rows()
	if not rows.is_empty() and not rows[0].disabled:
		rows[0].grab_focus()
		return
	for row: MapStatusRow in get_map_rows():
		if not row.get_button().disabled:
			row.get_button().grab_focus()
			return
	_close_button.grab_focus()


func _ask(question: String, units: PackedStringArray, source_id: int, target_id: int) -> void:
	_asked_units = units
	_asked_source = source_id
	_asked_target = target_id
	_question.text = question
	_pick_page.visible = false
	_confirm_page.visible = true
	_confirm_button.grab_focus()


func _name_of(unit_id: String) -> String:
	for row: SendUnitRow in get_unit_rows():
		if row.unit_id == unit_id:
			return row.get_unit_name()
	return unit_id


func _on_unit_row_picked(unit_id: String, is_picked: bool) -> void:
	if _encounter == null:
		return
	var row_source: int = -1
	for row: SendUnitRow in get_unit_rows():
		if row.unit_id == unit_id:
			row_source = row.source_session_id
	if is_picked:
		if row_source != _source_id:
			_picked = []
			_source_id = row_source
		if not _picked.has(unit_id):
			_picked.append(unit_id)
	else:
		var index: int = _picked.find(unit_id)
		if index >= 0:
			_picked.remove_at(index)
	refresh()


# A map picked with units already picked hands focus to Send, the next step.
func _on_map_row_pressed(session_id: int) -> void:
	_target_id = session_id
	refresh()
	if not _send_button.disabled:
		_send_button.grab_focus()


func _on_send_button_pressed() -> void:
	if _picked.is_empty() or _target_id < 0:
		return
	var names: PackedStringArray = []
	for unit_id: String in _picked:
		names.append(_name_of(unit_id))
	_ask(question_for(_encounter, _seat, names, _source_id, _target_id), _picked.duplicate(),
			_source_id, _target_id)


func _on_send_none_button_pressed() -> void:
	_ask(_NONE_QUESTION, PackedStringArray(), CoopViewModel.send_source(_encounter, _seat),
			SendUnitsCommand.NO_TARGET)


func _on_confirm_button_pressed() -> void:
	_is_sending = true
	_status.text = _SENDING
	_show_picks()
	refresh()
	send_confirmed.emit(_asked_units, _asked_source, _asked_target)


func _on_back_button_pressed() -> void:
	_show_picks()


func _on_close_button_pressed() -> void:
	closed.emit()
