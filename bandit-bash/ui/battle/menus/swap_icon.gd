# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_icon.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SwapIcon
extends Control
## The [SwapWindow]'s mark, as the CCoopSwap board draws it: two arrows passing each other, the
## upper to the right, the lower to the left, in the window title's colour (read from the theme,
## [member colour_type]'s font colour). The title beside it names the window. Ignores the mouse.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# The two arrows in a box of side 1, each a shaft then its head's two strokes.
const _ARROWS: Array = [
	[Vector2(0.15, 0.35), Vector2(0.85, 0.35)],
	[Vector2(0.65, 0.17), Vector2(0.85, 0.35), Vector2(0.65, 0.53)],
	[Vector2(0.85, 0.65), Vector2(0.15, 0.65)],
	[Vector2(0.35, 0.47), Vector2(0.15, 0.65), Vector2(0.35, 0.83)],
]

## The theme type whose [code]font_color[/code] the arrows take.
@export var colour_type: StringName = &"SwapWindowTitle":
	set(value):
		colour_type = value
		if not is_node_ready():
			return
		queue_redraw()

## The mark's side.[br]
## [b]Units:[/b] base units.
@export_range(8.0, 48.0, 1.0) var icon_size: float = 20.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		custom_minimum_size = Vector2(icon_size, icon_size)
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
	custom_minimum_size = Vector2(icon_size, icon_size)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var colour: Color = get_theme_color(&"font_color", colour_type)
	var origin: Vector2 = (size - Vector2(icon_size, icon_size)) * 0.5
	for stroke: Array in _ARROWS:
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(origin + point * icon_size)
		draw_polyline(points, colour, line_width, true)
