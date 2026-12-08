# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     emblem.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name Emblem
extends Control
## A round emblem, as the out-of-battle boards draw a chest, a Camp choice or an heirloom: a circle
## in the [code]bg[/code] token ringed in [member tint_token], holding [member texture] (an
## heirloom's icon) or else [member glyph] (a Material Design Icons codepoint) in the same tint.
## [member is_glowing] haloes it, as an opened chest; [member is_muted] greys it, as a refused
## choice. Draws at whatever size its parent gives it, centred; the halo spills past its rect.
## Colours come from [UiTokens]. Takes no input. Every glyph is a placeholder until the art pass.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

const _MDI_FONT: FontFile = preload(
		"res://assets/fonts/material_design_icons/material_design_icons.ttf"
)

# The halo's rings: each one's distance out from the ring, as a share of the radius, and its
# alpha.
const _HALO_RINGS: Array[Vector2] = [
	Vector2(0.06, 0.32), Vector2(0.12, 0.18), Vector2(0.2, 0.08),
]

# ASSUMPTION: (P24 290) the screens' glyphs stand in for the boards' pictures until art.
## The glyph drawn while there is no [member texture]: an MDI codepoint in hex, as pictogrammers.com
## lists it ("F0726" for mdi-treasure-chest). [b]Empty or not hex:[/b] the ring alone.
@export var glyph: String = "":
	set(value):
		glyph = value
		queue_redraw()

## The texture or glyph's size, as a share of the circle's diameter.[br]
## [b]0.0:[/b] nothing inside. [b]1.0:[/b] fills the circle.
@export_range(0.0, 1.0, 0.05) var icon_share: float = 0.45:
	set(value):
		icon_share = value
		queue_redraw()

## The ring's width.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no ring.
@export_range(0.0, 6.0, 0.5) var ring_width: float = 2.0:
	set(value):
		ring_width = value
		queue_redraw()

## The ring's and glyph's colour token ([method UiTokens.color]), such as [code]accent[/code], or
## [code]heal[/code] for the Feast.
@export var tint_token: StringName = UiTokens.ACCENT:
	set(value):
		tint_token = value
		queue_redraw()

## Whether a halo in the tint glows around the ring.
@export var is_glowing: bool = false:
	set(value):
		is_glowing = value
		queue_redraw()

## Whether it is greyed: ring in [code]border[/code], glyph in [code]text_muted[/code].
@export var is_muted: bool = false:
	set(value):
		is_muted = value
		queue_redraw()

## The texture drawn inside, such as an heirloom's icon; null draws [member glyph].
var texture: Texture2D = null:
	set(value):
		texture = value
		queue_redraw()


func _draw() -> void:
	var radius: float = minf(size.x, size.y) * 0.5
	if radius <= 0.0:
		return
	var centre: Vector2 = size * 0.5
	var tint: Color = UiTokens.color(UiTokens.BORDER if is_muted else tint_token)
	if is_glowing and not is_muted:
		for ring: Vector2 in _HALO_RINGS:
			draw_circle(centre, radius * (1.0 + ring.x), UiTokens.with_alpha(tint_token, ring.y))
	draw_circle(centre, radius, UiTokens.color(UiTokens.BG))
	if ring_width > 0.0:
		draw_arc(centre, radius - ring_width * 0.5, 0.0, TAU, 48, tint, ring_width, true)
	var inner: float = radius * 2.0 * icon_share
	if inner <= 0.0:
		return
	if texture != null:
		var box: Rect2 = Rect2(centre - Vector2(inner, inner) * 0.5, Vector2(inner, inner))
		draw_texture_rect(texture, _fitted(box, texture.get_size()), false,
				UiTokens.color(UiTokens.TEXT_MUTED) if is_muted else Color.WHITE)
		return
	var code: int = GlyphTable.codepoint_of(glyph)
	if code == 0:
		return
	var text: String = String.chr(code)
	var font_size: int = maxi(roundi(inner), 1)
	var text_size: Vector2 = _MDI_FONT.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	)
	var baseline: Vector2 = Vector2(
			centre.x - text_size.x * 0.5,
			centre.y + (_MDI_FONT.get_ascent(font_size) - _MDI_FONT.get_descent(font_size)) * 0.5
	)
	var glyph_tint: Color = UiTokens.color(UiTokens.TEXT_MUTED if is_muted else tint_token)
	draw_string(_MDI_FONT, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, glyph_tint)


## Whether the font holds [member glyph], for tests: false for an empty or unknown codepoint.
func has_glyph() -> bool:
	var code: int = GlyphTable.codepoint_of(glyph)
	return code != 0 and _MDI_FONT.has_char(code)


# box shrunk to source's aspect, centred, so an icon that isn't square isn't stretched.
func _fitted(box: Rect2, source: Vector2) -> Rect2:
	if source.x <= 0.0 or source.y <= 0.0:
		return box
	var fit: float = minf(box.size.x / source.x, box.size.y / source.y)
	var shown: Vector2 = source * fit
	return Rect2(box.position + (box.size - shown) * 0.5, shown)
