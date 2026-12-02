# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     exchange_tracker.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ExchangeTracker
extends RefCounted
## The rules state that lasts one exchange (profiles-and-defense.md): each unit's armor left, the
## Stance it has lost (Steadfast), whether its Slip is spent, and what each hit and turn did.
##
## [method ExchangeResolver.resolve] sets it as [member EffectEngine.exchange] before Before Combat
## and clears it after the exchange's last reaction, so leftover armor is lost then. It is never
## captured, followed or sent: every change to state still goes out as a fact, and no exchange is
## in progress between commands, when battles are saved. A forecast keeps the tracker its sandbox
## used ([CombatForecast]), so what it shows is what the exchange did. The engine holds it, so it
## names no combat class beyond its own rules' ([WeaponProfile]): the resolver hands it each
## unit's context ([member contexts]).
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## The unit that started the exchange.
var initiator_id: String = ""

## The unit it attacked.
var defender_id: String = ""

## True during the Before Combat drain: a Block gain by either unit becomes its armor, and one by
## any other unit is refused ([method EffectEngine.gain_block]).
var is_before_combat: bool = false

## Each unit's context for reading its own values in the exchange, with it in the attacker's
## place ([method ExchangeResolver.context]), by unit id: Steadfast's permission and cap are read
## with it. Set by the resolver before Before Combat, with no engine: one is lent only while a
## value is read, so a tracker kept after its exchange (a forecast's) holds no engine.
var contexts: Dictionary[String, EffectContext] = {}

## Each unit's [constant CombatValue.Key.ARMOR] as read at Before Combat, by unit id.
var armor_read: Dictionary[String, ValueBreakdown] = {}

## Block each unit was granted in the Before Combat window, which became armor, by unit id.
var armor_from_block: Dictionary[String, int] = {}

## Each unit's armor when the first attack started: [member armor_read] plus
## [member armor_from_block], by unit id.
var armor_at_start: Dictionary[String, int] = {}

## Stance each unit has lost in this exchange, by unit id.
var stance_lost: Dictionary[String, int] = {}

## Units whose Slip is spent, by unit id.
var slip_spent: Dictionary[String, bool] = {}

## Indices into [method ExchangeResolver.turn_order] of the defender turns Off-balance skipped.
var cancelled_turns: PackedInt32Array = []

## What each hit did in stages 6 to 9, by its [member EffectContext.attack_index].
var hits: Dictionary[int, Hit] = {}

## The hit [method DamagePipeline.apply] is applying; null between hits.
var current_hit: Hit = null

# Armor left, by unit id.
var _armor: Dictionary[String, int] = {}


func _init(initiator: String = "", defender: String = "") -> void:
	initiator_id = initiator
	defender_id = defender


## Whether [param unit_id] is one of the exchange's two units.
func has_unit(unit_id: String) -> bool:
	return not unit_id.is_empty() and (unit_id == initiator_id or unit_id == defender_id)


## The other unit of the exchange; empty when [param unit_id] isn't in it.
func opponent_of(unit_id: String) -> String:
	if unit_id == initiator_id:
		return defender_id
	if unit_id == defender_id:
		return initiator_id
	return ""


## Adds [param amount] Block granted to [param unit_id] in the Before Combat window to its armor.
func add_block_as_armor(unit_id: String, amount: int) -> void:
	var had: int = armor_from_block.get(unit_id, 0)
	armor_from_block[unit_id] = had + maxi(amount, 0)


## Sets [param unit_id]'s armor from [param read] (its armor value) and the Block it was granted
## at Before Combat; called once per unit, after the Before Combat drain.
func set_armor(unit_id: String, read: ValueBreakdown) -> void:
	armor_read[unit_id] = read
	var from_block: int = armor_from_block.get(unit_id, 0)
	var total: int = maxi(read.get_int(), 0) + from_block
	armor_at_start[unit_id] = total
	_armor[unit_id] = total


## [param unit_id]'s armor left; 0 for a unit outside the exchange.
func armor_of(unit_id: String) -> int:
	var left: int = _armor.get(unit_id, 0)
	return left


## Takes [param amount] from [param unit_id]'s armor left, never below 0.
func spend_armor(unit_id: String, amount: int) -> void:
	_armor[unit_id] = maxi(armor_of(unit_id) - amount, 0)


## The part of a Stance loss of [param loss] that [param unit_id] takes, with Steadfast's cap:
## a Steadfast unit ([method WeaponProfile.has_rule]) loses at most
## [constant CombatValue.Key.STANCE_LOSS_CAP] in the exchange, counting what it has lost already.
## Marks the hit being applied as Steadfast's when the cap stops Stance the unit would have lost.
## The whole [param loss] for a unit outside the exchange.
func limit_stance_loss(engine: EffectEngine, unit_id: String, loss: int) -> int:
	if loss <= 0 or not has_unit(unit_id):
		return loss
	var ctx: EffectContext = contexts.get(unit_id, null)
	if ctx != null:
		ctx.engine = engine
	var is_steadfast: bool = WeaponProfile.has_rule(
			engine, unit_id, CombatValue.Permission.STEADFAST, ctx
	)
	var cap: int = engine.stats(unit_id).get_int(CombatValue.Key.STANCE_LOSS_CAP, ctx)
	if ctx != null:
		ctx.engine = null
	if not is_steadfast:
		return loss
	var lost: int = stance_lost.get(unit_id, 0)
	var allowed: int = mini(loss, maxi(cap - lost, 0))
	var would_lose: int = mini(loss, engine.state.get_stance(unit_id))
	if allowed < would_lose and current_hit != null and current_hit.defender_id == unit_id:
		current_hit.is_steadfast = true
	return allowed


## Counts [param amount] Stance [param unit_id] lost, for Steadfast's cap.
func note_stance_lost(unit_id: String, amount: int) -> void:
	if amount > 0 and has_unit(unit_id):
		var lost: int = stance_lost.get(unit_id, 0)
		stance_lost[unit_id] = lost + amount


## A copy that shares nothing mutable with this one, for a sandbox made mid-exchange.
func copy() -> ExchangeTracker:
	var twin: ExchangeTracker = ExchangeTracker.new(initiator_id, defender_id)
	twin.is_before_combat = is_before_combat
	for unit_id: String in contexts:
		var ctx: EffectContext = contexts[unit_id].copy_for_reaction()
		ctx.instance = null
		ctx.fact = null
		ctx.engine = null
		twin.contexts[unit_id] = ctx
	twin.armor_read = armor_read.duplicate()
	twin.armor_from_block = armor_from_block.duplicate()
	twin.armor_at_start = armor_at_start.duplicate()
	twin.stance_lost = stance_lost.duplicate()
	twin.slip_spent = slip_spent.duplicate()
	twin.cancelled_turns = cancelled_turns.duplicate()
	for index: int in hits:
		twin.hits[index] = hits[index].copy()
	if current_hit != null:
		twin.current_hit = twin.hits.get(current_hit.index, current_hit.copy())
	twin._armor = _armor.duplicate()
	return twin


## What one hit did from stage 6 on, as [method DamagePipeline.apply] resolved it.
class Hit:
	extends RefCounted

	## Its [member EffectContext.attack_index].
	var index: int = -1
	## The unit that hit.
	var attacker_id: String = ""
	## The unit hit.
	var defender_id: String = ""
	## Its damage after stage 5, before armor.
	var damage: int = 0
	## Damage armor absorbed.
	var armor_absorbed: int = 0
	## Armor it cost: twice [member armor_absorbed] under Smash.
	var armor_spent: int = 0
	## Damage Block absorbed.
	var block_absorbed: int = 0
	## Block it cost: twice [member block_absorbed] under Smash.
	var block_spent: int = 0
	## Damage that reached HP.
	var hp_damage: int = 0
	## Whether it ignored armor and Block ([constant ModifyThat.Flag.SKIP_BLOCK]).
	var skipped_armor_and_block: bool = false
	## Whether Smash halved the armor or Block in its way.
	var is_smash: bool = false
	## Whether Slip cost the defender Stance though the hit didn't reach HP.
	var is_slip: bool = false
	## Whether Steadfast's cap stopped Stance the defender would have lost.
	var is_steadfast: bool = false
	## Stance the defender lost to it, extra loss included.
	var stance_lost: int = 0
	## The defender's Stance after it.
	var stance_after: int = 0

	## A copy with the same values.
	func copy() -> Hit:
		var twin: Hit = Hit.new()
		twin.index = index
		twin.attacker_id = attacker_id
		twin.defender_id = defender_id
		twin.damage = damage
		twin.armor_absorbed = armor_absorbed
		twin.armor_spent = armor_spent
		twin.block_absorbed = block_absorbed
		twin.block_spent = block_spent
		twin.hp_damage = hp_damage
		twin.skipped_armor_and_block = skipped_armor_and_block
		twin.is_smash = is_smash
		twin.is_slip = is_slip
		twin.is_steadfast = is_steadfast
		twin.stance_lost = stance_lost
		twin.stance_after = stance_after
		return twin
