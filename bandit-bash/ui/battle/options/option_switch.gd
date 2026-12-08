# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     option_switch.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name OptionSwitch
extends Control
## An on/off switch drawn from the [code]OptionSwitch[/code] theme type: the
## [code]track_on[/code] or [code]track_off[/code] box over its rect, and the [code]knob[/code]
## box ([code]knob_size[/code] square, [code]knob_inset[/code] from the edge) at the end it
## points to. It shows a state only; the [OptionToggleRow] it sits in takes the presses.

## The theme type its boxes and sizes come from.
const THEME_TYPE: StringName = &"OptionSwitch"

## Whether it shows on: the knob at the right, on the on track.
@export var is_on: bool = false:
	set(value):
		is_on = value
		queue_redraw()


func _draw() -> void:
	var track: StyleBox = get_theme_stylebox(&"track_on" if is_on else &"track_off", THEME_TYPE)
	draw_style_box(track, Rect2(Vector2.ZERO, size))
	var knob_size: float = float(get_theme_constant(&"knob_size", THEME_TYPE))
	var inset: float = float(get_theme_constant(&"knob_inset", THEME_TYPE))
	var x: float = size.x - inset - knob_size if is_on else inset
	var knob: Rect2 = Rect2(Vector2(x, (size.y - knob_size) / 2.0), Vector2.ONE * knob_size)
	draw_style_box(get_theme_stylebox(&"knob", THEME_TYPE), knob)
