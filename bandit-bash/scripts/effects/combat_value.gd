# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_value.gd
# Author:
# Created:  October 26, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name CombatValue
extends RefCounted
## Value and permission keys read during combat, other than the damage stages ([DamageStage]).
##
## Seeded with the combat core's keys (combat core plan, Value keys, permissions and facts) and the
## base stats; the units plan owns the stats' growths and meaning. Never instantiated.
##
## @tutorial(Event bus plan): docs/plans/2026-10-23-event-bus-and-effects.md

## A combat value. Values live in this class's block (0 to 999), unique across every value key
## class. [b]Append only[/b], with explicit values.
enum Key {
	## SPD minus the weight CON doesn't carry; the gap gives bonus turns.
	ATTACK_SPEED = 0,
	## Weapon slot, Equipment, Pouch and effect weight.
	NET_WEIGHT = 1,
	## Attacks per turn.
	ATK_X = 2,
	## Retired: no rule reads it, and its number is never reused, so a saved modifier on it can't
	## change meaning.
	PARRY = 3,
	## Hit chance before the defender's avoid.
	HIT = 4,
	## Avoid from terrain and effects.
	AVOID = 5,
	## Crit chance added to the base, against an Exposed defender only.
	CRIT_CHANCE = 6,
	## The crit multiplier of the damage stage [constant DamageStage.CRITICAL]. Its base comes from
	## the weapon type ([method DamagePipeline.crit_base]); effects change or replace it.
	CRIT_X = 7,
	## Stance after a refresh.
	STANCE_MAX = 8,
	## Tiles a shove pushes.
	SHOVE_DISTANCE = 9,
	## Shortest weapon range, in tiles.
	RANGE_MIN = 10,
	## Longest weapon range, in tiles.
	RANGE_MAX = 11,
	## The attack's [enum CombatFact.DamageType]. Enum-valued: replace-base and fixed modes only.
	DAMAGE_TYPE = 12,
	## How many times weapon damage counts against a unit the weapon is effective against.
	EFFECTIVE_MODIFIER = 13,
	## A staff's heal or Block amount.
	STAFF_AMOUNT = 14,
	## The move budget, in movement cost. The base stat MOV.
	MOVEMENT = 15,
	## Maximum HP.
	HP = 16,
	## Might: scales weapon damage.
	MGT = 17,
	## Speed: the base of Attack Speed.
	SPD = 18,
	## Defense: armor against Physical damage, half of it against Split.
	DEF = 19,
	## Resistance: armor against Magic damage, half of it against Split.
	RES = 20,
	## Constitution: carries weight without slowing Attack Speed.
	CON = 21,
	## Armor for one exchange, read at its Before Combat against the other unit's damage type: the
	## unit's DEF or RES and its tile's bonus as the base ([method DamagePipeline.armor]), "+armor"
	## effects on top. Absorbs before Block and is lost when the exchange ends.
	ARMOR = 22,
	## Stance a Steadfast unit can lose in one exchange
	## ([constant Permission.STEADFAST]); no cap without Steadfast.
	STANCE_LOSS_CAP = 23,
	## Stance a Phase Start refresh restores: the unit's max Stance as the base, at least 1
	## ([method PhaseRunner.refreshed]).
	REFRESH_STANCE = 24,
	## Block a Phase Start refresh keeps instead of clearing, up to what the unit has. 0 clears it.
	REFRESH_KEPT_BLOCK = 25,
}

## A base stat, for modifiers of per-stat keys ([constant CampaignValue.STAT_CAN_GROW],
## [constant CampaignValue.LEVEL_UP_GUARANTEED_GAINS]) and for the units plan's growths. Saved as an
## int: [b]append only[/b], with explicit values below [constant HIT_STAT].
enum Stat {
	## Maximum HP.
	HP = 0,
	## Might.
	MGT = 1,
	## Speed.
	SPD = 2,
	## Defense.
	DEF = 3,
	## Resistance.
	RES = 4,
	## Constitution.
	CON = 5,
	## Movement.
	MOV = 6,
}

## A combat permission: a yes or no answer, where any denial beats any grant. Values live in this
## class's permission block (3000 to 3999). [b]Append only[/b], with explicit values.
enum Permission {
	## May counter when the weapon's range covers the distance. Allowed by default; denied while
	## holding a staff.
	CAN_COUNTER = 3000,
	## May be shoved. Allowed by default; the Unshovable trait denies it, so no grant can cancel it.
	CAN_BE_SHOVED = 3001,
	## May spend the remaining movement after acting (Skirmisher). Off by default.
	MAY_MOVE_AFTER_ACTING = 3002,
	## Swaps weapons for free once per unit turn, before acting (Sidearm). Off by default.
	FREE_WEAPON_SWAP = 3003,
	# ASSUMPTION: the name stays, documented as retired (as PARRY), not removed with only the
	# number noted; awaiting confirmation.
	## Retired: nothing grants or reads it, and its number is never reused, so a saved modifier on
	## it can't change meaning. Off by default.
	SKIP_MITIGATION_ON_CRIT = 3004,
	## Opens a chest or door with a Lockpick (the Thief's innate grant). Denied by default.
	CAN_PICK_LOCKS = 3005,
	## May gain Block ([method EffectEngine.gain_block]). Allowed by default; Haunted denies it to
	## one unit for a turn, and a denied gain does nothing, records nothing and fires nothing.
	CAN_GAIN_BLOCK = 3006,
	## Loots as an enemy: opens a chest with no key and searches a searchable, carrying what it
	## takes until defeated (the Cutthroat's innate grant; [method MapObjects.is_looter]). Denied
	## by default. Player units loot without it.
	CAN_LOOT = 3007,
	## Its Curse is a Hex Storm: a hit's Stance loss reaches every unit within 2 tiles of the
	## target, not only those beside it (the Hex Matron's signature move grants it for its next
	## attack). Denied by default.
	HEX_STORM = 3008,
	## Works map objects as the Sapper does ([method MapObjects.works_objects]): among enemies, only
	## a unit with it pulls levers, douses Braziers, takes Passages and sets off powder kegs (a keg
	## from beside it, with no attack); once per turn, using an object doesn't take its action
	## ([method MapObjects.is_free_use]). The Sapper's Sabotage grants it. Denied by default.
	WORKS_OBJECTS = 3009,
	## Smash: armor and Block absorb at most half their value against this unit's hits and spend 2
	## per point absorbed. A Power weapon in hand counts as a grant
	## ([method WeaponProfile.has_rule]).
	SMASH = 3010,
	## Slip: once per exchange, this unit's hit that doesn't reach HP still costs the target 1
	## Stance. A Nimble weapon in hand counts as a grant.
	SLIP = 3011,
	## Steadfast: this unit loses at most [constant Key.STANCE_LOSS_CAP] Stance per exchange. A
	## Balance weapon in hand counts as a grant.
	STEADFAST = 3012,
	## Smash halves this unit's armor and Block. Allowed by default; denying it refuses Smash.
	CAN_BE_SMASHED = 3013,
	## Counters while Exposed, which Off-balance otherwise forbids. Off by default.
	CAN_COUNTER_WHILE_EXPOSED = 3014,
}

## The value key of each [enum Stat]; MOV is [constant MOVEMENT].
const STAT_KEYS: Dictionary[int, int] = {
	Stat.HP: Key.HP,
	Stat.MGT: Key.MGT,
	Stat.SPD: Key.SPD,
	Stat.DEF: Key.DEF,
	Stat.RES: Key.RES,
	Stat.CON: Key.CON,
	Stat.MOV: Key.MOVEMENT,
}

## The stat number a permanent Hit change records as its [constant CombatFact.Kind.STAT_CHANGED]
## key (a Hit stat booster or ingredient; items.md, Stat boosters). Hit is no [enum Stat]: it has
## no base and no growth, so per-stat keys never name it. Set apart from the [enum Stat] values,
## so an appended stat never collides with it.
const HIT_STAT: int = 100

## The value key of each stat number a permanent change can raise ([ChangeBaseStat] in its base
## mode): every [enum Stat]'s, and Hit's ([constant HIT_STAT]).
const PERMANENT_KEYS: Dictionary[int, int] = {
	Stat.HP: Key.HP,
	Stat.MGT: Key.MGT,
	Stat.SPD: Key.SPD,
	Stat.DEF: Key.DEF,
	Stat.RES: Key.RES,
	Stat.CON: Key.CON,
	Stat.MOV: Key.MOVEMENT,
	HIT_STAT: Key.HIT,
}

## The base of each key a unit has without one being set; keys not listed start at 0.
## Effectiveness is [code]EffectiveModifier = 3[/code] (game-vision.md, Damage;
## [code]Godot_FE[/code] ×3); a shove pushes 1 tile (game-vision.md, Shove: "1 tile by default");
## Steadfast loses at most 1 Stance per exchange (profiles-and-defense.md).
const DEFAULT_BASES: Dictionary[int, float] = {
	Key.EFFECTIVE_MODIFIER: 3.0,
	Key.SHOVE_DISTANCE: 1.0,
	Key.STANCE_LOSS_CAP: 1.0,
}

## Rounding of each key; keys not listed round [constant ValueBreakdown.HALF_UP].
const ROUNDING: Dictionary[int, int] = {}

## Keys whose value is an enum value, not a number: only replace-base and fixed modifiers apply.
const ENUM_KEYS: Array[int] = [Key.DAMAGE_TYPE]

## Game-rule lower bounds, applied after every modifier: a refresh restores at least 1 Stance
## (game-vision.md, Stance and Exposure), and armor, the Steadfast cap and kept Block never go
## below 0.
const RULE_MIN: Dictionary[int, float] = {
	Key.ARMOR: 0.0,
	Key.STANCE_LOSS_CAP: 0.0,
	Key.REFRESH_STANCE: 1.0,
	Key.REFRESH_KEPT_BLOCK: 0.0,
}

## Game-rule upper bounds, applied after every modifier. None.
const RULE_MAX: Dictionary[int, float] = {}

## The answer of each permission that no modifier grants or denies.
const PERMISSION_DEFAULTS: Dictionary[int, bool] = {
	Permission.CAN_COUNTER: true,
	Permission.CAN_BE_SHOVED: true,
	Permission.MAY_MOVE_AFTER_ACTING: false,
	Permission.FREE_WEAPON_SWAP: false,
	Permission.SKIP_MITIGATION_ON_CRIT: false,
	Permission.CAN_PICK_LOCKS: false,
	Permission.CAN_GAIN_BLOCK: true,
	Permission.CAN_LOOT: false,
	Permission.HEX_STORM: false,
	Permission.WORKS_OBJECTS: false,
	Permission.SMASH: false,
	Permission.SLIP: false,
	Permission.STEADFAST: false,
	Permission.CAN_BE_SMASHED: true,
	Permission.CAN_COUNTER_WHILE_EXPOSED: false,
}
