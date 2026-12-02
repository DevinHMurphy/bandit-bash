# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     off_balance_beat_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Off-balance's beat from real exchanges (profiles-and-defense.md, Exposure; ui/display suite),
## played from the Counter cancelled facts the rules record, on the M1 board: an attack by the
## host's player unit, an enemy's attack resolved in the enemy phase with the rest of that phase
## and the next Phase Start ahead of playback, and a client mirror that follows the host's batch
## (through JSON) with an equal state hash before its board plays it. Also the event log's line
## for it, once per exchange, after the strike that Exposed the defender.[br]
## Every case sets its scene up the same way on each side it builds: a player unit stood beside an
## enemy in the state (the tokens stay put), the defender Exposed, and the host's rolls forced to
## miss, so no hit changes what follows. No autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")

# The other UI cases' seed, the same for a host and its mirror: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where boards are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_host_attack()
	_test_enemy_phase()
	_test_client_mirror()
	_test_event_log_line()


# The host's player unit attacks an Exposed enemy that could counter: the exchange records one
# Counter cancelled per skipped turn, and the board shows the beat once, over the enemy.
func _test_host_attack() -> void:
	var board: BattleViewCases.Board = _board("host: the M1 battle begins", true)
	if board == null:
		return
	var pair: PackedStringArray = _pair(board.session, PLAYER)
	if pair.is_empty():
		_check.call("host: an M1 enemy can counter a player unit beside it", false)
		board.close()
		return
	var a: String = pair[0]
	var d: String = pair[1]
	board.session.state.set_stance(d, 0)
	var beats: Array[String] = _watch(board.view)
	var start: int = board.session.engine.fact_log.size()
	board.battle.submit(UnitTurnCommand.new(0, a, ATTACK, d), board.session.session_id)
	board.battle.resolve_queued()
	BattleViewCases.settle(board.view)
	var cancelled: Array[CombatFact] = _cancelled_since(board.session, start)
	_check.call("host: Counter cancelled names the enemy and the attacker", (
			not cancelled.is_empty() and cancelled[0].actor_id == d
			and cancelled[0].target_id == a and cancelled[0].key == 1
	), _lines(cancelled))
	_check.call("host: the beat plays once, over the enemy", beats == [d], str(beats))
	board.close()


# An enemy attacks an Exposed player unit that could counter, in the enemy phase: the whole phase
# and the next player Phase Start (which restores the unit's Stance) resolve before playback
# starts, and the beat still plays over the player unit, once per exchange that cancelled.
func _test_enemy_phase() -> void:
	var board: BattleViewCases.Board = _board("enemy phase: the M1 battle begins", true)
	if board == null:
		return
	var pair: PackedStringArray = _pair(board.session, ENEMY)
	if pair.is_empty():
		_check.call("enemy phase: a player unit can counter an M1 enemy beside it", false)
		board.close()
		return
	var d: String = pair[0]
	var a: String = pair[1]
	board.session.state.set_stance(a, 0)
	_first_enemy_command(board.session, d, a)
	var beats: Array[String] = _watch(board.view)
	var start: int = board.session.engine.fact_log.size()
	board.battle.submit(EndTurnCommand.new(0), board.session.session_id)
	board.battle.resolve_queued()
	BattleViewCases.settle(board.view)
	var facts: Array[CombatFact] = board.session.engine.fact_log.slice(start)
	var expected: Array[String] = _beats_of(facts)
	var cancelled: Array[CombatFact] = _cancelled_since(board.session, start)
	var is_scripted_cancelled: bool = false
	for fact: CombatFact in cancelled:
		is_scripted_cancelled = (
				is_scripted_cancelled or (fact.actor_id == a and fact.target_id == d)
		)
	_check.call("enemy phase: the enemy's exchange cancelled the unit's counter", (
			is_scripted_cancelled and board.session.state.get_stance(a) > 0
	), _lines(cancelled))
	_check.call("enemy phase: the beat plays over the unit, once per exchange", (
			expected.has(a) and beats == expected
	), "shown %s, expected %s" % [beats, expected])
	board.close()


# A client mirror built as its host was follows the host's attack batch through JSON: its hash
# equals the host's, it holds the same Counter cancelled, and its board plays the beat from it.
func _test_client_mirror() -> void:
	var host: BattleViewCases.Board = _board("mirror: the host's M1 battle begins", false)
	var mirror: BattleViewCases.Board = _board("mirror: the client's M1 battle begins", true)
	if host == null or mirror == null:
		for board: BattleViewCases.Board in [host, mirror]:
			if board != null:
				board.close()
		return
	var pair: PackedStringArray = _pair(host.session, PLAYER)
	var twin: PackedStringArray = _pair(mirror.session, PLAYER)
	var same_start: bool = (
			not pair.is_empty() and pair == twin
			and host.session.state_hash() == mirror.session.state_hash()
	)
	_check.call("mirror: built as the host, it starts equal", same_start, "%s / %s" % [pair, twin])
	if not same_start:
		host.close()
		mirror.close()
		return
	for board: BattleViewCases.Board in [host, mirror]:
		board.session.state.set_stance(pair[1], 0)
	var batches: Array[CombatSession.FactBatch] = []
	host.session.batch_resolved.connect(func(batch: CombatSession.FactBatch) -> void:
		batches.append(batch)
	)
	var beats: Array[String] = _watch(mirror.view)
	var start: int = mirror.session.engine.fact_log.size()
	host.battle.submit(UnitTurnCommand.new(0, pair[0], ATTACK, pair[1]), host.session.session_id)
	host.battle.resolve_queued()
	var results: Array[Error] = []
	for batch: CombatSession.FactBatch in batches:
		results.append(mirror.session.apply_batch(_through_json(batch)))
	BattleViewCases.settle(mirror.view)
	var hosted: Array[CombatFact] = _cancelled_since(host.session, start)
	var followed: Array[CombatFact] = _cancelled_since(mirror.session, start)
	_check.call("mirror: every batch applies, and the hashes are equal", (
			not batches.is_empty() and not results.has(ERR_INVALID_DATA)
			and results.count(OK) == results.size()
			and mirror.session.state_hash() == host.session.state_hash()
	), str(results))
	_check.call("mirror: it follows the host's Counter cancelled", (
			not followed.is_empty() and _lines(followed) == _lines(hosted)
	), _lines(followed))
	_check.call("mirror: its board plays the beat once, over the enemy", (
			beats == [pair[1]]
	), str(beats))
	host.close()
	mirror.close()


# The event log writes the cancel once per exchange, as the board's beat, after the strike line of
# the hit that Exposed the defender (armor took it whole, so Counter cancelled ends that strike).
func _test_event_log_line() -> void:
	var board: BattleViewCases.Board = _board("event log: the M1 battle begins", false)
	if board == null:
		return
	var a: String = board.session.state.units_of(PLAYER)[0]
	var d: String = board.session.state.units_of(ENEMY)[0]
	var writer: EventLogWriter = EventLogWriter.new(board.session)
	var facts: Array[CombatFact] = [
		_fact(CombatFact.Kind.BEFORE_COMBAT, a, d), _fact(CombatFact.Kind.BEFORE_COMBAT, d, a),
		_fact(CombatFact.Kind.ATTACK_MADE, a, d), _fact(CombatFact.Kind.HIT_TAKEN, d, a, 2),
		_fact(CombatFact.Kind.STANCE_CHANGED, d, a, -1),
		_cancel(d, a, 1), _cancel(d, a, 2),
		_fact(CombatFact.Kind.AFTER_COMBAT, a, d), _fact(CombatFact.Kind.AFTER_COMBAT, d, a),
	]
	var texts: PackedStringArray = []
	var groups: Array[EventLogWriter.Group] = []
	for fact: CombatFact in facts:
		for entry: EventLogWriter.Entry in writer.write(fact):
			texts.append(entry.text())
			groups.append(entry.group)
	var line: String = EventLogWriter.OFF_BALANCE_FORMAT % [BattleText.name_of(board.session, d)]
	var at: int = texts.find(line)
	var strike: int = -1
	for index: int in texts.size():
		if texts[index].contains("no damage"):
			strike = index
	_check.call("event log: one Off-balance line, a Combat line, after the strike's", (
			texts.count(line) == 1 and at > strike and strike >= 0
			and groups[at] == EventLogWriter.Group.COMBAT
	), " / ".join(texts))
	board.close()


# The M1 battle past its opening Start, on a board in the tree when with_view, as
# rework_display_cases.gd builds it. Two built from SEED are twins: the same ids and state.
func _board(case_name: String, with_view: bool) -> BattleViewCases.Board:
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run)
	if battle == null:
		_check.call(case_name, false, "begin_battle gave no battle")
		run.close()
		return null
	var board: BattleViewCases.Board = BattleViewCases.Board.new()
	board.run = run
	board.battle = battle
	board.session = battle.get_session(0)
	board.view = VIEW_SCENE.instantiate()
	if with_view:
		_root.add_child(board.view)
		board.view.bind(board.session)
	if board.session.state.map.opening_swap_open:
		board.battle.submit(StartCommand.new(0), board.session.session_id)
		board.battle.resolve_queued()
		if with_view:
			BattleViewCases.settle(board.view)
	board.session.engine.rolls = ForcedRolls.new(PackedInt32Array())
	return board


# Every Off-balance beat the board shows, by the unit it rises over, as it shows them.
func _watch(view: BattleView) -> Array[String]:
	var beats: Array[String] = []
	view.number_shown.connect(func(unit_id: String, style: DamageNumber.Style) -> void:
		if style == DamageNumber.Style.OFF_BALANCE:
			beats.append(unit_id)
	)
	return beats


# An attacker of side attacking_side stood beside a defender that can counter it, as
# [attacker, defender]: the first player unit (or the first enemy) that can attack the first
# enemy (or player unit) from a free tile beside it, moved there in the state. Empty for none.
static func _pair(
		session: CombatSession, attacking_side: CombatFact.CombatSide
) -> PackedStringArray:
	var state: CombatState = session.state
	var engine: EffectEngine = session.engine
	var defending_side: CombatFact.CombatSide = ENEMY if attacking_side == PLAYER else PLAYER
	for attacker: String in state.units_of(attacking_side):
		var home: Vector2i = state.tile_of(attacker)
		for defender: String in state.units_of(defending_side):
			var tile: Vector2i = state.tile_of(defender)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var beside: Vector2i = tile + step
				if state.grid.step(beside, Vector2i.ZERO) == CombatFact.NO_TILE:
					continue
				var standing: String = state.occupant_at(beside)
				if not standing.is_empty() and standing != attacker:
					continue
				state.move_unit(attacker, beside)
				var is_legal: bool = (
						ExchangeResolver.check(engine, state, attacker, defender).is_empty()
						and ExchangeResolver.turn_order(engine, state, attacker, defender)
						.has(defender)
				)
				if is_legal:
					return PackedStringArray([attacker, defender])
			state.move_unit(attacker, home)
	return PackedStringArray()


# Puts a registration first among session's enemy commands: enemy_id attacks target_id once, then
# the AI's own registrations give the rest of the phase as before.
static func _first_enemy_command(
		session: CombatSession, enemy_id: String, target_id: String
) -> void:
	var hooks: CombatHooks = CombatHooks.new()
	hooks.add(CombatHooks.Hook.ENEMY_COMMANDS, func(at: CombatSession) -> Command:
		if not at.state.has_unit(enemy_id) or at.state.unit(enemy_id).has_acted:
			return null
		return UnitTurnCommand.new(-1, enemy_id, ATTACK, target_id)
	)
	for hook: int in CombatHooks.Hook.values():
		for registered: Callable in session.hooks.get_registered(hook as CombatHooks.Hook):
			hooks.add(hook as CombatHooks.Hook, registered)
	session.hooks = hooks


# The beats a board shows for facts: the actor of each exchange's first Counter cancelled.
static func _beats_of(facts: Array[CombatFact]) -> Array[String]:
	var beats: Array[String] = []
	var open: String = ""
	var is_shown: bool = false
	for fact: CombatFact in facts:
		if fact.kind == CombatFact.Kind.BEFORE_COMBAT:
			if open == "%s>%s" % [fact.target_id, fact.actor_id]:
				open = ""
			else:
				open = "%s>%s" % [fact.actor_id, fact.target_id]
				is_shown = false
		elif fact.kind == CombatFact.Kind.COUNTER_CANCELLED and not is_shown:
			is_shown = true
			beats.append(fact.actor_id)
	return beats


# The Counter cancelled facts session recorded or applied from index start of its fact log.
static func _cancelled_since(session: CombatSession, start: int) -> Array[CombatFact]:
	var found: Array[CombatFact] = []
	for index: int in range(start, session.engine.fact_log.size()):
		var fact: CombatFact = session.engine.fact_log[index]
		if fact.kind == CombatFact.Kind.COUNTER_CANCELLED:
			found.append(fact)
	return found


static func _lines(facts: Array[CombatFact]) -> String:
	var lines: PackedStringArray = []
	for fact: CombatFact in facts:
		lines.append(fact.to_log_line())
	return " | ".join(lines)


# batch as a client receives it: to the wire, through JSON and back.
static func _through_json(batch: CombatSession.FactBatch) -> CombatSession.FactBatch:
	var wire: Variant = JSON.parse_string(JSON.stringify(batch.to_wire()))
	return CombatSession.FactBatch.from_wire(wire as Array)


static func _cancel(d: String, a: String, turn: int) -> CombatFact:
	var fact: CombatFact = _fact(CombatFact.Kind.COUNTER_CANCELLED, d, a)
	fact.key = turn
	return fact


static func _fact(
		kind: CombatFact.Kind, actor: String, target: String = "", amount: int = 0,
) -> CombatFact:
	var fact: CombatFact = CombatFact.new(kind, actor, target)
	fact.amount = amount
	return fact
