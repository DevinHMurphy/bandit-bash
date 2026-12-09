# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pick_check.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name PickCheck
extends Control
## The check box at the start of a [SendUnitRow], as the CCoopSend board draws it: an empty
## rounded box in the label colour, or a gold box with a dark tick while the unit is picked. The
## row's words say "Picked" too, so the gold is never the only sign. Drawn, not a [CheckBox], so
## the whole row stays the one control that takes focus and the press. Ignores the mouse.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# The tick's points, in a box of side 1: the board's "M5 12l5 5 9-10" in a 24 box.
const _TICK: Array[Vector2] = [Vector2(0.21, 0.5), Vector2(0.42, 0.71), Vector2(0.79, 0.29)]

## Whether the box shows the gold tick.
@export var is_checked: bool = false:
	set(value):
		is_checked = value
		if not is_node_ready():
			return
		queue_redraw()

## The box's side.[br]
## [b]Units:[/b] base units.
@export_range(8.0, 32.0, 1.0) var box_size: float = 18.0:
	set(value):
		box_size = value
		if not is_node_ready():
			return
		custom_minimum_size = Vector2(box_size, box_size)
		queue_redraw()

## The empty box's edge width, and the tick's.[br]
## [b]Units:[/b] base units.
@export_range(1.0, 4.0, 0.5) var line_width: float = 2.0:
	set(value):
		line_width = value
		if not is_node_ready():
			return
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(box_size, box_size)
	queue_redraw()


func _draw() -> void:
	var box: Rect2 = Rect2((size - Vector2(box_size, box_size)) * 0.5, Vector2(box_size, box_size))
	var radius: int = UiTokens.combat_size(UiTokens.COMBAT_RADIUS_CHIP)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	if is_checked:
		style.bg_color = UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	else:
		style.draw_center = false
		style.border_color = UiTokens.combat_color(UiTokens.COMBAT_LABEL)
		style.set_border_width_all(int(line_width))
	draw_style_box(style, box)
	if not is_checked:
		return
	var tick: PackedVector2Array = []
	for point: Vector2 in _TICK:
		tick.append(box.position + point * box_size)
	draw_polyline(tick, UiTokens.combat_color(UiTokens.COMBAT_SCREEN), line_width + 1.0, true)
