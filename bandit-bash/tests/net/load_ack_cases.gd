# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     load_ack_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## Each machine's own Loaded and load progress at the ready gate, for tests/net/run_all.gd, on a
## three-seat multiplayer run with a relay under each harness branch and a mirror per client: a
## client the harness delays holds the gate, which every seat loaded opens once; the host's own
## seat loads at once; a mirror behind the gate's seq holds its Loaded until its batch lands; a
## client on the screen before the gate opens, or arriving after, acknowledges it; progress
## arrives as throttled fractions only while loading that gate's screen; a rejoined seat loads the
## gate again; a gate opened again with the same key (no fact since) is loaded again by every seat
## with no close first, a seat elsewhere waiting until it shows the screen. The battle's start,
## with the host's real gameplay screen on the NetRelay autoload: its Begin and first Phase Start
## wait for every client, a delayed one included. Solo begins as before. Skipped without a test
## user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const LoopbackNetwork = preload("res://tests/net/harness/loopback_network.gd")

const HOST: int = NetHarness.HOST
const RELAY_NAME: StringName = &"NetRelay"
const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"

# The campaign's Steam ids are this plus the seat.
const FIRST_STEAM_ID: int = 76561198000000001

const SEAT_COUNT: int = 3
const LATE: int = 2

# Steps the harness holds the late client's packets: more than the steps a case takes before it
# checks that the gate still waits.
const DELAY_STEPS: int = 20
const EARLY_STEPS: int = 5

const SCREEN: SceneRouter.Screen = SceneRouter.Screen.CAMPAIGN_MAP
const OTHER_SCREEN: SceneRouter.Screen = SceneRouter.Screen.TREASURE

# Report calls in one burst, far faster than the throttle's interval.
const BURST: int = 50

const RUN_SEED: int = 0x10AD


func run() -> void:
	if not _has_test_user_dir():
		_skip("load acks: every case", "needs a test user folder (see run_all.gd's class doc)")
		return
	_test_hold()
	_test_seq()
	_test_arrival()
	_test_progress()
	_test_rejoin()
	_test_same_key()
	_test_battle_start()
	_test_solo()


# A client whose packets the harness delays holds the gate; the host's own seat loads at once;
# once the late client's state lands it loads and the gate opens, told once.
func _test_hold() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("load acks hold: the rig starts", false)
		return
	_show_all(rig, SCREEN)
	rig.harness.delay(HOST, LATE, DELAY_STEPS)
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SCREEN)
	var host_at_once: bool = host.gate_state().loaded_seats == PackedInt32Array([0])
	for _step: int in EARLY_STEPS:
		rig.harness.step()
	var held: ReadyGate.GateState = host.gate_state()
	_check("load acks hold: the host loads at once; a delayed client holds the gate", (
			host_at_once and held.loaded_seats == PackedInt32Array([0, 1])
			and rig.loaded.is_empty()
	), str(held.to_args()))
	rig.harness.step_until_idle()
	rig.harness.delay(HOST, LATE, 0)
	_check("load acks hold: once the delayed client loads, every seat loaded is told once", (
			host.gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
			and rig.loaded == [key]
			and rig.relay(LATE).gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
	), "%s; %s" % [rig.loaded, host.gate_state().to_args()])
	_stop(rig)


# A client whose mirror holds less than the gate's seq waits; the host's next batch brings the
# mirror past it, and its Loaded follows.
func _test_seq() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("load acks seq: the rig starts", false)
		return
	_show_all(rig, SCREEN)
	var behind: NetRelayScript = rig.relay(1)
	behind.hold_seq(NetRelayScript.NO_SEQ)
	var host: NetRelayScript = rig.relay(HOST)
	host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var waited: bool = host.gate_state().loaded_seats == PackedInt32Array([0, 2])
	var session: CampaignSession = CampaignService.session
	var node: int = session.run.next_nodes()[0]
	CampaignService.submit_command(RouteVoteCommand.for_session(session, HOST, node))
	rig.harness.step_until_idle()
	_check("load acks seq: a mirror behind the gate's seq waits, and loads once its batch lands", (
			waited
			and behind._held_seq == host._last_seq()
			and host.gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
	), "waited %s; held %d of %d; %s" % [
		waited, behind._held_seq, host._last_seq(), host.gate_state().to_args(),
	])
	_stop(rig)


# A client on the gate's screen before it opens acknowledges it as its state arrives; one on
# another screen waits, and acknowledges once it shows the gate's.
func _test_arrival() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("load acks arrival: the rig starts", false)
		return
	rig.relay(HOST).set_shown_screen(SCREEN)
	rig.relay(1).set_shown_screen(SCREEN)
	rig.relay(LATE).set_shown_screen(OTHER_SCREEN)
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var early: PackedInt32Array = host.gate_state().loaded_seats
	rig.relay(LATE).set_shown_screen(NetRelayScript.NO_SCREEN)
	rig.relay(LATE).set_shown_screen(SCREEN)
	rig.harness.step_until_idle()
	_check("load acks arrival: a client there first acknowledges; one elsewhere, once it arrives", (
			early == PackedInt32Array([0, 1])
			and host.gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
			and rig.loaded == [key]
	), "first %s; then %s" % [early, host.gate_state().to_args()])
	_stop(rig)


# Progress from a screen's load reaches everyone as a fraction, one burst sends one message, a
# load of another screen sends nothing, and nothing goes once the seat is Loaded.
func _test_progress() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("load acks progress: the rig starts", false)
		return
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var client: NetRelayScript = rig.relay(1)
	var heard_before: int = rig.host_changes
	client.report_load(OTHER_SCREEN, 0.4)
	for index: int in BURST:
		client.report_load(SCREEN, 0.25 + 0.01 * index)
	rig.harness.step_until_idle()
	var burst_changes: int = rig.host_changes - heard_before
	var progress: Dictionary[int, float] = rig.relay(LATE).gate_state().progress_by_seat
	var heard: float = progress.get(1, -1.0)
	client._progress_msec -= NetRelayScript.PROGRESS_INTERVAL_MSEC
	client.report_load(SCREEN, 1.5)
	rig.harness.step_until_idle()
	var clamped: float = host.gate_state().progress_by_seat.get(1, -1.0)
	_check("load acks progress: a burst sends one fraction, only for the gate's screen, clamped", (
			burst_changes == 1
			and heard == 0.25
			and progress.get_typed_value_builtin() == TYPE_FLOAT
			and clamped == 1.0
			and not host.gate_state().loaded_seats.has(1)
	), "changes %d; progress %s; clamped %s" % [burst_changes, progress, clamped])
	client.set_shown_screen(SCREEN)
	rig.harness.step_until_idle()
	var loaded_changes: int = rig.host_changes
	client._progress_msec -= NetRelayScript.PROGRESS_INTERVAL_MSEC
	client.report_load(SCREEN, 0.5)
	rig.harness.step_until_idle()
	var full: float = host.gate_state().progress_by_seat.get(1, -1.0)
	_check("load acks progress: once Loaded, a seat's load sends nothing more", (
			host.gate_state().loaded_seats.has(1)
			and rig.host_changes == loaded_changes
			and full == 1.0
			and key == host.gate_state().key
	), str(host.gate_state().to_args()))
	_stop(rig)


# A seat that loaded, then dropped, starts over at the gate; once it is back, its fresh state
# brings the gate again and it loads it on its own.
func _test_rejoin() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("load acks rejoin: the rig starts", false)
		return
	_show_all(rig, SCREEN)
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var all_loaded: bool = host.gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
	rig.harness.drop(LATE)
	rig.harness.step_until_idle()
	var reset: bool = (
			host.is_paused() and host.gate_state().loaded_seats == PackedInt32Array([0, 1])
	)
	var back: bool = rig.harness.reconnect(LATE)
	rig.relay(LATE).seat_members(_players(), _peers(rig))
	host.seat_members(_players(), _peers(rig))
	rig.harness.step_until_idle()
	_check("load acks rejoin: a rejoined seat loads the gate it hears again, on its own", (
			all_loaded and reset and back and not host.is_paused()
			and host.gate_state().key == key
			and host.gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
	), "loaded %s, reset %s, back %s; %s" % [
		all_loaded, reset, back, host.gate_state().to_args(),
	])
	_stop(rig)


# Every seat loaded, the host opens the same screen's gate again with no fact since, so its key is
# the same (a refused hand-off): each client acknowledges it again with no close first, and every
# seat loaded is told again. A client that left the screen meanwhile waits until it shows it.
func _test_same_key() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("load acks same key: the rig starts", false)
		return
	_show_all(rig, SCREEN)
	var host: NetRelayScript = rig.relay(HOST)
	var key: Vector2i = host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var first: PackedInt32Array = host.gate_state().loaded_seats
	var again: Vector2i = host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var reloaded: PackedInt32Array = host.gate_state().loaded_seats
	rig.relay(LATE).set_shown_screen(OTHER_SCREEN)
	host.open_gate(SCREEN)
	rig.harness.step_until_idle()
	var away: PackedInt32Array = host.gate_state().loaded_seats
	rig.relay(LATE).set_shown_screen(SCREEN)
	rig.harness.step_until_idle()
	_check("load acks same key: a gate opened again with its key is loaded again, no close first", (
			again == key
			and first == PackedInt32Array([0, 1, 2])
			and reloaded == PackedInt32Array([0, 1, 2])
			and away == PackedInt32Array([0, 1])
			and host.gate_state().loaded_seats == PackedInt32Array([0, 1, 2])
			and rig.loaded == [key, key, key]
	), "first %s, again %s, away %s, then %s; told %s" % [
		first, reloaded, away, host.gate_state().loaded_seats, rig.loaded,
	])
	_stop(rig)


# The host's real gameplay screen, on the NetRelay autoload, its peer on the tree's own API:
# Begin, and its first Phase Start, wait for every client to load the screen, a delayed one
# included; then the gate closes and the battle begins.
func _test_battle_start() -> void:
	var case_name: String = (
			"load acks battle: Begin and its first Phase Start wait for every client"
	)
	var battle: Battle = _start_battle()
	if battle == null:
		_check(case_name, false, "the rig didn't start")
		return
	var network: LoopbackNetwork = battle.harness.get_network()
	network.set_delay(LoopbackNetwork.HOST_ID, battle.harness.peer_id(1), DELAY_STEPS)
	for index: int in battle.harness.size():
		battle.relays[index].set_shown_screen(SceneRouter.Screen.GAMEPLAY)
	battle.screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_root.add_child(battle.screen)
	var key: Vector2i = NetRelay.gate_state().key
	var held_at_open: bool = CampaignService.session.encounter == null
	NetRelay.set_shown_screen(SceneRouter.Screen.GAMEPLAY)
	for _step: int in EARLY_STEPS:
		battle.step()
	var held_early: bool = (
			CampaignService.session.encounter == null
			and NetRelay.gate_state().loaded_seats == PackedInt32Array([0, 1])
	)
	battle.settle()
	network.set_delay(LoopbackNetwork.HOST_ID, battle.harness.peer_id(1), 0)
	var encounter: CombatEncounter = CampaignService.session.encounter
	var host_map: CombatSession = null
	if encounter != null:
		host_map = encounter.session_of_seat(CampaignData.HOST_SEAT)
	_check(case_name, (
			key.y == SceneRouter.Screen.GAMEPLAY
			and held_at_open and held_early
			and host_map != null and _has_phase_start(host_map)
			and not NetRelay.gate_state().is_open()
			and not battle.relays[0].gate_state().is_open()
	), "key %s; held %s, %s; begun %s; gate %s" % [
		key, held_at_open, held_early, encounter != null, NetRelay.gate_state().to_args(),
	])
	_stop_battle(battle)


# A solo run's gameplay screen begins its battle as it opens, with no gate.
func _test_solo() -> void:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(1)
	var err: Error = SaveService.start_new_solo_run(RUN_SEED)
	var run: CampaignSession = CampaignService.session
	if err != OK or run == null or run.run == null:
		_check("load acks solo: a solo run starts", false, error_string(err))
		_end_run(CampaignData.Mode.SOLO)
		return
	run.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	CampaignService.submit_command(ChooseNodeCommand.new(0, run.run.graph.nodes_on_floor(1)[0]))
	var screen: Node = (load(GAMEPLAY_SCENE) as PackedScene).instantiate()
	_root.add_child(screen)
	_check("load acks solo: a solo battle begins as its screen opens, with no gate", (
			run.encounter != null and not NetRelay.gate_state().is_open()
	))
	screen.free()
	_end_run(CampaignData.Mode.SOLO)


# Every relay of the rig shows screen, taking input.
func _show_all(rig: Rig, screen: SceneRouter.Screen) -> void:
	for index: int in rig.harness.size():
		rig.relay(index).set_shown_screen(screen)


# A three-seat multiplayer run through SaveService, no starting offers left, a harness with a
# relay under each branch, each seated by its own directory, and a mirror on each client, built
# from the host's state. Null, undone, when any of it fails.
func _start() -> Rig:
	var session: CampaignSession = _start_run()
	if session == null:
		return null
	var rig: Rig = Rig.new()
	rig.harness = NetHarness.new(_root)
	if not rig.harness.start(SEAT_COUNT - 1):
		_stop(rig)
		return null
	for index: int in rig.harness.size():
		var relay: NetRelayScript = NetRelayScript.new()
		relay.name = RELAY_NAME
		rig.harness.branch(index).add_child(relay)
		relay.seats = _directory(rig.harness)
		rig.relays.append(relay)
	rig.relay(HOST).gate_loaded.connect(rig.on_gate_loaded)
	rig.relay(HOST).gate_changed.connect(rig.on_host_gate_changed)
	for index: int in range(1, rig.harness.size()):
		var mirror: ClientMirror = ClientMirror.new(rig.relay(index), session.rng.run_seed)
		rig.mirrors.append(mirror)
		mirror.start()
	rig.harness.step_until_idle()
	for mirror: ClientMirror in rig.mirrors:
		if mirror.session == null:
			_stop(rig)
			return null
	return rig


func _stop(rig: Rig) -> void:
	for mirror: ClientMirror in rig.mirrors:
		mirror.close()
	rig.harness.stop()
	_end_run(CampaignData.Mode.MULTIPLAYER)


# The battle's rig: two client branches on the loopback network, the host's peer on the tree's own
# API (so the NetRelay autoload is the host, as the gameplay screen uses it), every relay seated
# and each client's mirror built; the run in its first Standard combat, the host's opening swap
# off so its map runs Phase Start at Begin. Null, undone, when any of it fails.
func _start_battle() -> Battle:
	var session: CampaignSession = _start_run()
	if session == null:
		return null
	var battle: Battle = Battle.new()
	battle.api = _root.get_tree().get_multiplayer()
	battle.kept_peer = battle.api.multiplayer_peer
	battle.kept_swap = SaveService.settings.is_opening_swap_on
	SaveService.settings.is_opening_swap_on = false
	battle.harness = NetHarness.new(_root)
	var network: LoopbackNetwork = battle.harness.get_network()
	battle.api.multiplayer_peer = network.create_host()
	var clients: Array[MultiplayerPeer] = []
	for _index: int in SEAT_COUNT - 1:
		clients.append(network.create_client())
	battle.harness.start_with_peers(clients)
	battle.settle()
	var seats: Dictionary[int, int] = {CampaignData.HOST_SEAT: LoopbackNetwork.HOST_ID}
	for index: int in battle.harness.size():
		seats[index + 1] = battle.harness.peer_id(index)
	NetRelay.seats = _directory_of(seats)
	for index: int in battle.harness.size():
		var relay: NetRelayScript = NetRelayScript.new()
		relay.name = RELAY_NAME
		battle.harness.branch(index).add_child(relay)
		relay.seats = _directory_of(seats)
		battle.relays.append(relay)
		var mirror: ClientMirror = ClientMirror.new(relay, session.rng.run_seed)
		battle.mirrors.append(mirror)
		mirror.start()
	battle.settle()
	var node: int = -1
	for next: int in session.run.next_nodes():
		if session.run.graph.type_of(next) == CampaignGraph.NodeType.STANDARD:
			node = next
			break
	for seat: int in session.seats:
		CampaignService.submit_command(RouteVoteCommand.for_session(session, seat, node))
	CampaignService.submit_command(RouteDrawCommand.for_session(session))
	battle.settle()
	var is_ready: bool = node >= 0 and session.run.flow.stage == RunFlow.Stage.NODE
	for mirror: ClientMirror in battle.mirrors:
		is_ready = is_ready and mirror.session != null
	if not is_ready:
		_stop_battle(battle)
		return null
	return battle


func _stop_battle(battle: Battle) -> void:
	if is_instance_valid(battle.screen):
		battle.screen.free()
	NetRelay.set_shown_screen(NetRelayScript.NO_SCREEN)
	NetRelay.close_gate()
	for mirror: ClientMirror in battle.mirrors:
		mirror.close()
	battle.harness.stop()
	if battle.api.multiplayer_peer != null:
		battle.api.multiplayer_peer.close()
	battle.api.multiplayer_peer = battle.kept_peer
	NetRelay.seats = null
	SaveService.settings.is_opening_swap_on = battle.kept_swap
	_end_run(CampaignData.Mode.MULTIPLAYER)


# A three-seat multiplayer run through SaveService with no starting offers left; null, undone,
# when it doesn't start.
func _start_run() -> CampaignSession:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(1)
	var steam_ids: PackedInt64Array = []
	for seat: int in SEAT_COUNT:
		steam_ids.append(FIRST_STEAM_ID + seat)
	var started: Error = SaveService.start_new_multiplayer_run(steam_ids)
	var session: CampaignSession = CampaignService.session
	if started != OK or session == null or session.run == null:
		_end_run(CampaignData.Mode.MULTIPLAYER)
		return null
	for seat: int in session.run.seat_numbers():
		session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


func _end_run(mode: CampaignData.Mode) -> void:
	if mode == CampaignData.Mode.MULTIPLAYER and SaveService.has_multiplayer_campaign():
		SaveService.abandon_run(mode)
	elif mode == CampaignData.Mode.SOLO and SaveService.campaign != null:
		SaveService.abandon_run(mode)
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")


# A directory seating each harness branch's peer as its index's seat.
func _directory(harness: NetHarness) -> SeatDirectory:
	var peers: Dictionary[int, int] = {}
	for seat: int in SEAT_COUNT:
		peers[seat] = harness.peer_id(seat)
	return _directory_of(peers)


func _directory_of(peers_by_seat: Dictionary[int, int]) -> SeatDirectory:
	var directory: SeatDirectory = SeatDirectory.new()
	for seat: int in peers_by_seat:
		directory.add_seat(seat, FIRST_STEAM_ID + seat, peers_by_seat[seat])
	return directory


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


static func _has_phase_start(map: CombatSession) -> bool:
	for fact: CombatFact in map.engine.fact_log:
		if fact.kind == CombatFact.Kind.PHASE_START:
			return true
	return false


# One case's peers: the harness, each branch's relay, each client's mirror, and what the host's
# relay told: every seat loaded, and how many gate changes it announced.
class Rig:
	extends RefCounted

	var harness: NetHarness = null
	var relays: Array[Node] = []
	var mirrors: Array[ClientMirror] = []
	var loaded: Array[Vector2i] = []
	var host_changes: int = 0

	func relay(index: int) -> NetRelayScript:
		return relays[index] as NetRelayScript

	func on_gate_loaded(key: Vector2i) -> void:
		loaded.append(key)

	func on_host_gate_changed(
			_key: Vector2i,
			_ready_seats: PackedInt32Array,
			_loaded_seats: PackedInt32Array,
			_progress_by_seat: Dictionary[int, float],
			_names: Dictionary[int, String],
	) -> void:
		host_changes += 1


# The battle case's peers: the tree's API, now the host's, with the peer it had; the client
# branches with their relays and mirrors; the gameplay screen; the opening-swap setting it had.
class Battle:
	extends RefCounted

	var api: MultiplayerAPI = null
	var kept_peer: MultiplayerPeer = null
	var kept_swap: bool = true
	var harness: NetHarness = null
	var relays: Array[NetRelayScript] = []
	var mirrors: Array[ClientMirror] = []
	var screen: BattleScreen = null

	# One loopback step, then a poll of every client branch and of the host's API.
	func step() -> void:
		harness.get_network().step()
		harness.poll()
		api.poll()

	# Steps until the loopback network is idle, at most NetHarness.STEP_LIMIT steps.
	func settle() -> void:
		for _taken: int in NetHarness.STEP_LIMIT:
			if harness.get_network().is_idle():
				return
			step()
