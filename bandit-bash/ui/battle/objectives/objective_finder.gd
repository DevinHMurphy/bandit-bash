# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_finder.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name ObjectiveFinder
extends RefCounted
## Where Find ([code]find_objective[/code], [BattleController]) takes the cursor: the tiles of what
## the objective marks, in order. Defeat the leader and the boss: each marked enemy still on the map,
## in [member HudViewModel.ObjectiveView.marked_left_ids] order. Seize and Defend: their tiles, in
## marker order. Rout and Survive mark nothing, so there is nowhere to go and Find's hint hides.[br]
## Cycling: from a target's tile the next one, wrapping; from anywhere else the first. Pure: reads
## the view and the state, changes neither.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md


## The tiles Find visits on [param session], in order; empty when the objective marks nothing.
static func targets(session: CombatSession) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var view: HudViewModel.ObjectiveView = HudViewModel.objective_view(session)
	if view == null:
		return tiles
	match view.objective:
		CombatMapDefinition.Objective.DEFEAT_LEADER, CombatMapDefinition.Objective.DEFEAT_BOSS:
			for unit_id: String in view.marked_left_ids:
				var tile: Vector2i = session.state.tile_of(unit_id)
				if tile != CombatFact.NO_TILE and not tiles.has(tile):
					tiles.append(tile)
		CombatMapDefinition.Objective.SEIZE:
			tiles.append_array(view.seize_tiles)
		CombatMapDefinition.Objective.DEFEND:
			tiles.append_array(view.defend_tiles)
	return tiles


## The tile Find takes the cursor to from [param from] on [param session]: the target after
## [param from] when it is one, wrapping, else the first; [constant CombatFact.NO_TILE] for none.
static func next_tile(session: CombatSession, from: Vector2i) -> Vector2i:
	var tiles: Array[Vector2i] = targets(session)
	if tiles.is_empty():
		return CombatFact.NO_TILE
	var at: int = tiles.find(from)
	return tiles[(at + 1) % tiles.size()] if at >= 0 else tiles[0]
