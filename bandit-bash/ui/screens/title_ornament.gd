# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     title_ornament.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name TitleOrnament
extends Control
## The rule under the Main Menu's title: a short [constant UiTokens.ACCENT] bar, an accent diamond,
## then a long thin [constant UiTokens.BORDER] line, left to right on one centre line. Draws
## itself from the tokens; its least size fits the parts, so a container lays it out like any
## control. Reading only; takes no input and lets the mouse through.

# The thin line's thickness, in base units: a hairline, as the board draws it.
const _TAIL_THICKNESS: float = 1.0

## The accent bar's length. [b]Units:[/b] base units. [b]0:[/b] no bar.
@export_range(0, 240, 1) var lead_length: int = 48:
	set(value):
		lead_length = value
		if not is_node_ready():
			return
		_refit()

## The accent bar's thickness. [b]Units:[/b] base units.
@export_range(1, 8, 1) var lead_thickness: int = 2:
	set(value):
		lead_thickness = value
		if not is_node_ready():
			return
		_refit()

## The diamond's side before its 45° turn, so it stands about 1.4 times as tall.
## [b]Units:[/b] base units. [b]0:[/b] no diamond.
@export_range(0, 24, 1) var diamond_side: int = 6:
	set(value):
		diamond_side = value
		if not is_node_ready():
			return
		_refit()

## The thin line's length. [b]Units:[/b] base units. [b]0:[/b] no line.
@export_range(0, 480, 1) var tail_length: int = 160:
	set(value):
		tail_length = value
		if not is_node_ready():
			return
		_refit()

## The gap on each side of the diamond. [b]Units:[/b] base units.
@export_range(0, 32, 1) var gap: int = 8:
	set(value):
		gap = value
		if not is_node_ready():
			return
		_refit()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refit()


func _draw() -> void:
	var middle: float = size.y / 2.0
	var x: float = 0.0
	if lead_length > 0:
		draw_rect(
				Rect2(x, middle - lead_thickness / 2.0, lead_length, lead_thickness),
				UiTokens.color(UiTokens.ACCENT)
		)
	x += lead_length + gap
	var reach: float = _diamond_reach()
	if diamond_side > 0:
		var centre: Vector2 = Vector2(x + reach, middle)
		var points: PackedVector2Array = [
			centre + Vector2(0.0, -reach), centre + Vector2(reach, 0.0),
			centre + Vector2(0.0, reach), centre + Vector2(-reach, 0.0),
		]
		draw_colored_polygon(points, UiTokens.color(UiTokens.ACCENT))
	x += reach * 2.0 + gap
	if tail_length > 0:
		draw_rect(
				Rect2(x, middle - _TAIL_THICKNESS / 2.0, tail_length, _TAIL_THICKNESS),
				UiTokens.color(UiTokens.BORDER)
		)


# Half the turned diamond's diagonal.
func _diamond_reach() -> float:
	return diamond_side * sqrt(2.0) / 2.0


func _refit() -> void:
	var reach: float = _diamond_reach()
	custom_minimum_size = Vector2(
			lead_length + gap * 2 + reach * 2.0 + tail_length,
			ceilf(maxf(reach * 2.0, float(lead_thickness)))
	)
	queue_redraw()
