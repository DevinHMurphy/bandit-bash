# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     glyph_table.gd
# Author:
# Created:  December 3, 2026
# Modified: December 3, 2026
# ==============================================================================

class_name GlyphTable
extends Resource
## Which Material Design Icons glyph each key shows beside its text: a menu action, an event log
## kind or a trait's trigger, to a codepoint, and one generic glyph for a key it doesn't list
## ([method glyph_for]). Data only, so the art pass can replace it without code.[br]
## Codepoints are written as pictogrammers.com lists them (hex, "F04E5" for mdi-sword) and drawn in
## [code]material_design_icons.ttf[/code] (MDI 7.4.47). A codepoint outside that font draws
## nothing. Every glyph in the game's three tables is a placeholder until the art pass (RF-008).
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The battle action menu's table, keyed by [enum TurnInputModel.ActionKind] name in lower case
## ("attack", "demolish"), plus "cancel" for the menu's way out.
const ACTION_MENU_PATH: String = "res://ui/battle/menus/action_glyphs.tres"

## The event log's table, keyed by [enum EventLogWriter.Group] name in lower case ("combat").
const LOG_KINDS_PATH: String = "res://ui/battle/hud/event_log/log_kind_glyphs.tres"

## The trait trigger table, keyed by [enum EffectTerms.Trigger] name in lower case
## ("before_combat", "always").
const TRAIT_TRIGGERS_PATH: String = "res://ui/common/trait_trigger_glyphs.tres"

## Each key's glyph. Keys are lower-case names, as the table's path constant says; values are MDI
## codepoints in hex, such as [code]"F04E5"[/code].[br]
## [b]Empty:[/b] every key shows [member generic_glyph].
@export var glyphs: Dictionary[String, String] = {}

## The glyph for a key [member glyphs] doesn't list, in hex as there.[br]
## [b]Empty or not hex:[/b] such a key shows no glyph.
@export var generic_glyph: String = ""


## The codepoint for [param key]: its entry, else [member generic_glyph]'s. 0 when the one found
## isn't hex.
func glyph_for(key: String) -> int:
	var code: String = generic_glyph
	if glyphs.has(key):
		code = glyphs[key]
	return codepoint_of(code)


## [method glyph_for]'s glyph as text to draw; empty when there is none.
func glyph_text(key: String) -> String:
	var code: int = glyph_for(key)
	if code == 0:
		return ""
	return String.chr(code)


## Whether [param key] has its own entry, not the generic glyph.
func has_glyph(key: String) -> bool:
	return glyphs.has(key)


## The table at [param path]; an empty one, with an error, when it doesn't load.
static func load_table(path: String) -> GlyphTable:
	var table: GlyphTable = load(path) as GlyphTable
	if table == null:
		push_error("GlyphTable: no table at %s" % [path])
		return GlyphTable.new()
	return table


## [param code], hex digits such as "F04E5", as a codepoint; 0 when it isn't hex.
static func codepoint_of(code: String) -> int:
	var digits: String = code.strip_edges()
	if digits.is_empty() or not digits.is_valid_hex_number(false):
		return 0
	return digits.hex_to_int()
