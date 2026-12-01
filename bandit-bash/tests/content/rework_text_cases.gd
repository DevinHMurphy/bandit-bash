# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rework_text_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The combat rework's text (keywords.md, profiles-and-defense.md), for the content suite: the
## glossary holds Armor, Smash, Slip and Steadfast and no Parry; every keyword tag in the catalog's
## effect text and in the generator's fixed phrases names a glossary entry; and the sentences the
## rework changed: a hit that ignores armor and Block, the Breaker's Stance loss with no "extra",
## "+N armor", and the profile rules as permissions.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

# The keywords the rework added, by id, with the colour group keywords.md gives each.
const NEW_KEYWORDS: Dictionary[String, KeywordEntry.ColourGroup] = {
	"armor": KeywordEntry.ColourGroup.BLOCK,
	"smash": KeywordEntry.ColourGroup.DANGER,
	"slip": KeywordEntry.ColourGroup.DANGER,
	"steadfast": KeywordEntry.ColourGroup.BLOCK,
}

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_glossary()
	_test_tags_resolve()
	_test_skip_block_sentence()
	_test_stance_loss_sentence()
	_test_armor_and_rules_text()


# The four new keywords, each with its colour group; Parry gone from the glossary and the ids.
func _test_glossary() -> void:
	var glossary: KeywordGlossary = KeywordGlossary.shared()
	if glossary == null:
		_ok("rework glossary: loads", false)
		return
	var wrong: PackedStringArray = []
	for id: String in NEW_KEYWORDS:
		var entry: KeywordEntry = glossary.entry(id)
		if entry == null or entry.colour_group != NEW_KEYWORDS[id]:
			wrong.append(id)
	_ok("rework glossary: Armor, Smash, Slip and Steadfast", wrong.is_empty(), ", ".join(wrong))
	_ok("rework glossary: no Parry", (
			glossary.entry("parry") == null
			and not EffectTerms.KEYWORD_IDS.values().has("parry")
			and not EffectTerms.KEYWORDS.has("Parry")
	))


# Every tag in every catalog carrier's marked text, and in the permission and key phrases the
# generator fills in, has a glossary entry, so every tooltip resolves.
func _test_tags_resolve() -> void:
	var glossary: KeywordGlossary = KeywordGlossary.shared()
	if glossary == null:
		_ok("rework tags: the glossary loads", false)
		return
	var lines: PackedStringArray = []
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for id: String in catalog.ids():
		var carrier: EffectCarrierDefinition = catalog.definition(id) as EffectCarrierDefinition
		if carrier != null:
			lines.append_array(carrier.describe_marked())
	for phrases: Dictionary in [
		EffectTerms.PERMISSION_ALLOWED_TEXT, EffectTerms.PERMISSION_DENIED_TEXT,
		EffectTerms.KEY_TEXT, EffectTerms.KEY_TEXT_ONE,
	]:
		for key: int in phrases:
			lines.append(str(phrases[key]))
	var unresolved: PackedStringArray = []
	var tags: int = 0
	for line: String in lines:
		for problem: String in EffectTerms.markup_problems(line):
			unresolved.append("%s (%s)" % [line, problem])
		for piece: PackedStringArray in EffectTerms.split_marked(line):
			if piece[0].is_empty():
				continue
			tags += 1
			if glossary.entry(piece[0]) == null:
				unresolved.append("%s (%s)" % [line, piece[0]])
	_ok("rework tags: every keyword tag has a glossary entry", (
			tags > 0 and unresolved.is_empty()
	), "; ".join(unresolved))


# SKIP_BLOCK on a dealt hit: "that hit ignores armor and Block", both keywords marked.
func _test_skip_block_sentence() -> void:
	var skip: ModifyThat = ModifyThat.new()
	skip.what = ModifyThat.What.FLAG
	skip.flag = ModifyThat.Flag.SKIP_BLOCK
	var marked: String = skip.describe_for_trigger(EffectTerms.Trigger.HIT_DEALT)
	_same(
			"rework text: SKIP_BLOCK, marked",
			marked,
			"that hit ignores [kw=armor]armor[/kw] and [kw=block]Block[/kw]"
	)
	_same(
			"rework text: SKIP_BLOCK, plain",
			EffectTerms.plain_text(marked),
			"that hit ignores armor and Block"
	)


# The Breaker's loss lands whether or not the hit reaches HP, so its sentence has no "extra".
func _test_stance_loss_sentence() -> void:
	var loss: ModifyThat = ModifyThat.new()
	loss.what = ModifyThat.What.EXTRA_STANCE_LOSS
	loss.value = 2.0
	_same(
			"rework text: a dealt hit's Stance loss",
			EffectTerms.plain_text(loss.describe_for_trigger(EffectTerms.Trigger.HIT_DEALT)),
			"the target loses 2 Stance"
	)


# "+3 armor", and the profile rules and their permissions as profiles-and-defense.md names them.
func _test_armor_and_rules_text() -> void:
	var rows: PackedStringArray = [
		EffectTerms.describe_modifier(CombatValue.Key.ARMOR, Modifier.Mode.ADD, 3.0),
		EffectTerms.describe_modifier(CombatValue.Permission.STEADFAST, Modifier.Mode.GRANT, 0.0),
		EffectTerms.describe_modifier(CombatValue.Permission.SMASH, Modifier.Mode.GRANT, 0.0),
		EffectTerms.describe_modifier(CombatValue.Permission.SLIP, Modifier.Mode.DENY, 0.0),
		EffectTerms.describe_modifier(
				CombatValue.Permission.CAN_BE_SMASHED, Modifier.Mode.DENY, 0.0
		),
		EffectTerms.describe_modifier(
				CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED, Modifier.Mode.GRANT, 0.0
		),
	]
	_same("rework text: armor and the profile rules", " | ".join(rows), " | ".join([
		"+3 armor",
		"Steadfast",
		"Smash",
		"no Slip",
		"Smash doesn't halve its armor or Block",
		"can counter while Exposed",
	]))


func _same(case_name: String, actual: String, expected: String) -> void:
	_ok(case_name, actual == expected, "got %s" % [actual])


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
