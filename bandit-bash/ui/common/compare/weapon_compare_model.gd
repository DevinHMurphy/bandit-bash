# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_compare_model.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name WeaponCompareModel
extends RefCounted
## The rows a [WeaponCompare] shows: one weapon now against another, each number read from its
## definition with its item's own changes (an infused weapon's deltas) added. Each row knows
## whether the new value is better, worse or the same, and the change as its tooltip says it.
## Shared by the Armory and the battle's Pouch swap, so it reads no run or combat state.
## Presentation only; static, never instantiated.
##
## @tutorial(UI redesign): docs/plans/2026-12-03-ui-redesign.md

## How the new value compares with the one now held.
enum Verdict {
	## No change, or nothing to compare with: plain text.
	SAME = 0,
	## Better: the new value in the better colour.
	BETTER = 1,
	## Worse: the new value in the worse colour.
	WORSE = 2,
}

## A cell with nothing in it: no weapon on that side.
const NONE: String = "—"

## A row's profile when it shows none.
const NO_PROFILE: int = -1

## The row labels, in the order the rows show.
const DAMAGE: String = "Damage"
const HIT: String = "Hit"
# ASSUMPTION: (P24 368) "Crit" with the weapon's own number and no "%", the chance in its tooltip.
const CRIT: String = "Crit"
const CRIT_X: String = "Crit ×"
const ATTACKS: String = "Attacks"
# ASSUMPTION: (P24 391) a reach reads "1" or "1–2", judged from its farthest tile.
const RANGE: String = "Range"
const WEIGHT: String = "Weight"
const PROFILE: String = "Profile"


## The rows comparing [param held] (with [param held_item]'s changes; null: nothing held) with
## [param offered] (with [param offered_item]'s): Damage, Hit, Crit, Crit ×, Attacks, Range, Weight
## and Profile. Empty when [param offered] is null.
static func rows(
		held: WeaponDefinition,
		held_item: ItemInstance,
		offered: WeaponDefinition,
		offered_item: ItemInstance = null,
) -> Array[Row]:
	var shown: Array[Row] = []
	if offered == null:
		return shown
	shown.append(_number_row(DAMAGE, held, held_item, offered, offered_item, &"damage",
			DamageStage.Key.ATTACK))
	shown.append(_number_row(HIT, held, held_item, offered, offered_item, &"hit",
			CombatValue.Key.HIT))
	var crit: Row = _number_row(CRIT, held, held_item, offered, offered_item, &"crit",
			CombatValue.Key.CRIT_CHANCE)
	crit.tooltip = _joined(crit.tooltip, chance_text(_value(offered, offered_item, &"crit",
			CombatValue.Key.CRIT_CHANCE)))
	shown.append(crit)
	shown.append(_crit_x_row(held, offered))
	shown.append(_number_row(ATTACKS, held, held_item, offered, offered_item, &"atk_x",
			CombatValue.Key.ATK_X))
	shown.append(_range_row(held, held_item, offered, offered_item))
	var weight: Row = _number_row(WEIGHT, held, held_item, offered, offered_item, &"weight",
			CombatValue.Key.NET_WEIGHT, true)
	shown.append(weight)
	shown.append(_profile_row(held, offered))
	return shown


## What a weapon's Crit of [param crit] makes the crit chance, as the Crit row's tooltip says it:
## the base ([constant ExchangeResolver.CRIT_BASE]) plus the weapon's, against an Exposed foe only.
static func chance_text(crit: int) -> String:
	return "Crit chance %d%%: %d + the weapon's %d, only against an Exposed foe." % [
		ExchangeResolver.CRIT_BASE + crit, ExchangeResolver.CRIT_BASE, crit,
	]


## [param weapon]'s profile as the Profile row reads it: its name, then its rule's name when it has
## one ("Power: Smash"); [constant NONE] for no weapon.
static func profile_text(weapon: WeaponDefinition) -> String:
	if weapon == null:
		return NONE
	var profile_name: String = WeaponProfile.name_of(weapon.profile)
	var rule: String = ProfileMark.rule_name(weapon.profile)
	return profile_name if rule.is_empty() else "%s: %s" % [profile_name, rule]


# A number from property of each weapon, each item's deltas of key added; the verdict from the
# change, lower_is_better turning it round (weight).
static func _number_row(
		label: String,
		held: WeaponDefinition,
		held_item: ItemInstance,
		offered: WeaponDefinition,
		offered_item: ItemInstance,
		property: StringName,
		key: int,
		lower_is_better: bool = false,
) -> Row:
	var after: int = _value(offered, offered_item, property, key)
	if held == null:
		return Row.new(label, NONE, str(after))
	var before: int = _value(held, held_item, property, key)
	return _compared(Row.new(label, str(before), str(after)), after - before, lower_is_better)


# The crit multiplier each weapon's type gives (DamagePipeline.crit_base): no prefix or change
# moves it, so it differs only between a dagger and any other type.
static func _crit_x_row(held: WeaponDefinition, offered: WeaponDefinition) -> Row:
	var after: float = DamagePipeline.crit_base(offered.weapon_type)
	var row: Row = Row.new(CRIT_X, NONE, _times(after))
	if held == null:
		return row
	var before: float = DamagePipeline.crit_base(held.weapon_type)
	row.before = _times(before)
	if not is_equal_approx(before, after):
		row.verdict = Verdict.BETTER if after > before else Verdict.WORSE
		row.tooltip = "%s %s → %s" % [CRIT_X, row.before, row.after]
	return row


# Each weapon's reach, "1" or "1–2"; the verdict from the farthest tile, as the forecast reads it.
static func _range_row(
		held: WeaponDefinition,
		held_item: ItemInstance,
		offered: WeaponDefinition,
		offered_item: ItemInstance,
) -> Row:
	var after_max: int = _value(offered, offered_item, &"range_max", CombatValue.Key.RANGE_MAX)
	var row: Row = Row.new(RANGE, NONE, _reach(offered.range_min, after_max))
	if held == null:
		return row
	var before_max: int = _value(held, held_item, &"range_max", CombatValue.Key.RANGE_MAX)
	row.before = _reach(held.range_min, before_max)
	return _compared(row, after_max - before_max, false)


static func _profile_row(held: WeaponDefinition, offered: WeaponDefinition) -> Row:
	var row: Row = Row.new(PROFILE, profile_text(held), profile_text(offered))
	row.before_profile = NO_PROFILE if held == null else held.profile
	row.after_profile = offered.profile
	return row


# Sets row's change, verdict and tooltip ("Damage +6") from change.
static func _compared(row: Row, change: int, lower_is_better: bool) -> Row:
	row.change = change
	if change == 0:
		return row
	var is_better: bool = change < 0 if lower_is_better else change > 0
	row.verdict = Verdict.BETTER if is_better else Verdict.WORSE
	row.tooltip = "%s %+d" % [row.label, change]
	return row


static func _value(
		weapon: WeaponDefinition, item: ItemInstance, property: StringName, key: int
) -> int:
	return (weapon.get(property) as int) + roundi(_delta(item, key))


static func _delta(item: ItemInstance, key: int) -> float:
	var total: float = 0.0
	if item == null:
		return total
	for delta: ItemInstance.StatDelta in item.stat_deltas:
		if delta.key == key:
			total += delta.amount
	return total


static func _reach(low: int, high: int) -> String:
	return str(high) if low >= high else "%d–%d" % [low, high]


static func _times(multiplier: float) -> String:
	return "×%s" % [EffectTerms.format_number(multiplier)]


static func _joined(first: String, second: String) -> String:
	if first.is_empty():
		return second
	return "%s\n%s" % [first, second]


## One row of a [WeaponCompare]: what it measures, both values as shown, and how the new one
## compares.
class Row:
	extends RefCounted

	## What the row measures, such as [code]Damage[/code].
	var label: String = ""
	## The value now held, as shown; [constant WeaponCompareModel.NONE] for nothing held.
	var before: String = ""
	## The new value, as shown.
	var after: String = ""
	## The new value less the held one, for a number row with both sides; 0 otherwise.
	var change: int = 0
	## How the new value compares: it picks the new value's colour.
	var verdict: WeaponCompareModel.Verdict = WeaponCompareModel.Verdict.SAME
	## The new value's tooltip: its change ("Damage +6"), and the Crit row's chance. Empty: none.
	var tooltip: String = ""
	## The held weapon's [enum WeaponProfile.Profile] for its icon; [constant NO_PROFILE]: none.
	var before_profile: int = WeaponCompareModel.NO_PROFILE
	## The new weapon's [enum WeaponProfile.Profile] for its icon; [constant NO_PROFILE]: none.
	var after_profile: int = WeaponCompareModel.NO_PROFILE

	func _init(row_label: String = "", before_text: String = "", after_text: String = "") -> void:
		label = row_label
		before = before_text
		after = after_text
