# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     modifier_glyph_table.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ModifierGlyphTable
extends Resource
## Which Material Design Icons glyph each modifier's source shows on a [ModifierIcon]: an effect's
## content id, else its carrier's, to a codepoint, and one generic glyph for a source it doesn't
## list ([method glyph_for]). Data only, so the art pass can replace it without code.[br]
## Codepoints are written as pictogrammers.com lists them (hex, "F075A" for mdi-music) and drawn
## in the [code]ModifierGlyph[/code] theme type's font, [code]material_design_icons.ttf[/code]
## (MDI 7.4.47). A codepoint outside that font draws nothing.
##
## @tutorial(RF-063): docs/design/rebalance-and-features.md

## Where the game's table is.
const DEFAULT_PATH: String = "res://ui/battle/unit/modifier_glyphs.tres"

## Each source's glyph, by content id: an effect's own id ("war_song", "charge"), or for an effect
## whose id is shared ("movement", "next_attack") its carrier's ("haste", "clarity"). Values are
## MDI codepoints in hex, such as [code]"F075A"[/code].[br]
## [b]Empty:[/b] every source shows [member generic_glyph].
@export var glyphs: Dictionary[String, String] = {}

## The glyph for a source [member glyphs] doesn't list, in hex as there.[br]
## [b]Empty or not hex:[/b] such a source shows no glyph, only its circle.
@export var generic_glyph: String = ""


## The codepoint for an effect with content id [param effect_id] carried by
## [param carrier_id] (empty for an effect that stands alone): the effect's entry, else the
## carrier's, else [member generic_glyph]'s. 0 when the one found isn't hex.
func glyph_for(effect_id: String, carrier_id: String = "") -> int:
	var code: String = generic_glyph
	if glyphs.has(effect_id):
		code = glyphs[effect_id]
	elif not carrier_id.is_empty() and glyphs.has(carrier_id):
		code = glyphs[carrier_id]
	return codepoint_of(code)


## Whether [param effect_id] or [param carrier_id] has its own entry, not the generic glyph.
func has_glyph(effect_id: String, carrier_id: String = "") -> bool:
	return glyphs.has(effect_id) or (not carrier_id.is_empty() and glyphs.has(carrier_id))


## The table at [constant DEFAULT_PATH]; an empty one, with an error, when it doesn't load.
static func load_default() -> ModifierGlyphTable:
	var table: ModifierGlyphTable = load(DEFAULT_PATH) as ModifierGlyphTable
	if table == null:
		push_error("ModifierGlyphTable: no table at %s" % [DEFAULT_PATH])
		return ModifierGlyphTable.new()
	return table


## [param code], hex digits such as "F075A", as a codepoint; 0 when it isn't hex.
static func codepoint_of(code: String) -> int:
	var digits: String = code.strip_edges()
	if digits.is_empty() or not digits.is_valid_hex_number(false):
		return 0
	return digits.hex_to_int()
