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
extends ItemArtSlot
## The Armory's [ItemArtSlot] (its well, art, empty dashes and frame) with a card's rarity look
## ([RarityStyle]): the frame in the look's token ([method RarityStyle.token_of]), square corners
## for weapons and rounder ones for Equipment and Pouch items ([member is_rounded]), and from
## Uncommon up a soft glow outside the frame and a small gem on its top-right corner. Shared by
## Unit detail's gear cards and the reward cards; holds no rules and ignores the mouse.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The glow outside the frame from Uncommon up, by [enum RarityStyle.Look]: its spread in base
## units and its opacity at the frame (tokens.json → rarity.glow, the art's).
const GLOWS: Dictionary[RarityStyle.Look, Vector2] = {
	RarityStyle.Look.UNCOMMON: Vector2(6.0, 0.35),
	RarityStyle.Look.RARE: Vector2(8.0, 0.4),
	RarityStyle.Look.LEGENDARY: Vector2(10.0, 0.6),
}

## The look drawn ([method RarityStyle.look_of]); it sets the frame's token.
@export var look: RarityStyle.Look = RarityStyle.Look.NONE:
	set(value):
		look = value
		frame_token = RarityStyle.token_of(look)

## Whether the corners are the rounder ones of Equipment and Pouch items ([member round_radius]);
## off, a weapon's square ones ([member square_radius]).
@export var is_rounded: bool = false:
	set(value):
		is_rounded = value
		corner_radius = get_corner_radius()

## A weapon's corner radius (tokens.json → rarity.frame_radius.weapon).[br]
## [b]Units:[/b] base units. [b]0:[/b] sharp corners.
@export_range(0, 20, 1) var square_radius: int = 6

# ASSUMPTION: (P24 411) tokens.json's 14, not the board's drawn 12; the frame's edge is the
# Armory's 1 unit, not the board's 2.
## An Equipment or Pouch item's corner radius (tokens.json → rarity.frame_radius.item).[br]
## [b]Units:[/b] base units.
@export_range(0, 20, 1) var round_radius: int = 14

## The gem's width and height, a diamond on the frame's top-right corner.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no gem even where the look has one.
@export_range(0.0, 16.0, 0.5) var gem_size: float = 8.0


func _ready() -> void:
	super()
	frame_token = RarityStyle.token_of(look)
	corner_radius = get_corner_radius()


func _draw() -> void:
	if get_state() == State.ITEM:
		_draw_glow()
	super()
	if get_state() == State.ITEM and is_gem_shown():
		_draw_gem(Vector2(size.x - 2.0, 2.0))


## The corner radius drawn: [member round_radius] or [member square_radius].
func get_corner_radius() -> int:
	return round_radius if is_rounded else square_radius


## Whether the gem shows, for tests: Uncommon and up, with a size.
func is_gem_shown() -> bool:
	return RarityStyle.has_gem(look) and gem_size > 0.0


# The glow: rings outside the frame fading out over its spread.
func _draw_glow() -> void:
	var glow: Vector2 = GLOWS.get(look, Vector2.ZERO)
	var colour: Color = RarityStyle.color_of(look)
	var radius: int = get_corner_radius()
	for ring: int in roundi(glow.x):
		var ring_box: StyleBoxFlat = StyleBoxFlat.new()
		ring_box.draw_center = false
		ring_box.set_border_width_all(1)
		ring_box.border_color = Color(colour, glow.y * (1.0 - float(ring) / glow.x))
		ring_box.set_corner_radius_all(radius + ring + 1)
		ring_box.set_expand_margin_all(ring + 1.0)
		draw_style_box(ring_box, Rect2(Vector2.ZERO, size))


# The gem, a diamond centred on at: the look's gem colour in a dark rim.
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
