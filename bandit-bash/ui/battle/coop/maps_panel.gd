# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     maps_panel.gd
# Author:
# Created:  November 23, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name MapsPanel
extends PanelContainer
## A co-op battle's maps, as one seat sees them, in a strip along the map's foot (CCoopView):
## "Maps", then a [MapStatusRow] card per map side by side (its own first), whose press views that
## map; under them the seat's call for aid ([AidButton], while its map is fought), Send units
## (while it may send) and Close. Each card carries its own captions. Opened by [CoopBattle], which
## holds turn input off meanwhile and acts on what it asks. Viewing a map where the seat has no
## units is read-only, since the rules refuse every command there; one where they stand is played.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions, read through the GUI unless noted):
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick   (focus along the cards, and along the
#                                                          buttons)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick   (down from a card to the buttons, up
#                                                          from a button to the viewed map's card)
#   "ui_accept"            -> Enter, Space; pad A [Cross] (press the focused card or button)
#   "ui_cancel"            -> Esc; pad B [Circle] (read in _input while shown,
#                             before the pause menu: close, as Close does)
#   Mouse: a click on a card or button.
# Hint context: MAPS ([CoopBattle.LIVE_ACTIONS]).
# ============================================================

## A card was pressed: view the map [param session_id].
signal view_requested(session_id: int)

## The call for aid was pressed: [param is_raised] the flag asked for.
signal aid_requested(is_raised: bool)

## Send units was pressed.
signal send_requested()

## Close or Back was pressed.
signal closed()

# ASSUMPTION: P24 522, a strip of cards along the map's foot, the buttons under them at the right.
## The card scene ([MapStatusRow]).[br]
## [b]Unset:[/b] no map cards show and an error is reported.
@export var row_scene: PackedScene = preload("res://ui/battle/coop/map_status_row.tscn")

# The map whose card the buttons go up to: the one viewed.
var _viewed_id: int = -1

@onready var _rows: HBoxContainer = %Rows
@onready var _aid_button: AidButton = %AidButton
@onready var _send_button: Button = %SendButton
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	visible = false
	_aid_button.aid_requested.connect(_on_aid_button_aid_requested)
	_send_button.pressed.connect(_on_send_button_pressed)
	_close_button.pressed.connect(_on_close_button_pressed)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	closed.emit()


## Shows [param maps] (the seat's own first), [param viewed_id] the map viewed now; the seat's
## call for aid as [param is_aid_raised] while [param is_own_open] (its map still fought),
## disabled while [param is_aid_waiting]; Send units while [param can_send]. Cards are rebuilt;
## focus is kept on the card or button it was on, else goes to the viewed map's card.
func show_maps(
		maps: Array[CoopViewModel.MapStatus],
		viewed_id: int,
		is_aid_raised: bool,
		is_own_open: bool,
		is_aid_waiting: bool,
		can_send: bool
) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focused_map: int = -1
	var row_of_focus: MapStatusRow = _row_of(focused)
	if row_of_focus != null:
		focused_map = row_of_focus.session_id
	_viewed_id = viewed_id
	_build_rows(maps.size())
	for i: int in maps.size():
		var row: MapStatusRow = _rows.get_child(i) as MapStatusRow
		row.show_status(maps[i], maps[i].session_id == viewed_id)
	_aid_button.show_flag(is_aid_raised, is_own_open, is_aid_waiting)
	_send_button.visible = can_send
	visible = true
	_link_focus()
	if focused_map >= 0:
		_focus_map(focused_map)
	elif focused == null or not is_ancestor_of(focused) or not focused.is_visible_in_tree():
		_focus_map(viewed_id)


## Hides the panel and gives up focus.
func close() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	visible = false


## Every map card, in order, for tests.
func get_rows() -> Array[MapStatusRow]:
	var found: Array[MapStatusRow] = []
	for child: Node in _rows.get_children():
		if child is MapStatusRow and not child.is_queued_for_deletion():
			found.append(child as MapStatusRow)
	return found


## The call for aid, for tests.
func get_aid_button() -> AidButton:
	return _aid_button


## Send units, for tests.
func get_send_button() -> Button:
	return _send_button


## Close, for tests.
func get_close_button() -> Button:
	return _close_button


# Keeps exactly count cards, adding and freeing at the end.
func _build_rows(count: int) -> void:
	if row_scene == null:
		push_error("MapsPanel: no row scene")
		return
	while _rows.get_child_count() > count:
		var last: Node = _rows.get_child(_rows.get_child_count() - 1)
		_rows.remove_child(last)
		last.queue_free()
	while _rows.get_child_count() < count:
		var row: MapStatusRow = row_scene.instantiate() as MapStatusRow
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(row)
		row.pressed.connect(_on_row_pressed)


# Links focus in a fixed order: along the cards, down from any card to the first button shown,
# along the buttons, and up from a button to the viewed map's card. Geometry alone could skip one.
func _link_focus() -> void:
	var buttons: Array[Button] = []
	for button: Button in [_aid_button, _send_button, _close_button]:
		if button.visible:
			buttons.append(button)
	var cards: Array[Control] = []
	var viewed_card: Control = null
	for row: MapStatusRow in get_rows():
		cards.append(row.get_button())
		if row.session_id == _viewed_id:
			viewed_card = row.get_button()
	if viewed_card == null and not cards.is_empty():
		viewed_card = cards[0]
	_link_line(cards)
	for card: Control in cards:
		card.focus_neighbor_bottom = card.get_path_to(buttons[0])
		card.focus_neighbor_top = card.get_path_to(card)
	var line: Array[Control] = []
	line.assign(buttons)
	_link_line(line)
	for button: Button in buttons:
		button.focus_neighbor_bottom = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(
				viewed_card if viewed_card != null else button
		)


# Links controls left to right, each end staying put.
func _link_line(controls: Array[Control]) -> void:
	for i: int in controls.size():
		var control: Control = controls[i]
		var left: Control = controls[i - 1] if i > 0 else control
		var right: Control = controls[i + 1] if i + 1 < controls.size() else control
		control.focus_neighbor_left = control.get_path_to(left)
		control.focus_neighbor_right = control.get_path_to(right)
		control.focus_previous = control.focus_neighbor_left
		control.focus_next = control.focus_neighbor_right


# Focuses the card of session_id, else the first focusable control.
func _focus_map(session_id: int) -> void:
	for row: MapStatusRow in get_rows():
		if row.session_id == session_id:
			row.get_button().grab_focus()
			return
	var rows: Array[MapStatusRow] = get_rows()
	if not rows.is_empty():
		rows[0].get_button().grab_focus()
	else:
		_close_button.grab_focus()


# The card holding control; null when it is in none.
func _row_of(control: Control) -> MapStatusRow:
	if control == null or not _rows.is_ancestor_of(control):
		return null
	var current: Node = control
	while current != null and current != _rows:
		if current is MapStatusRow:
			return current as MapStatusRow
		current = current.get_parent()
	return null


func _on_row_pressed(session_id: int) -> void:
	view_requested.emit(session_id)


func _on_aid_button_aid_requested(is_raised: bool) -> void:
	aid_requested.emit(is_raised)


func _on_send_button_pressed() -> void:
	send_requested.emit()


func _on_close_button_pressed() -> void:
	closed.emit()
