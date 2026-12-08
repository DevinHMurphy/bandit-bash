# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     option_check.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name OptionCheck
extends Control
## A check box drawn from the [code]OptionCheck[/code] theme type: the [code]box_on[/code] box
## with a tick in [code]check_color[/code] ([code]check_width[/code] wide) while checked, else
## the [code]box_off[/code] box. It shows a state only; the [LogKindCard] it sits in takes the
## presses.

## The theme type its boxes, colour and width come from.
const THEME_TYPE: StringName = &"OptionCheck"

# The tick's three points, as fractions of the box's size.
const _TICK: PackedVector2Array = [Vector2(0.25, 0.52), Vector2(0.43, 0.7), Vector2(0.76, 0.32)]

## Whether it shows checked.
@export var is_checked: bool = false:
	set(value):
		is_checked = value
		queue_redraw()


func _draw() -> void:
	var box: StyleBox = get_theme_stylebox(&"box_on" if is_checked else &"box_off", THEME_TYPE)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if not is_checked:
		return
	var points: PackedVector2Array = []
	for point: Vector2 in _TICK:
		points.append(point * size)
	draw_polyline(
			points, get_theme_color(&"check_color", THEME_TYPE),
			float(get_theme_constant(&"check_width", THEME_TYPE)), true
	)
