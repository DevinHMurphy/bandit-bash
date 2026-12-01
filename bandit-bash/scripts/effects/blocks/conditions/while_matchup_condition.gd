# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     while_matchup_condition.gd
# Author:
# Created:  October 26, 2026
# Modified: December 1, 2026
# ==============================================================================

@tool
class_name WhileMatchupCondition
extends EffectCondition
## Passes while this unit has a weapon-triangle result against its opponent: "while this unit has
## triangle Advantage" (Professional).
##
## The triangle is retired: it changes no Hit or damage. The matchup table ([method of]) lives on
## only for this condition, which [member EffectContext.matchup] carries for the attacker; the
## defender's is its mirror. Applies only from Before Combat to After Combat; outside an exchange
## it fails.
##
## @todo: TOD-001 - Retire with Professional's new effect, with the table and the context's matchup.
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## A weapon-triangle result. Saved as an int: [b]append only[/b].
enum Matchup {
	## This unit's profile beats the opponent's.
	ADVANTAGE = 0,
	## Same profile, or either has profile None.
	STANDOFF = 1,
	## The opponent's profile beats this unit's.
	DISADVANTAGE = 2,
}

# TODO(TOD-001): retire with Professional's new effect.
# The profile each profile beat in the retired triangle: Balance beat Nimble, Power beat Balance,
# Nimble beat Power.
const _BEATS: Dictionary[int, int] = {
	WeaponProfile.Profile.BALANCE: WeaponProfile.Profile.NIMBLE,
	WeaponProfile.Profile.POWER: WeaponProfile.Profile.BALANCE,
	WeaponProfile.Profile.NIMBLE: WeaponProfile.Profile.POWER,
}

## The result that must hold.
@export var matchup: Matchup = Matchup.ADVANTAGE


func describe() -> String:
	return "while this unit has triangle %s" % [(Matchup.find_key(matchup) as String).capitalize()]


func test(ctx: EffectContext) -> bool:
	return ctx.matchup_of(ctx.subject_id) == matchup


## The result for a weapon of [param attacker] profile against [param defender] profile: a
## Standoff when either is None or both are the same.
static func of(
		attacker: WeaponProfile.Profile, defender: WeaponProfile.Profile
) -> Matchup:
	if attacker == WeaponProfile.Profile.NONE or defender == WeaponProfile.Profile.NONE:
		return Matchup.STANDOFF
	if attacker == defender:
		return Matchup.STANDOFF
	if _BEATS[attacker] == defender:
		return Matchup.ADVANTAGE
	return Matchup.DISADVANTAGE
