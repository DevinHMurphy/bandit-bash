# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     selected_frame.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name SelectedFrame
extends Node2D
## The selected unit's mark (revision 6, December 7): a solid gold frame on its tile with a faint
## gold fill, and a gold pointer above the tile, each with a thin dark edge so it reads on any
## terrain. Centred on its tile; [TileCursor] places it on the unit the battle has selected,
## apart from the cursor. It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The frame's and pointer's colour. Defaults to the [code]combat_gold[/code] token.
@export var color: Color = UiTokens.combat_color(UiTokens.COMBAT_GOLD):
	set(value):
		color = value
		queue_redraw()

## The dark edge. Defaults to the [code]combat_screen[/code] token.
@export var edge_color: Color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN):
	set(value):
		edge_color = value
		queue_redraw()

## The frame's width, drawn inside the tile (revision 6: 3 px).[br]
## [b]Units:[/b] pixels.
@export_range(1.0, 8.0, 0.5) var frame_width: float = 3.0:
	set(value):
		frame_width = value
		queue_redraw()

## The fill's opacity over the tile (revision 6: 14%).[br]
## [b]0.0:[/b] no fill. [b]1.0:[/b] solid gold.
@export_range(0.0, 1.0, 0.01) var fill_alpha: float = 0.14:
	set(value):
		fill_alpha = value
		queue_redraw()

## The dark edge's width, around the frame and the pointer. [b]0.0:[/b] no edge.[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 3.0, 0.5) var edge_width: float = 1.0:
	set(value):
		edge_width = value
		queue_redraw()

# ASSUMPTION: (P24 424) the pointer's size and gap read off the revision 6 pictures.
## The pointer's width and height, a triangle pointing down at the tile.[br]
## [b]Units:[/b] pixels.
@export var pointer_size: Vector2 = Vector2(15.0, 8.0):
	set(value):
		pointer_size = value
		queue_redraw()

## The gap between the pointer's tip and the tile's top edge.[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 16.0, 0.5) var pointer_gap: float = 4.0:
	set(value):
		pointer_gap = value
		queue_redraw()

## The size of one tile, set by [TileCursor].[br]
## [b]Units:[/b] pixels.
var tile_size: Vector2 = Vector2(32.0, 32.0):
	set(value):
		tile_size = value
		queue_redraw()


func _draw() -> void:
	var tile: Rect2 = Rect2(-tile_size * 0.5, tile_size)
	var fill: Color = color
	fill.a *= fill_alpha
	draw_rect(tile, fill, true)
	if edge_width > 0.0:
		draw_rect(tile.grow(edge_width * 0.5), edge_color, false, edge_width)
		draw_rect(tile.grow(-frame_width - edge_width * 0.5), edge_color, false, edge_width)
	draw_rect(tile.grow(-frame_width * 0.5), color, false, frame_width)
	var pointer: PackedVector2Array = get_pointer()
	draw_colored_polygon(pointer, color)
	if edge_width > 0.0:
		var closed: PackedVector2Array = pointer.duplicate()
		closed.append(pointer[0])
		draw_polyline(closed, edge_color, edge_width, true)


## The pointer above the tile, around the origin: left, right and the tip pointing down.
func get_pointer() -> PackedVector2Array:
	var tip: Vector2 = Vector2(0.0, -tile_size.y * 0.5 - pointer_gap)
	return PackedVector2Array([
		tip + Vector2(-pointer_size.x * 0.5, -pointer_size.y),
		tip + Vector2(pointer_size.x * 0.5, -pointer_size.y),
		tip,
	])
