# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_ready_gate_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## Route votes open until Ready at the co-op map's ready gate, for tests/net/run_all.gd: a
## two-seat multiplayer run with the host's real map screen on the NetRelay autoload and the client
## as a harness branch with its relay and mirror. A Ready client's vote is refused by the host and
## shown locked; taken back, it changes. The host's Ready is disabled until it votes, and its own
## vote is locked while Ready. A client Ready with no vote follows the host's at the draw, which
## comes only once both are Ready, shows on the host for its moment, then routes once; every
## machine holds the same votes, Ready seats and drawn node. A client removed mid-vote lets the
## host's Ready through, and the host, alone, takes its vote. Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const LoopbackNetwork = preload("res://tests/net/harness/loopback_network.gd")
const RouteRecorder = preload("res://tests/net/harness/route_recorder.gd")

const RELAY_NAME: StringName = &"NetRelay"
const ROUTER_NAME: StringName = &"SceneRouter"
const HOST: int = CampaignData.HOST_SEAT
const CLIENT: int = 1
const SEAT_COUNT: int = 2
const FIRST_STEAM_ID: int = 76561198000000001
# A lobby id standing in for a Steam lobby, so the host's routes go to every peer.
const FAKE_LOBBY_ID: int = 0x6A7F
const MAP_PATH: String = "res://ui/campaign/campaign_map_screen.tscn"
const NO_ROUTE: int = -1

# The screens the host's routes go to, loaded here on the main thread and held while the cases
# run, as coop_gate_cases.gd holds them.
const ROUTED: Array[SceneRouter.Screen] = [
	SceneRouter.Screen.CAMPAIGN_MAP, SceneRouter.Screen.GAMEPLAY,
]

var _held_scenes: Array[Resource] = []

# The reasons of the client's commands settled, in order.
var _settled: PackedStringArray = []


func run() -> void:
	if not _has_test_user_dir():
		_skip("route ready gate: every case", "needs a test user folder (run_all.gd's class doc)")
		return
	for screen: SceneRouter.Screen in ROUTED:
		_held_scenes.append(load(SceneRouter.SCREEN_PATHS[screen]))
	_test_client_locked()
	_test_host_needs_vote()
	_test_follower_draw()
	_test_removed_mid_vote()
	_held_scenes.clear()


# The client votes and is Ready: the host shows its vote locked, and refuses its re-vote, which
# changes no machine's vote. Taken back, the client's re-vote goes on every machine.
func _test_client_locked() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("route ready gate lock: the rig starts", false)
		return
	var screen: Node = _open(rig)
	var next: PackedInt32Array = _run().next_nodes()
	var first: int = next[0]
	var last: int = next[next.size() - 1]
	_client_vote(rig, first)
	_client_ready(rig, true)
	var status: RouteVoteStatus = screen.call(&"get_vote_status")
	var map_view: CampaignMapView = screen.call(&"get_map_view")
	var badge: MapVoteBadge = map_view.get_vote_badge(first)
	var shown_locked: bool = (
			badge != null and badge.is_locked(CLIENT)
			and status.get_seat_lines()[CLIENT].ends_with("· Ready, locked")
			and rig.relay.gate_state().ready_seats == PackedInt32Array([CLIENT])
	)
	_settled.clear()
	_client_vote(rig, last)
	var refused: bool = (
			_settled.size() == 1
			and _settled[0] == "seat 1 is Ready; take Ready back to change its vote"
			and _vote_of(_run(), CLIENT) == first
			and _vote_of(rig.mirror.session.run, CLIENT) == first
	)
	_check("route ready gate lock: a Ready client's vote shows locked, and a re-vote is refused", (
			shown_locked and refused
	), "%s; %s; %s" % [status.get_seat_lines(), _settled, _run().route_votes])
	_client_ready(rig, false)
	_settled.clear()
	_client_vote(rig, last)
	badge = map_view.get_vote_badge(last)
	_check("route ready gate lock: taken back, the client's vote changes on every machine", (
			_settled == PackedStringArray([""])
			and _vote_of(_run(), CLIENT) == last
			and _vote_of(rig.mirror.session.run, CLIENT) == last
			and badge != null and not badge.is_locked(CLIENT)
	), "%s; %s" % [_settled, _run().route_votes])
	_stop(rig)


# The host's Ready is disabled, with its reason, until it votes; once Ready, a press on another
# node keeps its vote and says why; taken back, the press moves it.
func _test_host_needs_vote() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("route ready gate host: the rig starts", false)
		return
	var screen: Node = _open(rig)
	var status: RouteVoteStatus = screen.call(&"get_vote_status")
	var map_view: CampaignMapView = screen.call(&"get_map_view")
	var toggle: ReadyToggle = status.get_continue_button() as ReadyToggle
	var reachable: PackedInt32Array = map_view.get_reachable()
	var disabled_first: bool = toggle.disabled and toggle.text == "Ready (vote first)"
	_press(toggle)
	var unready: bool = _ready_seats().is_empty()
	_press(map_view.get_node_button(reachable[0]))
	var enabled: bool = not toggle.disabled and toggle.text == "Ready"
	_press(toggle)
	var host_ready: bool = _ready_seats() == PackedInt32Array([HOST]) and toggle.is_ready()
	var other: int = reachable[reachable.size() - 1]
	_press(map_view.get_node_button(other))
	var kept: bool = (
			_vote_of(_run(), HOST) == reachable[0]
			and screen.call(&"get_status_text") == (
					"You're Ready: take Ready back to change your vote."
			)
	)
	_press(toggle)
	_press(map_view.get_node_button(other))
	var moved: bool = _ready_seats().is_empty() and _vote_of(_run(), HOST) == other
	_check("route ready gate host: Ready is disabled until the host votes", (
			disabled_first and unready and enabled
	), "%s; %s" % [toggle.text, _ready_seats()])
	_check("route ready gate host: the host's vote is locked while Ready, and moves once not", (
			host_ready and kept and moved
	), "%s; %s; %s" % [host_ready, kept, _run().route_votes])
	_stop(rig)


# The client is Ready with no vote; the host votes and is Ready last. Nothing draws before; then
# the draw records the client's vote as the host's node, and every machine holds the same votes,
# Ready seats and drawn node. The host shows the draw with the follower marked, holds it, and
# routes once at the moment's end.
func _test_follower_draw() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("route ready gate follow: the rig starts", false)
		return
	var screen: Node = _open(rig)
	var node: int = _standard_node()
	_client_ready(rig, true)
	var client_ready: bool = (
			rig.relay.gate_state().ready_seats == _ready_seats()
			and _ready_seats() == PackedInt32Array([CLIENT])
	)
	var session: CampaignSession = CampaignService.session
	CampaignService.submit_command(RouteVoteCommand.for_session(session, HOST, node))
	rig.settle()
	var status: RouteVoteStatus = screen.call(&"get_vote_status")
	var follows_shown: bool = status.get_seat_lines()[CLIENT].ends_with(
			"· Ready, follows the host's vote"
	)
	var undrawn: bool = _run().is_on_map() and not screen.call(&"is_drawing")
	_press(status.get_continue_button())
	rig.settle()
	var mirror_run: CampaignRunState = rig.mirror.session.run
	var same: bool = (
			_run().route_votes.has(CLIENT) and _run().route_votes[CLIENT] == node
			and _run().route_votes == mirror_run.route_votes
			and _run().node == node and mirror_run.node == node
	)
	var drawn_shown: bool = (
			screen.call(&"is_drawing")
			and status.get_seat_lines()[CLIENT].ends_with("(followed the host)")
			and not SceneRouter.is_route_loading()
	)
	screen.call(&"end_draw_moment")
	rig.settle()
	_check("route ready gate follow: a client Ready with no vote shows following the host", (
			node >= 0 and client_ready and follows_shown and undrawn
	), "%s; %s" % [status.get_seat_lines(), _ready_seats()])
	_check("route ready gate follow: the draw takes the host's node for it on every machine", (
			same and drawn_shown
	), "%s / %s; node %d / %d" % [
		_run().route_votes, mirror_run.route_votes, _run().node, mirror_run.node,
	])
	_check("route ready gate follow: the moment's end routes the team once", (
			_take_route() == SceneRouter.Screen.GAMEPLAY
			and rig.recorder.routes == [SceneRouter.Screen.GAMEPLAY]
	), str(rig.recorder.routes))
	_stop(rig)


# The host votes and is Ready; the client, unvoted, is removed: the gate lets the host through,
# and the host, alone now, takes its own vote and routes.
func _test_removed_mid_vote() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("route ready gate removal: the rig starts", false)
		return
	var screen: Node = _open(rig)
	var node: int = _standard_node()
	var map_view: CampaignMapView = screen.call(&"get_map_view")
	_press(map_view.get_node_button(node))
	var status: RouteVoteStatus = screen.call(&"get_vote_status")
	_press(status.get_continue_button())
	var waited: bool = _run().is_on_map() and _ready_seats() == PackedInt32Array([HOST])
	CampaignService.forfeit_seat(CLIENT, true)
	NetRelay._gate_follow_seat(CLIENT, SeatDirectory.State.REMOVED)
	rig.settle()
	_check("route ready gate removal: a client removed mid-vote lets the host take its vote", (
			node >= 0 and waited
			and _run().node == node
			and _take_route() == SceneRouter.Screen.GAMEPLAY
	), "waited %s, node %d of %d" % [waited, _run().node, node])
	_stop(rig)


func _client_vote(rig: Rig, node: int) -> void:
	rig.mirror.submit_campaign(RouteVoteCommand.new(CLIENT, node))
	rig.settle()


func _client_ready(rig: Rig, is_ready: bool) -> void:
	rig.relay.send_seat_ready(rig.relay.gate_state().key, is_ready)
	rig.settle()


# Presses button as a pad or keyboard does: focus, then Enter.
func _press(button: Control) -> void:
	button.grab_focus()
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = KEY_ENTER
		event.keycode = KEY_ENTER
		event.pressed = is_down
		_root.push_input(event, true)


func _open(rig: Rig) -> Node:
	RunScreen.open_arrival(SceneRouter.Screen.CAMPAIGN_MAP)
	rig.screen = (load(MAP_PATH) as PackedScene).instantiate()
	_root.add_child(rig.screen)
	NetRelay.set_shown_screen(SceneRouter.Screen.CAMPAIGN_MAP)
	rig.relay.set_shown_screen(SceneRouter.Screen.CAMPAIGN_MAP)
	rig.settle()
	return rig.screen


# The host's route for everyone under way, taken off the router before it swaps the scene: its
# screen, or NO_ROUTE for none.
func _take_route() -> int:
	if not SceneRouter.is_route_loading():
		return NO_ROUTE
	var screen: int = SceneRouter._loading_screen
	ResourceLoader.load_threaded_get(SceneRouter._loading_path)
	SceneRouter._stop_route_load()
	return screen


func _ready_seats() -> PackedInt32Array:
	return NetRelay.gate_state().ready_seats


func _run() -> CampaignRunState:
	return CampaignService.session.run


# The last Standard combat among the run's next nodes; -1 with none.
func _standard_node() -> int:
	var node: int = -1
	for next: int in _run().next_nodes():
		if _run().graph.type_of(next) == CampaignGraph.NodeType.STANDARD:
			node = next
	return node


# seat's open vote on run; -1 with none.
func _vote_of(run: CampaignRunState, seat: int) -> int:
	var votes: Dictionary[int, int] = run.open_route_votes()
	return votes[seat] if votes.has(seat) else -1


func _start() -> Rig:
	var session: CampaignSession = _start_run()
	if session == null:
		return null
	var rig: Rig = Rig.new()
	rig.kept_screen = SceneRouter.current_screen
	rig.kept_previous = SceneRouter.previous_screen
	rig.api = _root.get_tree().get_multiplayer()
	rig.kept_peer = rig.api.multiplayer_peer
	rig.harness = NetHarness.new(_root)
	var network: LoopbackNetwork = rig.harness.get_network()
	rig.api.multiplayer_peer = network.create_host()
	var clients: Array[MultiplayerPeer] = [network.create_client()]
	rig.harness.start_with_peers(clients)
	rig.settle()
	var seats: Dictionary[int, int] = {
		HOST: LoopbackNetwork.HOST_ID, CLIENT: rig.harness.peer_id(0),
	}
	NetRelay.seats = _directory_of(seats)
	rig.relay = NetRelayScript.new()
	rig.relay.name = RELAY_NAME
	rig.harness.branch(0).add_child(rig.relay)
	rig.relay.seats = _directory_of(seats)
	rig.relay.command_settled.connect(_on_client_command_settled)
	rig.recorder = RouteRecorder.new()
	rig.recorder.name = ROUTER_NAME
	rig.harness.branch(0).add_child(rig.recorder)
	rig.mirror = ClientMirror.new(rig.relay, session.rng.run_seed)
	rig.mirror.start()
	rig.settle()
	if rig.mirror.session == null:
		_stop(rig)
		return null
	rig.kept_lobby = SteamNetwork.current_lobby_id
	SteamNetwork.current_lobby_id = FAKE_LOBBY_ID
	return rig


func _stop(rig: Rig) -> void:
	if rig == null:
		_end_run()
		return
	_take_route()
	if is_instance_valid(rig.screen):
		rig.screen.free()
	SteamNetwork.current_lobby_id = rig.kept_lobby
	NetRelay.set_shown_screen(NetRelayScript.NO_SCREEN)
	NetRelay.close_gate()
	if rig.mirror != null:
		rig.mirror.close()
	rig.harness.stop()
	if rig.api.multiplayer_peer != null:
		rig.api.multiplayer_peer.close()
	rig.api.multiplayer_peer = rig.kept_peer
	NetRelay.seats = null
	SceneRouter.current_screen = rig.kept_screen
	SceneRouter.previous_screen = rig.kept_previous
	_end_run()


func _start_run() -> CampaignSession:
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
	return session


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


func _on_client_command_settled(_token: int, reason: String) -> void:
	_settled.append(reason)


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# One case's peers and what it changed to put back, as coop_gate_cases.gd's.
class Rig:
	extends RefCounted

	var api: MultiplayerAPI = null
	var kept_peer: MultiplayerPeer = null
	var kept_lobby: int = 0
	var kept_screen: SceneRouter.Screen = SceneRouter.Screen.START
	var kept_previous: SceneRouter.Screen = SceneRouter.Screen.START
	var harness: NetHarness = null
	var relay: NetRelayScript = null
	var mirror: ClientMirror = null
	var recorder: RouteRecorder = null
	var screen: Node = null

	func step() -> void:
		harness.get_network().step()
		harness.poll()
		api.poll()

	func settle() -> void:
		for _taken: int in NetHarness.STEP_LIMIT:
			if harness.get_network().is_idle():
				return
			step()
