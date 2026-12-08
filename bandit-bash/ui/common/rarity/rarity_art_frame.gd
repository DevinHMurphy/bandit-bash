# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rarity_art_frame.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RarityArtFrame
extends CenterContainer
## The well an item's art sits in, framed in its rarity's colour ([RarityStyle]): a dark fill, a
## [member border_width] edge, square-cornered for weapons and rounder for Equipment and Pouch
## items ([member is_rounded]); from Uncommon up a soft glow and a small gem on the top-right
## corner. Its child (the item's icon) sits centred. Shared by Unit detail's gear cards and the
## reward cards; holds no rules and ignores the mouse.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The glow outside the frame from Uncommon up, by [enum RarityStyle.Look]: its spread in base
## units and its opacity at the edge (tokens.json → rarity.glow, the art's).
const GLOWS: Dictionary[RarityStyle.Look, Vector2] = {
	RarityStyle.Look.UNCOMMON: Vector2(6.0, 0.35),
	RarityStyle.Look.RARE: Vector2(8.0, 0.4),
	RarityStyle.Look.LEGENDARY: Vector2(10.0, 0.6),
}

## The look drawn ([method RarityStyle.look_of]).
@export var look: RarityStyle.Look = RarityStyle.Look.NONE:
	set(value):
		look = value
		if not is_node_ready():
			return
		queue_redraw()

## Whether the corners are the rounder ones of Equipment and Pouch items ([member round_radius]);
## off, a weapon's square ones ([member square_radius]).
@export var is_rounded: bool = false:
	set(value):
		is_rounded = value
		if not is_node_ready():
			return
		queue_redraw()

## A weapon's corner radius.[br]
## [b]Units:[/b] base units. [b]0:[/b] sharp corners.
@export_range(0, 20, 1) var square_radius: int = 6

## An Equipment or Pouch item's corner radius.[br]
## [b]Units:[/b] base units.
@export_range(0, 20, 1) var round_radius: int = 12

## The frame's edge width, as the boards draw it.[br]
## [b]Units:[/b] base units. [b]0:[/b] no edge, the fill alone.
@export_range(0, 6, 1) var border_width: int = 2

## The gem's width and height, a diamond on the top-right corner.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no gem even where the look has one.
@export_range(0.0, 16.0, 0.5) var gem_size: float = 8.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	item_rect_changed.connect(queue_redraw)


func _draw() -> void:
	var well: Rect2 = Rect2(Vector2.ZERO, size)
	var colour: Color = RarityStyle.color_of(look)
	var radius: int = get_corner_radius()
	var glow: Vector2 = GLOWS.get(look, Vector2.ZERO)
	for ring: int in roundi(glow.x):
		var ring_box: StyleBoxFlat = StyleBoxFlat.new()
		ring_box.draw_center = false
		ring_box.set_border_width_all(1)
		ring_box.border_color = Color(colour, glow.y * (1.0 - float(ring) / glow.x))
		ring_box.set_corner_radius_all(radius + ring + 1)
		ring_box.set_expand_margin_all(ring + 1.0)
		draw_style_box(ring_box, well)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	box.border_color = colour
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	draw_style_box(box, well)
	if RarityStyle.has_gem(look) and gem_size > 0.0:
		_draw_gem(Vector2(size.x - 2.0, 2.0))


## The corner radius drawn: [member round_radius] or [member square_radius].
func get_corner_radius() -> int:
	return round_radius if is_rounded else square_radius


## Whether the gem shows, for tests.
func is_gem_shown() -> bool:
	return RarityStyle.has_gem(look) and gem_size > 0.0


# The gem, a diamond centred on at: the rarity's colour in its setting's rim.
func _draw_gem(at: Vector2) -> void:
	var half: float = gem_size * 0.5
	var rim: PackedVector2Array = PackedVector2Array([
		at + Vector2(0.0, -half - 1.0), at + Vector2(half + 1.0, 0.0),
		at + Vector2(0.0, half + 1.0), at + Vector2(-half - 1.0, 0.0),
	])
	draw_colored_polygon(rim, RarityStyle.gem_setting_color(look))
	var stone: PackedVector2Array = PackedVector2Array([
		at + Vector2(0.0, -half), at + Vector2(half, 0.0),
		at + Vector2(0.0, half), at + Vector2(-half, 0.0),
	])
	draw_colored_polygon(stone, RarityStyle.gem_color(look))
