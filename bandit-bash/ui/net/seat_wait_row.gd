# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_wait_row.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name SeatWaitRow
extends PanelContainer
## One waited-for seat in the [SeatWaitOverlay]: a row edged in the seat's colour with the
## player's name in it and "Waiting for ‹name› · m:ss", and a slot at its end where the overlay
## puts Remove on the longest wait ([method get_button_slot]). Out of battle it takes the
## out-of-battle seat colours, in battle the battle's ([member is_battle]). Shows what it is given
## and holds no rules; takes no input or focus itself.
##
## @tutorial(UI redesign): docs/plans/2026-12-03-ui-redesign.md

## The width of the seat's colour edge on the row's left.[br]
## [b]Units:[/b] base units. Taken from the SeatWait board (4). [b]0:[/b] no edge.
@export_range(0, 8, 1) var edge_width: int = 4:
	set(value):
		edge_width = value
		if is_node_ready():
			_apply_look()

## The width of the seat's colour edge in battle.[br]
## [b]Units:[/b] base units. Taken from the SeatWaitBattle board (3).
@export_range(0, 8, 1) var battle_edge_width: int = 3:
	set(value):
		battle_edge_width = value
		if is_node_ready():
			_apply_look()

## Whether the row is drawn over the battle, in the battle's colours.
## [b]Off:[/b] the out-of-battle colours.
@export var is_battle: bool = false:
	set(value):
		is_battle = value
		if is_node_ready():
			_apply_look()

var _seat: int = -1

@onready var _name_label: Label = %Name
@onready var _line_label: Label = %Line
@onready var _slot: HBoxContainer = %ButtonSlot


func _ready() -> void:
	_apply_look()


## Shows [param seat]'s wait: [param seat_name] in its colour and [param line] beside it.
func show_wait(seat: int, seat_name: String, line: String) -> void:
	var seat_changed: bool = seat != _seat
	_seat = seat
	_name_label.text = seat_name
	_line_label.text = line
	if seat_changed:
		_apply_look()


## The seat shown; -1 before [method show_wait].
func get_seat() -> int:
	return _seat


## The wait line shown, "Waiting for Player 2 · 2:05".
func get_line_text() -> String:
	return _line_label.text


## Where the overlay puts a button for this seat, at the row's end.
func get_button_slot() -> HBoxContainer:
	return _slot


# The row's fill and the seat's edge, and the name in the seat's text colour, for the style.
func _apply_look() -> void:
	var fill: Color = UiTokens.color(UiTokens.BG)
	var edge: Color = Color.TRANSPARENT
	var text: Color = UiTokens.color(UiTokens.TEXT)
	var width: int = edge_width
	if is_battle:
		fill = UiTokens.combat_color(UiTokens.COMBAT_INSET)
		width = battle_edge_width
		text = UiTokens.combat_color(UiTokens.COMBAT_TEXT)
	if _seat >= 0:
		edge = UiTokens.combat_seat_color(_seat) if is_battle else UiTokens.seat_color(_seat)
		text = (
				UiTokens.combat_seat_text_color(_seat) if is_battle
				else UiTokens.seat_text_color(_seat)
		)
	add_theme_stylebox_override(&"panel", SeatEdge.box(
			get_theme_stylebox(&"panel", &"RowPanel"), fill, edge, width if _seat >= 0 else 0
	))
	_name_label.add_theme_color_override(&"font_color", text)
