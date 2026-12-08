# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     dashed_border.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name DashedBorder
extends Control
## A dashed outline around its parent's whole rect, as the boards draw an empty slot: dashes of
## [member dash] with gaps of [member gap] along each side, the corners solid arcs of
## [member corner_radius]. A [StyleBoxFlat] can't dash, so it draws itself. It outlines its parent
## Control's rect wherever its own rect sits: a container (a PanelContainer fits it inside its
## content margins) still gets the line on its edge, and the line follows the parent's size. Put it
## first among the parent's children, so their content draws over it. Ignores the mouse and focus.
##
## @tutorial(UI style guide): docs/design/ui-style.md

# Points in each corner's arc; enough for a smooth curve at the panels' radii (4 to 8).
const _ARC_POINTS: int = 8

## The [UiTokens] colour of the line: the out-of-battle [constant UiTokens.BORDER], as the boards
## draw an empty slot's edge.
@export var color_token: StringName = UiTokens.BORDER:
	set(value):
		color_token = value
		if not is_node_ready():
			return
		queue_redraw()

## The length of each dash along a side, measured on the boards (SaveSelect's empty card).[br]
## [b]Units:[/b] base units. [b]0:[/b] nothing is drawn.
@export_range(0.0, 32.0, 0.5) var dash: float = 3.0:
	set(value):
		dash = value
		if not is_node_ready():
			return
		queue_redraw()

## The space between two dashes. Tune with [member dash]: the boards' period is 5.[br]
## [b]Units:[/b] base units. [b]0:[/b] a solid line.
@export_range(0.0, 32.0, 0.5) var gap: float = 2.0:
	set(value):
		gap = value
		if not is_node_ready():
			return
		queue_redraw()

## The line's width, drawn inside the parent's rect.[br]
## [b]Units:[/b] base units. [b]0:[/b] nothing is drawn.
@export_range(0.0, 8.0, 0.5) var line_width: float = 1.0:
	set(value):
		line_width = value
		if not is_node_ready():
			return
		queue_redraw()

## The corners' radius; match the parent's style box (6 on a menu card).[br]
## [b]Units:[/b] base units. [b]0:[/b] square corners, the dashes meeting at them.
@export_range(0, 16, 1) var corner_radius: int = 6:
	set(value):
		corner_radius = value
		if not is_node_ready():
			return
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	# A container moves it as well as sizing it, and the outline is drawn relative to its position.
	item_rect_changed.connect(queue_redraw)
	queue_redraw()


# One draw_multiline for every dash and an arc per corner, rebuilt per redraw (a resize or an
# export change), not per frame.
func _draw() -> void:
	if line_width <= 0.0 or dash <= 0.0:
		return
	var colour: Color = UiTokens.color(color_token)
	var segments: PackedVector2Array = get_dash_segments()
	if not segments.is_empty():
		draw_multiline(segments, colour, line_width)
	var line: Rect2 = _line_rect()
	var radius: float = _line_radius(line)
	if radius <= 0.0:
		return
	var centres: Array[Vector2] = [
		line.position + Vector2(radius, radius),
		Vector2(line.end.x - radius, line.position.y + radius),
		line.end - Vector2(radius, radius),
		Vector2(line.position.x + radius, line.end.y - radius),
	]
	# Top left, top right, bottom right, bottom left: each arc starts where the side before ends.
	var starts: Array[float] = [PI, PI * 1.5, 0.0, PI * 0.5]
	for i: int in centres.size():
		draw_arc(
				centres[i], radius, starts[i], starts[i] + PI * 0.5, _ARC_POINTS, colour,
				line_width, true
		)


## The rect the line runs around: its parent Control's whole rect, in this node's own space; its
## own rect when it has no Control parent.
func get_outline_rect() -> Rect2:
	var parent: Control = get_parent_control()
	if parent == null:
		return Rect2(Vector2.ZERO, size)
	return Rect2(-position, parent.size)


## Every dash as a pair of points (start, end) in this node's space, side by side clockwise from
## the top left, as [method CanvasItem.draw_multiline] takes them; the corners' arcs aren't in it.
## Each side starts on a dash; the last one is cut short where the side ends.
func get_dash_segments() -> PackedVector2Array:
	var segments: PackedVector2Array = []
	if dash <= 0.0:
		return segments
	var line: Rect2 = _line_rect()
	var radius: float = _line_radius(line)
	var top_left: Vector2 = line.position
	var bottom_right: Vector2 = line.end
	var sides: Array[PackedVector2Array] = [
		PackedVector2Array([
			Vector2(top_left.x + radius, top_left.y), Vector2(bottom_right.x - radius, top_left.y),
		]),
		PackedVector2Array([
			Vector2(bottom_right.x, top_left.y + radius),
			Vector2(bottom_right.x, bottom_right.y - radius),
		]),
		PackedVector2Array([
			Vector2(bottom_right.x - radius, bottom_right.y),
			Vector2(top_left.x + radius, bottom_right.y),
		]),
		PackedVector2Array([
			Vector2(top_left.x, bottom_right.y - radius), Vector2(top_left.x, top_left.y + radius),
		]),
	]
	for side: PackedVector2Array in sides:
		var length: float = side[0].distance_to(side[1])
		var along: Vector2 = side[0].direction_to(side[1])
		var start: float = 0.0
		while start < length:
			segments.append(side[0] + along * start)
			segments.append(side[0] + along * minf(start + dash, length))
			start += dash + gap
	return segments


# The rect the line's centre runs along: the outline inset by half the width, so the whole line
# falls inside the parent and a 1-unit line sits on whole pixels.
func _line_rect() -> Rect2:
	return get_outline_rect().grow(-line_width * 0.5)


# The corner radius at the line's centre, no more than half the shorter side.
func _line_radius(line: Rect2) -> float:
	var most: float = minf(line.size.x, line.size.y) * 0.5
	return clampf(float(corner_radius) - line_width * 0.5, 0.0, maxf(most, 0.0))
