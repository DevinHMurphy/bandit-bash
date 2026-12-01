# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_end_gate_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## A co-op client's Ready at the battle's end gate, for tests/net/run_all.gd, on a two-seat run
## turned round: the client's real gameplay screen and mirror on the NetRelay autoload (the tree's
## API), the host a harness branch whose relay sends the host's batches and holds the gate. The
## client's Ready goes once every map has ended and its viewed board has settled, wherever the
## battle's last batch lands: its own map won first and still viewed (BUG-073); the host's map
## viewed when its own ends last; the viewed map ending last, its Ready only once its board has
## played the end. Then both seats go through and the host's end takes everyone to COMBAT_RESULTS.
## A lost run opens no end gate and goes to RESULTS. Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const LoopbackNetwork = preload("res://tests/net/harness/loopback_network.gd")
const Fixture = preload("res://tests/campaign/node_fixture.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const CoopBattleCases = preload("res://tests/net/coop_battle_cases.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"
const GAMEPLAY: SceneRouter.Screen = SceneRouter.Screen.GAMEPLAY
const RELAY_NAME: StringName = &"NetRelay"
const HOST: int = CampaignData.HOST_SEAT
const CLIENT: int = 1
const SEAT_COUNT: int = 2
const SAVE_NUMBER: int = 1
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# The campaign's Steam ids are this plus the seat.
const FIRST_STEAM_ID: int = 76561198000000701

# Each map's end is recorded outside any command, so any battle serves the won cases; pinned so
# every run draws the same one. The lost run's seed freezes the client's emptied map with no help
# left, as coop_battle_cases.gd's lost run does.
const WON_SEED: String = CoopBattleCases.VISIT_SEED
const LOST_SEED: String = CoopBattleCases.LOST_SEED


func run() -> void:
	if not _has_test_user_dir():
		_skip("coop end gate: every case", "needs a test user folder (see run_all.gd's class doc)")
		return
	_test_won_end(
			"coop end gate: the client's map won first and still viewed, the host's last: its Ready"
			+ " goes, both through, everyone to COMBAT_RESULTS (BUG-073)",
			CLIENT, PackedInt32Array([CLIENT, HOST]), true
	)
	_test_won_end(
			"coop end gate: the client viewing the host's map when its own ends last: its Ready"
			+ " goes, both through, everyone to COMBAT_RESULTS",
			HOST, PackedInt32Array([HOST, CLIENT]), true
	)
	_test_won_end(
			"coop end gate: the client viewing the map that ends last: its Ready waits for its"
			+ " board to play the end, then both through, everyone to COMBAT_RESULTS",
			CLIENT, PackedInt32Array([HOST, CLIENT]), false
	)
	# ASSUMPTION: "a lost co-op run" is CombatEncounter.is_run_lost() (a map frozen, no help left),
	# whose end opens no gate, not a battle whose every map ended lost.
	_test_lost_run()


# A won battle's end with the client viewing viewed_seat's map and the maps won in order, by seat;
# the client's board plays every end but the last. The host's board settles too, so its seat is
# Ready at the end gate it opens. With is_ready_early, the client's viewed board had already
# settled, so its Ready reaches the gate at once; else only once its board settles. Then the
# host's end takes the run to COMBAT_RESULTS, the client's mirror too.
func _test_won_end(
		case_name: String, viewed_seat: int, order: PackedInt32Array, is_ready_early: bool
) -> void:
	var rig: Rig = _start(WON_SEED)
	if rig == null:
		_check(case_name, false, "the rig didn't start")
		return
	var battle: CombatEncounter = rig.host.encounter
	var view: BattleView = rig.screen.get_view()
	var viewed: int = battle.session_of_seat(viewed_seat).session_id
	var is_viewed: bool = viewed_seat == CLIENT or rig.screen.view_map(viewed)
	for index: int in order.size():
		_end_map(rig, battle.session_of_seat(order[index]), PLAYER)
		if index < order.size() - 1:
			BattleViewCases.settle(view)
	var is_finished: bool = rig.mirror.session.encounter.is_finished()
	rig.host_gate = ScreenGate.new(GAMEPLAY, null, rig.host_relay)
	rig.host_gate.set_ready(true)
	rig.settle()
	var early: ReadyGate.GateState = rig.host_relay.gate_state()
	var released_early: int = rig.released.size()
	var is_waiting_right: bool = released_early == 1 if is_ready_early else (
			released_early == 0
			and early.ready_seats == PackedInt32Array([HOST])
			and early.loaded_seats == PackedInt32Array([HOST, CLIENT])
	)
	BattleViewCases.settle(view)
	rig.settle()
	var is_through: bool = rig.released.size() == 1 and rig.released[0].y == GAMEPLAY
	CampaignService.session = rig.host
	var ended: CampaignSession.BattleResult = CampaignService.end_battle()
	var host_next: SceneRouter.Screen = BattleScreen.screen_after_battle(CampaignService.session)
	rig.settle()
	var copy: CampaignSession = rig.mirror.session
	var client_next: int = -1
	if copy != null and copy.encounter == null:
		client_next = RunScreen.of(copy)
	_check(case_name, (
			is_viewed and is_finished and is_waiting_right and is_through
			and ended != null
			and host_next == SceneRouter.Screen.COMBAT_RESULTS
			and client_next == SceneRouter.Screen.COMBAT_RESULTS
	), "viewed s%d %s, maps ended %s, all ended on the client %s; at the host's Ready %d through,"
			% [viewed, is_viewed, order, is_finished, released_early]
			+ " gate ready %s loaded %s; then through %s; host to %s, client to %s" % [
				early.ready_seats, early.loaded_seats, rig.released,
				SceneRouter.Screen.find_key(host_next), SceneRouter.Screen.find_key(client_next),
			])
	_stop(rig)


# A lost co-op run: the host's map lost, the client's own emptied and frozen with no help left.
# The client's screen shows the run lost and makes no end gate, so no Ready goes; the host's end
# (after its hold, with no gate) ends the run, to RESULTS, and the client's mirror closes its
# battle.
func _test_lost_run() -> void:
	var case_name: String = (
			"coop end gate: a lost co-op run opens no end gate; the client sends no Ready, and the"
			+ " host's end goes to RESULTS"
	)
	var rig: Rig = _start(LOST_SEED)
	if rig == null:
		_check(case_name, false, "the rig didn't start")
		return
	var battle: CombatEncounter = rig.host.encounter
	var own: CombatSession = battle.session_of_seat(CLIENT)
	_end_map(rig, battle.session_of_seat(HOST), ENEMY)
	var everyone: Array[String] = []
	everyone.assign(own.state.units_of(PLAYER))
	var fell: String = _resolve(
			rig.host, CoopBattleCases.FellFixture.new(CLIENT, everyone), own.session_id
	)
	rig.settle()
	BattleViewCases.settle(rig.screen.get_view())
	# Stands for a frame: the co-op parts read the run's loss each frame.
	rig.screen.get_coop().refresh()
	rig.settle()
	var is_lost: bool = (
			rig.mirror.session.encounter.is_run_lost()
			and rig.screen.get_coop().is_run_lost_shown()
	)
	var is_gateless: bool = (
			rig.screen._end_gate == null
			and not rig.host_relay.gate_state().is_open()
			and not NetRelay.gate_state().is_open()
	)
	CampaignService.session = rig.host
	var ended: CampaignSession.BattleResult = CampaignService.end_battle()
	var host_next: SceneRouter.Screen = BattleScreen.screen_after_battle(CampaignService.session)
	rig.settle()
	var copy: CampaignSession = rig.mirror.session
	var is_closed: bool = copy != null and copy.encounter == null
	var record: ArchiveRecord = SaveService.take_ended_run()
	_check(case_name, (
			fell.is_empty() and is_lost and is_gateless and ended != null
			and host_next == SceneRouter.Screen.RESULTS
			and record != null and not record.won
			and is_closed
	), "fell %s, lost %s, no gate %s, host to %s, archived %s, client's battle closed %s" % [
		fell, is_lost, is_gateless, SceneRouter.Screen.find_key(host_next), record != null,
		is_closed,
	])
	_stop(rig)


# The rig: a two-seat multiplayer run on seed_text begun in its floor-1 Standard battle with no
# opening swap; the tree's API a loopback client holding the client's seat; the host a harness
# branch whose relay follows the run, shows the battle and holds the gate; the client's mirror,
# built from the host's snapshot, shown as the run on the client's gameplay screen, which views
# its own map. Null, undone, when any of it fails.
func _start(seed_text: String) -> Rig:
	var host: CampaignSession = _start_battle(seed_text)
	if host == null:
		return null
	var rig: Rig = Rig.new()
	rig.host = host
	rig.api = _root.get_tree().get_multiplayer()
	rig.kept_peer = rig.api.multiplayer_peer
	rig.harness = NetHarness.new(_root)
	var network: LoopbackNetwork = rig.harness.get_network()
	var hosts: Array[MultiplayerPeer] = [network.create_host()]
	rig.harness.start_with_peers(hosts)
	# SteamNetwork asks the host for admission on connecting, and the host's branch has no
	# SteamNetwork to hear it: held back while the rig is up.
	var admission: Callable = SteamNetwork._on_multiplayer_connected_to_server
	rig.is_admission_held = rig.api.connected_to_server.is_connected(admission)
	if rig.is_admission_held:
		rig.api.connected_to_server.disconnect(admission)
	rig.api.multiplayer_peer = network.create_client()
	rig.settle()
	var peers: Dictionary[int, int] = {
		HOST: LoopbackNetwork.HOST_ID, CLIENT: rig.api.get_unique_id(),
	}
	rig.host_relay = NetRelayScript.new()
	rig.host_relay.name = RELAY_NAME
	rig.harness.branch(0).add_child(rig.host_relay)
	rig.host_relay.seats = _directory_of(peers)
	rig.host_relay.set_shown_screen(GAMEPLAY)
	rig.host_relay.gate_released.connect(rig.on_host_gate_released)
	NetRelay.seats = _directory_of(peers)
	rig.mirror = ClientMirror.new(NetRelay, host.rng.run_seed)
	rig.mirror.start()
	rig.settle()
	var copy: CampaignSession = rig.mirror.session
	if copy == null or copy.encounter == null:
		_stop(rig)
		return null
	CampaignService.session = copy
	if not CampaignService.set_local_seat(CLIENT):
		_stop(rig)
		return null
	rig.screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	rig.screen.end_banner_time = 0.0
	_root.add_child(rig.screen)
	NetRelay.set_shown_screen(GAMEPLAY)
	rig.settle()
	if rig.screen.get_view().get_session() != copy.encounter.session_of_seat(CLIENT):
		_stop(rig)
		return null
	return rig


# The screen, gate and mirror go, the run back on the host's session; the tree's client peer goes
# before the host's branch, and nothing polls it after, so no machine here hears its host lost.
func _stop(rig: Rig) -> void:
	if is_instance_valid(rig.screen):
		rig.screen.free()
	if rig.host_gate != null:
		rig.host_gate.close()
	if CampaignService.session != null and CampaignService.session.is_mirror:
		CampaignService.session = rig.host
	if CampaignService.session != null:
		CampaignService.set_local_seat(HOST)
	NetRelay.set_shown_screen(NetRelayScript.NO_SCREEN)
	if rig.mirror != null:
		rig.mirror.close()
	var client_peer: MultiplayerPeer = rig.api.multiplayer_peer
	rig.api.multiplayer_peer = rig.kept_peer
	if client_peer != null:
		client_peer.close()
	rig.harness.stop()
	if rig.is_admission_held:
		rig.api.connected_to_server.connect(SteamNetwork._on_multiplayer_connected_to_server)
	NetRelay.seats = null
	_end_run()


# A two-seat multiplayer run on seed_text, no starting offers, in its floor-1 Standard battle,
# begun with no opening swap on any seat and every seat's Start taken. Null, undone, on failure.
func _start_battle(seed_text: String) -> CampaignSession:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(SAVE_NUMBER)
	var steam_ids: PackedInt64Array = []
	for seat: int in SEAT_COUNT:
		steam_ids.append(FIRST_STEAM_ID + seat)
	if SaveService.start_new_multiplayer_run(steam_ids) != OK:
		_end_run()
		return null
	# The run is rebuilt on the seed, as the debug command line's --run-seed= would make it.
	SaveService.campaign.run_seed = RunSeed.parse(seed_text)
	SaveService.campaign_activated.emit(CampaignData.Mode.MULTIPLAYER, false)
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null:
		_end_run()
		return null
	for seat: int in session.run.seat_numbers():
		session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	if not Fixture.enter(session.run, CampaignGraph.NodeType.STANDARD):
		_end_run()
		return null
	var request: CampaignSession.BattleRequest = session.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		_end_run()
		return null
	for seat: int in session.run.seat_numbers():
		request.opening_swap[seat] = false
	if CampaignService.begin_battle(request) != OK or session.encounter == null:
		_end_run()
		return null
	for map: CombatSession in session.encounter.get_sessions():
		for seat: int in map.state.seats_to_start.duplicate():
			_resolve(session, StartCommand.new(seat), map.session_id)
	return session


# Resolves command on the host's map session_id directly on its battle, as the host's
# CampaignService.submit_combat() does (the tree's API is the client's here); returns its
# refusal, empty when it resolved. The host's relay sends the batches.
func _resolve(host: CampaignSession, command: Command, session_id: int) -> String:
	host.encounter.submit(command, session_id)
	for batch: CombatSession.FactBatch in host.encounter.resolve_queued():
		if batch.is_rejected() and batch.arrival == command.arrival:
			return batch.rejected_reason
	return ""


# Ends map's combat with winner on the host, outside any command, as the objectives check would;
# sent as its own batch, and delivered.
func _end_map(rig: Rig, map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	map.engine.record(ended)
	map.flush("test end")
	rig.settle()


func _end_run() -> void:
	if SaveService.has_multiplayer_campaign():
		SaveService.abandon_run(CampaignData.Mode.MULTIPLAYER)
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")


func _directory_of(peers_by_seat: Dictionary[int, int]) -> SeatDirectory:
	var directory: SeatDirectory = SeatDirectory.new()
	for seat: int in peers_by_seat:
		directory.add_seat(seat, FIRST_STEAM_ID + seat, peers_by_seat[seat])
	return directory


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# One case's peers and what it changed to put back: the host's run, the tree's API and its peer,
# SteamNetwork's admission request held back, the harness with the host's relay and its end gate,
# the client's mirror and screen, and each gate key the host's relay let through.
class Rig:
	extends RefCounted

	var host: CampaignSession = null
	var api: MultiplayerAPI = null
	var kept_peer: MultiplayerPeer = null
	var is_admission_held: bool = false
	var harness: NetHarness = null
	var host_relay: NetRelayScript = null
	var host_gate: ScreenGate = null
	var mirror: ClientMirror = null
	var screen: BattleScreen = null
	var released: Array[Vector2i] = []

	# One loopback step, then a poll of the host's branch and of the tree's (the client's) API.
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

	func on_host_gate_released(key: Vector2i) -> void:
		released.append(key)
