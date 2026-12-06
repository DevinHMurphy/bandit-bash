# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_pips.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name SeatPips
extends HBoxContainer
## A row of seat pips: a round badge per seat in the seat's colour with its number (seat 0 is 1),
## each overlapping the one before, ringed in the page's background so the overlap reads. Shows
## what it is given and holds no rules; takes no input or focus.

## The pip's diameter.[br]
## [b]Units:[/b] base units. Taken from the lobby commander boards (24).
@export_range(8, 64, 1) var pip_size: int = 24:
	set(value):
		pip_size = value
		if is_node_ready():
			_rebuild()

## How far each pip overlaps the one before.[br]
## [b]Units:[/b] base units. Taken from the boards (5). [b]0:[/b] pips touch.
@export_range(0, 32, 1) var overlap: int = 5:
	set(value):
		overlap = value
		if is_node_ready():
			add_theme_constant_override(&"separation", -overlap)

## The ring around each pip, in the page's background colour.[br]
## [b]Units:[/b] base units. Taken from the boards (2). [b]0:[/b] no ring.
@export_range(0, 8, 1) var ring_width: int = 2:
	set(value):
		ring_width = value
		if is_node_ready():
			_rebuild()

var _seats: PackedInt32Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", -overlap)
	_rebuild()


## Shows a pip per seat of [param seats], in that order; none hides the row.
func show_seats(seats: PackedInt32Array) -> void:
	_seats = seats.duplicate()
	if is_node_ready():
		_rebuild()


## The seats shown, in order.
func get_seats() -> PackedInt32Array:
	return _seats.duplicate()


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	visible = not _seats.is_empty()
	for seat: int in _seats:
		add_child(_pip(seat))


func _pip(seat: int) -> Label:
	var pip: Label = Label.new()
	pip.theme_type_variation = &"SmallLabel"
	pip.text = str(seat + 1)
	pip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pip.custom_minimum_size = Vector2(pip_size, pip_size)
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiTokens.seat_color(seat)
	box.border_color = UiTokens.color(UiTokens.BG)
	box.set_border_width_all(ring_width)
	box.set_corner_radius_all(ceili(float(pip_size) / 2.0))
	pip.add_theme_stylebox_override(&"normal", box)
	pip.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.BG))
	return pip
