# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_profile.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name WeaponProfile
extends RefCounted
## A weapon's profile and the one rule it gives its holder (profiles-and-defense.md): Power
## Smash, Nimble Slip, Balance Steadfast, None no rule.
##
## The rule follows the weapon in the Weapon slot, for enemies too. Each rule is also a
## [enum CombatValue.Permission] an effect or status may grant or deny, so [method has_rule] counts
## the profile as one more grant: any grant, the profile's included, gives the rule, and any denial
## takes it away. Pure and static; never instantiated.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## A weapon's profile. Saved as an int in content and by name in combat snapshots:
## [b]append only[/b], with explicit values.
enum Profile {
	## No rule (bows, gauntlets, staves).
	NONE = 0,
	## Steadfast: loses at most [constant CombatValue.Key.STANCE_LOSS_CAP] Stance per exchange.
	BALANCE = 1,
	## Smash: armor and Block count half against its hits.
	POWER = 2,
	## Slip: a hit that doesn't reach HP still costs 1 Stance, once per exchange.
	NIMBLE = 3,
}

## The rule each profile gives, as the permission it counts as granting. None gives none.
const RULES: Dictionary[int, int] = {
	Profile.BALANCE: CombatValue.Permission.STEADFAST,
	Profile.POWER: CombatValue.Permission.SMASH,
	Profile.NIMBLE: CombatValue.Permission.SLIP,
}


## Whether [param unit_id] has the rule [param rule] (one of [constant RULES]'s permissions) in
## [param ctx]: granted by its weapon's profile or an effect, and denied by nothing.
static func has_rule(
		engine: EffectEngine, unit_id: String, rule: int, ctx: EffectContext = null
) -> bool:
	if not engine.state.has_unit(unit_id):
		return false
	var answer: ValueBreakdown = engine.stats(unit_id).explain_permission(rule, ctx)
	if answer.is_allowed():
		return true
	for line: ValueBreakdown.Line in answer.lines:
		if line.modifier != null and line.modifier.mode == Modifier.Mode.DENY:
			return false
	var weapon_id: String = engine.state.equipped_weapon_id(unit_id)
	if weapon_id.is_empty():
		return false
	return RULES.get(engine.state.weapon_profile_of(weapon_id), -1) == rule


## A profile's name as players read it: "Power", "Balance", "Nimble", "None".
static func name_of(profile: Profile) -> String:
	return (Profile.find_key(profile) as String).capitalize()
