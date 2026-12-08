# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rarity_card_frame.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RarityCardFrame
extends Control
## A card's rarity marks around its parent Control's whole rect ([RarityStyle]): the band across
## the top ([member band_height]; Legendary's runs purple to gold and back), and from Rare up a
## hairline on the edge with a soft glow outside it, and behind all a large faint [member glyph]
## at the card's right. It draws itself, as [DashedBorder] does, so any card (a Unit detail gear
## card, a reward card) takes it by holding one as its first child; the card's content draws over
## it. Ignores the mouse and focus. Redraws only when its look, glyph or size changes.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The look drawn ([method RarityStyle.look_of]). [b]None:[/b] no band, hairline or glow.
@export var look: RarityStyle.Look = RarityStyle.Look.NONE:
	set(value):
		look = value
		if not is_node_ready():
			return
		queue_redraw()

## The band's height across the card's top, as the boards draw it.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no band.
@export_range(0.0, 8.0, 0.5) var band_height: float = 3.0:
	set(value):
		band_height = value
		if not is_node_ready():
			return
		queue_redraw()

## The card's corner radius, so the hairline and glow follow its corners.[br]
## [b]Units:[/b] base units. [b]0:[/b] square corners.
@export_range(0, 16, 1) var corner_radius: int = 6:
	set(value):
		corner_radius = value
		if not is_node_ready():
			return
		queue_redraw()

## How far the glow spreads outside the card, one faint ring per unit.[br]
## [b]Units:[/b] base units. [b]0:[/b] the hairline alone.
@export_range(0, 24, 1) var glow_size: int = 6:
	set(value):
		glow_size = value
		if not is_node_ready():
			return
		queue_redraw()

## The glow's opacity at the card's edge, fading to 0 at [member glow_size] (Rare's 0.32 on the
## boards). [b]0.0:[/b] no glow.
@export_range(0.0, 1.0, 0.01) var glow_alpha: float = 0.32:
	set(value):
		glow_alpha = value
		if not is_node_ready():
			return
		queue_redraw()

# ASSUMPTION: no type glyphs (sword, shield, pouch) exist yet; a card passes its item's icon.
## The type's glyph drawn large and faint behind the card's right side, as tall as the card.[br]
## [b]Unset:[/b] no glyph.
@export var glyph: Texture2D = null:
	set(value):
		glyph = value
		if not is_node_ready():
			return
		queue_redraw()

## The glyph's opacity (tokens.json → rarity.glyph_opacity). [b]0.0:[/b] no glyph.
@export_range(0.0, 1.0, 0.01) var glyph_opacity: float = 0.07:
	set(value):
		glyph_opacity = value
		if not is_node_ready():
			return
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	# A container moves it as well as sizing it, and the marks are drawn relative to its position.
	item_rect_changed.connect(queue_redraw)


func _draw() -> void:
	var card: Rect2 = get_card_rect()
	if card.size.x <= 0.0 or card.size.y <= 0.0:
		return
	if glyph != null and glyph_opacity > 0.0:
		var side: float = card.size.y
		var at: Vector2 = Vector2(card.end.x - side, card.position.y)
		var tint: Color = Color(Color.WHITE, glyph_opacity)
		draw_texture_rect(glyph, Rect2(at, Vector2(side, side)), false, tint)
	var colour: Color = RarityStyle.color_of(look)
	if RarityStyle.has_glow(look):
		for ring: int in glow_size:
			var fade: float = 1.0 - float(ring) / float(maxi(glow_size, 1))
			draw_style_box(_outline(Color(colour, glow_alpha * fade), ring + 1.0), card)
		draw_style_box(_outline(colour, 0.0), card)
	if RarityStyle.has_band(look) and band_height > 0.0:
		_draw_band(Rect2(card.position, Vector2(card.size.x, band_height)), colour)


## The card's rect the marks follow: its parent Control's whole rect, in this node's own space;
## its own rect when it has no Control parent.
func get_card_rect() -> Rect2:
	var parent: Control = get_parent() as Control
	if parent == null:
		return Rect2(Vector2.ZERO, size)
	return Rect2(-position, parent.size)


# The band: one colour, or Legendary's purple to gold to purple, in two blended halves.
func _draw_band(band: Rect2, colour: Color) -> void:
	if look != RarityStyle.Look.LEGENDARY:
		var top: StyleBoxFlat = StyleBoxFlat.new()
		top.bg_color = colour
		top.corner_radius_top_left = mini(corner_radius, roundi(band.size.y))
		top.corner_radius_top_right = top.corner_radius_top_left
		draw_style_box(top, band)
		return
	var gold: Color = RarityStyle.gem_color(look)
	var middle: float = band.position.x + band.size.x * 0.5
	var halves: Array[Array] = [
		[band.position.x, middle, colour, gold], [middle, band.end.x, gold, colour],
	]
	for half: Array in halves:
		var left: float = half[0]
		var right: float = half[1]
		draw_polygon(
				PackedVector2Array([
					Vector2(left, band.position.y), Vector2(right, band.position.y),
					Vector2(right, band.end.y), Vector2(left, band.end.y),
				]),
				PackedColorArray([half[2], half[3], half[3], half[2]])
		)


# A 1-unit outline of the card's shape, grown outward by grow units.
func _outline(colour: Color, grow: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = colour
	box.set_border_width_all(1)
	box.set_corner_radius_all(corner_radius + roundi(grow))
	box.set_expand_margin_all(grow)
	box.anti_aliasing = true
	return box
