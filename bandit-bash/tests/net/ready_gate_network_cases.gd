# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     ready_gate_network_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## Ready gate cases for tests/net/run_all.gd (NetRelay's gate and its [code]_seat_ready[/code],
## [code]_seat_load_progress[/code], [code]_seat_loaded[/code] and [code]_gate_state[/code]), on a
## three-seat multiplayer run with a relay under each harness branch: a gate opens for every seat
## at the run's seq and every client hears it; Ready and its take-back, progress (throttled) and
## Loaded reach the host and every client; every seat loaded and every seat through are each told
## once, and the gate closes; a forfeit and a Remove mid-gate let the others through; a message
## for a closed or unknown gate is dropped and logged; a drop holds the gate and its seat starts
## over, and its rejoin hears the gate and goes on; solo has no gate; the state reaches a client
## in TeamReadyStatus.set_state()'s types. Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

const HOST: int = NetHarness.HOST

# Every relay's name under its branch: the same on each, so RPC paths match.
const RELAY_NAME: StringName = &"NetRelay"

# The campaign's Steam ids are this plus the seat.
const FIRST_STEAM_ID: int = 76561198000000001

const SEAT_COUNT: int = 3
const LEAVER: int = 2

const STATUS_SCENE: String = "res://ui/common/team_ready_status.tscn"


func run() -> void:
	if not _has_test_user_dir():
		_skip(
				"ready gate network: every case",
				"needs a test user folder (see run_all.gd's class doc)"
		)
		return
	_test_flow()
	_test_forfeit()
	_test_removal()
	_test_stale()
	_test_pause()
	_test_solo()


# One gate from its opening to letting the team through.
func _test_flow() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("ready gate network flow: the rig starts", false)
		return
	var host: NetRelayScript = rig.relay(HOST)
	var screen: SceneRouter.Screen = SceneRouter.Screen.CAMPAIGN_MAP
	var recorded: Array[CampaignFact] = CampaignService.session.run.fact_log
	var seq: int = 0 if recorded.is_empty() else recorded[recorded.size() - 1].seq
	var key: Vector2i = host.open_gate(screen)
	rig.harness.step_until_idle()
	var everyone: bool = true
	for index: int in rig.harness.size():
		var heard: Array = rig.last(index)
		everyone = everyone and rig.heard[index].size() == 1 and heard[0] == key
		everyone = everyone and (heard[4] as Dictionary).keys() == [0, 1, 2]
		everyone = everyone and (heard[1] as PackedInt32Array).is_empty()
	_check("ready gate network open: keyed by the run's seq and screen; all hear every seat", (
			key == ReadyGate.key_of(seq, screen) and everyone
			and rig.relay(1).gate_state().names[2] == CampaignLink.seat_name(2)
			and host.gate_state().is_open()
	), "%s, %s" % [key, rig.heard])
	_check_types(rig)

	rig.relay(1).send_seat_ready(key, true)
	rig.harness.step_until_idle()
	_check("ready gate network ready: a client's Ready reaches the host and every client", (
			_every_ready(rig, [1])
	), str(rig.last(2)))
	rig.relay(1).send_seat_ready(key, false)
	rig.harness.step_until_idle()
	_check("ready gate network unready: a Ready taken back reaches everyone", _every_ready(rig, []))
	var host_took: bool = host.send_seat_ready(key, true)
	rig.harness.step_until_idle()
	_check("ready gate network ready: the host's own Ready applies at once", (
			host_took and _every_ready(rig, [0])
	))

	var client: NetRelayScript = rig.relay(2)
	var first: bool = client.send_load_progress(key, 0.5)
	var too_soon: bool = client.send_load_progress(key, 0.6)
	var unchanged: bool = client.send_load_progress(key, 0.5)
	rig.harness.step_until_idle()
	_check("ready gate network progress: it reaches all; one too soon or unchanged isn't sent", (
			first and not too_soon and not unchanged
			and _progress_everywhere(rig, 2, 0.5)
	), str(rig.last(1)))
	client._progress_msec -= NetRelayScript.PROGRESS_INTERVAL_MSEC
	var later: bool = client.send_load_progress(key, 0.75)
	rig.harness.step_until_idle()
	_check("ready gate network progress: one after the interval is sent", (
			later and _progress_everywhere(rig, 2, 0.75)
	))

	client.send_loaded(key)
	rig.harness.step_until_idle()
	_check("ready gate network loaded: a client's Loaded reaches everyone, its bar full", (
			_every_loaded(rig, [2]) and _progress_everywhere(rig, 2, 1.0)
			and rig.loaded.is_empty()
	))
	host.send_loaded(key)
	rig.relay(1).send_loaded(key)
	rig.harness.step_until_idle()
	rig.relay(1).send_loaded(key)
	rig.harness.step_until_idle()
	_check("ready gate network loaded: every seat loaded is told once, and nobody is through", (
			rig.loaded == [key] and rig.released.is_empty() and host.gate_state().is_open()
	), "%s, %s" % [rig.loaded, rig.released])

	rig.relay(1).send_seat_ready(key, true)
	rig.relay(2).send_seat_ready(key, true)
	rig.harness.step_until_idle()
	rig.relay(2).send_seat_ready(key, true)
	rig.harness.step_until_idle()
	_check("ready gate network through: every seat Ready and Loaded lets the team through once", (
			rig.released == [key] and not host.gate_state().is_open()
			and _every_ready(rig, [0, 1, 2], false)
	), "%s; %s" % [rig.released, rig.last(1)])
	_stop(rig)


# A seat forfeits while the others are through: the gate lets them go.
func _test_forfeit() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("ready gate network forfeit: the rig starts", false)
		return
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SceneRouter.Screen.TREASURE)
	rig.harness.step_until_idle()
	_through(rig, [HOST, 1], key)
	var waited: bool = rig.released.is_empty()
	rig.relay(LEAVER).send_campaign(ForfeitCommand.new(LEAVER))
	rig.harness.step_until_idle()
	var names: Dictionary = rig.last(1)[4]
	_check("ready gate network forfeit: a forfeit mid-gate lets the others through, once", (
			waited and rig.released == [key] and names.keys() == [0, 1]
			and host.seats.state_of(LEAVER) == SeatDirectory.State.REMOVED
	), "%s, %s" % [rig.released, names])
	_stop(rig)


# A seat drops; the gate holds; the host's Remove after the wait lets the others through.
func _test_removal() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("ready gate network removal: the rig starts", false)
		return
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SceneRouter.Screen.ARMORY)
	rig.harness.step_until_idle()
	rig.harness.drop(LEAVER)
	rig.harness.step_until_idle()
	_through(rig, [HOST, 1], key)
	var held: bool = rig.released.is_empty() and host.is_paused()
	host._process(NetRelayScript.REMOVE_WAIT)
	CampaignService.forfeit_seat(LEAVER, true)
	var removed: bool = host.remove_seat(LEAVER)
	rig.harness.step_until_idle()
	_check("ready gate network removal: a Remove mid-gate lets the others through, once", (
			held and removed and rig.released == [key] and not host.is_paused()
			and (rig.last(1)[4] as Dictionary).keys() == [0, 1]
	), "%s, paused %s" % [rig.released, host.is_paused()])
	_stop(rig)


# Messages for a gate that closed, or never was, are dropped and logged.
func _test_stale() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("ready gate network stale: the rig starts", false)
		return
	var host: NetRelayScript = rig.relay(HOST)
	var old: Vector2i = host.open_gate(SceneRouter.Screen.CAMP)
	rig.harness.step_until_idle()
	host.close_gate()
	rig.harness.step_until_idle()
	var closed_heard: bool = not rig.relay(1).gate_state().is_open() and rig.last(1)[0] == old
	var key: Vector2i = host.open_gate(SceneRouter.Screen.EVENT)
	rig.harness.step_until_idle()
	var heard_before: int = rig.heard[2].size()
	var catcher: ErrorCatcher = ErrorCatcher.new()
	OS.add_logger(catcher)
	rig.relay(1).send_seat_ready(old, true)
	rig.relay(1).send_loaded(Vector2i(999, SceneRouter.Screen.EVENT))
	rig.relay(1).send_load_progress(old, 0.5)
	rig.harness.step_until_idle()
	OS.remove_logger(catcher)
	var dropped: int = 0
	for line: String in catcher.get_errors():
		if line.contains("dropped") and line.contains("which isn't open"):
			dropped += 1
	var state: ReadyGate.GateState = host.gate_state()
	_check("ready gate network stale: closing is heard as a gate with no seats", closed_heard)
	_check("ready gate network stale: a closed or unknown gate's messages are dropped and logged", (
			dropped == 3 and state.key == key
			and state.ready_seats.is_empty() and state.loaded_seats.is_empty()
			and state.progress_by_seat.is_empty()
			and rig.heard[2].size() == heard_before
	), "%d logged: %s" % [dropped, catcher.get_errors()])
	_stop(rig)


# A seat drops after it was through: it starts over, the gate holds while the run is paused, and
# once it rejoins it hears the gate and goes on.
func _test_pause() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("ready gate network pause: the rig starts", false)
		return
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SceneRouter.Screen.GUILDHALL)
	rig.harness.step_until_idle()
	_through(rig, [LEAVER], key)
	rig.harness.drop(LEAVER)
	rig.harness.step_until_idle()
	_through(rig, [HOST, 1], key)
	var state: ReadyGate.GateState = host.gate_state()
	_check("ready gate network pause: a drop holds the gate, its seat starting over", (
			host.is_paused() and rig.released.is_empty() and state.is_open()
			and state.names.has(LEAVER)
			and state.ready_seats == PackedInt32Array([0, 1])
			and state.loaded_seats == PackedInt32Array([0, 1])
	), str(state.to_args()))
	var heard_before: int = rig.heard[LEAVER].size()
	var back: bool = rig.harness.reconnect(LEAVER)
	host.seat_members(_players(), _peers(rig))
	rig.harness.step_until_idle()
	var rejoined: ReadyGate.GateState = rig.relay(LEAVER).gate_state()
	_check("ready gate network pause: the rejoined seat hears the gate as it stands", (
			back and not host.is_paused()
			and rig.heard[LEAVER].size() == heard_before + 1
			and rejoined.key == key and not rejoined.loaded_seats.has(LEAVER)
			and rig.released.is_empty()
	), "%s" % [rejoined.to_args()])
	_through(rig, [LEAVER], key)
	_check("ready gate network pause: once it loads and readies again, the team goes on", (
			rig.released == [key]
	), str(rig.released))
	_stop(rig)


func _test_solo() -> void:
	var relay: NetRelayScript = _root.get_node(^"NetRelay") as NetRelayScript
	_check("ready gate network solo: no gate opens, and nothing is sent or taken", (
			relay != null
			and relay.open_gate(SceneRouter.Screen.CAMPAIGN_MAP) == ReadyGate.NO_KEY
			and not relay.send_seat_ready(Vector2i(0, 9), true)
			and not relay.send_load_progress(Vector2i(0, 9), 0.5)
			and not relay.send_loaded(Vector2i(0, 9))
			and not relay.gate_state().is_open()
	))


# The state a client heard came in TeamReadyStatus.set_state()'s types (its handler is typed so)
# and feeds it unchanged.
func _check_types(rig: Rig) -> void:
	var heard: Array = rig.last(1)
	var ready_seats: PackedInt32Array = heard[1]
	var loaded_seats: PackedInt32Array = heard[2]
	var progress: Dictionary[int, float] = heard[3]
	var names: Dictionary[int, String] = heard[4]
	var typed: bool = (
			progress.get_typed_key_builtin() == TYPE_INT
			and progress.get_typed_value_builtin() == TYPE_FLOAT
			and names.get_typed_key_builtin() == TYPE_INT
			and names.get_typed_value_builtin() == TYPE_STRING
	)
	var shown: PackedInt32Array = []
	var scene: PackedScene = load(STATUS_SCENE) as PackedScene
	if scene != null:
		var status: TeamReadyStatus = scene.instantiate() as TeamReadyStatus
		_root.add_child(status)
		status.set_state(ready_seats, loaded_seats, progress, names)
		shown = status.get_seats()
		status.free()
	_check("ready gate network types: a client's state is typed as TeamReadyStatus takes it", (
			typed and shown == PackedInt32Array([0, 1, 2])
	), "%s, %s" % [heard, shown])


# Each of indices loads, then presses Ready, at the gate key.
func _through(rig: Rig, indices: Array, key: Vector2i) -> void:
	for index: int in indices:
		rig.relay(index).send_loaded(key)
		rig.relay(index).send_seat_ready(key, true)
	rig.harness.step_until_idle()


# Whether the host and every client hold the Ready seats expected; with is_open, an open gate.
func _every_ready(rig: Rig, expected: Array, is_open: bool = true) -> bool:
	var seats: PackedInt32Array = PackedInt32Array(expected)
	var held: bool = rig.relay(HOST).gate_state().is_open() == is_open
	if is_open:
		held = held and rig.relay(HOST).gate_state().ready_seats == seats
	for index: int in range(1, rig.harness.size()):
		held = held and rig.relay(index).gate_state().ready_seats == seats
	return held


func _every_loaded(rig: Rig, expected: Array) -> bool:
	var seats: PackedInt32Array = PackedInt32Array(expected)
	var held: bool = true
	for index: int in rig.harness.size():
		held = held and rig.relay(index).gate_state().loaded_seats == seats
	return held


func _progress_everywhere(rig: Rig, seat: int, fraction: float) -> bool:
	var held: bool = true
	for index: int in rig.harness.size():
		held = held and rig.relay(index).gate_state().progress_by_seat.get(seat, -1.0) == fraction
	return held


# A three-seat multiplayer run through SaveService, no starting offers left, and a harness with a
# relay under each branch, the host's seating every branch. Null, undone, when any of it fails.
func _start() -> Rig:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(1)
	var steam_ids: PackedInt64Array = []
	for seat: int in SEAT_COUNT:
		steam_ids.append(FIRST_STEAM_ID + seat)
	var started: Error = SaveService.start_new_multiplayer_run(steam_ids)
	var session: CampaignSession = CampaignService.session
	if started != OK or session == null or session.run == null:
		_end_run()
		return null
	for seat: int in session.run.seat_numbers():
		session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	var rig: Rig = Rig.new()
	rig.harness = NetHarness.new(_root)
	if not rig.harness.start(SEAT_COUNT - 1):
		_stop(rig)
		return null
	for index: int in rig.harness.size():
		var relay: NetRelayScript = NetRelayScript.new()
		relay.name = RELAY_NAME
		rig.harness.branch(index).add_child(relay)
		rig.relays.append(relay)
		rig.heard.append([])
		relay.gate_changed.connect(rig.on_gate_changed.bind(index))
	rig.relay(HOST).gate_loaded.connect(rig.on_gate_loaded)
	rig.relay(HOST).gate_released.connect(rig.on_gate_released)
	var directory: SeatDirectory = SeatDirectory.new()
	for seat: int in SEAT_COUNT:
		directory.add_seat(seat, FIRST_STEAM_ID + seat, rig.harness.peer_id(seat))
	rig.relay(HOST).seats = directory
	return rig


func _stop(rig: Rig) -> void:
	rig.harness.stop()
	_end_run()


func _end_run() -> void:
	if SaveService.has_multiplayer_campaign():
		SaveService.abandon_run(CampaignData.Mode.MULTIPLAYER)
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")


# Each seat's Steam id, as the campaign's players are.
func _players() -> Dictionary[int, int]:
	var steam_ids: Dictionary[int, int] = {}
	for seat: int in SEAT_COUNT:
		steam_ids[seat] = FIRST_STEAM_ID + seat
	return steam_ids


# Each linked branch's peer by its seat's Steam id, as the admitted members are.
func _peers(rig: Rig) -> Dictionary[int, int]:
	var by_steam_id: Dictionary[int, int] = {}
	for seat: int in SEAT_COUNT:
		if rig.harness.is_linked(seat):
			by_steam_id[FIRST_STEAM_ID + seat] = rig.harness.peer_id(seat)
	return by_steam_id


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# One case's peers: the harness, each branch's relay, the gate states each heard (each as the
# signal's arguments) and the host's gate signals.
class Rig:
	extends RefCounted

	var harness: NetHarness = null
	var relays: Array[Node] = []
	var heard: Array[Array] = []
	var loaded: Array[Vector2i] = []
	var released: Array[Vector2i] = []

	func relay(index: int) -> NetRelayScript:
		return relays[index] as NetRelayScript

	# The last state branch index heard; empty before any.
	func last(index: int) -> Array:
		var states: Array = heard[index]
		return [] if states.is_empty() else states[states.size() - 1]

	# Typed as TeamReadyStatus.set_state() is, so a state in other types fails the call.
	func on_gate_changed(
			key: Vector2i,
			ready_seats: PackedInt32Array,
			loaded_seats: PackedInt32Array,
			progress_by_seat: Dictionary[int, float],
			names: Dictionary[int, String],
			index: int,
	) -> void:
		heard[index].append([key, ready_seats, loaded_seats, progress_by_seat, names])

	func on_gate_loaded(key: Vector2i) -> void:
		loaded.append(key)

	func on_gate_released(key: Vector2i) -> void:
		released.append(key)
