# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     foe_held_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/sessions/sessions_case_base.gd"
## A modifier held by the opponent across co-op maps, for tests/sessions/run_all.gd (commanders
## plan, CT19 Cases): seat 0's army effect "Exposed foes have -20 Hit against your units", built
## here since no content holds one, follows seat 0's unit sent to seat 1's map, so an Exposed foe
## there has -20 Hit against it, and its full Hit against seat 1's own unit beside it.
##
## Each map is its seat's fixture map with a Drengr at (0, 3); seat 1's also has a Brute at (3, 2)
## with Hit 80. Seat 0 wins its map and sends its Drengr to seat 1's, as a real send does.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "sessions"

const PLAYER_TILE: Vector2i = Vector2i(0, 3)
const ENEMY_TILE: Vector2i = Vector2i(3, 2)

# The heirloom's owner, who sends, and the teammate whose map the unit lands on.
const OWNER: int = 0
const TEAMMATE: int = 1

# The foe's Hit before the effect, and the effect's cut on an Exposed foe.
const FOE_HIT: float = 80.0
const CLAN_HIT: int = 20


func run() -> void:
	_run(_test_sent_unit_keeps_it)


# The Brute's Hit on the sent unit and on the teammate's own unit, unbroken and then Exposed.
func _test_sent_unit_keeps_it() -> bool:
	var battle: Battle = Battle.new(PackedInt32Array([OWNER, TEAMMATE]))
	battle.set_up()
	battle.open()
	for seat: int in [OWNER, TEAMMATE]:
		battle.add_unit(seat, "Drengr", PLAYER, seat, PLAYER_TILE)
	var brute: String = battle.add_unit(TEAMMATE, "Brute", ENEMY, -1, ENEMY_TILE)
	var home: CombatSession = battle.encounter.session_of_seat(OWNER)
	home.engine.register(battle.army_effect(OWNER, _foe_held_cut()))
	var map: CombatSession = battle.encounter.session_of_seat(TEAMMATE)
	for session: CombatSession in battle.encounter.get_sessions():
		session.open_battle()
	map.engine.set_base(brute, CombatValue.Key.HIT, FOE_HIT)

	var sent: String = _land_send(battle, home, map.session_id)
	var teammates: Array[String] = _units_of(map, TEAMMATE)
	var own: String = "" if teammates.is_empty() else teammates[0]
	if sent.is_empty() or own.is_empty() or not map.state.has_unit(sent):
		_check("foe-held across maps: the sent unit landed beside the teammate's", false, (
				"%s %s" % [sent, own]
		))
		return true
	var before: Array[int] = [_hit(map, brute, sent), _hit(map, brute, own)]
	map.state.set_stance(brute, 0)
	var after: Array[int] = [_hit(map, brute, sent), _hit(map, brute, own)]
	_check("foe-held across maps: an Exposed foe has -20 Hit on the sent unit only", (
			after[0] == before[0] - CLAN_HIT and after[1] == before[1]
	), "before %s, after %s" % [before, after])
	_check("foe-held across maps: no diagnostics", map.engine.diagnostics.is_empty(), (
			" | ".join(map.engine.diagnostics)
	))
	return true


# Always, Your Unit: while the opponent is Exposed, -CLAN_HIT Hit held by the opponent.
func _foe_held_cut() -> EffectDefinition:
	var exposed: WhileStateCondition = WhileStateCondition.new()
	exposed.state = WhileStateCondition.State.EXPOSED
	exposed.subject = WhileStateCondition.Subject.OPPONENT
	var cut: ModifyValue = ModifyValue.new()
	cut.key = CombatValue.Key.HIT
	cut.value = -float(CLAN_HIT)
	cut.holder = ModifyValue.Holder.OPPONENT
	var effect: EffectDefinition = EffectDefinition.new()
	effect.id = "exposed_foes_hit"
	effect.scope = EffectTerms.Scope.YOUR_UNIT
	effect.conditions = [exposed]
	effect.operations = [cut]
	return effect


# Wins home's map and sends its first unit of seat OWNER to the map to_session_id, landed there at
# once. Returns the unit's id; empty when it had none.
func _land_send(battle: Battle, home: CombatSession, to_session_id: int) -> String:
	battle.encounter.submit(EndMapFixture.new(), home.session_id)
	battle.encounter.resolve_queued()
	var units: Array[String] = _units_of(home, OWNER)
	if units.is_empty():
		return ""
	battle.encounter.send_unit(units[0], home.session_id, to_session_id, CombatFact.NO_TILE)
	battle.encounter.deliver_arrivals(to_session_id)
	battle.encounter.get_session(to_session_id).flush("arrived")
	return units[0]


# attacker_id's Hit on defender_id on session's map, as an exchange it starts reads it.
func _hit(session: CombatSession, attacker_id: String, defender_id: String) -> int:
	var ctx: EffectContext = ExchangeResolver.context(
			session.engine, session.state, attacker_id, defender_id, attacker_id, 0
	)
	return ExchangeResolver.hit_chance(session.engine, session.state, ctx)


func _units_of(session: CombatSession, seat: int) -> Array[String]:
	var found: Array[String] = []
	for unit_id: String in session.state.units_of(PLAYER):
		if session.state.seat_of(unit_id) == seat:
			found.append(unit_id)
	return found
