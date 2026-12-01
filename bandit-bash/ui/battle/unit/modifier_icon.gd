# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     modifier_icon.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ModifierIcon
extends Panel
## One active modifier's glyph on a dark circle (RF-063; ui-style.md, Icons: the placeholder
## style), in a [ModifierRow] under a unit's HP bar and on the unit detail's modifier rows.
##
## Draws the [ModifierViewModel] it is handed ([method show_modifier]) and holds no rules. The
## circle is the theme's [code]ModifierIcon[/code] panel; the glyph is drawn centred in the
## [constant GLYPH_TYPE] Label type's font, size and colour ([code]battle_theme.tres[/code]: the
## icon font, 12 units, [code]accent[/code]). It is drawn, not a [Label], because it is an icon
## under the 14-unit text floor, which the capture scan applies to every visible label. It never
## takes the mouse: whoever holds it shows the tooltip.
##
## @tutorial(RF-063): docs/design/rebalance-and-features.md

## The theme type the glyph's font, size and colour are read from.
const GLYPH_TYPE: StringName = &"ModifierGlyph"

## The modifier shown; null for none.
var view: ModifierViewModel = null

# The glyph drawn, as text; empty for none.
var _glyph: String = ""


func _draw() -> void:
	if _glyph.is_empty():
		return
	var font: Font = get_theme_font(&"font", GLYPH_TYPE)
	var font_size: int = get_theme_font_size(&"font_size", GLYPH_TYPE)
	var width: float = font.get_string_size(
			_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
	).x
	var top: float = (size.y - font.get_height(font_size)) / 2.0
	var baseline: Vector2 = Vector2(
			(size.x - width) / 2.0, top + font.get_ascent(font_size)
	)
	draw_string(
			font, baseline, _glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
			get_theme_color(&"font_color", GLYPH_TYPE),
	)


## Shows [param modifier]'s glyph; null shows an empty circle.
func show_modifier(modifier: ModifierViewModel) -> void:
	view = modifier
	_glyph = "" if modifier == null else modifier.glyph_text()
	queue_redraw()


## The glyph drawn, as text, for tests; empty for none.
func get_glyph_text() -> String:
	return _glyph
