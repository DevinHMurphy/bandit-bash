# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_view_model.gd
# Author:
# Created:  November 5, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name IntentViewModel
extends RefCounted
## What the intent display draws for one [Intents]: each acting enemy's icon, what it will do this
## turn ([method action_lines]) and line, in the order the enemy phase is expected to play
## (game-vision.md, Enemy intentions).
##
## Plain data built from the session's board, so tests read it without rendering. For a move
## preview ([method Intents.preview]) the moved player unit stands on
## [member Intents.moved_to], so a line at it points at the hovered tile, not where its token is.
## [IntentDisplay] draws it.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

# The hover text's sentences, one per line, each filled with a display name ([BattleText]); an
# object's name is lowercased after "the". The wording is the user's playtest examples', and the
# user's for the Sapper's lines (set off, take, ", then").
const ATTACK_LINE: String = "Attack %s"
const ATTACK_OBJECT_LINE: String = "Attack the %s"
const BLOW_UP_LINE: String = "Blow up the %s"
const HEAL_LINE: String = "Heal %s"
const HEAL_SELF_LINE: String = "Heal itself"
const STAFF_LINE: String = "Use its staff on %s"
const ADVANCE_LINE: String = "Move into attack range of %s"
const LOOT_LINE: String = "Loot the %s"
const SEARCH_LINE: String = "Search the %s"
const PULL_LINE: String = "Pull the %s"
const DOUSE_LINE: String = "Douse the %s"
const SET_OFF_LINE: String = "Set off the %s"
const TAKE_LINE: String = "Take the %s"
const USE_LINE: String = "Use the %s"
# A Sapper's object use and what it does after, as one line: "Pull the lever, then attack Archer".
const FOLLOW_UP_LINE: String = "%s, then %s"
const REGROUP_LINE: String = "Regroup with its allies"
const WAIT_LINE: String = "Wait"
const SIGNATURE_LINE: String = "Also use %s"
const DEFEAT_LINE: String = "Could defeat %s"
# "Sing" for every EnemyIntent.buff_name: the Warcaller's songs are the only ones; a buff that
# isn't a song needs its own verb.
const SONG_LINE: String = "Sing %s"

## [member Entry.object_kind] for an intent that uses no map object.
const NO_OBJECT: int = -1

## Whether these are a move preview's re-planned intents, not the session's current ones.
var is_preview: bool = false

## Every enemy that would act, in [member EnemyIntent.order].
var entries: Array[Entry] = []


## The entry of [param enemy_id]; null for an enemy that doesn't act.
func entry_of(enemy_id: String) -> Entry:
	for entry: Entry in entries:
		if entry.enemy_id == enemy_id:
			return entry
	return null


## The entries that draw a line (a target other than the enemy itself), in order.
func lines() -> Array[Entry]:
	var found: Array[Entry] = []
	for entry: Entry in entries:
		if entry.has_line():
			found.append(entry)
	return found


## The model of [param intents] on [param session]'s board. [param is_previewed]: they are a move
## preview's. [param changed]: the enemies whose intent differs from the current one
## ([member MovePreview.changed_enemies]); empty for the current intents.
static func build(
		session: CombatSession,
		intents: Intents,
		is_previewed: bool,
		changed: PackedStringArray = PackedStringArray()
) -> IntentViewModel:
	var model: IntentViewModel = IntentViewModel.new()
	model.is_preview = is_previewed
	if intents == null:
		return model
	var state: CombatState = session.state
	for intent: EnemyIntent in intents.enemies:
		if not state.has_unit(intent.unit_id):
			continue
		var entry: Entry = Entry.new()
		entry.enemy_id = intent.unit_id
		entry.enemy_name = BattleText.name_of(session, intent.unit_id)
		entry.kind = intent.kind
		entry.order = intent.order
		entry.rule_text = intent.target_rule_text
		entry.rule_id = intent.target_rule_id
		var definition: EnemyClassDefinition = EffectCatalog.index().enemy_class(
				state.unit_type_of(intent.unit_id)
		)
		if definition != null:
			entry.holds_post = definition.holds_post
			entry.is_darkness_rule = intent.target_rule_id != definition.target_rule_id
		_fill_lines(entry, session, intent)
		entry.action_text = "\n".join(action_lines(session, intent))
		entry.enemy_tile = state.tile_of(intent.unit_id)
		entry.target_id = intent.target_id
		entry.is_changed = changed.has(intent.unit_id)
		entry.buff_name = intent.buff_name
		if intent.target_id == intents.moved_unit_id and not intents.moved_unit_id.is_empty():
			entry.target_tile = intents.moved_to
		elif state.has_unit(intent.target_id):
			entry.target_tile = state.tile_of(intent.target_id)
		elif not intent.target_id.is_empty() and state.map.object(intent.target_id) != null:
			# An object use's lever, Brazier or container, or a keg an attack blows.
			entry.target_tile = state.map.object(intent.target_id).tile
		model.entries.append(entry)
	return model


## What [param intent] does this turn, in short plain lines naming its targets as
## [param session] shows them, never by id: its action ("Attack Archer", "Loot the chest"), with a
## Sapper's [member EnemyIntent.follow_up] after it ("Pull the lever, then attack Archer"), the
## song its next landed hit sings ("Sing War Song"), its signature move, then each player unit its
## forecast could defeat. Read from the plan and the intent, never the enemy's class, so a new class
## or a redesigned move needs no wording of its own.
static func action_lines(session: CombatSession, intent: EnemyIntent) -> PackedStringArray:
	var entry: Entry = Entry.new()
	_fill_lines(entry, session, intent)
	var lines: PackedStringArray = [entry.action_line]
	for line: String in [entry.song_line, entry.signature_line, entry.defeat_line]:
		if not line.is_empty():
			lines.append(line)
	return lines


# Fills entry's action, song, signature and defeat lines and the used object's kind from intent,
# as action_lines() words them.
static func _fill_lines(entry: Entry, session: CombatSession, intent: EnemyIntent) -> void:
	var action: String = _action_line(session, intent)
	if intent.follow_up != null:
		var then: String = _action_line(session, intent.follow_up)
		action = FOLLOW_UP_LINE % [action, then.left(1).to_lower() + then.substr(1)]
	entry.action_line = action
	entry.song_line = "" if intent.buff_name.is_empty() else SONG_LINE % [intent.buff_name]
	entry.signature_line = ""
	if intent.kind == EnemyIntent.Kind.SIGNATURE and not intent.signature_name.is_empty():
		entry.signature_line = SIGNATURE_LINE % [intent.signature_name]
	entry.defeat_line = ""
	if not intent.defeats.is_empty():
		entry.defeat_line = DEFEAT_LINE % [_names(session, intent.defeats)]
	entry.object_kind = NO_OBJECT
	var used: MapState.ObjectState = session.state.map.object(intent.target_id)
	if intent.kind == EnemyIntent.Kind.USE_OBJECT and used != null:
		entry.object_kind = used.kind


# The action's own line, from what the plan does: the intent's kind stands in for a plan-less
# intent, a guard reading as a regroup when it walks. A map object is looked up first: a keg or
# debris is a unit on the board too, but reads as the object it is.
static func _action_line(session: CombatSession, intent: EnemyIntent) -> String:
	var target_id: String = intent.target_id
	var used: MapState.ObjectState = session.state.map.object(target_id)
	var target: String = BattleText.name_of(session, target_id)
	match _plan_kind(intent):
		EnemyPlan.Kind.ATTACK:
			if used == null:
				return ATTACK_LINE % [target]
			var line: String = (
					BLOW_UP_LINE if used.kind == MapLayout.ObjectKind.POWDER_KEG
					else ATTACK_OBJECT_LINE
			)
			return line % [target.to_lower()]
		EnemyPlan.Kind.STAFF:
			if target_id == intent.unit_id:
				return HEAL_SELF_LINE
			return (HEAL_LINE if intent.kind == EnemyIntent.Kind.HEAL else STAFF_LINE) % [target]
		EnemyPlan.Kind.ADVANCE:
			return ADVANCE_LINE % [target]
		EnemyPlan.Kind.LOOT, EnemyPlan.Kind.USE_OBJECT:
			return _object_line(used, target)
		EnemyPlan.Kind.REGROUP:
			return REGROUP_LINE
	return WAIT_LINE


# Its plan's kind; for an intent with no plan, the kind its icon stands for.
static func _plan_kind(intent: EnemyIntent) -> EnemyPlan.Kind:
	if intent.plan != null:
		return intent.plan.kind
	match intent.kind:
		EnemyIntent.Kind.ATTACK:
			return EnemyPlan.Kind.ATTACK
		EnemyIntent.Kind.HEAL:
			return EnemyPlan.Kind.STAFF
		EnemyIntent.Kind.ADVANCE:
			return EnemyPlan.Kind.ADVANCE
		EnemyIntent.Kind.USE_OBJECT:
			return EnemyPlan.Kind.USE_OBJECT
	return EnemyPlan.Kind.REGROUP if intent.path.size() > 1 else EnemyPlan.Kind.WAIT


# An object use by what the object is: a chest looted, another container searched, a lever pulled,
# a Brazier doused, a powder keg set off (a Sapper beside it), a Passage taken. target is its
# display name.
static func _object_line(used: MapState.ObjectState, target: String) -> String:
	if used == null:
		return USE_LINE % [target.to_lower()]
	match used.kind:
		MapLayout.ObjectKind.CHEST:
			return LOOT_LINE % [target.to_lower()]
		MapLayout.ObjectKind.HOUSE, MapLayout.ObjectKind.FOOD_SHELF, \
				MapLayout.ObjectKind.BOOK_SHELF, MapLayout.ObjectKind.WEAPON_RACK:
			return SEARCH_LINE % [target.to_lower()]
		MapLayout.ObjectKind.LEVER:
			return PULL_LINE % [target.to_lower()]
		MapLayout.ObjectKind.BRAZIER:
			return DOUSE_LINE % [target.to_lower()]
		MapLayout.ObjectKind.POWDER_KEG:
			return SET_OFF_LINE % [target.to_lower()]
		MapLayout.ObjectKind.PASSAGE:
			return TAKE_LINE % [target.to_lower()]
	return USE_LINE % [target.to_lower()]


# Display names in reading order: "Archer", "Archer and Mage", "Archer, Mage and Fighter".
static func _names(session: CombatSession, ids: PackedStringArray) -> String:
	var names: PackedStringArray = []
	for id: String in ids:
		names.append(BattleText.name_of(session, id))
	if names.size() < 2:
		return "".join(names)
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


## One enemy's intent as the board draws it.
class Entry:
	extends RefCounted

	## The enemy.
	var enemy_id: String = ""
	## Its display name, the description's heading ([BattleText]).
	var enemy_name: String = ""
	## Its icon.
	var kind: EnemyIntent.Kind = EnemyIntent.Kind.GUARD
	## Its place in the expected phase, from 0; the line shows it from 1.
	var order: int = 0
	## Its target rule as the player reads it; empty for an enemy with no class.
	var rule_text: String = ""
	## The rule it plays ([member EnemyIntent.target_rule_id]), which picks the rule's glyph.
	var rule_id: String = ""
	## Whether its class holds its post (the Powder Baron): its rule reads as guarding the throne.
	var holds_post: bool = false
	## Whether the darkness has switched it off its class's rule, to the nearest foe.
	var is_darkness_rule: bool = false
	## What it will do this turn, one line each ([method IntentViewModel.action_lines]); never
	## empty for a built entry.
	var action_text: String = ""
	## The first of those lines, its action ("Attack Archer").
	var action_line: String = ""
	## The song its next landed hit sings ("Sing War Song"); empty for none.
	var song_line: String = ""
	## The signature move it fires first ("Also use Command"); empty for none.
	var signature_line: String = ""
	## The player units its forecast defeats ("Could defeat Archer"); empty for none.
	var defeat_line: String = ""
	## The [enum MapLayout.ObjectKind] of the map object a Use object intent uses, which leads its
	## action line; [constant IntentViewModel.NO_OBJECT] for any other intent.
	var object_kind: int = NO_OBJECT
	## The tile it stands on now.
	var enemy_tile: Vector2i = CombatFact.NO_TILE
	## The unit it attacks, heals or advances on, or the map object it uses or blows; empty for a
	## guard.
	var target_id: String = ""
	## Where that unit or object stands on the board read; [constant CombatFact.NO_TILE] for none.
	var target_tile: Vector2i = CombatFact.NO_TILE
	## In a preview, whether this intent differs from the current one.
	var is_changed: bool = false
	## The song its next landed hit sings ([member EnemyIntent.buff_name]), which its icon marks;
	## empty for none.
	var buff_name: String = ""

	## Whether it draws a line: it has a target on the board other than itself.
	func has_line() -> bool:
		return target_tile != CombatFact.NO_TILE and target_tile != enemy_tile
