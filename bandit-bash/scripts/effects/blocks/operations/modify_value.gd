# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     modify_value.gd
# Author:
# Created:  October 26, 2026
# Modified: November 30, 2026
# ==============================================================================

@tool
class_name ModifyValue
extends EffectOperation
## An always-on modifier on a value key: "+8 Combat Gold", "-2 SPD", "Range Max 2 instead of its
## base".
##
## Used by effects with trigger Always. Without conditions or [member per] it is part of the
## owner's cached stat sheet; with While conditions or [member per] it is checked live on every
## query. Becomes a [Modifier] sourced to the carrier at runtime ([method make_modifier];
## [method make_live_modifier] scales it by [member per]).[br]
## Held by the opponent ([member holder]), it sits on the foe of a unit in its scope instead,
## only in that exchange's queries: "Exposed foes have -20 Hit against your units".
##
## @tutorial(Event bus plan): docs/plans/2026-10-23-event-bus-and-effects.md
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

## Whose values the modifier changes. Saved as an int: [b]append only[/b].
enum Holder {
	## The unit the effect reaches: its own unit, or each unit in its scope.
	UNIT = 0,
	## The opponent of a unit the effect reaches, in an exchange between the two, for value
	## queries made with that exchange's context only ([EffectEngine]).
	OPPONENT = 1,
}

## The value key changed: a [CombatValue], [DamageStage] or [CampaignValue] key.
@export var key: int = 0

## How [member value] changes the key. Permission modes don't apply here; use [SetPermission].
@export var mode: Modifier.Mode = Modifier.Mode.ADD

## The addend, factor (+20% is 1.2), bound or replacement, in the key's own units. For an
## enum-valued key such as Damage Type, the enum value.
@export var value: float = 0.0

## The stat a per-stat key changes, such as MGT for Training Weights' Level Up Guaranteed Gains.
##
## [b]None:[/b] the key isn't per stat. Ignored by every other key.
@export var stat: int = Modifier.NO_STAT

## Scales [member value] by an amount read on every query: "+2 damage per adjacent ally" (the
## Hound's Pack) is [member value] 2 per a [CountOf] of adjacent allies. Meant for Add.[br]
## [b]Null:[/b] [member value] as it is, cached with the sheet when the effect has no conditions.
@export var per: ValueSource = null

## Who the modifier sits on. [b]Unit:[/b] the units the effect reaches, as always.
## [b]Opponent:[/b] the foe each of them is in an exchange with, and only in that exchange: its
## Hit on the unit panel stays its own. Needs an Always effect scoped This unit or Your Unit; its
## conditions read as for the reached unit, so "the opponent" is the foe.
@export var holder: Holder = Holder.UNIT


func _validate_property(property: Dictionary) -> void:
	if property["name"] == "key":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = EffectTerms.value_key_hint()
	elif property["name"] == "stat":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = EffectTerms.stat_hint()


func describe() -> String:
	if is_held_by_opponent():
		return "foes have %s" % [describe_change()]
	return describe_change()


## The change alone, with no holder: "-20 Hit", "+2 damage × the number of adjacent allies".
func describe_change() -> String:
	var change: String = EffectTerms.describe_modifier_marked(key, mode, value, stat)
	if per == null:
		return change
	return "%s × %s" % [change, per.describe()]


## Whether the modifier sits on the opponent ([member holder]).
func is_held_by_opponent() -> bool:
	return holder == Holder.OPPONENT


## Always-on modifiers are read by value queries, not applied: this only reports a content error.
func apply(ctx: EffectContext) -> void:
	ctx.engine.diagnostics.append(
			"ModifyValue: %s applies only on an Always effect" % [ctx.instance.instance_id]
	)


## This operation as a [Modifier] sourced to [param instance].
func make_modifier(instance: EffectInstance) -> Modifier:
	var modifier: Modifier = Modifier.new(
			key, mode, value, instance.source_kind, instance.instance_id, instance.label
	)
	modifier.stat = stat
	return modifier


## Live while [member per] is set: its amount changes with the board.
func is_live() -> bool:
	return per != null


## [method make_modifier] with [member value] times [member per]'s amount for [param ctx], whose
## instance and subject the engine sets to this effect and its unit.
func make_live_modifier(instance: EffectInstance, ctx: EffectContext) -> Modifier:
	var modifier: Modifier = make_modifier(instance)
	if per != null:
		modifier.value = value * per.evaluate(ctx)
	return modifier
