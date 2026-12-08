# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_dash.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RouteDash
extends Control
## The dashed line the campaign map draws from the current stop to the one just chosen
## (motion.md, Choose a stop): from [member from_point] towards [member to_point], as far as
## [member progress] along it. [method draw_to] tweens the progress over Motion's Stage; under
## reduced motion the whole line fades in instead. Placed over a [CampaignMapView] at its size, in
## its coordinates. Shows only; ignores the mouse and focus.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

## The line's colour. Defaults to the [code]accent[/code] token, as the Motion board's dash.
@export var color: Color = UiTokens.color(UiTokens.ACCENT):
	set(value):
		color = value
		if not is_node_ready():
			return
		queue_redraw()

## How thick the line is.[br]
## [b]Units:[/b] base units, as the map's paths ([member CampaignMapView.edge_width]).
@export_range(1.0, 8.0, 0.5) var line_width: float = 2.0:
	set(value):
		line_width = value
		if not is_node_ready():
			return
		queue_redraw()

## The length of each dash, and of the gap after it.[br]
## [b]Units:[/b] base units. [b]0:[/b] a solid line.
# ASSUMPTION: (P24 503) the TransitionsPlay board's dash, about 4 units at 1280×800.
@export_range(0.0, 16.0, 0.5) var dash: float = 4.0:
	set(value):
		dash = value
		if not is_node_ready():
			return
		queue_redraw()

## Where the line starts, in this control's coordinates.
var from_point: Vector2 = Vector2.ZERO

## Where the line ends, in this control's coordinates.
var to_point: Vector2 = Vector2.ZERO

## How much of the line shows. [b]0:[/b] none. [b]1:[/b] all of it.
var progress: float = 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _draw() -> void:
	if progress <= 0.0:
		return
	var end: Vector2 = from_point.lerp(to_point, progress)
	if dash <= 0.0:
		draw_line(from_point, end, color, line_width, true)
		return
	draw_dashed_line(from_point, end, color, line_width, dash)


## Draws the line from [param from] to [param to] over Motion's Stage, after [param delay]
## seconds; returns the tween. Under reduced motion the whole line fades in.
func draw_to(from: Vector2, to: Vector2, delay: float = 0.0) -> Tween:
	from_point = from
	to_point = to
	var made: Tween = Motion.tween(self)
	if Motion.reduced:
		progress = 1.0
		modulate.a = 0.0
		Motion.apply_ease(made.tween_property(
				self, ^"modulate:a", 1.0, Motion.seconds(Motion.REDUCED_DURATION)
		).set_delay(delay), Motion.Ease.ENTER)
		return made
	modulate.a = 1.0
	progress = 0.0
	Motion.apply_ease(made.tween_property(
			self, ^"progress", 1.0, Motion.seconds(Motion.Duration.STAGE)
	).set_delay(delay), Motion.Ease.MOVE)
	return made
