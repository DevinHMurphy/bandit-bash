# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     landing_forfeit_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/sessions/sessions_case_base.gd"
## A client's mirror hearing a unit's landing on a teammate's map and its seat's forfeit with no
## frame between them, for tests/net/run_all.gd (BUG-079): every batch applies, the landing is
## recorded as the host records it (where the unit arrived, its seat a sender to that map) and the
## mirror matches the host hash for hash, at 2 seats and at 4, where a staying seat's unit lands
## in the same frame. The host records a landing as it lands, so no forfeit there finds one
## pending. A battle resumed from a snapshot taken between the landing and the forfeit, the host's
## or the mirror's, matches the host after the forfeit.
##
## Each map is the fixture map with its seat's Drengr at (0, 3) and a Brute at (3, 2). Nothing here
## reads a mirror between the batches it applies, as no frame runs between two batches heard
## together.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const PLAYER_TILE: Vector2i = Vector2i(0, 3)
const ENEMY_TILE: Vector2i = Vector2i(3, 2)

# The seat that forfeits, and the teammate whose map its unit lands on.
const LEAVER: int = 1
const TEAMMATE: int = 0

# At four seats, a seat that stays: its unit lands on the teammate's map in the same frame.
const STAYER: int = 2


func run() -> void:
	for seat_count: int in [2, 4]:
		_run(_test_same_frame.bind(seat_count))
	_run(_test_host_order)
	_run(_test_resume_between)


# The leaver's unit (and at four seats the stayer's) is sent and heard on its way; then its landing
# and the leaver's forfeit reach the mirror together, with nothing between them.
func _test_same_frame(seat_count: int) -> bool:
	var label: String = "landing and forfeit heard together, %d seats" % [seat_count]
	var host: Battle = _coop(seat_count)
	var mirror: Battle = _coop(seat_count)
	_open(host)
	var loaded: Error = _load(mirror, _snapshot_of(host))
	var feed: MirrorFeed = MirrorFeed.new(host, mirror)
	var sending: PackedInt32Array = [LEAVER]
	if seat_count >= 4:
		sending.append(STAYER)
	var sent: Array[String] = []
	for seat: int in sending:
		sent.append(_send(host, seat))
	var before: Array[Error] = feed.drain()
	var was_on_way: bool = mirror.encounter.units_in_transit().size() == sending.size()
	host.encounter.deliver_arrivals(TEAMMATE)
	host.encounter.get_session(TEAMMATE).flush("arrived")
	var went: bool = host.encounter.forfeit(LEAVER)
	var together: Array[Error] = feed.drain()
	var target: CombatSession = mirror.encounter.get_session(TEAMMATE)
	var stayer_kept: bool = (
			seat_count < 4 or mirror.encounter.session_of_unit(sent[1]) == target
	)
	_check("%s: every batch applies, no hash differs" % [label], (
			loaded == OK and went and was_on_way
			and before.count(OK) == before.size()
			and together.size() >= 2 and together.count(OK) == together.size()
	), "loaded %s; before %s; together %s" % [error_string(loaded), before, together])
	_check("%s: the mirror's battle matches the host's" % [label], _matches(host, mirror))
	_check("%s: the landing is recorded as the host has it" % [label], (
			mirror.encounter.senders_of(TEAMMATE) == sending
			and host.encounter.senders_of(TEAMMATE) == sending
			and mirror.encounter.units_in_transit().is_empty()
			and mirror.encounter.session_of_unit(sent[0]) == null
			and stayer_kept
			and mirror.encounter.forfeited_seats() == PackedInt32Array([LEAVER])
	), "senders %s on the mirror, %s on the host; on their way %s" % [
		mirror.encounter.senders_of(TEAMMATE), host.encounter.senders_of(TEAMMATE),
		mirror.encounter.units_in_transit(),
	])
	return true


# On the host a landing leaves the units on their way as it lands, so a forfeit accepted after it
# never finds one pending. Read from the bookkeeping itself: every public read settles first.
func _test_host_order() -> bool:
	var host: Battle = _coop(2)
	_open(host)
	var sent: String = _send(host, LEAVER)
	var landed: PackedStringArray = host.encounter.deliver_arrivals(TEAMMATE)
	var encounter: CombatEncounter = host.encounter
	var arrived_on: int = encounter._arrived_on.get(sent, -1)
	var senders: PackedInt32Array = encounter._senders.get(TEAMMATE, PackedInt32Array())
	var is_recorded: bool = (
			encounter._in_transit.is_empty()
			and arrived_on == TEAMMATE
			and senders == PackedInt32Array([LEAVER])
	)
	var went: bool = encounter.forfeit(LEAVER)
	var still_arrived_on: int = encounter._arrived_on.get(sent, -1)
	_check("landing then forfeit on the host: recorded as it lands, never pending at a forfeit", (
			landed.has(sent) and is_recorded and went
			and encounter.senders_of(TEAMMATE) == PackedInt32Array([LEAVER])
			and still_arrived_on == TEAMMATE
	), "landed %s, recorded %s, forfeit %s" % [landed, is_recorded, went])
	return true


# Snapshots taken after the landing reached the mirror and before the forfeit: the host's, which a
# rejoining client and a resumed host load, and the mirror's own, its landing still pending. Each
# battle built from them then hears or runs the forfeit and matches the host.
func _test_resume_between() -> bool:
	var host: Battle = _coop(2)
	var mirror: Battle = _coop(2)
	_open(host)
	var loaded: Error = _load(mirror, _snapshot_of(host))
	var feed: MirrorFeed = MirrorFeed.new(host, mirror)
	_send(host, LEAVER)
	var results: Array[Error] = feed.drain()
	host.encounter.deliver_arrivals(TEAMMATE)
	host.encounter.get_session(TEAMMATE).flush("arrived")
	results.append_array(feed.drain())
	var host_between: Dictionary = _snapshot_of(host)
	var mirror_between: Dictionary = _snapshot_of(mirror)
	var from_host: Battle = _coop(2)
	var from_mirror: Battle = _coop(2)
	var resumed_host: Battle = _coop(2)
	var loads: Array[Error] = [
		_load(from_host, host_between),
		_load(from_mirror, mirror_between),
		_load(resumed_host, host_between),
	]
	var host_feed: MirrorFeed = MirrorFeed.new(host, from_host)
	var mirror_feed: MirrorFeed = MirrorFeed.new(host, from_mirror)
	var went: bool = host.encounter.forfeit(LEAVER) and resumed_host.encounter.forfeit(LEAVER)
	results.append_array(feed.drain())
	results.append_array(host_feed.drain())
	results.append_array(mirror_feed.drain())
	_check("resume between the landing and the forfeit: every battle matches the host", (
			loaded == OK and loads.count(OK) == loads.size() and went
			and results.count(OK) == results.size()
			and _matches(host, mirror)
			and _matches(host, from_host)
			and _matches(host, from_mirror)
			and _matches(host, resumed_host)
			and from_mirror.encounter.senders_of(TEAMMATE) == PackedInt32Array([LEAVER])
	), "loads %s; applied %s; mirror %s, from the host's %s, from the mirror's %s, host %s" % [
		loads, results, _matches(host, mirror), _matches(host, from_host),
		_matches(host, from_mirror), _matches(host, resumed_host),
	])
	return true


# A battle of seat_count seats on the fixture map, each map with its seat's Drengr and a Brute.
func _coop(seat_count: int) -> Battle:
	var seats: PackedInt32Array = []
	for seat: int in seat_count:
		seats.append(seat)
	var battle: Battle = Battle.new(seats)
	battle.set_up()
	battle.open()
	for seat: int in seat_count:
		battle.add_unit(seat, "Drengr", PLAYER, seat, PLAYER_TILE)
		battle.add_unit(seat, "Brute", ENEMY, -1, ENEMY_TILE)
	for session: CombatSession in battle.encounter.get_sessions():
		session.engine.verify = true
	return battle


func _open(battle: Battle) -> void:
	for session: CombatSession in battle.encounter.get_sessions():
		session.open_battle(PackedInt32Array())


# Submits command to session_id through the encounter and resolves it.
func _resolve(battle: Battle, command: Command, session_id: int) -> void:
	battle.encounter.submit(command, session_id)
	battle.encounter.resolve_queued()


# Wins seat's map and sends its Drengr toward the teammate's map, not landed yet. Returns its id.
func _send(battle: Battle, seat: int) -> String:
	var source: CombatSession = battle.encounter.session_of_seat(seat)
	_resolve(battle, EndMapFixture.new(), source.session_id)
	var sent: String = ""
	for unit_id: String in source.state.units_of(PLAYER):
		if source.state.seat_of(unit_id) == seat:
			sent = unit_id
			break
	battle.encounter.send_unit(sent, source.session_id, TEAMMATE, CombatFact.NO_TILE)
	return sent


# battle's snapshot after a trip through JSON, as saves and the wire carry it.
func _snapshot_of(battle: Battle) -> Dictionary:
	return WireCases.Kit.through_json(battle.encounter.snapshot(_by_id)) as Dictionary


func _load(battle: Battle, data: Dictionary) -> Error:
	return battle.encounter.load_snapshot(data, _definition_of)


# Whether other's encounter and every map hash as host's do.
func _matches(host: Battle, other: Battle) -> bool:
	if other.encounter.state_hash() != host.encounter.state_hash():
		return false
	for session: CombatSession in host.encounter.get_sessions():
		if other.encounter.get_session(session.session_id).state_hash() != session.state_hash():
			return false
	return true


func _by_id(definition: EffectDefinition) -> String:
	return definition.id


func _definition_of(reference: String) -> EffectDefinition:
	return EffectInstance.catalog_definition(reference)


# The host's batches, encounter and maps alike, in the order sent; drain() applies them to the
# mirror and reads nothing else, so no landing settles between two of them.
class MirrorFeed:
	extends RefCounted

	var _mirror: Battle = null
	var _sent: Array[CombatSession.FactBatch] = []
	var _is_encounter: Array[bool] = []

	func _init(host: Battle, mirror: Battle) -> void:
		_mirror = mirror
		host.encounter.batch_resolved.connect(_on_batch.bind(true))
		for session: CombatSession in host.encounter.get_sessions():
			session.batch_resolved.connect(_on_batch.bind(false))

	## Applies every batch sent since the last call, each through JSON as the wire carries it.
	## Returns what each apply returned, in order.
	func drain() -> Array[Error]:
		var results: Array[Error] = []
		for index: int in _sent.size():
			var batch: CombatSession.FactBatch = WireCases.Kit.batch_through_json(_sent[index])
			if _is_encounter[index]:
				results.append(_mirror.encounter.apply_batch(batch))
			else:
				results.append(_mirror.encounter.get_session(batch.session_id).apply_batch(batch))
		_sent.clear()
		_is_encounter.clear()
		return results

	func _on_batch(batch: CombatSession.FactBatch, is_encounter: bool) -> void:
		if batch.is_rejected():
			return
		_sent.append(batch)
		_is_encounter.append(is_encounter)
