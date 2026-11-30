# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     enemy_intent.gd
# Author:
# Created:  November 3, 2026
# Modified: November 29, 2026
# ==============================================================================

class_name EnemyIntent
extends RefCounted
## One enemy's next turn as the intents show it: its icon, its target rule, why it chose this, and
## what P07 draws its line and area from (game-vision.md, Enemy intentions; enemies and AI plan,
## questions 3, 4 and 9).
##
## Built by [Intents] from the [EnemyPlan] the AI chose on the board as the AI expects it, so
## [member order] is its place in the phase if every forecast hit lands. Kills are read from the
## plan's forecast ([member defeats]), not only [member decided_by]: a Cleave splash kill usually
## wins on [constant EnemyPlan.Step.KILL_CHANCE], because the Brute could strike that unit
## directly too. Plain data.
##
## @tutorial(Enemies and AI plan): docs/plans/2026-10-30-enemies-and-ai.md

## The intent icon. Append only: P07 keys its icons by it.
enum Kind {
	## Attacks [member target_id] from [member tile].
	ATTACK = 0,
	## Heals [member target_id] from [member tile] with its staff.
	HEAL = 1,
	## Holds near its pack or its tile: a Support regroup, or a Wait.
	GUARD = 2,
	## Walks toward [member target_id], the nearest foe by path cost.
	ADVANCE = 3,
	## Uses the map object [member target_id] from [member tile]: loots a chest or searchable,
	## pulls a lever, douses a Brazier, sets off a powder keg or takes a Passage; [member area]
	## shows what changes, and a Sapper's [member follow_up] what it does after.
	USE_OBJECT = 4,
	## Its signature move ([member EnemyClassDefinition.signature_move]) fires at the coming enemy
	## Phase Start, before it acts: [member signature_name] names it, and [member area] holds the
	## tiles it covers. Target, tile and path still show the action its [member plan] takes after.
	SIGNATURE = 5,
}

# The rule text once the darkness has switched an enemy to the nearest foe (enemies and AI plan,
# question 23): the-darkness.md's "moves toward and attacks the nearest reachable target", read at
# a glance like the classes' first clauses.
const _DARKNESS_RULE_TEXT: String = "Nearest foe"

## The enemy.
var unit_id: String = ""

## Its place in the phase as the AI expects it, from 0.
var order: int = 0

## The icon.
var kind: Kind = Kind.GUARD

## The behavior it plays, after the darkness switch.
var behavior: EnemyClassDefinition.Behavior = EnemyClassDefinition.Behavior.AGGRESSIVE

## The target rule it plays ([constant ContentIds.TARGET_RULES]); empty for an enemy with no class.
var target_rule_id: String = ""

## The rule as players read it beside the icon ([member EnemyClassDefinition.target_rule_text]);
## "Nearest foe" once the darkness has switched it. Empty for an enemy with no class.
var target_rule_text: String = ""

## Whether its forecast defeats a player unit: its target, or another by splash.
var is_kill: bool = false

## The rating step that chose this plan over its best rival ([member EnemyPlan.decided_by]).
var decided_by: EnemyPlan.Step = EnemyPlan.Step.ONLY_OPTION

## The unit it attacks, heals or advances on; a map object's id for [constant Kind.USE_OBJECT]
## and for a powder keg it blows (an attack); empty for [constant Kind.GUARD].
var target_id: String = ""

## The tile it acts from: the end of [member path], or its own tile.
var tile: Vector2i = CombatFact.NO_TILE

## The tiles it walks, starting on its own tile; empty when it stays.
var path: Array[Vector2i] = []

## The weapon an attack names: empty for the one in hand, the stowed one for a Sidearm swap.
var weapon_id: String = ""

## The tiles its splash or curse would hit (Cleave around [member tile], Trample and Curse
## around its target, each powder keg's blast that goes off), in row-major order; for an object
## use, the doors a lever moves, the tiles a Brazier lights or a keg's blast (chains included),
## and its [member follow_up]'s area too. Empty when none applies.
var area: Array[Vector2i] = []

## Every player unit its forecast defeats, in state order; for an object use, the units its use
## defeats, then its [member follow_up]'s.
var defeats: PackedStringArray = []

## Every other unit of its own side its forecast defeats (friendly fire), in state order; never the
## enemy itself, whose fall to a counter its plan's forecast shows. An object use's as
## [member defeats].
var allies_defeated: PackedStringArray = []

## What a Sapper does after its free object use, from where the use leaves it (the far end of a
## Passage): an attack, or an object used as its action, as an intent of its own with the same
## [member order]. Null when it does nothing after, and for every other intent.
var follow_up: EnemyIntent = null

## The plan it came from, with its forecast; read-only.
var plan: EnemyPlan = null

## The signature move it fires first, as players read it ("Command"); empty unless [member kind]
## is [constant Kind.SIGNATURE].
var signature_name: String = ""

## What its next landed hit gives its allies this turn, as players read it: the Warcaller's song,
## "War Song" or "Blade Ward" ([method buff_of]). Shown whatever [member kind] is, since a hit
## may still come as a counter. Empty for an enemy with no such effect.
var buff_name: String = ""


## Why it chose this, as the player reads it: [constant EnemyPlan.Step.KILL] whenever its
## forecast defeats a player unit, else [member decided_by].
func reason() -> EnemyPlan.Step:
	return EnemyPlan.Step.KILL if is_kill else decided_by


## The intent as one line for logs and tests, such as
## [code]1 e1 attack p2 from (3, 2), kill, defeats p2[/code].
func describe() -> String:
	var icon: String = (Kind.find_key(kind) as String).to_lower()
	var parts: PackedStringArray = ["%d %s %s" % [order, unit_id, icon]]
	if kind == Kind.SIGNATURE:
		parts[0] += " %s" % [signature_name]
	if not target_id.is_empty():
		parts[0] += " %s" % [target_id]
	parts[0] += " from %s" % [tile]
	parts.append((EnemyPlan.Step.find_key(reason()) as String).to_lower())
	if not defeats.is_empty():
		parts.append("defeats %s" % [" ".join(defeats)])
	if not allies_defeated.is_empty():
		parts.append("fells allies %s" % [" ".join(allies_defeated)])
	if not area.is_empty():
		parts.append("area %d tiles" % [area.size()])
	if not buff_name.is_empty():
		parts.append("buff %s" % [buff_name])
	if follow_up != null:
		var then: String = (Kind.find_key(follow_up.kind) as String).to_lower()
		parts.append("then %s %s from %s" % [then, follow_up.target_id, follow_up.tile])
	return ", ".join(parts)


## Shows its signature move [param move_name] firing before it acts, over [param tiles]: the icon
## becomes [constant Kind.SIGNATURE], and [param tiles] join the action's own [member area].
func show_signature(move_name: String, tiles: Array[Vector2i]) -> void:
	kind = Kind.SIGNATURE
	signature_name = move_name
	var covered: Dictionary[Vector2i, bool] = {}
	for tile: Vector2i in area:
		covered[tile] = true
	for tile: Vector2i in tiles:
		covered[tile] = true
	area.assign(covered.keys())
	area.sort_custom(EnemyPlan.tile_precedes)


## The intent of [param chosen], the [param place]-th enemy to act on [param engine]'s board,
## read before the plan is carried out; its follow-up after a free object use as
## [member follow_up]. [param definition]: the enemy's class; null for none.
static func from_plan(
		engine: EffectEngine,
		chosen: EnemyPlan,
		place: int,
		definition: EnemyClassDefinition
) -> EnemyIntent:
	var state: CombatState = engine.state
	var intent: EnemyIntent = EnemyIntent.new()
	intent.plan = chosen
	intent.unit_id = chosen.actor_id
	intent.order = place
	intent.kind = _kind_of(state, chosen)
	intent.behavior = chosen.behavior
	intent.target_rule_id = chosen.target_rule_id
	if definition != null and definition.target_rule_id == chosen.target_rule_id:
		intent.target_rule_text = definition.target_rule_text
	elif definition != null:
		# Only the darkness plays a rule other than the class's ([method EnemyAI.decide]).
		intent.target_rule_text = _DARKNESS_RULE_TEXT
	intent.is_kill = chosen.is_kill
	intent.decided_by = chosen.decided_by
	intent.buff_name = buff_of(engine, chosen.actor_id)
	if intent.kind != Kind.GUARD:
		intent.target_id = chosen.target_id
	intent.tile = chosen.tile
	intent.path = chosen.path.duplicate()
	intent.weapon_id = chosen.weapon_id
	if intent.kind == Kind.USE_OBJECT:
		intent.area = _object_area(state, state.map.object(chosen.target_id))
		_add_losses(intent, state, chosen.object_defeats, chosen.actor_id)
		for unit_id: String in chosen.object_defeats:
			var keg: MapState.ObjectState = state.map.object(unit_id)
			if keg != null and keg.kind == MapLayout.ObjectKind.POWDER_KEG:
				intent.area.append_array(_blast_of(state, keg))
		if chosen.follow_up != null:
			intent.follow_up = from_plan(engine, chosen.follow_up, place, definition)
			_add_losses(intent, state, intent.follow_up.defeats, chosen.actor_id)
			_add_losses(intent, state, intent.follow_up.allies_defeated, chosen.actor_id)
			intent.area.append_array(intent.follow_up.area)
		intent.area = _row_major(intent.area)
		return intent
	if chosen.forecast == null:
		return intent
	for outcome: CombatForecast.UnitOutcome in chosen.forecast.units:
		if not outcome.is_defeated:
			continue
		if state.side_of(outcome.unit_id) == CombatFact.CombatSide.PLAYER:
			intent.defeats.append(outcome.unit_id)
		elif outcome.unit_id != chosen.actor_id:
			if state.side_of(outcome.unit_id) == state.side_of(chosen.actor_id):
				intent.allies_defeated.append(outcome.unit_id)
	intent.area = _splash_area(engine, chosen)
	return intent


## The label of [param unit_id]'s own Hit dealt effect that takes turns ([WhileTurnCondition])
## and whose turn it is on [param engine]'s board: what its next landed hit this turn gives its
## allies ("War Song"). Empty when it has none, or none passes. Changes nothing.
static func buff_of(engine: EffectEngine, unit_id: String) -> String:
	var ctx: EffectContext = EffectContext.new()
	ctx.engine = engine
	ctx.subject_id = unit_id
	ctx.is_query = true
	for instance: EffectInstance in engine.get_instances():
		var definition: EffectDefinition = instance.definition
		var is_own_hit: bool = (
				definition != null
				and instance.owner != null
				and instance.owner.subject_id() == unit_id
				and definition.trigger == EffectTerms.Trigger.HIT_DEALT
		)
		if not is_own_hit or engine.is_dormant(instance):
			continue
		var turns: Array[WhileTurnCondition] = []
		for condition: EffectCondition in definition.conditions:
			if condition is WhileTurnCondition:
				turns.append(condition as WhileTurnCondition)
		if turns.is_empty():
			continue
		ctx.instance = instance
		var passes: bool = true
		for turn: WhileTurnCondition in turns:
			passes = passes and turn.test(ctx)
		if passes:
			return instance.label
	return ""


static func _kind_of(state: CombatState, chosen: EnemyPlan) -> Kind:
	match chosen.kind:
		EnemyPlan.Kind.ATTACK:
			return Kind.ATTACK
		EnemyPlan.Kind.STAFF:
			var held: CombatState.WeaponStats = state.equipped_weapon(chosen.actor_id)
			if held != null and held.staff == CombatState.WeaponStats.Staff.HEAL:
				return Kind.HEAL
		EnemyPlan.Kind.ADVANCE:
			return Kind.ADVANCE
		EnemyPlan.Kind.LOOT, EnemyPlan.Kind.USE_OBJECT:
			return Kind.USE_OBJECT
	# A Support regroup and a Wait show the guard icon (question 23): the vision's icon list
	# (attack, guard, buff, advance) has no regroup or wait icon.
	return Kind.GUARD


# What an object use changes: the doors in a lever's group, or the tiles on the map a lit
# Brazier holds at Dusk (DarknessState); empty for a container, a Passage and a keg, whose
# blasts from_plan reads from the kegs its use breaks. Row-major order.
static func _object_area(state: CombatState, used: MapState.ObjectState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if used == null:
		return tiles
	match used.kind:
		MapLayout.ObjectKind.LEVER:
			for door: MapState.ObjectState in state.map.objects_of(MapLayout.ObjectKind.DOOR):
				if door.group_id == used.group_id:
					tiles.append(door.tile)
		MapLayout.ObjectKind.BRAZIER:
			var light: Vector2i = Vector2i(0, DarknessState.BRAZIER_RADIUS)
			for tile: Vector2i in DangerZone.tiles_within(used.tile, light):
				if state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE:
					tiles.append(tile)
	tiles.sort_custom(EnemyPlan.tile_precedes)
	return tiles


# Adds each of unit_ids to intent's defeats (a player unit) or allies_defeated (another of
# actor_id's side), once each and in the order given; objects are neither.
static func _add_losses(
		intent: EnemyIntent, state: CombatState, unit_ids: PackedStringArray, actor_id: String
) -> void:
	for unit_id: String in unit_ids:
		var side: CombatFact.CombatSide = state.side_of(unit_id)
		if side == CombatFact.CombatSide.PLAYER and not intent.defeats.has(unit_id):
			intent.defeats.append(unit_id)
		elif unit_id != actor_id and side == state.side_of(actor_id):
			if not intent.allies_defeated.has(unit_id):
				intent.allies_defeated.append(unit_id)


# The tiles on state's map a blast of keg covers (MapObjects.KEG_BLAST).
static func _blast_of(state: CombatState, keg: MapState.ObjectState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for tile: Vector2i in MapObjects.KEG_BLAST.tiles(keg.tile):
		if state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE:
			tiles.append(tile)
	return tiles


# tiles once each, in row-major order.
static func _row_major(tiles: Array[Vector2i]) -> Array[Vector2i]:
	var covered: Dictionary[Vector2i, bool] = {}
	for tile: Vector2i in tiles:
		covered[tile] = true
	var sorted: Array[Vector2i] = []
	sorted.assign(covered.keys())
	sorted.sort_custom(EnemyPlan.tile_precedes)
	return sorted


# The tiles of every splash area the plan's forecast fired: each of the enemy's activated effects
# that deals splash to an Area or takes Block or Stance across one (_area_hit_by), centered where
# the enemy acts from (the owner, or the fact's actor on its Hit dealt) or on its target (the
# fact's target, the command's target), less the target's tile where the Area spares the fact's
# target (Cleave) and the enemy's where it spares its owner (Trample, Curse); and the blast of each
# powder keg the forecast breaks.
static func _splash_area(engine: EffectEngine, chosen: EnemyPlan) -> Array[Vector2i]:
	var state: CombatState = engine.state
	var covered: Dictionary[Vector2i, bool] = {}
	for outcome: CombatForecast.UnitOutcome in chosen.forecast.units:
		var keg: MapState.ObjectState = state.map.object(outcome.unit_id)
		if outcome.is_defeated and keg != null and keg.kind == MapLayout.ObjectKind.POWDER_KEG:
			for tile: Vector2i in MapObjects.KEG_BLAST.tiles(keg.tile):
				if state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE:
					covered[tile] = true
	var fired: Dictionary[String, bool] = {}
	for fact: CombatFact in chosen.forecast.facts:
		if fact.kind != CombatFact.Kind.EFFECT_ACTIVATED or fact.actor_id != chosen.actor_id:
			continue
		if fired.has(fact.source_effect_id):
			continue
		fired[fact.source_effect_id] = true
		var instance: EffectInstance = engine.get_instance(fact.source_effect_id)
		if instance == null:
			continue
		for operation: EffectOperation in instance.definition.operations:
			var area: Area = _area_hit_by(operation)
			if area == null or area.shape == null:
				continue
			var struck: Vector2i = state.tile_of(chosen.target_id)
			var center: Vector2i = chosen.tile
			if area.center != Area.Center.OWNER and area.center != Area.Center.FACT_ACTOR:
				center = struck
			for tile: Vector2i in area.shape.tiles(center):
				if area.is_fact_target_excluded and tile == struck:
					continue
				if area.is_owner_excluded and tile == chosen.tile:
					continue
				if state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE:
					covered[tile] = true
	var tiles: Array[Vector2i] = []
	tiles.assign(covered.keys())
	tiles.sort_custom(EnemyPlan.tile_precedes)
	return tiles


# The Area operation hurts: splash dealt to one (Cleave, Trample), or a loss of Block or Stance
# across one (the Hexer's Curse); null for anything else.
static func _area_hit_by(operation: EffectOperation) -> Area:
	var splash: DealSplash = operation as DealSplash
	if splash != null:
		return splash.target as Area
	var gain: GainResource = operation as GainResource
	if gain == null or gain.pool == GainResource.Pool.HP:
		return null
	var amount: Constant = gain.amount as Constant
	if amount == null or amount.value >= 0.0:
		return null
	return gain.target as Area
