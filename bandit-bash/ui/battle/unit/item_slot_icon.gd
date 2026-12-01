# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_slot_icon.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ItemSlotIcon
extends Panel
## One inventory slot on a unit's token (RF-074), in its [ItemSlots] column: the item's icon on
## the dark square ([code]ItemSlotIcon[/code] theme type), or [member fallback_glyph] for an item
## with none; an empty slot as a dim outline ([code]ItemSlotEmpty[/code]) when its view asks for
## one, else nothing. An item with limited uses draws them at its bottom-left corner in the
## [code]ItemSlotUses[/code] type, overhanging it so the icon still reads; a spent one dims.
## The count and glyph are drawn, not [Label]s: icons under the label floor's size. Draws the
## [ItemSlotViewModel] it is handed and holds no rules; it never takes the mouse.
##
## @tutorial(RF-074): docs/design/rebalance-and-features.md

## The theme type of a slot holding an item.
const FILLED_TYPE: StringName = &"ItemSlotIcon"
## The theme type of an empty slot's outline.
const EMPTY_TYPE: StringName = &"ItemSlotEmpty"
# ASSUMPTION: the count keeps the board's 14-unit text floor (ItemSlotUses), so it is larger than
# the icon's corner and overhangs it; RF-074 asks for a small number.
## The theme type the uses count's font, size, colour and outline are read from.
const USES_TYPE: StringName = &"ItemSlotUses"
## The theme type the fallback glyph's font, size and colour are read from: the modifier icons'.
const GLYPH_TYPE: StringName = &"ModifierGlyph"

# The inset between the square's edge and the icon drawn in it: its 1-unit border.
const _ICON_INSET: float = 1.0

# ASSUMPTION: the neutral glyph for an item with no icon is MDI's sack (a bag), with no basis.
## The glyph drawn for an item with no icon, an MDI codepoint in hex as [ModifierGlyphTable]
## writes them.[br]
## [b]Empty or not hex:[/b] such an item shows only its square.
@export var fallback_glyph: String = "F0D2E"

# ASSUMPTION: the spent look reuses the style guide's disabled opacity (45%); no basis for a slot.
## How opaque a spent item's icon draws: a potion used this map, which refills on the next.[br]
## [b]1.0:[/b] spent items look like the rest. [b]0.0:[/b] they vanish.
@export_range(0.0, 1.0, 0.05) var spent_alpha: float = 0.45

# ASSUMPTION: where the count sits (this and uses_drop) is tuned in the captures, with no basis.
## Where the uses count's right edge sits, from the icon's left edge.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the count ends at the icon's edge, wholly outside it.
@export_range(-16.0, 16.0, 1.0) var uses_right: float = 4.0

## Where the uses count's baseline sits, below the icon's bottom edge.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] on the icon's bottom edge.
@export_range(-16.0, 16.0, 1.0) var uses_drop: float = 3.0

## The slot shown; null for none.
var view: ItemSlotViewModel = null


func _draw() -> void:
	if view == null or view.is_empty():
		return
	var is_spent: bool = view.has_uses() and view.uses_left == 0
	var tint: Color = Color(1.0, 1.0, 1.0, spent_alpha if is_spent else 1.0)
	if view.icon != null:
		var inner: Rect2 = Rect2(Vector2.ZERO, size).grow(-_ICON_INSET)
		draw_texture_rect(view.icon, inner, false, tint)
	else:
		_draw_glyph(tint)
	if view.slot == ItemSlotViewModel.Slot.POUCH and view.has_uses():
		_draw_uses()


## Shows [param slot_view]: its icon, its outline when empty and outlined, or nothing.
func show_slot(slot_view: ItemSlotViewModel) -> void:
	view = slot_view
	var is_filled: bool = slot_view != null and not slot_view.is_empty()
	visible = is_filled or (slot_view != null and slot_view.is_outlined)
	theme_type_variation = FILLED_TYPE if is_filled else EMPTY_TYPE
	queue_redraw()


## Whether it shows an item (not an outline or nothing).
func is_filled() -> bool:
	return visible and view != null and not view.is_empty()


## Whether it shows an empty slot's outline.
func is_outline() -> bool:
	return visible and view != null and view.is_empty()


## The uses count drawn, as text, for tests; empty when none is drawn.
func get_uses_text() -> String:
	if not is_filled() or view.slot != ItemSlotViewModel.Slot.POUCH or not view.has_uses():
		return ""
	return str(view.uses_left)


## Whether the fallback glyph draws in place of an icon, for tests.
func is_fallback_shown() -> bool:
	return is_filled() and view.icon == null


func _draw_glyph(tint: Color) -> void:
	var code: int = ModifierGlyphTable.codepoint_of(fallback_glyph)
	if code <= 0:
		return
	var glyph: String = String.chr(code)
	var font: Font = get_theme_font(&"font", GLYPH_TYPE)
	var font_size: int = get_theme_font_size(&"font_size", GLYPH_TYPE)
	var width: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var top: float = (size.y - font.get_height(font_size)) / 2.0
	var baseline: Vector2 = Vector2((size.x - width) / 2.0, top + font.get_ascent(font_size))
	draw_string(
			font, baseline, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
			get_theme_color(&"font_color", GLYPH_TYPE) * tint,
	)


func _draw_uses() -> void:
	var text: String = str(view.uses_left)
	var font: Font = get_theme_font(&"font", USES_TYPE)
	var font_size: int = get_theme_font_size(&"font_size", USES_TYPE)
	var outline: int = get_theme_constant(&"outline_size", USES_TYPE)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var baseline: Vector2 = Vector2(uses_right - width, size.y + uses_drop)
	if outline > 0:
		draw_string_outline(
				font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, outline,
				get_theme_color(&"font_outline_color", USES_TYPE),
		)
	draw_string(
			font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
			get_theme_color(&"font_color", USES_TYPE),
	)
