# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     glyph_table_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 3, 2026
# ==============================================================================

extends RefCounted
## The redesign's glyph tables ([GlyphTable]), for the content suite: the menu action, event log
## kind and trait trigger tables each load and list every key their source has (each
## [enum TurnInputModel.ActionKind] and Cancel, each [constant EventLogWriter.GROUPS] group,
## each [enum EffectTerms.Trigger], so every trigger a unit or enemy trait uses), every entry and
## generic glyph is hex and drawn by the MDI font, and a key a table doesn't list shows the
## generic glyph.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const MDI_FONT: String = "res://assets/fonts/material_design_icons/material_design_icons.ttf"

# The menu's way out, listed beside the actions though it is no ActionKind.
const CANCEL_KEY: String = "cancel"

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	var actions: GlyphTable = _load("menu actions", GlyphTable.ACTION_MENU_PATH)
	var kinds: GlyphTable = _load("log kinds", GlyphTable.LOG_KINDS_PATH)
	var triggers: GlyphTable = _load("trait triggers", GlyphTable.TRAIT_TRIGGERS_PATH)
	_test_action_keys(actions)
	_test_log_keys(kinds)
	_test_trigger_keys(triggers)
	_test_traits_covered(triggers)
	var font: FontFile = load(MDI_FONT) as FontFile
	_check.call("glyph tables: the MDI font loads", font != null, MDI_FONT)
	_test_in_font("menu actions", actions, font)
	_test_in_font("log kinds", kinds, font)
	_test_in_font("trait triggers", triggers, font)
	_test_generic(actions)


# The table at [param path], checked to load as a GlyphTable; an empty one when it doesn't.
func _load(name: String, path: String) -> GlyphTable:
	var table: GlyphTable = load(path) as GlyphTable
	_check.call("glyph tables: the %s table loads" % [name], table != null, path)
	if table == null:
		return GlyphTable.new()
	return table


# Every action the battle's action menu can list has its own glyph, and so has Cancel.
func _test_action_keys(table: GlyphTable) -> void:
	var missing: PackedStringArray = []
	var keys: PackedStringArray = [CANCEL_KEY]
	for name: String in TurnInputModel.ActionKind.keys():
		keys.append(name.to_lower())
	for key: String in keys:
		if not table.has_glyph(key):
			missing.append(key)
	_check.call("glyph tables: every menu action and Cancel has a glyph", (
			missing.is_empty()
	), ", ".join(missing))


# Every filter group of the event log has its own glyph.
func _test_log_keys(table: GlyphTable) -> void:
	var missing: PackedStringArray = []
	for group: EventLogWriter.Group in EventLogWriter.GROUPS:
		var key: String = str(EventLogWriter.Group.find_key(group)).to_lower()
		if not table.has_glyph(key):
			missing.append(key)
	_check.call("glyph tables: every event log kind has a glyph", (
			missing.is_empty() and not EventLogWriter.GROUPS.is_empty()
	), ", ".join(missing))


# Every trigger of the effect model has its own glyph, and the table lists nothing else.
func _test_trigger_keys(table: GlyphTable) -> void:
	var missing: PackedStringArray = []
	var names: PackedStringArray = []
	for name: String in EffectTerms.Trigger.keys():
		names.append(name.to_lower())
		if not table.has_glyph(name.to_lower()):
			missing.append(name.to_lower())
	var extra: PackedStringArray = []
	for key: String in table.glyphs:
		if not names.has(key):
			extra.append(key)
	_check.call("glyph tables: every trigger has a glyph, and only triggers are listed", (
			missing.is_empty() and extra.is_empty()
	), "missing %s; extra %s" % [", ".join(missing), ", ".join(extra)])


# Every trigger a unit type's, commander's or enemy class's trait uses, upgraded or not, has its
# own glyph: the triggers the data uses (Before Combat, After Combat, Always and the rest).
func _test_traits_covered(table: GlyphTable) -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var used: Dictionary[String, bool] = {}
	for kind: EffectCatalog.Kind in [
		EffectCatalog.Kind.UNIT_TYPE, EffectCatalog.Kind.COMMANDER, EffectCatalog.Kind.ENEMY_CLASS,
	]:
		for resource: Resource in catalog.all_of(kind):
			var unit_type: UnitTypeDefinition = resource as UnitTypeDefinition
			if unit_type == null:
				continue
			var effects: Array[EffectDefinition] = []
			effects.append_array(unit_type.effects)
			effects.append_array(unit_type.upgraded_effects)
			for effect: EffectDefinition in effects:
				if effect != null:
					used[str(EffectTerms.Trigger.find_key(effect.trigger)).to_lower()] = true
	var missing: PackedStringArray = []
	for key: String in used:
		if not table.has_glyph(key):
			missing.append(key)
	_check.call("glyph tables: every trigger the traits use has a glyph", (
			used.has("before_combat") and used.has("after_combat") and used.has("always")
			and missing.is_empty()
	), "used %s; missing %s" % [", ".join(used.keys()), ", ".join(missing)])


# Every glyph the table names, and its generic one, is hex and drawn by the font.
func _test_in_font(name: String, table: GlyphTable, font: FontFile) -> void:
	var missing: PackedStringArray = []
	var codes: PackedStringArray = [table.generic_glyph]
	for key: String in table.glyphs:
		codes.append(table.glyphs[key])
	for code: String in codes:
		var codepoint: int = GlyphTable.codepoint_of(code)
		if font == null or codepoint <= 0 or not font.has_char(codepoint):
			missing.append(code)
	_check.call("glyph tables: every %s glyph is in the MDI font" % [name], (
			font != null and not table.glyphs.is_empty() and missing.is_empty()
	), ", ".join(missing))


# A key the table doesn't list draws the generic glyph; a listed one draws its own.
func _test_generic(table: GlyphTable) -> void:
	var generic: int = GlyphTable.codepoint_of(table.generic_glyph)
	var attack: int = table.glyph_for("attack")
	_check.call("glyph tables: an unlisted key gets the generic glyph", (
			generic > 0 and table.glyph_for("no_such_action") == generic
			and not table.has_glyph("no_such_action")
			and attack > 0 and attack != generic
			and table.glyph_text("attack") == String.chr(attack)
	), "generic %X, attack %X" % [generic, attack])
