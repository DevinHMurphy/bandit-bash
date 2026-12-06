# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_seat_row.gd
# Author:
# Created:  December 4, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name LobbySeatRow
extends PanelContainer
## One seat in the lobby's list. A member ([method show_member]): a row edged in the seat's colour
## with the name in that colour over a line ("Host · You"), the [LobbyCommanderChip], and a state
## chip: Ready, Not ready, or Missing for a campaign player not back. An open seat
## ([method show_open]): a plain bordered row, "Seat 3" and "Open · share the code or invite a
## friend". Shows what the lobby gives it and holds no rules; takes no input or focus.

## The open seat's line beside its seat number.
const OPEN_TEXT: String = "Open · share the code or invite a friend"

## The open seat's name: [code]%d[/code] the seat's number, seat 0 being 1.
const OPEN_SEAT_FORMAT: String = "Seat %d"

## A member's state chip: Ready.
const READY_TEXT: String = "Ready"

## A member's state chip: not Ready.
const NOT_READY_TEXT: String = "Not ready"

## A resume lobby's campaign player not back yet.
const MISSING_TEXT: String = "Missing"

# The state chip's padding, from the Lobby board.
const _CHIP_PAD_SIDE: float = 10.0
const _CHIP_PAD_VERTICAL: float = 4.0

## The width of the seat's colour edge on a member's row.[br]
## [b]Units:[/b] base units. Taken from the Lobby board (6). [b]0:[/b] no edge.
@export_range(0, 12, 1) var edge_width: int = 6:
	set(value):
		edge_width = value
		if is_node_ready():
			_apply_look()

## The space inside the row before and after its content.[br]
## [b]Units:[/b] base units. Taken from the Lobby board (20).
@export_range(0.0, 48.0, 1.0) var side_padding: float = 20.0:
	set(value):
		side_padding = value
		if is_node_ready():
			_apply_look()

## A member row's height and an open seat's.[br]
## [b]Units:[/b] base units. Taken from the Lobby board (80 and 56).
@export var row_heights: Vector2i = Vector2i(80, 56):
	set(value):
		row_heights = value
		if is_node_ready():
			_apply_look()

# What the last show was given, kept so a row built while its lobby is out of the tree (the
# router keeps screens) draws it once it enters.
var _seat: int = -1
var _is_open: bool = false
var _state: String = ""
var _name: String = ""
var _sub: String = ""

@onready var _name_label: Label = %Name
@onready var _sub_label: Label = %Sub
@onready var _open_label: Label = %OpenLine
@onready var _state_label: Label = %State


func _ready() -> void:
	_apply_look()


## Shows a member at [param seat] named [param seat_name], with [param sub_line] under the name
## ("Host · You", may be empty), commanding [param type_id], in [param state]: one of
## [constant READY_TEXT], [constant NOT_READY_TEXT] or [constant MISSING_TEXT].
func show_member(
		seat: int, seat_name: String, sub_line: String, type_id: String, state: String
) -> void:
	_seat = seat
	_is_open = false
	_state = state
	_name = seat_name
	_sub = sub_line
	get_chip().show_commander(type_id)
	if is_node_ready():
		_apply_look()


## Shows [param seat] open: "Seat 3" and [constant OPEN_TEXT].
func show_open(seat: int) -> void:
	_seat = seat
	_is_open = true
	_state = ""
	_name = OPEN_SEAT_FORMAT % [seat + 1]
	_sub = ""
	if is_node_ready():
		_apply_look()


## The seat shown; -1 before either show.
func get_seat() -> int:
	return _seat


## Whether it shows an open seat.
func is_open() -> bool:
	return _is_open


## The name shown: the member's, or "Seat 3".
func get_name_text() -> String:
	return _name


## The line under a member's name; "" with none or on an open seat.
func get_sub_text() -> String:
	return _sub


## The state chip's text; "" on an open seat.
func get_state_text() -> String:
	return _state


## The commander chip; hidden on an open seat. Found by its unique name, so it answers before the
## row is ready too.
func get_chip() -> LobbyCommanderChip:
	return get_node(^"%LobbyCommanderChip") as LobbyCommanderChip


## The row as one line: "Player 2 · You · Iron Viper · Not ready", or "Seat 3 · Open · share the
## code or invite a friend". For tests and captures.
func get_line() -> String:
	if _is_open:
		return "%s · %s" % [_name, OPEN_TEXT]
	var parts: PackedStringArray = [_name]
	if not _sub.is_empty():
		parts.append(_sub)
	parts.append(get_chip().get_commander_name())
	parts.append(_state)
	return " · ".join(parts)


# A member: the panel fill edged in the seat's colour, the name in the seat's text colour, the
# state chip on the page's background (Ready in the heal text, Missing in the danger text). An
# open seat: no fill, the border all round, muted text.
func _apply_look() -> void:
	_name_label.text = _name
	_sub_label.text = _sub
	_sub_label.visible = not _is_open and not _sub.is_empty()
	_state_label.text = _state
	var base: StyleBox = get_theme_stylebox(&"panel", &"RowPanel")
	var box: StyleBoxFlat = null
	if _is_open or _seat < 0:
		box = SeatEdge.filled(base, Color.TRANSPARENT, UiTokens.color(UiTokens.BORDER))
	else:
		box = SeatEdge.filled(base, UiTokens.color(UiTokens.PANEL), UiTokens.color(UiTokens.BORDER))
		box.border_width_left = edge_width
		box.border_color = UiTokens.seat_color(_seat)
	box.content_margin_left = side_padding
	box.content_margin_right = side_padding
	add_theme_stylebox_override(&"panel", box)
	custom_minimum_size.y = float(row_heights.y if _is_open else row_heights.x)
	_name_label.theme_type_variation = &"BodyLabel" if _is_open else &"HeaderLabel"
	var name_colour: Color = UiTokens.color(UiTokens.TEXT_MUTED)
	if not _is_open and _seat >= 0:
		name_colour = UiTokens.seat_text_color(_seat)
	_name_label.add_theme_color_override(&"font_color", name_colour)
	get_chip().visible = not _is_open
	_open_label.visible = _is_open
	_state_label.visible = not _is_open and not _state.is_empty()
	_state_label.add_theme_color_override(&"font_color", _state_colour())
	var chip_box: StyleBoxFlat = SeatEdge.filled(
			base, UiTokens.color(UiTokens.BG), Color.TRANSPARENT
	)
	chip_box.set_border_width_all(0)
	chip_box.content_margin_left = _CHIP_PAD_SIDE
	chip_box.content_margin_right = _CHIP_PAD_SIDE
	chip_box.content_margin_top = _CHIP_PAD_VERTICAL
	chip_box.content_margin_bottom = _CHIP_PAD_VERTICAL
	_state_label.add_theme_stylebox_override(&"normal", chip_box)


func _state_colour() -> Color:
	match _state:
		READY_TEXT:
			return UiTokens.color(UiTokens.HEAL_TEXT)
		MISSING_TEXT:
			return UiTokens.color(UiTokens.DANGER_TEXT)
	return UiTokens.color(UiTokens.TEXT_MUTED)
