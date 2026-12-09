# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     sent_mark.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SentMark
extends Control
## The mark at the start of a [SentUnitRow], as the CCoopSendSent board draws it: an arrow into a
## bar, in the battle colour of the seat whose map the unit went to. The row names that map in the
## same colour, so the colour is never the only sign. Ignores the mouse.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# The arrow and the bar, in a box of side 1: the board's 24-unit path "M3 12h13M11 6l6 6-6 6",
# "M20 4v16".
const _STROKES: Array = [
	[Vector2(0.125, 0.5), Vector2(0.667, 0.5)],
	[Vector2(0.458, 0.25), Vector2(0.708, 0.5), Vector2(0.458, 0.75)],
	[Vector2(0.833, 0.167), Vector2(0.833, 0.833)],
]

## The seat whose battle colour the mark takes ([method UiTokens.combat_seat_color]).[br]
## [b]Below 0:[/b] the muted text colour.
@export_range(-1, 3, 1) var seat: int = -1:
	set(value):
		seat = value
		if not is_node_ready():
			return
		queue_redraw()

## The mark's side.[br]
## [b]Units:[/b] base units.
@export_range(8.0, 32.0, 1.0) var mark_size: float = 16.0:
	set(value):
		mark_size = value
		if not is_node_ready():
			return
		custom_minimum_size = Vector2(mark_size, mark_size)
		queue_redraw()

## The strokes' width.[br]
## [b]Units:[/b] base units.
@export_range(1.0, 4.0, 0.1) var line_width: float = 2.0:
	set(value):
		line_width = value
		if not is_node_ready():
			return
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(mark_size, mark_size)
	queue_redraw()


func _draw() -> void:
	var colour: Color = UiTokens.combat_color(UiTokens.COMBAT_TEXT_MUTED)
	if seat >= 0:
		colour = UiTokens.combat_seat_color(seat)
	var origin: Vector2 = (size - Vector2(mark_size, mark_size)) * 0.5
	for stroke: Array in _STROKES:
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(origin + point * mark_size)
		draw_polyline(points, colour, line_width, true)
