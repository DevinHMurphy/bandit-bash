# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     395_battle_enemy_phase.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The enemy phase with an enemy's defender outlined: every unit waits, the turn ends, and playback
## is stepped until an enemy attacks, then paused for the shot and played out. Noted and skipped
## when no enemy attacks in the phase. The battle ends idle in the next player phase.[br]
## Needs: the battle screen open, idle in the player phase (380_battle_pause); 400_victory wins
## the battle from wherever it stands.

# Playback steps, a frame's worth each, the phase may take before an enemy attacks.
const MAX_STEPS: int = 1800


func run() -> bool:
	var view: BattleView = battle_view()
	var session: CombatSession = view.get_session()
	if session.is_finished:
		note("the battle has ended: no enemy phase shot")
		return true
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		session.submit(UnitTurnCommand.new(0, unit_id, UnitTurnCommand.Action.WAIT))
		session.resolve_next()
	session.submit(EndTurnCommand.new(0))
	session.resolve_next()
	var marked: bool = false
	for _step: int in MAX_STEPS:
		if view.get_act_mark() != null:
			marked = true
			break
		if view.is_settled():
			break
		view.advance(1.0 / 60.0)
	if marked:
		session.playback.pause()
		await frames(SETTLE_FRAMES)
		await capture("battle_enemy_defender")
		session.playback.resume()
	else:
		note("no enemy attacked this phase: no defender shot")
	settle(view)
	await frames(SETTLE_FRAMES)
	return true
