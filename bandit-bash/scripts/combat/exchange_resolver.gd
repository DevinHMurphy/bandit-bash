# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     exchange_resolver.gd
# Author:
# Created:  October 27, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name ExchangeResolver
extends RefCounted
## One combat exchange, from Before Combat to After Combat.
##
## An [ExchangeTracker] holds the exchange's armor, Steadfast and Slip state as
## [member EffectEngine.exchange]. Before Combat fires for both units and the queue drains (Block
## granted there becomes armor); each unit's armor is then read against the other's damage type.
## The attacker takes the first turn, the defender the second if it can counter, then the faster
## unit its [BonusTurns]; a defender turn is skipped, with a fact, while it is Off-balance
## ([method is_off_balance]). Each turn makes AtkX attacks: 2RN Hit, a crit roll against an Exposed
## defender, then [DamagePipeline]. It stops at the first defeat. After Combat fires, "this
## exchange" modifiers expire, the queue drains and the tracker goes. A map object as defender is
## hit with no roll, never crit and never counters. Pure and static: the same code runs for real
## resolution, a forecast and an AI branch; the caller starts the step.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## The crit chance against an Exposed defender before bonuses: [code]ExposureConstant[/code]
## (game-vision.md, Stance and Exposure).
const CRIT_BASE: int = 25


## Resolves an exchange of [param attacker_id] on [param defender_id]. An illegal exchange records
## nothing; see [member Result.reason]. A legal one marks the attacker as having acted, and an
## attack staff spends a use first ([method ItemUseResolver.use_effects]).
static func resolve(
		engine: EffectEngine, state: CombatState, attacker_id: String, defender_id: String
) -> Result:
	var result: Result = Result.new()
	result.reason = check(engine, state, attacker_id, defender_id)
	if not result.reason.is_empty():
		return result
	result.is_legal = true
	state.unit(attacker_id).has_acted = true
	var weapon: CombatState.WeaponStats = state.equipped_weapon(attacker_id)
	if weapon.staff == CombatState.WeaponStats.Staff.ATTACK:
		ItemUseResolver.spend(
				engine, ItemUseResolver.use_effects(engine, weapon.id), defender_id
		)

	var tracker: ExchangeTracker = ExchangeTracker.new(attacker_id, defender_id)
	for unit_id: String in [attacker_id, defender_id]:
		var other: String = defender_id if unit_id == attacker_id else attacker_id
		var own: EffectContext = context(engine, state, unit_id, other, attacker_id, -1)
		own.engine = null
		tracker.contexts[unit_id] = own
	var outer: ExchangeTracker = engine.exchange
	engine.exchange = tracker
	tracker.is_before_combat = true
	var before: EffectContext = context(engine, state, attacker_id, defender_id, attacker_id, -1)
	engine.record(CombatFact.new(CombatFact.Kind.BEFORE_COMBAT, attacker_id, defender_id), before)
	engine.record(CombatFact.new(CombatFact.Kind.BEFORE_COMBAT, defender_id, attacker_id), before)
	engine.drain()
	tracker.is_before_combat = false
	for unit_id: String in [attacker_id, defender_id]:
		var other: String = defender_id if unit_id == attacker_id else attacker_id
		tracker.set_armor(unit_id, armor_of(engine, state, unit_id, other, attacker_id))

	result.can_counter = can_counter(engine, state, defender_id, attacker_id)
	var order: PackedStringArray = turn_order(engine, state, attacker_id, defender_id)
	result.turns = order.size()
	var index: int = 0
	for turn: int in order.size():
		var turn_unit: String = order[turn]
		var target: String = defender_id if turn_unit == attacker_id else attacker_id
		if not state.has_unit(turn_unit) or not state.has_unit(target):
			break
		if turn_unit == defender_id and is_off_balance(engine, state, defender_id, attacker_id):
			tracker.cancelled_turns.append(turn)
			_record_cancelled(engine, state, defender_id, attacker_id, turn)
			continue
		var count: int = attacks_per_turn(engine, state, turn_unit, target, attacker_id)
		for i: int in count:
			var ctx: EffectContext = context(
					engine, state, turn_unit, target, attacker_id, index
			)
			index += 1
			if attack(engine, state, ctx):
				break
		if not state.has_unit(turn_unit) or not state.has_unit(target):
			break
	result.attacks = index
	result.cancelled_turns = tracker.cancelled_turns.size()
	result.attacker_defeated = not state.has_unit(attacker_id)
	result.defender_defeated = not state.has_unit(defender_id)

	var after: EffectContext = context(engine, state, attacker_id, defender_id, attacker_id, -1)
	for unit_id: String in [attacker_id, defender_id]:
		if state.has_unit(unit_id):
			var other: String = defender_id if unit_id == attacker_id else attacker_id
			engine.record(CombatFact.new(CombatFact.Kind.AFTER_COMBAT, unit_id, other), after)
	engine.reach_boundary(EffectEngine.Boundary.EXCHANGE_END)
	engine.drain()
	# The exchange, and so Steadfast's cap, lasts through After Combat's reactions (the
	# Hexer's Curse included); the tracker goes once they have resolved.
	engine.exchange = outer
	return result


## Why [param attacker_id] can't attack [param defender_id] now; empty when it can. Legal: both on
## the map, the defender an enemy or a map object, the attacker holds a weapon that isn't a Block
## or heal staff (an attack staff needs a use left), and its range covers the distance. A player
## unit's empty Weapon slot holds its default ([Loadout]), so "no weapon" is a unit whose type
## names none (a test-built unit, a map object).
static func check(
		engine: EffectEngine, state: CombatState, attacker_id: String, defender_id: String
) -> String:
	if not state.has_unit(attacker_id) or not state.has_unit(defender_id):
		return "not on the map"
	if _is_object(state, attacker_id):
		return "an object can't attack"
	if not _is_object(state, defender_id) and not engine.matches_side(
			state.side_of(attacker_id), defender_id, EffectTerms.UnitSide.ENEMY
	):
		return "not an enemy"
	var weapon: CombatState.WeaponStats = state.equipped_weapon(attacker_id)
	if weapon == null:
		return "no weapon"
	if weapon.is_staff() and weapon.staff != CombatState.WeaponStats.Staff.ATTACK:
		return "a support staff can't attack"
	if not ItemUseResolver.has_uses(ItemUseResolver.use_effects(engine, weapon.id)):
		return "no uses left"
	var ctx: EffectContext = context(engine, state, attacker_id, defender_id, attacker_id, -1)
	if not in_range(engine, attacker_id, ctx):
		return "out of range"
	return ""


## Whether [param defender_id] can counter [param attacker_id]: it holds a weapon that isn't a
## staff, its range covers the distance, and nothing denies
## [constant CombatValue.Permission.CAN_COUNTER]. Stance isn't read: an Off-balance defender's
## turns stay in [method turn_order] and are skipped as they come ([method is_off_balance]).
static func can_counter(
		engine: EffectEngine, state: CombatState, defender_id: String, attacker_id: String
) -> bool:
	var weapon: CombatState.WeaponStats = state.equipped_weapon(defender_id)
	if weapon == null or weapon.is_staff():
		return false
	var ctx: EffectContext = context(engine, state, defender_id, attacker_id, attacker_id, -1)
	if not in_range(engine, defender_id, ctx):
		return false
	return engine.stats(defender_id).is_allowed(CombatValue.Permission.CAN_COUNTER, ctx)


## The units taking each turn, in order: the attacker, the defender if it can counter, then the
## faster unit's bonus turns from the Attack Speed gap. A unit that can't counter gets no turns.
## Defender turns Off-balance will skip are listed, so the forecast can show them cancelled.
static func turn_order(
		engine: EffectEngine, state: CombatState, attacker_id: String, defender_id: String
) -> PackedStringArray:
	var order: PackedStringArray = [attacker_id]
	var counters: bool = can_counter(engine, state, defender_id, attacker_id)
	if counters:
		order.append(defender_id)
	var ctx: EffectContext = context(engine, state, attacker_id, defender_id, attacker_id, -1)
	var gap: int = (
			attack_speed(engine, attacker_id, ctx).get_int()
			- attack_speed(engine, defender_id, ctx).get_int()
	)
	var faster: String = attacker_id if gap > 0 else defender_id
	if faster == defender_id and not counters:
		return order
	for i: int in BonusTurns.count(absi(gap)):
		order.append(faster)
	return order


## Attack Speed of [param unit_id]: [code]SPD - max(0, NET_WEIGHT - CON)[/code] as the base, with
## every Attack Speed modifier on top.
static func attack_speed(
		engine: EffectEngine, unit_id: String, ctx: EffectContext
) -> ValueBreakdown:
	var sheet: StatSheet = engine.stats(unit_id)
	var burden: float = maxf(
			sheet.get_value(CombatValue.Key.NET_WEIGHT, ctx)
			- sheet.get_value(CombatValue.Key.CON, ctx),
			0.0
	)
	var base: float = sheet.get_value(CombatValue.Key.SPD, ctx) - burden
	return DamagePipeline.value_with_base(
			engine, unit_id, CombatValue.Key.ATTACK_SPEED, base, "SPD - weight", ctx
	)


## Attacks [param unit_id] makes in one turn against [param target_id]: its AtkX, read in that
## exchange, at least 1.
static func attacks_per_turn(
		engine: EffectEngine,
		state: CombatState,
		unit_id: String,
		target_id: String,
		initiator_id: String
) -> int:
	var ctx: EffectContext = context(engine, state, unit_id, target_id, initiator_id, -1)
	# A turn still makes at least 1 attack, the floor the Parry formula had, should an
	# effect lower AtkX below 1.
	return maxi(1, engine.stats(unit_id).get_int(CombatValue.Key.ATK_X, ctx))


## Whether [param defender_id] is Off-balance against [param attacker_id] now, so its turn as the
## defender is skipped: it is Exposed (Stance 0) and not allowed
## [constant CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED] (the Berserker). Read at the start of
## each of its turns. A map object never counters, so it is never Off-balance.
static func is_off_balance(
		engine: EffectEngine, state: CombatState, defender_id: String, attacker_id: String
) -> bool:
	if not state.has_unit(defender_id) or _is_object(state, defender_id):
		return false
	if state.get_stance(defender_id) > 0:
		return false
	var ctx: EffectContext = context(engine, state, defender_id, attacker_id, attacker_id, -1)
	return not engine.stats(defender_id).is_allowed(
			CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED, ctx
	)


## [param unit_id]'s armor in its exchange with [param other_id], which [param initiator_id]
## started: [method DamagePipeline.armor] against [param other_id]'s damage type after overrides,
## both read with [param other_id]'s attack context.
static func armor_of(
		engine: EffectEngine,
		state: CombatState,
		unit_id: String,
		other_id: String,
		initiator_id: String
) -> ValueBreakdown:
	var ctx: EffectContext = context(engine, state, other_id, unit_id, initiator_id, -1)
	var incoming: CombatFact.DamageType = (
			engine.stats(other_id).get_int(CombatValue.Key.DAMAGE_TYPE, ctx)
			as CombatFact.DamageType
	)
	return DamagePipeline.armor(engine, state, unit_id, incoming, ctx)


## [param ctx]'s attacker's Hit against its defender: weapon Hit and effects, minus the defender's
## avoid (terrain plus effects), clamped to 0 to 100.
static func hit_chance(engine: EffectEngine, state: CombatState, ctx: EffectContext) -> int:
	var hit: float = engine.stats(ctx.attacker_id).get_value(CombatValue.Key.HIT, ctx)
	var terrain: int = state.grid.tile_bonus(state.tile_of(ctx.defender_id)).avoid
	var avoid: ValueBreakdown = DamagePipeline.value_with_base(
			engine, ctx.defender_id, CombatValue.Key.AVOID, terrain, "terrain", ctx
	)
	var chance: float = hit - avoid.total
	return clampi(ValueBreakdown.round_to_int(chance, ValueBreakdown.Rounding.HALF_UP), 0, 100)


## One attack in [param ctx]: Attack made (its inline window first), the 2RN hit roll, then on a
## hit Hit dealt and Hit taken (windows through stage 8), the crit roll against an Exposed
## defender, Crit dealt and Crit taken, the damage stages, and a defeat. A map object is hit with
## no roll and never crit. Spends one use of the attacker's "next attack" modifiers. Returns
## whether the defender was defeated.
static func attack(engine: EffectEngine, state: CombatState, ctx: EffectContext) -> bool:
	var a: String = ctx.attacker_id
	var d: String = ctx.defender_id
	var is_on_object: bool = _is_object(state, d)
	var made: CombatFact = CombatFact.new(CombatFact.Kind.ATTACK_MADE, a, d)
	engine.open_window(made, ctx)
	engine.record(made, ctx)

	if not is_on_object and not engine.rolls.roll_hit_2rn(hit_chance(engine, state, ctx)):
		engine.record(CombatFact.new(CombatFact.Kind.MISSED, a, d), ctx)
		engine.record(CombatFact.new(CombatFact.Kind.DODGED, d, a), ctx)
		engine.reach_boundary(EffectEngine.Boundary.ATTACK_RESOLVED, a)
		return false

	# An object has no Stance, so it is never Exposed and never crit.
	ctx.defender_was_exposed = not is_on_object and state.get_stance(d) == 0
	var facts: Array[CombatFact] = [
		CombatFact.new(CombatFact.Kind.HIT_DEALT, a, d),
		CombatFact.new(CombatFact.Kind.HIT_TAKEN, d, a),
	]
	for fact: CombatFact in facts:
		engine.open_window(fact, ctx)
	if ctx.defender_was_exposed:
		var chance: int = CRIT_BASE + engine.stats(a).get_int(CombatValue.Key.CRIT_CHANCE, ctx)
		ctx.is_crit = engine.rolls.roll_percent(chance)
	if ctx.is_crit:
		var crits: Array[CombatFact] = [
			CombatFact.new(CombatFact.Kind.CRIT_DEALT, a, d),
			CombatFact.new(CombatFact.Kind.CRIT_TAKEN, d, a),
		]
		for fact: CombatFact in crits:
			engine.open_window(fact, ctx)
		facts.append_array(crits)

	var hit: DamagePipeline.HitDamage = DamagePipeline.compute(engine, state, ctx)
	for fact: CombatFact in facts:
		fact.amount = hit.damage
		fact.damage_type = hit.damage_type
		engine.record(fact, ctx)
	DamagePipeline.apply(engine, state, ctx, hit.damage, hit.damage_type)
	var defeated: bool = state.get_hp(d) == 0
	if defeated:
		state.defeat(engine, d, a)
	engine.reach_boundary(EffectEngine.Boundary.ATTACK_RESOLVED, a)
	return defeated


## A context for [param attacker_id]'s attack on [param defender_id] in the exchange
## [param initiator_id] started: weapon, origin tile and distance filled in.
## [param index]: the attack's position in the exchange, or -1 outside an attack.
static func context(
		engine: EffectEngine,
		state: CombatState,
		attacker_id: String,
		defender_id: String,
		initiator_id: String,
		index: int
) -> EffectContext:
	var ctx: EffectContext = EffectContext.new()
	ctx.engine = engine
	ctx.attacker_id = attacker_id
	ctx.defender_id = defender_id
	ctx.initiator_id = initiator_id
	ctx.weapon_id = state.equipped_weapon_id(attacker_id)
	ctx.origin_tile = state.tile_of(attacker_id)
	ctx.distance = state.grid.distance(ctx.origin_tile, state.tile_of(defender_id))
	ctx.attack_index = index
	return ctx


## [param unit_id]'s range with [param weapon_id], as (shortest, longest): the one read of range
## outside an attack, for the danger zone, the move preview and the enemy AI. The weapon in hand
## reads the unit's values; a stowed one is swapped in on a sandbox copy first, so whatever
## depends on the weapon in hand (the Short Quiver's bows, the weapon's own effects) counts as it
## will after the swap. Any other weapon gives its record's own range, (0, 0) when it has none.
static func weapon_range(engine: EffectEngine, unit_id: String, weapon_id: String) -> Vector2i:
	var state: CombatState = engine.state
	var holder: CombatUnitState = state.unit(unit_id)
	if holder != null and not weapon_id.is_empty():
		if weapon_id == holder.equipped_weapon_id:
			return _range_now(engine, unit_id)
		if weapon_id == holder.stowed_weapon_id:
			var trial: EffectEngine = engine.copy_for_sandbox(ForcedRolls.new())
			var trial_state: CombatState = trial.state
			var swapped: CombatUnitState = trial_state.unit(unit_id)
			swapped.stowed_weapon_id = swapped.equipped_weapon_id
			swapped.equipped_weapon_id = weapon_id
			trial_state.load_bases(trial, unit_id)
			return _range_now(trial, unit_id)
	var record: CombatState.WeaponStats = state.weapon(weapon_id)
	return Vector2i.ZERO if record == null else Vector2i(record.range_min, record.range_max)


## Whether [param ctx]'s distance is within [param unit_id]'s range, read with [param ctx].
static func in_range(engine: EffectEngine, unit_id: String, ctx: EffectContext) -> bool:
	var sheet: StatSheet = engine.stats(unit_id)
	return (
			ctx.distance >= sheet.get_int(CombatValue.Key.RANGE_MIN, ctx)
			and ctx.distance <= sheet.get_int(CombatValue.Key.RANGE_MAX, ctx)
	)


# unit_id's range on engine's map now, from its values for the weapon in hand.
static func _range_now(engine: EffectEngine, unit_id: String) -> Vector2i:
	var sheet: StatSheet = engine.stats(unit_id)
	return Vector2i(
			sheet.get_int(CombatValue.Key.RANGE_MIN), sheet.get_int(CombatValue.Key.RANGE_MAX)
	)


# Records that Off-balance skipped defender_id's turn at index turn of the order against
# attacker_id, so playback shows the cancel exactly, wherever it runs behind the state.
static func _record_cancelled(
		engine: EffectEngine,
		state: CombatState,
		defender_id: String,
		attacker_id: String,
		turn: int
) -> void:
	# The defender as actor, the attacker as target (the pair its Before Combat
	# names), the turn's index in turn_order() as key, no amount; the fields await confirmation.
	var fact: CombatFact = CombatFact.new(
			CombatFact.Kind.COUNTER_CANCELLED, defender_id, attacker_id
	)
	fact.key = turn
	engine.record(fact, context(engine, state, defender_id, attacker_id, attacker_id, -1))


# Whether id is a map object on the map: a breakable, of side NONE.
static func _is_object(state: CombatState, id: String) -> bool:
	return state.has_unit(id) and state.side_of(id) == CombatFact.CombatSide.NONE


## What an exchange did, for its caller (the command, the forecast, the AI).
class Result:
	extends RefCounted

	## Whether the exchange was legal and resolved.
	var is_legal: bool = false
	## Why it wasn't; empty when it was.
	var reason: String = ""
	## Whether the defender could counter, Off-balance aside.
	var can_counter: bool = false
	## Turns in the order, bonus turns included, whether or not all were reached.
	var turns: int = 0
	## Defender turns Off-balance skipped.
	var cancelled_turns: int = 0
	## Attacks made.
	var attacks: int = 0
	## Whether the attacker was defeated.
	var attacker_defeated: bool = false
	## Whether the defender was defeated.
	var defender_defeated: bool = false
