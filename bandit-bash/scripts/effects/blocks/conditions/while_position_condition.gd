# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     while_position_condition.gd
# Author:
# Created:  October 26, 2026
# Modified: November 29, 2026
# ==============================================================================

@tool
class_name WhilePositionCondition
extends EffectCondition
## Passes while this unit's position or movement fits: at maximum range, at range N or more,
## moved N+ tiles, hasn't moved, no ally closer to an enemy, adjacent to or within N tiles of a
## unit, adjacent to another player's unit, its opponent beside another of its allies.
##
## Terms follow effect-triggers.md, Position and movement: adjacent means the four orthogonal
## neighbors; "within N tiles" is grid distance, ignoring walls and terrain, the only effect
## distance (combat map plan, question 12). Checked live. Never matches across parallel maps.
##
## @tutorial(Effect triggers): docs/design/effect-triggers.md

## The position test. Saved as an int: [b]append only[/b].
enum Kind {
	## The opponent is at the far end of this unit's weapon range.
	AT_MAXIMUM_RANGE = 0,
	## This unit moved at least [member tiles] tiles during its current turn.
	MOVED_AT_LEAST = 1,
	## This unit has moved 0 tiles this turn.
	HAS_NOT_MOVED = 2,
	## No ally of this unit is closer to its nearest enemy than this unit is; a tie still counts.
	NO_ALLY_CLOSER_TO_ENEMY = 3,
	## A unit of [member side] is on an orthogonally neighboring tile.
	ADJACENT_TO = 4,
	## A unit of [member side] is within [member tiles] tiles by grid distance.
	WITHIN = 5,
	## The opponent is [member tiles] or more tiles away, by the attack's distance: "Hit dealt at
	## range 2 or more" (the Simple Quiver). Fails outside an attack.
	RANGE_AT_LEAST = 6,
	## A friendly unit controlled by another seat is on an orthogonally neighboring tile: "adjacent
	## to a unit of another player" (Brothers in Arms). Never passes in solo.
	ADJACENT_TO_OTHER_PLAYER = 7,
	## A unit of [member side], other than this unit, stands on a tile orthogonally beside the
	## opponent: "while the target is adjacent to another ally of this unit" (the Goblin's
	## Flank). Fails outside an attack.
	OPPONENT_ADJACENT_TO = 8,
}

## The position test.
@export var kind: Kind = Kind.AT_MAXIMUM_RANGE

## Tiles for [constant MOVED_AT_LEAST], [constant WITHIN] and [constant RANGE_AT_LEAST]; ignored
## by the other kinds.
##
## [b]Units:[/b] tiles. [b]1 with WITHIN:[/b] the same as adjacent. [b]1 with RANGE_AT_LEAST:[/b]
## any attack.
@export_range(0, 99) var tiles: int = 1

## Which units count for [constant ADJACENT_TO], [constant WITHIN] and
## [constant OPPONENT_ADJACENT_TO], relative to this unit; ignored by the others.
@export var side: EffectTerms.UnitSide = EffectTerms.UnitSide.ALLY


func describe() -> String:
	match kind:
		Kind.AT_MAXIMUM_RANGE:
			return "while at maximum range"
		Kind.MOVED_AT_LEAST:
			return "while this unit moved %d+ tiles this turn" % [tiles]
		Kind.HAS_NOT_MOVED:
			return "while it hasn't moved this turn"
		Kind.NO_ALLY_CLOSER_TO_ENEMY:
			return "while no ally is closer to an enemy than this unit"
		Kind.ADJACENT_TO:
			return "while adjacent to %s" % [_side_noun()]
		Kind.WITHIN:
			var unit_word: String = "tile" if tiles == 1 else "tiles"
			return "while within %d %s of %s" % [tiles, unit_word, _side_noun()]
		Kind.RANGE_AT_LEAST:
			return "while at range %d or more" % [tiles]
		Kind.ADJACENT_TO_OTHER_PLAYER:
			return "while adjacent to a unit of another player"
		Kind.OPPONENT_ADJACENT_TO:
			return "while the opponent is adjacent to %s of this unit" % [_other_noun()]
	return "while in position"


func test(ctx: EffectContext) -> bool:
	var engine: EffectEngine = ctx.engine
	var unit_id: String = ctx.subject_id
	if not engine.state.has_unit(unit_id):
		return false
	match kind:
		Kind.AT_MAXIMUM_RANGE:
			if ctx.opponent_of(unit_id).is_empty():
				return false
			return ctx.distance == engine.stats(unit_id).get_int(CombatValue.Key.RANGE_MAX, ctx)
		Kind.MOVED_AT_LEAST:
			return engine.state.tiles_moved(unit_id) >= tiles
		Kind.HAS_NOT_MOVED:
			return engine.state.tiles_moved(unit_id) == 0
		Kind.NO_ALLY_CLOSER_TO_ENEMY:
			return _no_ally_closer(engine, unit_id)
		Kind.ADJACENT_TO:
			return _any_near(engine, unit_id, 1)
		Kind.WITHIN:
			return _any_near(engine, unit_id, tiles)
		Kind.RANGE_AT_LEAST:
			if ctx.opponent_of(unit_id).is_empty():
				return false
			return ctx.distance >= tiles
		Kind.ADJACENT_TO_OTHER_PLAYER:
			return _next_to_other_seat(engine, unit_id)
		Kind.OPPONENT_ADJACENT_TO:
			return _beside_opponent(engine, unit_id, ctx.opponent_of(unit_id))
	return false


func _side_noun() -> String:
	match side:
		EffectTerms.UnitSide.ALLY:
			return "an ally"
		EffectTerms.UnitSide.ENEMY:
			return "an enemy"
	return "a unit"


# _side_noun() for a unit other than this one: "another ally", "an enemy", "another unit".
func _other_noun() -> String:
	match side:
		EffectTerms.UnitSide.ALLY:
			return "another ally"
		EffectTerms.UnitSide.ENEMY:
			return "an enemy"
	return "another unit"


# Whether a unit of `side` (relative to unit_id), neither unit_id nor the opponent, stands next to
# the opponent. A map object has no side, so it never counts as an ally or an enemy.
func _beside_opponent(engine: EffectEngine, unit_id: String, opponent: String) -> bool:
	if not engine.state.has_unit(opponent):
		return false
	var own_side: CombatFact.CombatSide = engine.state.side_of(unit_id)
	for other: String in engine.state.unit_ids():
		if other == unit_id or other == opponent:
			continue
		if not engine.matches_side(own_side, other, side):
			continue
		if engine.tile_distance(opponent, other) == 1:
			return true
	return false


# Whether a unit of `side` (relative to unit_id) is within `reach` tiles by grid distance.
func _any_near(engine: EffectEngine, unit_id: String, reach: int) -> bool:
	var own_side: CombatFact.CombatSide = engine.state.side_of(unit_id)
	for other: String in engine.state.unit_ids():
		if other == unit_id or not engine.matches_side(own_side, other, side):
			continue
		var steps: int = engine.tile_distance(unit_id, other)
		if steps >= 1 and steps <= reach:
			return true
	return false


# Whether a friendly unit of a seat other than unit_id's stands next to it. Enemies and objects have
# no seat, so only player units count.
func _next_to_other_seat(engine: EffectEngine, unit_id: String) -> bool:
	var own_side: CombatFact.CombatSide = engine.state.side_of(unit_id)
	var own_seat: int = engine.state.seat_of(unit_id)
	for other: String in engine.state.unit_ids():
		var seat: int = engine.state.seat_of(other)
		if seat < 0 or seat == own_seat:
			continue
		if not engine.matches_side(own_side, other, EffectTerms.UnitSide.ALLY):
			continue
		if engine.tile_distance(unit_id, other) == 1:
			return true
	return false


func _no_ally_closer(engine: EffectEngine, unit_id: String) -> bool:
	var own: int = _nearest_enemy(engine, unit_id)
	# With no enemy on the map, no ally is closer, so the condition passes.
	if own < 0:
		return true
	var own_side: CombatFact.CombatSide = engine.state.side_of(unit_id)
	for ally: String in engine.state.unit_ids():
		if ally == unit_id:
			continue
		if not engine.matches_side(own_side, ally, EffectTerms.UnitSide.ALLY):
			continue
		var theirs: int = _nearest_enemy(engine, ally)
		if theirs >= 0 and theirs < own:
			return false
	return true


# Tile distance from unit_id to its nearest enemy, or -1 when it has none.
static func _nearest_enemy(engine: EffectEngine, unit_id: String) -> int:
	var own_side: CombatFact.CombatSide = engine.state.side_of(unit_id)
	var nearest: int = -1
	for other: String in engine.state.unit_ids():
		if not engine.matches_side(own_side, other, EffectTerms.UnitSide.ENEMY):
			continue
		var distance: int = engine.tile_distance(unit_id, other)
		if nearest < 0 or distance < nearest:
			nearest = distance
	return nearest
