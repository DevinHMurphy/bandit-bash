# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     modifier_view_model.gd
# Author:
# Created:  December 1, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name ModifierViewModel
extends RefCounted
## One active modifier on a unit, by its source, as plain data for a [ModifierIcon], its tooltip
## and the unit detail's list (RF-063): the source's name, effect text, change now and glyph
## ([ModifierGlyphTable]). Holds no rule: every number is [method StatSheet.explain]'s.[br]
## [b]What counts[/b] ([method read_unit]): every timed modifier the unit holds (War Song's +3, a
## rune's boost, Haunted's ban), and every conditional or board-reading effect whose modifier
## changes the unit now, read with no attack in flight (Charge after a move, Pack beside an ally,
## Bedrock while it has Stance). Always-on traits, heirlooms and gear never show: they are the same
## on every such unit and the unit detail lists them. One-shot gains (Blade Ward's Block) and
## bonuses that need a target (Flank) aren't modifiers held between attacks, so they don't show.
##
## @tutorial(RF-063): docs/design/rebalance-and-features.md

## Its source: the effect instance's id. Never shown.
var source_id: String = ""
## The source effect's content id ("war_song"); the glyph table's first key.
var effect_id: String = ""
## The content id of what carries the effect ("haste"); empty for an effect that stands alone.
var carrier_id: String = ""
## The source's display name ([member EffectInstance.label]), such as "War Song".
var name: String = ""
## The source's effect text ([method EffectDefinition.describe]).
var text: String = ""
## [member text] with its keywords marked, for an [EffectText].
var marked_text: String = ""
## What it changes on the unit now, plain, one entry per distinct change, such as "+3 Attack";
## empty when unknown.
var changes: PackedStringArray = []
## Its MDI codepoint ([method ModifierGlyphTable.glyph_for]); 0 draws no glyph.
var glyph: int = 0
## How many timed modifiers the unit holds from it; 0 for a conditional one.
var count: int = 0

# The carrier of each definition seen (EffectInstance.catalog_reference scans the whole catalog),
# kept for the game: catalog definitions never change, and a battle's made ones are few and small.
static var _carriers: Dictionary[EffectDefinition, String] = {}


## The glyph as text, drawn in the icon font ([ModifierIcon]); empty for none.
func glyph_text() -> String:
	return "" if glyph <= 0 else String.chr(glyph)


## Whether it is a timed modifier the unit holds (it came with a MODIFIER_GAINED fact).
func is_timed() -> bool:
	return count > 0


## [member changes] as one line, such as "+3 Attack, +1 Hit"; empty for none.
func change_text() -> String:
	return ", ".join(changes)


## Adds [param change] to [member changes] unless it is empty or already there.
func add_change(change: String) -> void:
	if not change.is_empty() and not changes.has(change):
		changes.append(change)


# What counts (timed, and conditional ones on now; not always-on, one-shot or
# per-target effects) is the recommendation awaiting the user's word on RF-063's "every active
# modifier".
## [param unit_id]'s active modifiers on [param session], one per source: its timed ones in the
## order gained, then its conditional ones in the engine's order (see the class doc). Reads the
## session as it is now, so presentation calls it only when the board shows that state.
static func read_unit(
		session: CombatSession, unit_id: String, table: ModifierGlyphTable
) -> Array[ModifierViewModel]:
	var views: Array[ModifierViewModel] = []
	if session == null or not session.state.has_unit(unit_id):
		return views
	var by_source: Dictionary[String, ModifierViewModel] = {}
	for timed: TimedModifier in session.engine.get_timed_modifiers(unit_id):
		var view: ModifierViewModel = _view_for(
				session, timed.source_effect_id, table, by_source, views
		)
		if view != null:
			view.count += 1
			_add_change(view, timed.modifier)
	var sheet: StatSheet = session.stats(unit_id)
	var answers: Dictionary[Vector2i, ValueBreakdown] = {}
	for instance: EffectInstance in session.engine.get_instances():
		if not _is_conditional(instance) or not session.engine.applies_to(instance, unit_id):
			continue
		for operation: EffectOperation in instance.definition.operations:
			var value_op: ModifyValue = operation as ModifyValue
			if value_op == null or value_op.is_held_by_opponent():
				continue
			var slot: Vector2i = Vector2i(value_op.key, value_op.stat)
			if not answers.has(slot):
				answers[slot] = sheet.explain(value_op.key, null, value_op.stat)
			for line: ValueBreakdown.Line in answers[slot].lines:
				if (
						not line.applied or line.modifier == null
						or line.modifier.source_id != instance.instance_id
						or not changes_value(line.modifier)
				):
					continue
				var view: ModifierViewModel = _view_for(
						session, instance.instance_id, table, by_source, views
				)
				if view != null:
					_add_change(view, line.modifier)
	return views


## The view for source instance [param source_id] on [param session], with no changes and a
## count of 0; null when the session has no such instance.
static func of_source(
		session: CombatSession, source_id: String, table: ModifierGlyphTable
) -> ModifierViewModel:
	if session == null:
		return null
	var instance: EffectInstance = session.engine.get_instance(source_id)
	if instance == null or instance.definition == null:
		return null
	var view: ModifierViewModel = ModifierViewModel.new()
	view.source_id = source_id
	view.effect_id = instance.definition.id
	view.carrier_id = carrier_of(instance.definition)
	view.name = instance.label
	view.text = instance.definition.describe()
	view.marked_text = instance.definition.describe_marked()
	view.glyph = 0 if table == null else table.glyph_for(view.effect_id, view.carrier_id)
	return view


## The plain change a MODIFIER_GAINED [param fact] gives, such as "+3 Attack", from the
## [AddTimedModifier] it names; empty when it names none.
static func gained_change(session: CombatSession, fact: CombatFact) -> String:
	var instance: EffectInstance = session.engine.get_instance(fact.source_effect_id)
	if instance == null or instance.definition == null:
		return ""
	var operations: Array[EffectOperation] = instance.definition.operations
	if fact.key < 0 or fact.key >= operations.size():
		return ""
	var timed: AddTimedModifier = operations[fact.key] as AddTimedModifier
	if timed == null:
		return ""
	return EffectTerms.describe_modifier(timed.key, timed.mode, timed.value)


## Whether [param modifier] changes its value: an add of 0 or a factor of 1 doesn't (Charge
## before a move); every other mode does.
static func changes_value(modifier: Modifier) -> bool:
	match modifier.mode:
		Modifier.Mode.ADD:
			return not is_zero_approx(modifier.value)
		Modifier.Mode.MULTIPLY:
			return not is_equal_approx(modifier.value, 1.0)
	return true


## The content id of what carries [param definition]; empty for an effect that stands alone in
## the catalog, or one the catalog doesn't hold.
static func carrier_of(definition: EffectDefinition) -> String:
	if definition == null:
		return ""
	if not _carriers.has(definition):
		var reference: String = EffectInstance.catalog_reference(definition)
		_carriers[definition] = reference.get_slice("#", 0) if reference.contains("#") else ""
	return _carriers[definition]


# Whether instance is an always-on effect whose modifiers depend on the board: it has conditions,
# or an amount that reads the board. A per amount of the owner's own level isn't one: a level
# holds for the whole battle, so the engine's live check is narrowed here, not reused.
static func _is_conditional(instance: EffectInstance) -> bool:
	var definition: EffectDefinition = instance.definition
	if definition == null or definition.trigger != EffectTerms.Trigger.ALWAYS:
		return false
	if not definition.conditions.is_empty():
		return true
	for operation: EffectOperation in definition.operations:
		var value_op: ModifyValue = operation as ModifyValue
		if value_op != null and value_op.is_live() and not _reads_own_level(value_op):
			return true
	return false


# Whether value_op's per amount is the owner's own level, which no move on the board changes.
static func _reads_own_level(value_op: ModifyValue) -> bool:
	var level: LevelOf = value_op.per as LevelOf
	return level != null and level.subject == null


# The view for source_id, made and appended to views on first sight; null when the session has no
# such instance.
static func _view_for(
		session: CombatSession,
		source_id: String,
		table: ModifierGlyphTable,
		by_source: Dictionary[String, ModifierViewModel],
		views: Array[ModifierViewModel],
) -> ModifierViewModel:
	if by_source.has(source_id):
		return by_source[source_id]
	var view: ModifierViewModel = of_source(session, source_id, table)
	if view == null:
		return null
	by_source[source_id] = view
	views.append(view)
	return view


# Adds modifier's change to view's changes, once per distinct wording.
static func _add_change(view: ModifierViewModel, modifier: Modifier) -> void:
	view.add_change(EffectTerms.describe_modifier(
			modifier.key, modifier.mode, modifier.value, modifier.stat
	))
