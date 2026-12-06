# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_tile_marks.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name ObjectiveTileMarks
extends Node2D
## What the objective's tiles show over the seize, defend and point [TileOverlay]s (CTileOverlays):
## each [ObjectiveTileMark]'s icon at the tile's centre, a defend tile's second, inner edge (red
## with an enemy on it), an open point's orange hatch, and a closed point's gray fill, edge and
## struck horn. A tile a unit stands on draws no icon: the unit's badge column carries it. Sits
## over the overlays and under ranges, path, cursor and units, in [BattleView]'s order. Draws
## what [method show_marks] gives it; holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The icon font the glyphs are drawn in (Material Design Icons).[br]
## [b]Null:[/b] no icons are drawn.
@export var glyph_font: Font = null:
	set(value):
		glyph_font = value
		queue_redraw()

## The glyph's size.[br]
## [b]Units:[/b] board pixels, of a 32-pixel tile.
@export_range(4, 32, 1) var glyph_size: int = 14:
	set(value):
		glyph_size = value
		queue_redraw()

## The dark disc's radius under each icon, so it reads over any terrain.[br]
## [b]Units:[/b] board pixels. [b]0.0:[/b] no disc.
@export_range(0.0, 16.0, 0.5) var disc_radius: float = 9.0:
	set(value):
		disc_radius = value
		queue_redraw()

## The disc's opacity over the terrain.[br]
## [b]0.0:[/b] no disc. [b]1.0:[/b] opaque.
@export_range(0.0, 1.0, 0.05) var disc_alpha: float = 0.7:
	set(value):
		disc_alpha = value
		queue_redraw()

## How far inside the tile a defend tile's inner edge is drawn.[br]
## [b]Units:[/b] board pixels. [b]0.0:[/b] on the tile's edge.
@export_range(0.0, 12.0, 0.5) var inner_inset: float = 4.0:
	set(value):
		inner_inset = value
		queue_redraw()

## The width of the edges drawn here: a defend tile's inner one, a closed point's.[br]
## [b]Units:[/b] board pixels. [b]0.0:[/b] no edge.
@export_range(0.0, 4.0, 0.5) var edge_width: float = 2.0:
	set(value):
		edge_width = value
		queue_redraw()

## The gap between an open point's hatch lines, across the tile.[br]
## [b]Units:[/b] board pixels. Below 2.0 the lines merge into a fill.
@export_range(2.0, 16.0, 0.5) var hatch_spacing: float = 6.0:
	set(value):
		hatch_spacing = value
		queue_redraw()

## Each hatch line's width.[br]
## [b]Units:[/b] board pixels. [b]0.0:[/b] no hatch.
@export_range(0.0, 4.0, 0.5) var hatch_width: float = 1.5:
	set(value):
		hatch_width = value
		queue_redraw()

## The hatch's opacity.[br]
## [b]0.0:[/b] no hatch. [b]1.0:[/b] opaque.
@export_range(0.0, 1.0, 0.05) var hatch_alpha: float = 0.5:
	set(value):
		hatch_alpha = value
		queue_redraw()

## The size of one tile. Set by [BattleView] from the map's tile set.[br]
## [b]Units:[/b] board pixels.
var tile_size: Vector2 = Vector2(32.0, 32.0)

## Where tile (0, 0)'s top-left corner is, in this node's space. Set by [BattleView].
var origin: Vector2 = Vector2.ZERO

var _marks: Array[ObjectiveTileMark] = []
var _occupied: Array[Vector2i] = []


func _draw() -> void:
	for mark: ObjectiveTileMark in _marks:
		var rect: Rect2 = Rect2(origin + Vector2(mark.tile) * tile_size, tile_size)
		match mark.kind:
			ObjectiveTileMark.Kind.DEFEND, ObjectiveTileMark.Kind.DEFEND_TAKEN:
				_draw_defend(mark, rect)
			ObjectiveTileMark.Kind.POINT_OPEN:
				_draw_hatch(mark, rect)
			ObjectiveTileMark.Kind.POINT_CLOSED:
				draw_rect(rect, mark.fill())
				_draw_edge(rect.grow(-edge_width * 0.5), mark.color())
		if is_icon_shown(mark.tile):
			_draw_icon(mark, rect.get_center())


## Draws [param marks] in place of those drawn; [param occupied] lists the tiles units stand on,
## which draw no icon.
func show_marks(marks: Array[ObjectiveTileMark], occupied: Array[Vector2i]) -> void:
	_marks = marks.duplicate()
	_occupied = occupied.duplicate()
	queue_redraw()


## Draws nothing.
func clear() -> void:
	_marks.clear()
	_occupied.clear()
	queue_redraw()


## The marks drawn, in the order given.
func shown_marks() -> Array[ObjectiveTileMark]:
	return _marks.duplicate()


## The mark drawn on [param tile]; null for none.
func mark_on(tile: Vector2i) -> ObjectiveTileMark:
	for mark: ObjectiveTileMark in _marks:
		if mark.tile == tile:
			return mark
	return null


## Whether [param tile] draws its mark's icon: it has a mark and no unit stands on it.
func is_icon_shown(tile: Vector2i) -> bool:
	return mark_on(tile) != null and not _occupied.has(tile)


# A defend tile's inner edge; one an enemy stands on is filled red over the overlay's teal.
func _draw_defend(mark: ObjectiveTileMark, rect: Rect2) -> void:
	if mark.kind == ObjectiveTileMark.Kind.DEFEND_TAKEN:
		draw_rect(rect, mark.fill())
		_draw_edge(rect.grow(-edge_width * 0.5), mark.color())
	_draw_edge(rect.grow(-inner_inset - edge_width * 0.5), mark.color())


func _draw_edge(rect: Rect2, color: Color) -> void:
	if edge_width > 0.0 and rect.has_area():
		draw_rect(rect, color, false, edge_width)


# Lines rising left to right across the tile, each cut to its sides.
func _draw_hatch(mark: ObjectiveTileMark, rect: Rect2) -> void:
	if hatch_width <= 0.0 or hatch_alpha <= 0.0:
		return
	var color: Color = Color(mark.color(), hatch_alpha)
	var rise: float = rect.size.y
	var x: float = rect.position.x - rise + hatch_spacing * 0.5
	while x < rect.end.x:
		var start: float = clampf((rect.position.x - x) / rise, 0.0, 1.0)
		var end: float = clampf((rect.end.x - x) / rise, 0.0, 1.0)
		if end > start:
			draw_line(
					Vector2(x + start * rise, rect.end.y - start * rise),
					Vector2(x + end * rise, rect.end.y - end * rise),
					color, hatch_width, true,
			)
		x += hatch_spacing


func _draw_icon(mark: ObjectiveTileMark, center: Vector2) -> void:
	if disc_radius > 0.0 and disc_alpha > 0.0:
		var disc: Color = UiTokens.combat_with_alpha(UiTokens.COMBAT_SCREEN, disc_alpha)
		draw_circle(center, disc_radius, disc)
	var text: String = mark.glyph_text()
	if glyph_font == null or text.is_empty():
		return
	var width: float = glyph_font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size
	).x
	var baseline: float = (
			center.y - glyph_font.get_height(glyph_size) * 0.5 + glyph_font.get_ascent(glyph_size)
	)
	var ink: Color = mark.color()
	draw_string(
			glyph_font, Vector2(center.x - width * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, glyph_size, ink,
	)
	if mark.is_struck():
		var reach: float = disc_radius * 0.7
		draw_line(center - Vector2(reach, reach), center + Vector2(reach, reach), ink, 1.5, true)
