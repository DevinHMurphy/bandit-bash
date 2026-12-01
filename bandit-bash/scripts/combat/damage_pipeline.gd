# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     damage_pipeline.gd
# Author:
# Created:  October 27, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name DamagePipeline
extends RefCounted
## The nine damage stages of one hit (game-vision.md, Combat; profiles-and-defense.md).
##
## [method compute] runs stages 1 to 5: Attack (weapon damage, Might, flat bonuses,
## effectiveness), Mitigation (effects only, which may go below 0), Critical (the weapon type's
## multiplier), and Multipliers stay exact, and stage 5 rounds once, halves up, never below 0.
## [method apply] runs stages 6 to 9: the exchange's armor absorbs, then Block, HP takes the rest,
## and Stance falls by 1 only when the hit reached HP; Slip, Steadfast and extra loss apply
## whether or not it did. Smash halves armor and Block against a Power hit.[br]
## Every value is read through the engine with the hit's [EffectContext], so "that hit" modifiers
## from either side's inline windows apply. Pure and static; never instantiated.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## How much Might adds per point: every MVP weapon has a scaling modifier of 1 (game-vision.md,
## Weapons and equipment).
const SCALING_MODIFIER: float = 1.0

## Stance a hit costs when its damage reaches HP, before extra loss (game-vision.md, stage 9).
const STANCE_LOSS: float = 1.0

## Stance Slip costs when the hit doesn't reach HP (profiles-and-defense.md, Nimble: Slip).
const SLIP_STANCE_LOSS: int = 1

## The crit multiplier's base for every weapon type not in [constant CRIT_MULTIPLIER_BY_TYPE]
## (profiles-and-defense.md, Crits: ×2 for every weapon).
const CRIT_MULTIPLIER: float = 2.0

## Weapon types whose crit multiplier's base differs from [constant CRIT_MULTIPLIER]: daggers
## triple (profiles-and-defense.md, Crits).
const CRIT_MULTIPLIER_BY_TYPE: Dictionary[String, float] = {
	ContentIds.WEAPON_DAGGER: 3.0,
}

## What Smash divides armor and Block by: each absorbs at most half its value, rounded down
## (profiles-and-defense.md, Smash in numbers).
const SMASH_DIVISOR: int = 2

## Armor or Block Smash spends per point absorbed.
const SMASH_SPEND: int = 2


## Stages 1 to 5 of the hit in [param ctx] (its attacker, defender, weapon and crit set): the exact
## value of each stage and the damage, rounded once.
static func compute(engine: EffectEngine, state: CombatState, ctx: EffectContext) -> HitDamage:
	var attacker: String = ctx.attacker_id
	var defender: String = ctx.defender_id
	var hit: HitDamage = HitDamage.new()
	var weapon: CombatState.WeaponStats = state.weapon(ctx.weapon_id)
	var weapon_damage: float = 0.0 if weapon == null else float(weapon.damage)
	var sheet: StatSheet = engine.stats(attacker)

	hit.attack = sheet.get_value(DamageStage.Key.ATTACK, ctx)
	hit.attack += SCALING_MODIFIER * sheet.get_value(CombatValue.Key.MGT, ctx)
	hit.is_effective = _is_effective(state, weapon, defender)
	if hit.is_effective:
		var times: float = sheet.get_value(CombatValue.Key.EFFECTIVE_MODIFIER, ctx)
		hit.attack += (times - 1.0) * weapon_damage

	hit.damage_type = sheet.get_int(CombatValue.Key.DAMAGE_TYPE, ctx) as CombatFact.DamageType
	if not skips_mitigation(engine, ctx, hit.damage_type):
		hit.mitigation = mitigation(engine, defender, ctx).total

	if ctx.is_crit:
		hit.critical = critical(engine, state, ctx).total
	hit.outgoing = sheet.explain(DamageStage.Key.MULTIPLIERS, ctx)
	hit.incoming = engine.stats(defender).explain(DamageStage.Key.INCOMING_MULTIPLIERS, ctx)
	hit.multipliers = hit.outgoing.total * hit.incoming.total

	hit.exact = (hit.attack - hit.mitigation) * hit.critical * hit.multipliers
	hit.damage = maxi(ValueBreakdown.round_to_int(hit.exact, ValueBreakdown.Rounding.HALF_UP), 0)
	return hit


## Whether the hit in [param ctx], of [param damage_type], skips stage 2: Pure damage, a hit with
## [constant ModifyThat.Flag.SKIP_MITIGATION], or a crit by a unit allowed
## [constant CombatValue.Permission.SKIP_MITIGATION_ON_CRIT].
static func skips_mitigation(
		engine: EffectEngine, ctx: EffectContext, damage_type: CombatFact.DamageType
) -> bool:
	return (
			damage_type == CombatFact.DamageType.PURE
			or ctx.has_flag(ModifyThat.Flag.SKIP_MITIGATION)
			or (
					ctx.is_crit
					and engine.stats(ctx.attacker_id).is_allowed(
							CombatValue.Permission.SKIP_MITIGATION_ON_CRIT, ctx
					)
			)
	)


## Stage 2 for [param defender]: every Mitigation modifier ("take 5 less damage", "takes 2 more
## damage"), with no floor. DEF and RES are armor, not Mitigation.
static func mitigation(
		engine: EffectEngine, defender: String, ctx: EffectContext
) -> ValueBreakdown:
	return engine.stats(defender).explain(DamageStage.Key.MITIGATION, ctx)


## Stage 3's multiplier for the crit in [param ctx]: [method crit_multiplier] as the base and every
## Critical stage modifier on top.
static func critical(
		engine: EffectEngine, state: CombatState, ctx: EffectContext
) -> ValueBreakdown:
	var crit_x: float = crit_multiplier(engine, state, ctx).total
	return value_with_base(
			engine, ctx.attacker_id, DamageStage.Key.CRITICAL, crit_x, "CritX", ctx
	)


## [param ctx]'s attacker's [constant CombatValue.Key.CRIT_X]: [method crit_base] of its weapon's
## type as the base, so a battle saved with the old per-weapon multiplier resumes under the type's,
## and every modifier ("crits deal ×1.5") on top.
static func crit_multiplier(
		engine: EffectEngine, state: CombatState, ctx: EffectContext
) -> ValueBreakdown:
	var weapon_type: String = state.weapon_type_of(ctx.weapon_id)
	return value_with_base(
			engine,
			ctx.attacker_id,
			CombatValue.Key.CRIT_X,
			crit_base(weapon_type),
			weapon_type if not weapon_type.is_empty() else "rule",
			ctx
	)


## The crit multiplier's base for a weapon of [param weapon_type]: ×3 for daggers, ×2 for any other
## (an empty type included).
static func crit_base(weapon_type: String) -> float:
	return CRIT_MULTIPLIER_BY_TYPE.get(weapon_type, CRIT_MULTIPLIER)


## [param unit_id]'s armor against [param damage_type], for [param ctx]'s exchange: its DEF and its
## tile's DEF bonus against Physical (or no type), RES and the RES bonus against Magic, half of both
## against Split, as the base, then every [constant CombatValue.Key.ARMOR] modifier, never below 0.
## Pure damage meets no armor. A map object takes no tile bonus.
static func armor(
		engine: EffectEngine,
		state: CombatState,
		unit_id: String,
		damage_type: CombatFact.DamageType,
		ctx: EffectContext
) -> ValueBreakdown:
	# ASSUMPTION: Pure damage meets no armor at all, "+armor" effects included, as it skips
	# Mitigation; the design names only the stat ("none against Pure").
	if damage_type == CombatFact.DamageType.PURE:
		return ValueBreakdown.compute(CombatValue.Key.ARMOR, 0.0, "pure", [])
	var sheet: StatSheet = engine.stats(unit_id)
	var bonus: CombatGrid.TileBonus = CombatGrid.TileBonus.new()
	# ASSUMPTION: a breakable object's own DEF or RES is its armor, as it was its mitigation.
	# ASSUMPTION: an object takes no terrain DEF or RES (the plan names only its own; Godot_FE gave
	# an entity its own terrain in place of the tile's).
	if state.side_of(unit_id) != CombatFact.CombatSide.NONE:
		bonus = state.grid.tile_bonus(state.tile_of(unit_id))
	var defense: float = sheet.get_value(CombatValue.Key.DEF, ctx) + bonus.defense
	var resistance: float = sheet.get_value(CombatValue.Key.RES, ctx) + bonus.resistance
	var base: float = defense
	var label: String = "DEF"
	match damage_type:
		CombatFact.DamageType.MAGIC:
			base = resistance
			label = "RES"
		CombatFact.DamageType.SPLIT:
			base = (defense + resistance) / 2.0
			label = "half DEF and RES"
	return value_with_base(engine, unit_id, CombatValue.Key.ARMOR, base, label, ctx)


## Stages 6 to 9 of a hit of [param damage] from [param ctx]'s attacker. Armor (the exchange's,
## [member EffectEngine.exchange]) absorbs first, then Block, then HP; a hit with
## [constant ModifyThat.Flag.SKIP_BLOCK] skips both layers. Damage dealt and Damage taken record
## what reached Block and HP; Smash's extra Block spend is a Block lost naming the attacker. Then,
## if the defender survives, Stance: 1 when the hit reached HP, else Slip's 1 once per exchange,
## plus the hit's extra loss either way, through Steadfast's cap; and lifesteal. Returns HP lost.
static func apply(
		engine: EffectEngine,
		state: CombatState,
		ctx: EffectContext,
		damage: int,
		damage_type: CombatFact.DamageType
) -> int:
	var attacker: String = ctx.attacker_id
	var defender: String = ctx.defender_id
	if not state.has_unit(defender):
		return 0
	var tracker: ExchangeTracker = engine.exchange
	var hit: ExchangeTracker.Hit = ExchangeTracker.Hit.new()
	hit.index = ctx.attack_index
	hit.attacker_id = attacker
	hit.defender_id = defender
	hit.damage = maxi(damage, 0)
	hit.skipped_armor_and_block = ctx.has_flag(ModifyThat.Flag.SKIP_BLOCK)
	var has_armor: bool = (
			tracker != null and tracker.has_unit(defender) and not hit.skipped_armor_and_block
	)
	var armor_left: int = tracker.armor_of(defender) if has_armor else 0
	var block: int = state.get_block(defender)
	var smashes: bool = (
			not hit.skipped_armor_and_block
			and (armor_left > 0 or block > 0)
			and is_smashing(engine, ctx)
	)
	hit.is_smash = smashes

	var rest: int = hit.damage
	var armor_layer: Vector2i = absorb(armor_left, rest, smashes)
	hit.armor_absorbed = armor_layer.x
	hit.armor_spent = armor_layer.y
	rest -= armor_layer.x
	if has_armor:
		tracker.spend_armor(defender, armor_layer.y)
	var block_layer: Vector2i = Vector2i.ZERO
	if not hit.skipped_armor_and_block:
		block_layer = absorb(block, rest, smashes)
	hit.block_absorbed = block_layer.x
	hit.block_spent = block_layer.y
	rest -= block_layer.x
	var hp: int = state.get_hp(defender)
	hit.hp_damage = mini(hp, rest)
	state.set_block(defender, block - block_layer.x)
	state.set_hp(defender, hp - hit.hp_damage)
	if block_layer.x + hit.hp_damage > 0:
		_record_damage(engine, ctx, block_layer.x, hit.hp_damage, damage_type)
	if block_layer.y > block_layer.x:
		_record_smashed_block(engine, state, ctx, block_layer.y - block_layer.x)

	if tracker != null:
		tracker.hits[hit.index] = hit
		tracker.current_hit = hit
	# ASSUMPTION: Slip and extra loss apply to every landed hit, one of 0 damage after stage 5
	# included: it landed and didn't reach HP.
	if state.get_hp(defender) > 0:
		var loss: float = ctx.extra_stance_loss()
		if hit.hp_damage > 0:
			loss += STANCE_LOSS
		elif _slips(engine, state, ctx, tracker):
			loss += SLIP_STANCE_LOSS
			tracker.slip_spent[attacker] = true
			hit.is_slip = true
		hit.stance_lost = -engine.change_stance(defender, -loss, attacker)
	hit.stance_after = state.get_stance(defender)
	if tracker != null:
		tracker.current_hit = null
	if ctx.has_flag(ModifyThat.Flag.LIFESTEAL) and hit.hp_damage > 0:
		engine.heal(attacker, hit.hp_damage)
	return hit.hp_damage


## What a layer of [param layer] (armor or Block) does to [param damage]: as (absorbed, spent).
## It absorbs up to its value and spends what it absorbs; under Smash ([param smashed]) it absorbs
## at most half its value, rounded down, and spends 2 per point absorbed.
static func absorb(layer: int, damage: int, smashed: bool) -> Vector2i:
	if layer <= 0 or damage <= 0:
		return Vector2i.ZERO
	if not smashed:
		var taken: int = mini(layer, damage)
		return Vector2i(taken, taken)
	var absorbed: int = mini(floori(float(layer) / float(SMASH_DIVISOR)), damage)
	return Vector2i(absorbed, absorbed * SMASH_SPEND)


## Whether Smash applies to the hit in [param ctx]: its attacker has Smash
## ([method WeaponProfile.has_rule]) and its defender doesn't refuse it
## ([constant CombatValue.Permission.CAN_BE_SMASHED], Bulwark's denial).
static func is_smashing(engine: EffectEngine, ctx: EffectContext) -> bool:
	return (
			WeaponProfile.has_rule(
					engine, ctx.attacker_id, CombatValue.Permission.SMASH, ctx
			)
			and engine.stats(ctx.defender_id).is_allowed(
					CombatValue.Permission.CAN_BE_SMASHED, ctx
			)
	)


## [param key] for [param subject_id] with [param base] in place of its sheet's base, and every
## modifier the sheet and the engine's live part give it: a value whose base is a rule or the map
## (Attack Speed, avoid with terrain, armor, the crit multiplier), so every modifier mode applies.
static func value_with_base(
		engine: EffectEngine,
		subject_id: String,
		key: int,
		base: float,
		label: String,
		ctx: EffectContext
) -> ValueBreakdown:
	var modifiers: Array[Modifier] = engine.stats(subject_id).get_modifiers(key)
	modifiers.append_array(engine.live_modifiers(subject_id, key, ctx))
	return ValueBreakdown.compute(key, base, label, modifiers)


# Damage dealt and Damage taken for a hit whose damage reached Block (absorbed) and HP.
static func _record_damage(
		engine: EffectEngine,
		ctx: EffectContext,
		absorbed: int,
		to_hp: int,
		damage_type: CombatFact.DamageType
) -> void:
	var attacker: String = ctx.attacker_id
	var defender: String = ctx.defender_id
	for kind: CombatFact.Kind in [CombatFact.Kind.DAMAGE_DEALT, CombatFact.Kind.DAMAGE_TAKEN]:
		var dealt: bool = kind == CombatFact.Kind.DAMAGE_DEALT
		var fact: CombatFact = CombatFact.new(
				kind, attacker if dealt else defender, defender if dealt else attacker
		)
		fact.amount = absorbed + to_hp
		fact.hp_amount = to_hp
		fact.block_amount = absorbed
		fact.damage_type = damage_type
		fact.source = CombatFact.Source.ATTACK
		engine.record(fact, ctx)


# The Block Smash spends past what it absorbed, already taken off by the caller's stage 7: a Block
# lost of amount, naming the attacker, so a mirror removes it as the host did.
static func _record_smashed_block(
		engine: EffectEngine, state: CombatState, ctx: EffectContext, amount: int
) -> void:
	var defender: String = ctx.defender_id
	state.set_block(defender, maxi(state.get_block(defender) - amount, 0))
	# ASSUMPTION: a Block lost naming the attacker carries the spend, so Damage taken keeps the
	# Block it absorbed and the fact format is unchanged.
	var fact: CombatFact = CombatFact.new(CombatFact.Kind.BLOCK_LOST, defender, ctx.attacker_id)
	fact.amount = amount
	fact.block_amount = amount
	fact.source = CombatFact.Source.ATTACK
	engine.record(fact, ctx)


# Whether Slip costs the defender Stance on a hit that didn't reach HP: the attacker has Slip and
# hasn't spent it this exchange, and the defender has Stance to lose. Only inside an exchange.
static func _slips(
		engine: EffectEngine, state: CombatState, ctx: EffectContext, tracker: ExchangeTracker
) -> bool:
	if tracker == null or tracker.slip_spent.get(ctx.attacker_id, false):
		return false
	if state.get_stance(ctx.defender_id) <= 0:
		return false
	return WeaponProfile.has_rule(engine, ctx.attacker_id, CombatValue.Permission.SLIP, ctx)


# Whether weapon is effective against defender: one of its tags, or ContentIds.TAG_BREAKABLE for
# a breakable map object (a keg, debris). A breakable's unit carries no tags, so no saved battle
# needs one: the object's kind says it.
static func _is_effective(
		state: CombatState, weapon: CombatState.WeaponStats, defender: String
) -> bool:
	if weapon == null or not state.has_unit(defender):
		return false
	for tag: String in state.unit(defender).tags:
		if weapon.effective_against.has(tag):
			return true
	if not weapon.effective_against.has(ContentIds.TAG_BREAKABLE):
		return false
	var placed: MapState.ObjectState = state.map.object(defender)
	return placed != null and MapObjects.BREAKABLE_STATS.has(placed.kind)


## Stages 1 to 5 of one hit, exact until [member damage].
class HitDamage:
	extends RefCounted

	## Stage 1: weapon damage, Might, flat bonuses and effectiveness.
	var attack: float = 0.0
	## Stage 2: the defender's Mitigation effects, subtracted; 0 when skipped. Below 0 it adds
	## damage.
	var mitigation: float = 0.0
	## Stage 3: the crit multiplier; 1 without a crit.
	var critical: float = 1.0
	## Stage 4: [member outgoing] times [member incoming].
	var multipliers: float = 1.0
	## Stage 4's attacker side, one line per source: its Multipliers, with every "that hit"
	## modifier on the key from either side's inline windows.
	var outgoing: ValueBreakdown = null
	## Stage 4's defender side, one line per source: its Incoming multipliers.
	var incoming: ValueBreakdown = null
	## Stages 1 to 4 combined, before rounding.
	var exact: float = 0.0
	## Stage 5: rounded once, halves up, never below 0. 0 is fully countered. Armor and Block
	## absorb from it afterwards.
	var damage: int = 0
	## The hit's damage type, after any override.
	var damage_type: CombatFact.DamageType = CombatFact.DamageType.PHYSICAL
	## Whether the weapon is effective against the defender.
	var is_effective: bool = false
