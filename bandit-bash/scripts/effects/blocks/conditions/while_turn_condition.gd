# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     while_turn_condition.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

@tool
class_name WhileTurnCondition
extends EffectCondition
## Passes on every Nth turn of the battle from a first one: "on odd turns", "on even turns", so
## two effects can take turns (the Warcaller's War Song and Blade Ward).
##
## Reads [method SandboxState.turn_number], which rises at each player Phase Start: a turn is a
## player phase and the enemy phase after it, so a hit in either phase of a turn passes alike, and
## the intent shown in the player phase holds for the enemy phase it previews. Before the first
## Phase Start (turn 0) it reads as turn 1. Checked live; tests no unit.
##
## @tutorial(Effect triggers): docs/design/effect-triggers.md

## How many turns apart it passes.[br]
## [b]Units:[/b] turns. [b]1:[/b] every turn from [member first]. [b]2:[/b] every other turn.
@export_range(1, 99) var every: int = 2

## The first turn it passes on, counted from 1.[br]
## [b]Units:[/b] turns. [b]1 with every 2:[/b] odd turns. [b]2 with every 2:[/b] even turns.
@export_range(1, 99) var first: int = 1


func describe() -> String:
	if every == 2 and first <= 2:
		return "on odd turns" if first == 1 else "on even turns"
	if every == 1:
		return "from turn %d" % [first]
	return "on turn %d and every %s turn after" % [first, EffectTerms.ordinal(every)]


func names_this_unit() -> bool:
	return false


## Whether the battle's current turn is [member first] or [member every] turns after it, any
## number of times.
func test(ctx: EffectContext) -> bool:
	var turn: int = maxi(ctx.engine.state.turn_number(), 1)
	return turn >= first and (turn - first) % maxi(every, 1) == 0
