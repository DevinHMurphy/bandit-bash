# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_draw_frame.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RouteDrawFrame
extends Control
## The frame the co-op route draw steps through the voted stops (motion.md, Co-op: route draw): a
## ring [member margin] units outside a stop, in [member color]. A plain Control on the
## [CampaignMapView], never in a container, so the view moves its position directly; it sizes
## itself round the stop it is put on ([method frame]). Shows only; ignores the mouse and focus.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

## The ring's colour. Defaults to the [code]accent[/code] token, as the draw frame on the Motion
## board.
@export var color: Color = UiTokens.color(UiTokens.ACCENT):
	set(value):
		color = value
		if not is_node_ready():
			return
		queue_redraw()

## How thick the ring is: the focus ring's 2.[br]
## [b]Units:[/b] base units.
@export_range(1.0, 8.0, 0.5) var ring_width: float = 2.0:
	set(value):
		ring_width = value
		if not is_node_ready():
			return
		queue_redraw()

## How far outside the stop's edge the ring sits.[br]
## [b]Units:[/b] base units. [b]0:[/b] on the stop's edge.
# ASSUMPTION: (P24 506) the ring sits clear of the stop's own 3-unit reachable outline.
@export_range(0.0, 16.0, 1.0) var margin: float = 4.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _draw() -> void:
	var radius: float = minf(size.x, size.y) * 0.5 - ring_width * 0.5
	if radius <= 0.0:
		return
	draw_arc(size * 0.5, radius, 0.0, TAU, 48, color, ring_width, true)


## The frame's rect round a stop at [param center] of [param stop_size], in its parent's space.
func rect_round(center: Vector2, stop_size: Vector2) -> Rect2:
	var side: Vector2 = stop_size + Vector2(margin, margin) * 2.0
	return Rect2(center - side * 0.5, side)


## Puts the frame round a stop at [param center] of [param stop_size] at once.
func frame(center: Vector2, stop_size: Vector2) -> void:
	var rect: Rect2 = rect_round(center, stop_size)
	position = rect.position
	size = rect.size
	queue_redraw()
