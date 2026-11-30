# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     enemy_plan.gd
# Author:
# Created:  October 30, 2026
# Modified: November 29, 2026
# ==============================================================================

class_name EnemyPlan
extends RefCounted
## One enemy's turn as the AI rates it: where it ends, what it does there, to whom, and the
## numbers each rating step compares ([EnemyAI]; enemies and AI plan, question 7).
##
## [method is_better_than] compares two plans step by step in [enum Step] order and stops at the
## first difference, so [member decided_by] names the step a player can read the choice from: the
## kill, the target rule, the damage share, the terrain. Every key is a number the forecast panel
## or the map shows. The target rule only compares one enemy's own options: two enemies' rules
## measure different things, so the turn order ([method EnemyAI.next_plan]) skips that step.[br]
## Plain data, built by [EnemyAI] only; [method to_command] gives the turn it plans.
##
## @tutorial(Enemies and AI plan): docs/plans/2026-10-30-enemies-and-ai.md

## What the plan does, which also orders plans of different kinds: a looter's loot (and a
## Saboteur's object use, [method action_rank]) first, then attacks, staves, object uses, moves and
## a plain Wait ([constant Step.ACTION]). A kill is compared before the kind, so only a kill beats
## looting. Append only.
enum Kind {
	## Attacks [member target_id] from [member tile].
	ATTACK = 0,
	## Uses its heal staff on [member target_id] from [member tile].
	STAFF = 1,
	## Walks toward [member target_id], the nearest foe by path cost, and waits.
	ADVANCE = 2,
	## Walks to a tile and waits: Support with nobody to heal, near its allies where the fewest
	## player units can attack it; or a Stonelet taking its place beside its back-line ally.
	REGROUP = 3,
	## Waits where it stands: no option, or no enemy class to play.
	WAIT = 4,
	## A looter (a Cutthroat) opens the chest or searches the searchable [member target_id] on
	## [member tile], denying its contents to the player ([method MapObjects.use]).
	LOOT = 5,
	## Uses the map object [member target_id] from [member tile]: pulls a lever to seal the
	## objective's route, douses a lit Brazier whose light covers a player unit, sets off a powder
	## keg or takes a Passage; a Sapper's [member follow_up] then acts from where that leaves it.
	USE_OBJECT = 6,
}

## The rating steps, in the order they are compared, except [constant ALLIES_BESIDE]: appended,
## it comes right after [constant PROGRESS]. Each names what the player sees decide it.
enum Step {
	## The plan had nothing to beat.
	ONLY_OPTION = 0,
	## (a) It defeats a player unit if its hits land: its target, or another by splash.
	KILL = 1,
	## (a) Among kills, the higher chance that those hits land.
	KILL_CHANCE = 2,
	## Its [enum Kind]: loot, then attacks, staves, object uses, moves, Wait.
	ACTION = 3,
	## (b) The behavior's target rule. Same enemy only.
	TARGET_RULE = 4,
	## (c) Expected damage as a share of the target's maximum HP.
	VALUE = 5,
	## Support: fewer player units can attack the end tile next phase.
	SAFETY = 6,
	## Support regrouping: nearer its allies.
	PACK = 7,
	## Advancing: less path cost left to a tile it could attack its foe from.
	PROGRESS = 8,
	## (d) The end tile's terrain: avoid ÷ 50 + DEF + RES.
	TERRAIN = 9,
	## (e) Less path cost to the end tile.
	PATH_COST = 10,
	## (e) The end tile first in row-major order (row, then column).
	TILE_ORDER = 11,
	## (e) The target's id first in string order.
	TARGET_ORDER = 12,
	## The weapon in hand before the stowed one.
	WEAPON_ORDER = 13,
	## The acting enemy's id first in string order; two enemies never end on one tile, so this
	## only separates plans built on different boards.
	ACTOR_ORDER = 14,
	## A Hound or a Warcaller advancing: more allies beside the end tile, its pack moving together.
	ALLIES_BESIDE = 15,
}

## The enemy whose turn it is.
var actor_id: String = ""

## What it does.
var kind: Kind = Kind.WAIT

## The behavior it played, after the darkness switch ([method EnemyAI.decide]).
var behavior: EnemyClassDefinition.Behavior = EnemyClassDefinition.Behavior.AGGRESSIVE

## The target rule it played, from [constant ContentIds.TARGET_RULES]; empty for an enemy with no
## enemy class.
var target_rule_id: String = ""

## The unit it attacks, heals or advances on (a powder keg's object id when it attacks one); the
## user itself for a range-0 staff; the object for [constant Kind.LOOT] and
## [constant Kind.USE_OBJECT]; empty for [constant Kind.REGROUP] and [constant Kind.WAIT].
var target_id: String = ""

## The weapon an attack names: empty for the one in hand, the stowed one for a free Sidearm swap.
var weapon_id: String = ""

## The tiles it walks, starting on its own tile ([member UnitTurnCommand.path]); empty when it
## stays.
var path: Array[Vector2i] = []

## The tile it ends on and acts from.
var tile: Vector2i = CombatFact.NO_TILE

## Movement cost of [member path].
var path_cost: int = 0

## Whether [member tile] is flooded by the darkness.
var is_flooded: bool = false

## (a) Whether a player unit is defeated in the forecast, where every hit lands: its target, or
## another by splash such as Cleave. [member forecast]'s units name who falls; its own side's
## losses never count.
var is_kill: bool = false

## (a) The chance every one of its attacks in that forecast lands; 0 for no kill.
var kill_chance: float = 0.0

## (b) The target rule's measure of [member target_id], or of [member tile] for a rule about
## where it stands (the allies beside a Warcaller's attack); lower is better. Each rule's number
## is set in [method EnemyAI.decide], such as the path cost to the nearest tile it attacks from.
var target_rule_key: float = 0.0

## (c) Expected damage ÷ the target's maximum HP, capped at 1, × 100, or × 150 when the enemy
## takes no damage back ([constant EnemyAI.VALUE_WEIGHT]); 0 for anything but an attack.
var value: float = 0.0

## Support: player units that could attack [member tile] next phase; 0 for other behaviors.
var safety: int = 0

## Support regrouping: tile distance from [member tile] to every ally, summed; 0 otherwise.
var pack: int = 0

## Advancing: path cost left from [member tile] to a tile it could attack its foe from. A
## Stonelet short of its back-line ally: the cost left to a tile beside that ally.
var progress: int = 0

## A Hound or a Warcaller advancing: allies on the four tiles beside [member tile]; 0 for every
## other plan.
var allies_beside: int = 0

## (d) The terrain of [member tile]: avoid ÷ 50 + DEF + RES ([method EnemyAI.terrain_rating]).
var terrain: float = 0.0

## 0 for the weapon in hand, 1 for the stowed one.
var weapon_order: int = 0

## The step that made it beat the enemy's best option on another target or of another kind: why
## this target. When every option shares both, its next-best option: why this tile.
var decided_by: Step = Step.ONLY_OPTION

## The preview it was rated on ([CombatForecast]); null for a move or a Wait.
var forecast: CombatForecast.Forecast = null

## Whether it is the second move after acting ([method EnemyAI.decide_second_move]): an
## [constant Kind.ADVANCE] walks as [constant UnitTurnCommand.Action.MOVE], and a Wait ends the
## pending move.
var is_second_move: bool = false

## A Saboteur's object use: the player units it catches, its target rule's measure. A keg's blast
## (chains included) the units it damages, a Brazier's light the units in it, a lever the units
## whose route to the objective it lengthens; 0 for a Passage and every other plan.
var caught: int = 0

## Every unit an object use defeats, any side (a keg's blast, kegs included), in state order;
## empty for every other plan. A plan with [member forecast] names its losses there.
var object_defeats: PackedStringArray = []

## The action a free object use leaves it ([method MapObjects.is_free_use]): an attack, or an object
## used as its action after a Passage, decided from where the use leaves it on the board after it.
## Null when it waits after, or the use isn't free. [member is_kill], [member kill_chance] and
## [member value] count it.
var follow_up: EnemyPlan = null


## The turn this plan takes, as the enemy side sends it: seat -1.
func to_command() -> UnitTurnCommand:
	var action: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT
	var command_target: String = ""
	if is_second_move:
		# Typed, not a bare [] in a ternary: an untyped Array fails the constructor's
		# Array[Vector2i] at runtime, and the command comes back null.
		var walk: Array[Vector2i] = []
		if kind == Kind.ADVANCE and not path.is_empty():
			action = UnitTurnCommand.Action.MOVE
			walk = path
		return UnitTurnCommand.new(-1, actor_id, action, "", walk)
	if kind == Kind.ATTACK:
		action = UnitTurnCommand.Action.ATTACK
		command_target = target_id
	elif kind == Kind.STAFF:
		action = UnitTurnCommand.Action.STAFF
		# A range-0 staff names no target; the command fills in the user.
		command_target = "" if target_id == actor_id else target_id
	elif kind == Kind.LOOT or kind == Kind.USE_OBJECT:
		action = UnitTurnCommand.Action.USE_OBJECT
		command_target = target_id
	var command: UnitTurnCommand = UnitTurnCommand.new(-1, actor_id, action, command_target, path)
	command.weapon_id = weapon_id
	return command


## Whether this plan rates above [param other], step by step in [enum Step] order. The target
## rule counts only between plans of the same enemy.
func is_better_than(other: EnemyPlan) -> bool:
	return _compare(other) > 0


## The first step at which this plan and [param other] differ; [constant Step.ONLY_OPTION] when
## they rate equal or [param other] is null.
func deciding_step(other: EnemyPlan) -> Step:
	if other == null:
		return Step.ONLY_OPTION
	return absi(_compare(other)) as Step


# The first differing step, positive when this plan wins it and negative when other does; 0 when
# every step ties.
func _compare(other: EnemyPlan) -> int:
	if is_kill != other.is_kill:
		return Step.KILL if is_kill else -Step.KILL
	if kill_chance != other.kill_chance:
		return Step.KILL_CHANCE if kill_chance > other.kill_chance else -Step.KILL_CHANCE
	var rank: int = action_rank()
	var other_rank: int = other.action_rank()
	if rank != other_rank:
		return Step.ACTION if rank < other_rank else -Step.ACTION
	if actor_id == other.actor_id and target_rule_key != other.target_rule_key:
		return (
				Step.TARGET_RULE if target_rule_key < other.target_rule_key
				else -Step.TARGET_RULE
		)
	if value != other.value:
		return Step.VALUE if value > other.value else -Step.VALUE
	if safety != other.safety:
		return Step.SAFETY if safety < other.safety else -Step.SAFETY
	if pack != other.pack:
		return Step.PACK if pack < other.pack else -Step.PACK
	if progress != other.progress:
		return Step.PROGRESS if progress < other.progress else -Step.PROGRESS
	if allies_beside != other.allies_beside:
		return (
				Step.ALLIES_BESIDE if allies_beside > other.allies_beside
				else -Step.ALLIES_BESIDE
		)
	if terrain != other.terrain:
		return Step.TERRAIN if terrain > other.terrain else -Step.TERRAIN
	if path_cost != other.path_cost:
		return Step.PATH_COST if path_cost < other.path_cost else -Step.PATH_COST
	if tile != other.tile:
		return Step.TILE_ORDER if tile_precedes(tile, other.tile) else -Step.TILE_ORDER
	if target_id != other.target_id:
		return Step.TARGET_ORDER if target_id < other.target_id else -Step.TARGET_ORDER
	if weapon_order != other.weapon_order:
		return Step.WEAPON_ORDER if weapon_order < other.weapon_order else -Step.WEAPON_ORDER
	if actor_id != other.actor_id:
		return Step.ACTOR_ORDER if actor_id < other.actor_id else -Step.ACTOR_ORDER
	return 0


## Its place in [constant Step.ACTION], lower first: by [member kind], except a Saboteur's object
## use, which ranks with looting when it catches a player unit (objects first) and as its
## [member follow_up] when it catches none (a Passage taken to reach a foe or an object).
func action_rank() -> int:
	var is_saboteur: bool = behavior == EnemyClassDefinition.Behavior.SABOTEUR
	if kind == Kind.USE_OBJECT and is_saboteur:
		if caught > 0:
			return _kind_rank(Kind.LOOT)
		if follow_up != null:
			return follow_up.action_rank()
	return _kind_rank(kind)


## The tile order of (e): row, then column.
static func tile_precedes(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


# Advancing and regrouping are both moves and rank together. Looting ranks above attacks, so a
# Cutthroat takes a chest over any attack but a kill; object uses rank below staves, so an enemy
# pulls or douses only with nothing to attack or heal.
static func _kind_rank(of_kind: Kind) -> int:
	match of_kind:
		Kind.LOOT:
			return 0
		Kind.ATTACK:
			return 1
		Kind.STAFF:
			return 2
		Kind.USE_OBJECT:
			return 3
		Kind.ADVANCE, Kind.REGROUP:
			return 4
	return 5
