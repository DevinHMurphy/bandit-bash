# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     badge_glyph.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name BadgeGlyph
extends Control
## One square badge in a unit's badge column ([UnitInfo]): an MDI glyph on a small rounded fill,
## such as a leader's crown, an elite's mark or the objective tile it stands on (MapUnits7,
## CTileOverlays). Drawn, not a [Label]: the glyph's font and size are the theme's
## [code]ModifierGlyph[/code] ones, so every badge draws in the icon font at the battle's 12 floor.
## Colours come from combat tokens; holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The theme type whose font and font size the glyph is drawn in.
const GLYPH_TYPE: StringName = &"ModifierGlyph"

## The glyph drawn: an MDI codepoint in hex, such as [code]F01A5[/code] for a crown
## ([method ModifierGlyphTable.codepoint_of]).[br]
## [b]Empty:[/b] the fill shows alone.
@export var glyph: String = "":
	set(value):
		glyph = value
		queue_redraw()

## The glyph's colour token ([method UiTokens.combat_color]).[br]
## [b]Empty:[/b] [constant UiTokens.COMBAT_TEXT].
@export var glyph_token: StringName = &"":
	set(value):
		glyph_token = value
		queue_redraw()

## The fill's colour token, drawn at its own alpha.[br]
## [b]Empty:[/b] [constant UiTokens.COMBAT_SCREEN] at [member fill_alpha].
@export var fill_token: StringName = &"":
	set(value):
		fill_token = value
		queue_redraw()

## The default fill's opacity (MapUnits7's 0.7 dark square), used while [member fill_token] is
## empty.[br]
## [b]0.0:[/b] no fill. [b]1.0:[/b] opaque.
@export_range(0.0, 1.0, 0.05) var fill_alpha: float = 0.7:
	set(value):
		fill_alpha = value
		queue_redraw()

## The fill's corner radius.[br]
## [b]Units:[/b] pixels at the info's scale. [b]0.0:[/b] square corners.
@export_range(0.0, 8.0, 0.5) var corner_radius: float = 2.0:
	set(value):
		corner_radius = value
		queue_redraw()

## Whether a line strikes the glyph through, corner to corner (a closed reinforcement point).
@export var is_struck: bool = false:
	set(value):
		is_struck = value
		queue_redraw()


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	var fill: Color = drawn_fill()
	if fill.a > 0.0:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(roundi(corner_radius))
		draw_style_box(style, box)
	var code: int = ModifierGlyphTable.codepoint_of(glyph)
	if code <= 0:
		return
	var font: Font = get_theme_font(&"font", GLYPH_TYPE)
	var font_size: int = get_theme_font_size(&"font_size", GLYPH_TYPE)
	if font == null:
		return
	var text: String = String.chr(code)
	var ink: Color = drawn_glyph_color()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline: float = (size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	draw_string(
			font, Vector2((size.x - width) * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, ink,
	)
	if is_struck:
		draw_line(box.position + Vector2(2.0, 2.0), box.end - Vector2(2.0, 2.0), ink, 1.5)


## Shows [param code] (hex) in [param token]'s colour on [param fill] (a token; empty for the
## default dark fill).
func show_glyph(code: String, token: StringName, fill: StringName = &"") -> void:
	glyph = code
	glyph_token = token
	fill_token = fill


## The glyph's colour as drawn.
func drawn_glyph_color() -> Color:
	return UiTokens.combat_color(
			UiTokens.COMBAT_TEXT if glyph_token.is_empty() else glyph_token
	)


## The fill's colour as drawn.
func drawn_fill() -> Color:
	if fill_token.is_empty():
		return UiTokens.combat_with_alpha(UiTokens.COMBAT_SCREEN, fill_alpha)
	return UiTokens.combat_color(fill_token)


## Whether the badge shows.
func is_shown() -> bool:
	return visible
