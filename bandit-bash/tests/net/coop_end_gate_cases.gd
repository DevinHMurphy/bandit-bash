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
## A co-op seat's Ready at the battle's end gate, for tests/net/run_all.gd, with one machine's real
## gameplay screen on the NetRelay autoload (the tree's API) and the others harness branches. A
## client's Ready goes once every map has ended and its viewed board has settled, wherever the
## battle's last batch lands (BUG-073): its own map won first and still viewed; the host's map
## viewed when its own ends last; the viewed map ending last, only once its board played the end.
## A forfeit that ends the last map being fought sends only encounter facts, and still brings the
## host's board (two seats) and a staying client's (three) to the end gate (BUG-078); a forfeiter
## with a unit on a teammate's map still in play leaves the battle going on, also when a mirror
## hears its landing and the forfeit with no frame between (BUG-079); no forfeit makes a mirror's
## hash differ. Each won case ends at COMBAT_RESULTS; a lost run opens no end gate and goes to
## RESULTS. Skipped without a test user folder.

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

# The forfeit's three-seat run: the seat that leaves, a harness client beside the tree's client.
const LEAVER: int = 2
const FORFEIT_SEAT_COUNT: int = 3

# The host screen's end banner time, in seconds: its hold never ends inside a case, so the screen
# never routes; the case ends the battle itself.
const LONG_HOLD: float = 600.0

# What CombatEncounter.apply_batch() logs, as a warning, when a mirror's battle differs from the
# host's; the resync that follows repairs it, so a case reads the log.
const MISMATCH_TEXT: String = "mirror hash mismatch"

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
	# "A lost co-op run" is CombatEncounter.is_run_lost() (a map frozen, no help left),
	# whose end opens no gate, not a battle whose every map ended lost.
	_test_lost_run()
	_test_forfeit_on_host(
			"coop end gate forfeit: the host's map won, the client forfeits on the last map being"
			+ " fought: the host's board holds the end and its gate lets it through once the seat"
			+ " is let go; the forfeiter gets its record; the host to COMBAT_RESULTS (BUG-078)",
			false
	)
	_test_forfeit_on_host(
			"coop end gate forfeit: the client forfeits with its unit on the host's map still in"
			+ " play: the battle goes on; the host's map won, its gate lets it through; the host to"
			+ " COMBAT_RESULTS",
			true
	)
	_test_forfeit_on_host(
			"coop end gate forfeit: the client forfeits with its unit's landing not yet read on its"
			+ " mirror: no hash differs; the battle goes on, the host to COMBAT_RESULTS (BUG-079)",
			true, false
	)
	_test_forfeit_on_client(
			"coop end gate forfeit, three seats: the host's and the client's maps won, the third"
			+ " seat forfeits on the last map being fought: the client's Ready goes, both through,"
			+ " everyone to COMBAT_RESULTS (BUG-078)",
			false
	)
	_test_forfeit_on_client(
			"coop end gate forfeit, three seats: the third seat forfeits with its unit on the"
			+ " host's map still in play: no Ready yet; the host's map won, the client's Ready"
			+ " goes, both through, everyone to COMBAT_RESULTS",
			true
	)
	_test_forfeit_on_client(
			"coop end gate forfeit, three seats: the client hears the third seat's landing and"
			+ " forfeit with no frame between: no hash differs, the landing kept; then both"
			+ " through, everyone to COMBAT_RESULTS (BUG-079)",
			true, false
	)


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


# Two seats, the host's real screen viewing its own map: the client forfeits through its mirror, as
# a player does, and the host's relay resolves it and lets the seat go. With has_unit_away, the
# client's map was won first and one of its units landed on the host's map, so the battle goes on
# until the host's map is won; else the host's map was won first and the forfeit ends the battle,
# its only batch the encounter's. Either way the host's board holds the end, its end gate lets it
# through, the forfeiter hears its record, and the host's end goes to COMBAT_RESULTS. Without
# is_settled, nothing reads the client's mirror between the landing and the forfeit. No mirror
# logs a hash mismatch.
func _test_forfeit_on_host(
		case_name: String, has_unit_away: bool, is_settled: bool = true
) -> void:
	var rig: Rig = _start_on_host(WON_SEED)
	if rig == null:
		_check(case_name, false, "the rig didn't start")
		return
	var battle: CombatEncounter = rig.host.encounter
	var own: CombatSession = battle.session_of_seat(HOST)
	var view: BattleView = rig.screen.get_view()
	var catcher: ErrorCatcher = ErrorCatcher.new()
	OS.add_logger(catcher)
	var visitor: String = ""
	if has_unit_away:
		_end_map(rig, battle.session_of_seat(CLIENT), PLAYER)
		visitor = _land_visitor(rig, battle, battle.session_of_seat(CLIENT), own, is_settled)
	else:
		_end_map(rig, own, PLAYER)
	BattleViewCases.settle(view)
	var was_held: bool = rig.screen.is_end_held()
	rig.mirrors[CLIENT].submit_campaign(ForfeitCommand.new(CLIENT))
	rig.settle()
	OS.remove_logger(catcher)
	var mismatches: PackedStringArray = _mismatches(catcher)
	var is_let_go: bool = (
			battle.forfeited_seats() == PackedInt32Array([CLIENT])
			and NetRelay.seats.state_of(CLIENT) == SeatDirectory.State.REMOVED
			and rig.left == PackedInt32Array([CLIENT])
	)
	var is_going_on: bool = true
	if has_unit_away:
		is_going_on = (
				not visitor.is_empty() and not own.state.has_unit(visitor)
				and not battle.is_finished() and not rig.screen.is_end_held()
				and rig.released.is_empty()
		)
		_end_map(rig, own, PLAYER)
	BattleViewCases.settle(view)
	rig.settle()
	var is_held: bool = rig.screen.is_end_held()
	var is_through: bool = rig.released.size() == 1 and rig.released[0].y == GAMEPLAY
	var ended: CampaignSession.BattleResult = CampaignService.end_battle()
	var host_next: SceneRouter.Screen = BattleScreen.screen_after_battle(CampaignService.session)
	_check(case_name, (
			not was_held and is_let_go and is_going_on and is_held and is_through
			and ended != null
			and host_next == SceneRouter.Screen.COMBAT_RESULTS
			and mismatches.is_empty()
	), "held before %s; forfeited %s, let go %s, record heard by %s; visitor %s, going on %s;"
			% [was_held, battle.forfeited_seats(), is_let_go, rig.left, visitor, is_going_on]
			+ " held %s, through %s; host to %s; mismatches %s" % [
				is_held, rig.released, SceneRouter.Screen.find_key(host_next), mismatches,
			])
	_stop(rig)


# Three seats, the client's real screen viewing its own map, won: the third seat, a harness client,
# forfeits, the host resolving it and letting the seat go (_forfeit_on_host()). With has_unit_away,
# the third seat's map was won first and one of its units landed on the host's map, so the battle
# goes on until the host's map is won; else the host's map was won first and the forfeit ends the
# battle, its only batch the encounter's. Then the client's Ready reaches the host's gate, both go
# through, and the host's end takes everyone to COMBAT_RESULTS. Without is_settled, the client's
# mirror hears the landing and the forfeit with nothing reading it between, its own map's end
# heard after the forfeit; the leaver stays a sender to the host's map, as on the host. No mirror
# logs a hash mismatch.
func _test_forfeit_on_client(
		case_name: String, has_unit_away: bool, is_settled: bool = true
) -> void:
	# The client's side of a forfeit needs three seats: only a client forfeits
	# (ForfeitCommand), so a two-seat battle has no client left to reach the end gate.
	var rig: Rig = _start(WON_SEED, FORFEIT_SEAT_COUNT)
	if rig == null:
		_check(case_name, false, "the rig didn't start")
		return
	var battle: CombatEncounter = rig.host.encounter
	var host_map: CombatSession = battle.session_of_seat(HOST)
	var view: BattleView = rig.screen.get_view()
	var catcher: ErrorCatcher = ErrorCatcher.new()
	OS.add_logger(catcher)
	var visitor: String = ""
	if has_unit_away:
		_end_map(rig, battle.session_of_seat(LEAVER), PLAYER)
		visitor = _land_visitor(
				rig, battle, battle.session_of_seat(LEAVER), host_map, is_settled
		)
	else:
		_end_map(rig, host_map, PLAYER)
	var was_ready: bool = false
	if is_settled:
		_end_map(rig, battle.session_of_seat(CLIENT), PLAYER)
		BattleViewCases.settle(view)
		rig.settle()
		was_ready = rig.screen._end_gate != null
	var is_forfeited: bool = _forfeit_on_host(rig, LEAVER)
	OS.remove_logger(catcher)
	var mismatches: PackedStringArray = _mismatches(catcher)
	var copy: CombatEncounter = rig.mirror.session.encounter
	var is_kept: bool = (
			copy.senders_of(host_map.session_id) == battle.senders_of(host_map.session_id)
			and copy.senders_of(host_map.session_id) == PackedInt32Array([LEAVER])
			and copy.state_hash() == battle.state_hash()
	)
	if not is_settled:
		_end_map(rig, battle.session_of_seat(CLIENT), PLAYER)
		BattleViewCases.settle(view)
		rig.settle()
	var is_let_go: bool = (
			is_forfeited
			and copy.forfeited_seats() == PackedInt32Array([LEAVER])
			and NetRelay.seats.state_of(LEAVER) == SeatDirectory.State.REMOVED
			and rig.left == PackedInt32Array([LEAVER])
	)
	var is_going_on: bool = true
	if has_unit_away:
		is_going_on = (
				not visitor.is_empty() and is_kept
				and not copy.get_session(host_map.session_id).state.has_unit(visitor)
				and not copy.is_finished() and rig.screen._end_gate == null
		)
		_end_map(rig, host_map, PLAYER)
	var is_ready: bool = rig.screen._end_gate != null and rig.screen._end_gate.is_ready()
	rig.host_gate = ScreenGate.new(GAMEPLAY, null, rig.host_relay)
	rig.host_gate.set_ready(true)
	rig.settle()
	var gate: ReadyGate.GateState = rig.host_relay.gate_state()
	var is_through: bool = rig.released.size() == 1 and rig.released[0].y == GAMEPLAY
	CampaignService.session = rig.host
	var ended: CampaignSession.BattleResult = CampaignService.end_battle()
	var host_next: SceneRouter.Screen = BattleScreen.screen_after_battle(CampaignService.session)
	rig.settle()
	var mirrored: CampaignSession = rig.mirror.session
	var client_next: int = -1
	if mirrored != null and mirrored.encounter == null:
		client_next = RunScreen.of(mirrored)
	_check(case_name, (
			not was_ready and is_let_go and is_going_on and is_ready and is_through
			and ended != null
			and host_next == SceneRouter.Screen.COMBAT_RESULTS
			and client_next == SceneRouter.Screen.COMBAT_RESULTS
			and mismatches.is_empty()
	), "Ready before %s; forfeited %s, let go %s, record heard by %s; visitor %s, going on %s;"
			% [was_ready, copy.forfeited_seats(), is_let_go, rig.left, visitor, is_going_on]
			+ " kept %s, mismatches %s;" % [is_kept, mismatches]
			+ " client Ready %s; gate ready %s loaded %s, through %s; host to %s, client to %s" % [
				is_ready, gate.ready_seats, gate.loaded_seats, rig.released,
				SceneRouter.Screen.find_key(host_next), SceneRouter.Screen.find_key(client_next),
			])
	_stop(rig)


# The client rig: a multiplayer run of seat_count seats on seed_text begun in its floor-1 Standard
# battle with no opening swap; the tree's API a loopback client holding the client's seat; the host
# a harness branch whose relay follows the run, shows the battle and holds the gate; with three
# seats, the leaver's seat a second harness client with a relay; the client's mirror, built from
# the host's snapshot, shown as the run on the client's gameplay screen, which views its own map.
# Null, undone, when any of it fails.
func _start(seed_text: String, seat_count: int = SEAT_COUNT) -> Rig:
	var host: CampaignSession = _start_battle(seed_text, seat_count)
	if host == null:
		return null
	var rig: Rig = Rig.new()
	rig.host = host
	rig.api = _root.get_tree().get_multiplayer()
	rig.kept_peer = rig.api.multiplayer_peer
	rig.harness = NetHarness.new(_root)
	var network: LoopbackNetwork = rig.harness.get_network()
	var branch_peers: Array[MultiplayerPeer] = [network.create_host()]
	if seat_count > SEAT_COUNT:
		branch_peers.append(network.create_client())
	rig.harness.start_with_peers(branch_peers)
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
	if seat_count > SEAT_COUNT:
		peers[LEAVER] = rig.harness.peer_id(1)
	rig.host_relay = NetRelayScript.new()
	rig.host_relay.name = RELAY_NAME
	rig.harness.branch(0).add_child(rig.host_relay)
	rig.host_relay.seats = _directory_of(peers)
	rig.host_relay.set_shown_screen(GAMEPLAY)
	rig.host_relay.gate_released.connect(rig.on_host_gate_released)
	if seat_count > SEAT_COUNT:
		var leaver: NetRelayScript = NetRelayScript.new()
		leaver.name = RELAY_NAME
		rig.harness.branch(1).add_child(leaver)
		leaver.seats = _directory_of(peers)
		leaver.left_run.connect(rig.on_left_run.bind(LEAVER))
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


# The host rig: a two-seat multiplayer run on seed_text begun as _start_battle() begins it; the
# tree's API the loopback host, so the NetRelay autoload is the host's relay and the host's real
# gameplay screen runs on it, viewing its own map with a hold that never ends here; the client a
# harness branch with its relay and mirror, built from the host's snapshot. Null, undone, when any
# of it fails.
func _start_on_host(seed_text: String) -> Rig:
	var host: CampaignSession = _start_battle(seed_text, SEAT_COUNT)
	if host == null:
		return null
	var rig: Rig = Rig.new()
	rig.is_host_screen = true
	rig.host = host
	rig.api = _root.get_tree().get_multiplayer()
	rig.kept_peer = rig.api.multiplayer_peer
	rig.harness = NetHarness.new(_root)
	var network: LoopbackNetwork = rig.harness.get_network()
	rig.api.multiplayer_peer = network.create_host()
	var clients: Array[MultiplayerPeer] = [network.create_client()]
	rig.harness.start_with_peers(clients)
	rig.settle()
	var peers: Dictionary[int, int] = {
		HOST: LoopbackNetwork.HOST_ID, CLIENT: rig.harness.peer_id(0),
	}
	NetRelay.seats = _directory_of(peers)
	var relay: NetRelayScript = NetRelayScript.new()
	relay.name = RELAY_NAME
	rig.harness.branch(0).add_child(relay)
	relay.seats = _directory_of(peers)
	relay.left_run.connect(rig.on_left_run.bind(CLIENT))
	var mirror: ClientMirror = ClientMirror.new(relay, host.rng.run_seed)
	rig.mirrors[CLIENT] = mirror
	mirror.start()
	rig.settle()
	if mirror.session == null or mirror.session.encounter == null:
		_stop(rig)
		return null
	NetRelay.gate_released.connect(rig.on_host_gate_released)
	rig.screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	rig.screen.end_banner_time = LONG_HOLD
	_root.add_child(rig.screen)
	NetRelay.set_shown_screen(GAMEPLAY)
	rig.settle()
	if rig.screen.get_view().get_session() != host.encounter.session_of_seat(HOST):
		_stop(rig)
		return null
	return rig


# The screen, gates and mirrors go, the run back on the host's session; the tree's peer goes
# before the harness branches, and nothing polls them after, so no machine here hears another
# lost. On the host rig the host's gate closes first, while the tree is still the host, and the
# let-go forfeiter's cut-off timer goes, as a later case's loopback peer may reuse its id.
func _stop(rig: Rig) -> void:
	if is_instance_valid(rig.screen):
		rig.screen.free()
	if rig.host_gate != null:
		rig.host_gate.close()
	if NetRelay.gate_released.is_connected(rig.on_host_gate_released):
		NetRelay.gate_released.disconnect(rig.on_host_gate_released)
	if rig.is_host_screen:
		NetRelay.close_gate()
		NetRelay._letting_go.clear()
	if CampaignService.session != null and CampaignService.session.is_mirror:
		CampaignService.session = rig.host
	if CampaignService.session != null:
		CampaignService.set_local_seat(HOST)
	NetRelay.set_shown_screen(NetRelayScript.NO_SCREEN)
	if rig.mirror != null:
		rig.mirror.close()
	for mirror: ClientMirror in rig.mirrors.values():
		mirror.close()
	var tree_peer: MultiplayerPeer = rig.api.multiplayer_peer
	rig.api.multiplayer_peer = rig.kept_peer
	if tree_peer != null:
		tree_peer.close()
	rig.harness.stop()
	if rig.is_admission_held:
		rig.api.connected_to_server.connect(SteamNetwork._on_multiplayer_connected_to_server)
	NetRelay.seats = null
	_end_run()


# A multiplayer run of seat_count seats on seed_text, no starting offers, in its floor-1 Standard
# battle, begun with no opening swap on any seat and every seat's Start taken. Null, undone, on
# failure.
func _start_battle(seed_text: String, seat_count: int) -> CampaignSession:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(SAVE_NUMBER)
	var steam_ids: PackedInt64Array = []
	for seat: int in seat_count:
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


# On the host, sends a unit of the won map from's own seat to the map to and lands it there now,
# the battle clock waived, as tools may (CombatEncounter.send_unit(), deliver_arrivals()); its
# batches are sent and delivered, then, when is_settled, every mirror stands for a frame. Returns
# its id; empty when none landed.
func _land_visitor(
		rig: Rig,
		battle: CombatEncounter,
		from: CombatSession,
		to: CombatSession,
		is_settled: bool,
) -> String:
	var unit_id: String = ""
	for candidate: String in from.state.units_of(PLAYER):
		if from.seats.has(from.state.seat_of(candidate)):
			unit_id = candidate
			break
	if unit_id.is_empty():
		return ""
	if not battle.send_unit(unit_id, from.session_id, to.session_id, CombatFact.NO_TILE).is_empty():
		return ""
	if not battle.deliver_arrivals(to.session_id).has(unit_id):
		return ""
	to.flush("test landing")
	rig.settle()
	if is_settled:
		_stand_for_a_frame(rig)
	return unit_id


# Stands for a frame on every client mirror: a client's co-op parts read its battle each frame
# (CoopBattle.refresh()), which settles a landing its map's batch brought. An encounter batch heard
# first settles it too (CombatEncounter.apply_batch()).
func _stand_for_a_frame(rig: Rig) -> void:
	var mirrors: Array[ClientMirror] = []
	mirrors.assign(rig.mirrors.values())
	if rig.mirror != null:
		mirrors.append(rig.mirror)
	for mirror: ClientMirror in mirrors:
		if mirror.session != null and mirror.session.encounter != null:
			mirror.session.encounter.units_in_transit()


# The host's side of seat's forfeit in the client rig, as the host's relay runs one a client sent
# (NetRelay's _submit_campaign()): the rules and the seat set aside, as
# CampaignService.forfeit_seat() does (it refuses here, the tree's API being a client), then the
# seat let go. Every batch is sent and delivered. Returns whether the forfeit resolved.
func _forfeit_on_host(rig: Rig, seat: int) -> bool:
	var left: CampaignBatch = rig.host.forfeit_seat(seat)
	if left == null or left.is_rejected():
		return false
	SaveService.set_aside_player(seat)
	rig.host_relay._let_go(seat, rig.host_relay.seats.peer_of_seat(seat))
	rig.settle()
	return true


# The lines catcher kept from a mirror whose battle no longer matched the host's.
func _mismatches(catcher: ErrorCatcher) -> PackedStringArray:
	var found: PackedStringArray = []
	for line: String in catcher.get_errors():
		if line.contains(MISMATCH_TEXT):
			found.append(line)
	return found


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
# SteamNetwork's admission request held back, the harness. The client rig: the host's relay and its
# end gate, the client's mirror and screen. The host rig (is_host_screen): the host's screen, each
# client branch's mirror by seat. Both: each gate key the host's relay let through, and each seat
# whose relay heard its forfeit's record.
class Rig:
	extends RefCounted

	var is_host_screen: bool = false
	var host: CampaignSession = null
	var api: MultiplayerAPI = null
	var kept_peer: MultiplayerPeer = null
	var is_admission_held: bool = false
	var harness: NetHarness = null
	var host_relay: NetRelayScript = null
	var host_gate: ScreenGate = null
	var mirror: ClientMirror = null
	var mirrors: Dictionary[int, ClientMirror] = {}
	var screen: BattleScreen = null
	var released: Array[Vector2i] = []
	var left: PackedInt32Array = []

	# One loopback step, then a poll of the harness branches and of the tree's API.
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

	func on_left_run(_record: ArchiveRecord, seat: int) -> void:
		left.append(seat)
