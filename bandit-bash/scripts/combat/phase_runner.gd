# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     phase_runner.gd
# Author:
# Created:  October 28, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name PhaseRunner
extends RefCounted
## The turn loop of one map: Phase Start and Phase End for each side, the enemy phase as one
## command, and the [CombatHooks] other plans register into.
##
## [method open_battle] starts turn 1, or the opening swap window first ([method start]). A turn is
## one player phase, then one enemy phase; the turn rises at the player Phase Start. The last
## seat's [method end_turn] resolves the rest of the turn as one command; every step ends with
## [method end_step]. An action records no Unit Turn End; its side's Phase End records one.[br]
## [b]A frozen co-op map:[/b] one with no player unit left is held at its next player Phase Start
## once the phase in progress finishes (at once for one emptied mid-phase: [method end_step],
## [method after_seat_left]), and runs nothing until arrivals land ([method resume]). Solo maps
## never freeze. Pure rules code, main thread only: it never awaits and records every change.
##
## @todo: TOD-001 - a later rule could let the darkness keep rising on a frozen map, at the hold.
## @tutorial(Combat core plan): docs/plans/2026-10-26-combat-core.md
## @tutorial(Co-op combat plan): docs/plans/2026-11-20-coop-combat.md

## How many commands the [constant CombatHooks.Hook.ENEMY_COMMANDS] hook may give per enemy on the
## map at the enemy Phase Start: its action, and a second move after acting or a free object use
## before it (no class has both). More is an AI fault, reported as a diagnostic, and the side's
## turns end.
const ENEMY_COMMANDS_PER_UNIT: int = 2


## Opens the battle on [param session] once its army is deployed. When any of [param swap_seats]
## (the seats whose opening-swap setting is on) has units on the map, opens the opening swap
## window instead ([member MapState.opening_swap_open], [member CombatState.seats_to_start]) and
## records nothing; turn 1 waits for their Start commands ([method start]). Otherwise runs turn
## 1's player Phase Start, then the step's end. Records outside any command; the caller flushes
## the batch.
static func open_battle(
		session: CombatSession, swap_seats: PackedInt32Array = PackedInt32Array()
) -> void:
	var waiting: PackedInt32Array = []
	for seat: int in seats_with_units(session):
		if swap_seats.has(seat):
			waiting.append(seat)
	if not waiting.is_empty():
		session.state.seats_to_start = waiting
		session.state.map.opening_swap_open = true
		return
	_phase_start(session, CombatFact.CombatSide.PLAYER)
	end_step(session)


## [param seat]'s Start in the opening swap window, recorded
## ([constant CombatFact.Kind.SEAT_STARTED]) so mirrors follow it. When no seat is left to start,
## closes the window and runs turn 1's player Phase Start, so position effects read the tiles after
## every swap. The session ends the step ([method CombatSession.resolve_next]).
static func start(session: CombatSession, seat: int) -> void:
	var state: CombatState = session.state
	var index: int = state.seats_to_start.find(seat)
	if index >= 0:
		state.seats_to_start.remove_at(index)
	_record_seat(session, CombatFact.Kind.SEAT_STARTED, seat)
	if not state.seats_to_start.is_empty():
		return
	_open_turn_one(session)


## Ends [param seat]'s turn in the player phase, recorded ([constant CombatFact.Kind.TURN_ENDED])
## so mirrors follow it. When every seat with units on the map has ended, resolves the rest of the
## turn as one command: player Phase End, the enemy phase and the next player Phase Start. The
## session ends the last step ([method CombatSession.resolve_next]).
static func end_turn(session: CombatSession, seat: int) -> void:
	session.state.ended_seats.append(seat)
	_record_seat(session, CombatFact.Kind.TURN_ENDED, seat)
	if not seats_to_end(session).is_empty():
		return
	_finish_turn(session)


## Moves [param session]'s map on once a seat's last unit has left it ([CombatEncounter]) and the
## seat is out of its seats to start and to end: an opening swap window nobody is left to start
## closes into turn 1, and a player phase with no seat left to end (none, on a map left empty) runs
## the rest of the turn as the last End Turn does, so an emptied map freezes. Otherwise changes
## nothing. Records outside any command and ends the step; the caller sends the batch.
static func after_seat_left(session: CombatSession) -> void:
	var state: CombatState = session.state
	if session.is_finished:
		return
	if state.map.opening_swap_open:
		if state.seats_to_start.is_empty():
			_open_turn_one(session)
			end_step(session)
		return
	if (
			state.phase_side != CombatFact.CombatSide.PLAYER
			or state.is_phase_ended
			or not seats_to_end(session).is_empty()
	):
		return
	_finish_turn(session)
	end_step(session)


## Runs the player Phase Start that frozen [param session] is held at, then the step's end: units
## on their way land ([constant CombatHooks.Hook.ARRIVALS]), and with a player unit then on the map
## its turn rises and it goes on. Call it between steps once a unit is sent there
## ([CombatEncounter]). It records outside any command, so the caller sends the batch
## ([method CombatSession.flush]).
## Returns whether the Phase Start ran: false, changing nothing, for a map that isn't frozen or
## still has no player unit after the arrivals.
static func resume(session: CombatSession) -> bool:
	var state: CombatState = session.state
	if (
			session.is_finished
			or state.phase_side != CombatFact.CombatSide.ENEMY
			or not state.is_phase_ended
			or not _is_held(session)
	):
		return false
	_phase_start(session, CombatFact.CombatSide.PLAYER)
	# Held again: no arrival landed, so the phase never started.
	if state.phase_side != CombatFact.CombatSide.PLAYER:
		return false
	end_step(session)
	return true


## The boundary from the player phase to the enemy phase on [param session]: the player Phase End
## ([constant CombatHooks.Hook.PHASE_END_EFFECTS] included) and its step's end, then the enemy
## Phase Start and its step's end ([method end_step]). [method end_turn] crosses it.
## [param sandbox]: a [Sandbox]'s engine copied from [param session]'s; when given, the boundary
## runs there through a stand-in session sharing [param session]'s hooks and setup, so every
## registration reads and changes only the sandbox ([Intents] foresees the enemy phase this way).
## Returns whether the combat goes on.
static func cross_to_enemy_phase(session: CombatSession, sandbox: EffectEngine = null) -> bool:
	var on: CombatSession = session if sandbox == null else _stand_in(session, sandbox)
	_phase_end(on, CombatFact.CombatSide.PLAYER)
	if not _end_crossing_step(on, sandbox):
		return false
	_phase_start(on, CombatFact.CombatSide.ENEMY)
	return _end_crossing_step(on, sandbox)


## Ends a resolution step: [constant CombatHooks.Hook.AFTER_STEP] in registration order, each
## followed by the drain. Skipped once the map's combat has ended. On a co-op map whose player
## phase the step left with no player unit, no seat can end its turn, so the rest of the turn runs
## here at once, as the last end turn runs it, and the map freezes at the next player Phase Start.
## Returns whether the combat goes on.
static func end_step(session: CombatSession) -> bool:
	if session.is_finished:
		return false
	for run: Callable in session.hooks.get_registered(CombatHooks.Hook.AFTER_STEP):
		run.call(session)
		session.engine.drain()
	if session.is_finished:
		return false
	var state: CombatState = session.state
	if (
			state.phase_side == CombatFact.CombatSide.PLAYER
			and not state.is_phase_ended
			and _is_held(session)
	):
		_finish_turn(session)
		# The next player Phase Start's own step: held there, or going on with the arrivals.
		return end_step(session)
	return true


## The seats of [param session] with units on its map that haven't ended their turn this player
## phase, ascending. The player phase ends when none is left.
static func seats_to_end(session: CombatSession) -> PackedInt32Array:
	var waiting: PackedInt32Array = []
	for seat: int in seats_with_units(session):
		if not session.state.ended_seats.has(seat):
			waiting.append(seat)
	return waiting


## The seats that have at least one player unit on [param session]'s map, ascending: its own
## seats' and those of units sent there from another map ([CombatEncounter]), which take their
## turn and end it there too. [member CombatSession.seats] stays the map's own.
static func seats_with_units(session: CombatSession) -> PackedInt32Array:
	var found: PackedInt32Array = []
	for unit_id: String in session.state.units_of(CombatFact.CombatSide.PLAYER):
		var seat: int = session.state.seat_of(unit_id)
		if seat >= 0 and not found.has(seat):
			found.append(seat)
	found.sort()
	return found


## The Block and Stance [param unit_id] has after its Phase Start refresh, as (Block, Stance): the
## Block it keeps ([constant CombatValue.Key.REFRESH_KEPT_BLOCK], at most what it has; 0 by
## default) and the Stance the refresh restores ([constant CombatValue.Key.REFRESH_STANCE]: its max
## Stance as the base, at least 1). The host's refresh and a mirror's [method CombatState.follow]
## both read it, so they agree.
static func refreshed(engine: EffectEngine, state: CombatState, unit_id: String) -> Vector2i:
	var sheet: StatSheet = engine.stats(unit_id)
	var kept: int = sheet.get_int(CombatValue.Key.REFRESH_KEPT_BLOCK)
	var stance: ValueBreakdown = DamagePipeline.value_with_base(
			engine,
			unit_id,
			CombatValue.Key.REFRESH_STANCE,
			sheet.get_value(CombatValue.Key.STANCE_MAX),
			"max Stance",
			null
	)
	return Vector2i(mini(state.get_block(unit_id), maxi(kept, 0)), stance.get_int())


# A session for cross_to_enemy_phase on sandbox: the sandbox's state and engine with session's
# hooks, map, setup, seats and commanders. Its own bus, playback and fact log are never used.
static func _stand_in(session: CombatSession, sandbox: EffectEngine) -> CombatSession:
	# NOTE: carries every session member a PHASE_END_EFFECTS, PHASE_START_EFFECTS,
	# TERRAIN_HEALING_ALLOWED or AFTER_STEP registration reads (KegBarrage reads run_seed); a
	# registration reading another needs a line here.
	var stand_in: CombatSession = CombatSession.new(
			session.session_id,
			session.seats,
			MapGrid.new(session.layout),
			sandbox.rolls,
			session.ids
	)
	var sandbox_state: CombatState = sandbox.state
	stand_in.state = sandbox_state
	stand_in.engine = sandbox
	stand_in.hooks = session.hooks
	stand_in.setup = session.setup
	stand_in.seat_setup = session.seat_setup
	stand_in.commander_ids = session.commander_ids.duplicate()
	stand_in.is_finished = session.is_finished
	stand_in.is_won = session.is_won
	stand_in.run_seed = session.run_seed
	return stand_in


# end_step for cross_to_enemy_phase. A stand-in has no observer on the sandbox, so it reads the
# combat's end from the sandbox's facts, as CombatSession's observer does.
static func _end_crossing_step(on: CombatSession, sandbox: EffectEngine) -> bool:
	var goes_on: bool = end_step(on)
	if sandbox == null:
		return goes_on
	for fact: CombatFact in sandbox.fact_log:
		if fact.kind == CombatFact.Kind.COMBAT_ENDED:
			on.is_finished = true
			on.is_won = fact.side == CombatFact.CombatSide.PLAYER
	return not on.is_finished


# Records kind (TURN_ENDED or SEAT_STARTED) for seat on session: no actor, the seat in amount.
static func _record_seat(session: CombatSession, kind: CombatFact.Kind, seat: int) -> void:
	var fact: CombatFact = CombatFact.new(kind)
	fact.amount = seat
	session.engine.record(fact)


# Closes session's opening swap window and runs turn 1's player Phase Start.
static func _open_turn_one(session: CombatSession) -> void:
	session.state.map.opening_swap_open = false
	_phase_start(session, CombatFact.CombatSide.PLAYER)


# The rest of the turn once the player phase is over: player Phase End and enemy Phase Start, each
# enemy's turn, enemy Phase End, each AFTER_ENEMY_PHASE registration as its own step (the darkness
# phase first), then the next player Phase Start, whose step the caller ends.
static func _finish_turn(session: CombatSession) -> void:
	if not cross_to_enemy_phase(session):
		return
	if not _enemy_turns(session):
		return
	_phase_end(session, CombatFact.CombatSide.ENEMY)
	if not end_step(session):
		return
	for run: Callable in session.hooks.get_registered(CombatHooks.Hook.AFTER_ENEMY_PHASE):
		session.engine.begin_step()
		run.call(session)
		session.engine.drain()
		if not end_step(session):
			return
	_phase_start(session, CombatFact.CombatSide.PLAYER)


# Phase Start, in order: (player only) ARRIVALS, where a frozen co-op map is held; each unit of the
# side refreshed (Block 0, Stance to its maximum); terrain healing; PHASE_START; UNIT_TURN_START
# for each unit in placement order (roster, then spawn); the drain; PHASE_START_EFFECTS; then, for
# the player side, INTENTS. A held map records nothing past its arrivals, and its phase side and
# turn stay as the enemy Phase End left them.
static func _phase_start(session: CombatSession, side: CombatFact.CombatSide) -> void:
	var state: CombatState = session.state
	var engine: EffectEngine = session.engine
	engine.begin_step()
	if side == CombatFact.CombatSide.PLAYER:
		for run: Callable in session.hooks.get_registered(CombatHooks.Hook.ARRIVALS):
			run.call(session)
		if _is_held(session):
			# TODO(TOD-001): a later rule could let the darkness keep rising on a frozen map; it
			# would hook in here.
			return
		state.turn += 1
		state.ended_seats.clear()
	state.phase_side = side
	state.is_phase_ended = false
	# A unit can be shoved once per phase, whichever side's phase it is.
	for unit_id: String in state.unit_ids():
		state.unit(unit_id).has_been_shoved = false

	var units: PackedStringArray = state.units_of(side)
	for unit_id: String in units:
		_refresh(engine, state, unit_id)
	for unit_id: String in units:
		_heal_on_terrain(session, unit_id)
	var started: CombatFact = CombatFact.new(CombatFact.Kind.PHASE_START)
	started.side = side
	started.amount = state.turn
	engine.record(started)
	for unit_id: String in state.units_of(side):
		var turn_start: CombatFact = CombatFact.new(CombatFact.Kind.UNIT_TURN_START, unit_id)
		turn_start.tile = state.tile_of(unit_id)
		engine.record(turn_start)
	engine.drain()
	for run: Callable in session.hooks.get_registered(CombatHooks.Hook.PHASE_START_EFFECTS):
		run.call(session, side)
		engine.drain()
	if side == CombatFact.CombatSide.PLAYER:
		for run: Callable in session.hooks.get_registered(CombatHooks.Hook.INTENTS):
			run.call(session)
			engine.drain()


static func _phase_end(session: CombatSession, side: CombatFact.CombatSide) -> void:
	var state: CombatState = session.state
	var engine: EffectEngine = session.engine
	engine.begin_step()
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.PHASE_END)
	ended.side = side
	engine.record(ended)
	for unit_id: String in state.units_of(side):
		var turn_end: CombatFact = CombatFact.new(CombatFact.Kind.UNIT_TURN_END, unit_id)
		turn_end.tile = state.tile_of(unit_id)
		engine.record(turn_end)
	# Phase End and Unit Turn End effects land before the PHASE_END_EFFECTS registrations.
	engine.drain()
	for run: Callable in session.hooks.get_registered(CombatHooks.Hook.PHASE_END_EFFECTS):
		run.call(session, side)
	engine.drain()
	engine.reach_boundary(EffectEngine.Boundary.PHASE_END)
	state.is_phase_ended = true


# Each enemy's turn, one step each. Returns whether the combat goes on.
static func _enemy_turns(session: CombatSession) -> bool:
	var state: CombatState = session.state
	var engine: EffectEngine = session.engine
	if not session.hooks.has_registered(CombatHooks.Hook.ENEMY_COMMANDS):
		for unit_id: String in state.units_of(CombatFact.CombatSide.ENEMY):
			if not state.has_unit(unit_id) or state.unit(unit_id).has_acted:
				continue
			engine.begin_step()
			state.wait(engine, unit_id)
			engine.drain()
			if not end_step(session):
				return false
		return true

	var limit: int = ENEMY_COMMANDS_PER_UNIT * state.units_of(CombatFact.CombatSide.ENEMY).size()
	for given: int in limit + 1:
		var command: Command = _next_enemy_command(session)
		if command == null:
			return true
		if given == limit:
			engine.diagnostics.append(
					"PhaseRunner: ENEMY_COMMANDS gave more than %d commands" % [limit]
			)
			return true
		var reason: String = _enemy_command_reason(session, command)
		if not reason.is_empty():
			engine.diagnostics.append(
					"PhaseRunner: enemy %s %s rejected - %s"
					% [command.get_label(), command.actor_id, reason]
			)
			continue
		engine.begin_step()
		command.resolve(session)
		engine.drain()
		if not end_step(session):
			return false
	return true


static func _next_enemy_command(session: CombatSession) -> Command:
	for run: Callable in session.hooks.get_registered(CombatHooks.Hook.ENEMY_COMMANDS):
		var command: Command = run.call(session)
		if command != null:
			return command
	return null


# The checks the session's queue makes, for a command no seat sent: it acts for an enemy, which
# has no seat.
static func _enemy_command_reason(session: CombatSession, command: Command) -> String:
	var state: CombatState = session.state
	if (
			command.actor_id.is_empty()
			or state.side_of(command.actor_id) != CombatFact.CombatSide.ENEMY
			or state.seat_of(command.actor_id) != command.seat
	):
		return "not an enemy's command"
	return command.validate(session)


# Phase Start step 1: Block and Stance refreshed ([method refreshed]), and the turn's own state
# cleared.
static func _refresh(engine: EffectEngine, state: CombatState, unit_id: String) -> void:
	var unit: CombatUnitState = state.unit(unit_id)
	unit.has_acted = false
	unit.tiles_moved = 0
	unit.movement_spent = 0
	unit.is_second_move_pending = false
	unit.has_used_sidearm = false
	unit.has_used_free_object = false
	var after: Vector2i = refreshed(engine, state, unit_id)
	state.set_block(unit_id, after.x)
	state.set_stance(unit_id, after.y)
	engine.record(CombatFact.new(CombatFact.Kind.BLOCK_STANCE_REFRESHED, unit_id))


# Phase Start step 2: the tile's flat and percent healing, through the engine's one heal path, for
# a damaged unit whose heal no TERRAIN_HEALING_ALLOWED registration stops.
static func _heal_on_terrain(session: CombatSession, unit_id: String) -> void:
	var state: CombatState = session.state
	var bonus: CombatGrid.TileBonus = state.grid.tile_bonus(state.tile_of(unit_id))
	if bonus.heal_flat <= 0 and bonus.heal_percent <= 0:
		return
	var max_hp: int = session.engine.stats(unit_id).get_int(CombatValue.Key.HP)
	if state.get_hp(unit_id) >= max_hp:
		return
	for run: Callable in session.hooks.get_registered(CombatHooks.Hook.TERRAIN_HEALING_ALLOWED):
		var is_allowed: bool = run.call(session, unit_id)
		if not is_allowed:
			return
	# The percent part is exact and the heal path rounds the total once, half up (event bus plan,
	# questions 17 and 29); Godot_FE floored the percent part on its own.
	var amount: float = bonus.heal_flat + max_hp * bonus.heal_percent / 100.0
	session.engine.heal(unit_id, amount)


# Whether a player Phase Start on session holds instead of starting: a co-op map, past battle
# start, with no player unit on it. CombatEncounter.is_frozen reads the same state.
static func _is_held(session: CombatSession) -> bool:
	if session.setup == null or session.state.turn < 1:
		return false
	# ASSUMPTION: co-op is the setup naming more than one seat: run_setup fills one entry per seat
	# of the encounter, at Begin and on a resume, so this equals CombatEncounter.seats.size() > 1
	# for code that sees only the session. Objectives reads it the same way.
	if session.setup.seats.size() <= 1:
		return false
	return session.state.units_of(CombatFact.CombatSide.PLAYER).is_empty()
