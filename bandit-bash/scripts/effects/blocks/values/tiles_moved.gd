# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     tiles_moved.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

@tool
class_name TilesMoved
extends ValueSource
## The tiles the effect's owner moved this turn: "+1 Attack × the tiles this unit moved this turn"
## (the Hakkapel's Charge).
##
## Read live from the battle state ([method SandboxState.tiles_moved]), as
## [constant WhilePositionCondition.Kind.MOVED_AT_LEAST] reads it: path steps of its own walks,
## never a shove or a swap, and 0 outside its own side's phase. A forecast and the AI walk the
## planned path first, so they read the same count the real exchange does.
##
## @tutorial(Effect triggers): docs/design/effect-triggers.md


func describe() -> String:
	return "the tiles this unit moved this turn"


## The owner's tiles moved this turn; 0 when it has left the battle.
func evaluate(ctx: EffectContext) -> float:
	var unit_id: String = ctx.owner_unit_id()
	var state: SandboxState = ctx.engine.state
	if unit_id.is_empty() or state == null or not state.has_unit(unit_id):
		return 0.0
	return float(state.tiles_moved(unit_id))
