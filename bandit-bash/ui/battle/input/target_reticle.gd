# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     target_reticle.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name TargetReticle
extends Node2D
## The target cursor (revision 6, December 7): four gold corner brackets just outside the tile and
## a tick at the middle of each side pointing in, with no outline between them. Every stroke has a
## thin dark edge under it, so it reads on any terrain. Centred on its tile; [TileCursor] shows it
## while a target is picked. It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The strokes' colour. Defaults to the [code]combat_gold[/code] token.
@export var color: Color = UiTokens.combat_color(UiTokens.COMBAT_GOLD):
	set(value):
		color = value
		queue_redraw()

## The dark edge under every stroke. Defaults to the [code]combat_screen[/code] token.
@export var edge_color: Color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN):
	set(value):
		edge_color = value
		queue_redraw()

# ASSUMPTION: (P24 424) stroke, bracket and tick sizes read off the revision 6 pictures; no token
# sets them.
## The strokes' width.[br]
## [b]Units:[/b] pixels.
@export_range(1.0, 6.0, 0.5) var line_width: float = 2.0:
	set(value):
		line_width = value
		queue_redraw()

## The dark edge's width on each side of a stroke. [b]0.0:[/b] no edge.[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 3.0, 0.5) var edge_width: float = 1.0:
	set(value):
		edge_width = value
		queue_redraw()

## How far outside the tile the brackets sit.[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 12.0, 0.5) var outset: float = 3.0:
	set(value):
		outset = value
		queue_redraw()

## Each bracket arm's length, along the tile's edge.[br]
## [b]Units:[/b] pixels.
@export_range(2.0, 24.0, 0.5) var arm_length: float = 8.0:
	set(value):
		arm_length = value
		queue_redraw()

## Each tick's length, pointing in from the bracket's line.[br]
## [b]Units:[/b] pixels. [b]0.0:[/b] no ticks.
@export_range(0.0, 16.0, 0.5) var tick_length: float = 5.0:
	set(value):
		tick_length = value
		queue_redraw()

## The size of one tile, set by [TileCursor].[br]
## [b]Units:[/b] pixels.
var tile_size: Vector2 = Vector2(32.0, 32.0):
	set(value):
		tile_size = value
		queue_redraw()


func _draw() -> void:
	var strokes: Array[PackedVector2Array] = get_strokes()
	if edge_width > 0.0:
		for stroke: PackedVector2Array in strokes:
			draw_polyline(stroke, edge_color, line_width + edge_width * 2.0)
	for stroke: PackedVector2Array in strokes:
		draw_polyline(stroke, color, line_width)


## The reticle's strokes around the origin: four corner brackets, then four ticks.
func get_strokes() -> Array[PackedVector2Array]:
	var strokes: Array[PackedVector2Array] = []
	var half: Vector2 = tile_size * 0.5 + Vector2.ONE * outset
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at: Vector2 = half * corner
		strokes.append(PackedVector2Array([
			at - Vector2(0.0, corner.y * arm_length),
			at,
			at - Vector2(corner.x * arm_length, 0.0),
		]))
	if tick_length <= 0.0:
		return strokes
	for side: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var outer: Vector2 = side * (half * side.abs()).length()
		strokes.append(PackedVector2Array([outer, outer - side * tick_length]))
	return strokes
