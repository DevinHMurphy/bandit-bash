# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_gate_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## Every co-op screen on the ready gate, for tests/net/run_all.gd: a two-seat multiplayer run with
## the host's real screen on the NetRelay autoload (the tree's API) and the client as a harness
## branch with its relay, mirror and a route recorder in SceneRouter's place. Each screen waits for
## both seats' Loaded and Ready, a take-back works until it opens, and once through the host
## transitions with today's commands and routes once: Treasure (with the unclaimed confirm and a
## refused hand-off that opens the gate again once, the client's Ready going again), Camp, Armory
## (a seat removed mid-gate), Guildhall, the node placeholder, the combat results (BUG-057), the
## Boss's end (BUG-056), the starting heirloom, the map's draw and Loading. A client's ScreenGate
## follows a gate reopened at its key, closed first or not; turned round (the client on the tree),
## a client's Treasure, Armory and Guildhall send no roll (BUG-070). The loading overlay shows on a
## scene-changing hand-off only. Solo is unchanged. Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const LoopbackNetwork = preload("res://tests/net/harness/loopback_network.gd")
const RouteRecorder = preload("res://tests/net/harness/route_recorder.gd")
const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RELAY_NAME: StringName = &"NetRelay"
const ROUTER_NAME: StringName = &"SceneRouter"
const HOST: int = CampaignData.HOST_SEAT
const CLIENT: int = 1
const SEAT_COUNT: int = 2

# The campaign's Steam ids are this plus the seat.
const FIRST_STEAM_ID: int = 76561198000000001

# A lobby id standing in for a Steam lobby, so the host's routes go to every peer. No member is
# listed, so SaveService sends nobody its checkpoints.
const FAKE_LOBBY_ID: int = 0x6A7E

const RUN_SEED: int = 0x6A7E

const TREASURE_PATH: String = "res://ui/campaign/treasure_screen.tscn"
const CAMP_PATH: String = "res://ui/campaign/camp_screen.tscn"
const ARMORY_PATH: String = "res://ui/campaign/armory_screen.tscn"
const GUILDHALL_PATH: String = "res://ui/campaign/guildhall_screen.tscn"
const PLACEHOLDER_PATH: String = "res://ui/campaign/node_placeholder_screen.tscn"
const RESULTS_PATH: String = "res://ui/campaign/combat_results_screen.tscn"
const HEIRLOOM_PATH: String = "res://ui/campaign/starting_heirloom_screen.tscn"
const MAP_PATH: String = "res://ui/campaign/campaign_map_screen.tscn"
const LOADING_PATH: String = "res://ui/screens/loading_gate.tscn"

const NO_ROUTE: int = -1

# The screens the host's routes go to, loaded here on the main thread and held while the cases
# run: the router's threaded load then finds each cached. Loaded on a worker by a run that quits
# in the same frame, the larger ones leaked objects at exit.
const ROUTED: Array[SceneRouter.Screen] = [
	SceneRouter.Screen.CAMPAIGN_MAP, SceneRouter.Screen.GAMEPLAY, SceneRouter.Screen.RESULTS,
]

var _held_scenes: Array[Resource] = []

# Whether each gate state the client's relay heard was a closed one, in order.
var _client_heard_closed: Array[bool] = []

# The reasons of the client's commands settled, in order: one per command it sent.
var _settled: PackedStringArray = []

# The labels of the host session's batches that resolved, and how many commands it refused.
var _host_labels: PackedStringArray = []
var _host_refusals: int = 0


func run() -> void:
	if not _has_test_user_dir():
		_skip("coop gates: every case", "needs a test user folder (see run_all.gd's class doc)")
		return
	for screen: SceneRouter.Screen in ROUTED:
		_held_scenes.append(load(SceneRouter.SCREEN_PATHS[screen]))
	_test_treasure()
	_test_unclaimed_chest()
	_test_refused_hand_off()
	_test_reopened_key()
	_test_end_gate_key()
	_test_client_rolls()
	_test_camp()
	_test_removed_mid_gate()
	_test_guildhall()
	_test_placeholder()
	_test_results()
	_test_boss_end()
	_test_starting_heirloom()
	_test_map_draw()
	_test_loading()
	_test_overlay()
	_test_solo()
	_held_scenes.clear()


# Treasure: both seats' Loaded, then a client's take-back, the host's Ready and its take-back
# leave the team there; both Ready, the host's Leave takes the team to the map, routed once, with
# the map's gate open before the route.
func _test_treasure() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.TREASURE):
		_check("coop gates treasure: the rig starts", false)
		_stop(rig)
		return
	rig.relay.set_shown_screen(NetRelayScript.NO_SCREEN)
	var screen: Node = _open(rig, SceneRouter.Screen.TREASURE, TREASURE_PATH, false)
	var waited_load: bool = NetRelay.gate_state().loaded_seats == PackedInt32Array([HOST])
	rig.relay.set_shown_screen(SceneRouter.Screen.TREASURE)
	rig.settle()
	var loaded: bool = NetRelay.gate_state().loaded_seats == PackedInt32Array([HOST, CLIENT])
	for seat: int in [HOST, CLIENT]:
		CampaignService.submit_command(TreasureCommand.new(seat, false))
	rig.settle()
	_client_ready(rig, true)
	var client_ready: bool = _ready_seats() == PackedInt32Array([CLIENT])
	_client_ready(rig, false)
	var client_back: bool = _ready_seats().is_empty()
	var leave: ReadyToggle = screen.call(&"get_leave_button") as ReadyToggle
	_press(leave)
	var host_waits: bool = (
			_ready_seats() == PackedInt32Array([HOST]) and leave.is_ready()
			and not _run().is_on_map() and not SceneRouter.is_route_loading()
	)
	_press(leave)
	var host_back: bool = _ready_seats().is_empty() and not leave.is_ready()
	_press(leave)
	_client_ready(rig, true)
	var routed: int = _take_route()
	_check("coop gates treasure: the gate waits for both Loaded and Ready; take-backs work", (
			waited_load and loaded and client_ready and client_back and host_waits and host_back
	), "load %s/%s, client %s/%s, host %s/%s" % [
		waited_load, loaded, client_ready, client_back, host_waits, host_back,
	])
	_check("coop gates treasure: once through, the host leaves and routes everyone once", (
			_run().is_on_map() and routed == SceneRouter.Screen.CAMPAIGN_MAP
			and rig.recorder.routes == [SceneRouter.Screen.CAMPAIGN_MAP]
			and NetRelay.gate_state().key.y == SceneRouter.Screen.CAMPAIGN_MAP
	), "on map %s, routed %d, client %s, gate %s" % [
		_run().is_on_map(), routed, rig.recorder.routes, NetRelay.gate_state().to_args(),
	])
	_stop(rig)


# The seat's chest still closed: Ready asks "Skip your unclaimed rewards", Stay keeps the chest
# and Ready, Skip gives it up and only then readies (P18 question 5).
func _test_unclaimed_chest() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.TREASURE):
		_check("coop gates unclaimed: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.TREASURE, TREASURE_PATH)
	var leave: ReadyToggle = screen.call(&"get_leave_button") as ReadyToggle
	var confirm: LeaveConfirmDialog = screen.call(&"get_confirm_dialog")
	_press(leave)
	var asked: bool = (
			confirm.visible and confirm.get_question().begins_with("Skip your unclaimed rewards")
			and confirm.get_leave_button().text == LeaveConfirmDialog.SKIP_TEXT
			and _chest_open(HOST) and _ready_seats().is_empty()
	)
	confirm.get_stay_button().pressed.emit()
	var stayed: bool = _chest_open(HOST) and _ready_seats().is_empty() and not leave.is_ready()
	_press(leave)
	confirm.get_leave_button().pressed.emit()
	_check("coop gates unclaimed: Ready asks to skip; Stay keeps it; Skip gives it up, readies", (
			asked and stayed and not _chest_open(HOST)
			and _ready_seats() == PackedInt32Array([HOST]) and leave.is_ready()
	), "asked %s (%s), stayed %s, ready %s" % [
		asked, confirm.get_question(), stayed, _ready_seats(),
	])
	_stop(rig)


# Both seats Ready (the client's through its own ScreenGate) while the client's chest is still
# closed: the host's Leave is refused and the gate opens again once, with the same key and no
# close heard; every machine loads it again, the client's Ready goes again on its own, and the team
# stays. Once the client's chest is taken, the host's next press takes the team to the map.
func _test_refused_hand_off() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.TREASURE):
		_check("coop gates refused: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.TREASURE, TREASURE_PATH)
	var client_gate: ScreenGate = ScreenGate.new(SceneRouter.Screen.TREASURE, null, rig.relay)
	CampaignService.submit_command(TreasureCommand.new(HOST, false))
	rig.settle()
	var first: Vector2i = NetRelay.gate_state().key
	var leave: ReadyToggle = screen.call(&"get_leave_button") as ReadyToggle
	_press(leave)
	_client_heard_closed.clear()
	rig.relay.gate_changed.connect(_on_client_relay_gate_changed)
	client_gate.set_ready(true)
	rig.settle()
	rig.relay.gate_changed.disconnect(_on_client_relay_gate_changed)
	var state: ReadyGate.GateState = NetRelay.gate_state()
	_check("coop gates refused: a refused Leave opens the gate again once; the client's Ready goes "
			+ "again with no close heard; nobody moves", (
			state.is_open() and state.key == first and not _client_heard_closed.has(true)
			and state.loaded_seats == PackedInt32Array([HOST, CLIENT])
			and state.ready_seats == PackedInt32Array([CLIENT]) and client_gate.is_ready()
			and not leave.is_ready() and not _run().is_on_map()
			and _take_route() == NO_ROUTE and rig.recorder.routes.is_empty()
	), "%s; closes heard %s; %s" % [
		state.to_args(), _client_heard_closed, screen.call(&"get_status_text"),
	])
	CampaignService.submit_command(TreasureCommand.new(CLIENT, false))
	rig.settle()
	_press(leave)
	rig.settle()
	_check("coop gates refused: both Readies work on the next press; the team leaves once", (
			_run().is_on_map() and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
			and rig.recorder.routes == [SceneRouter.Screen.CAMPAIGN_MAP]
	), "on map %s, client %s, gate %s" % [
		_run().is_on_map(), rig.recorder.routes, NetRelay.gate_state().to_args(),
	])
	client_gate.close()
	_stop(rig)


# A client's ScreenGate when the host opens its gate again with the same key and no close: a Ready
# the state stops listing goes again, and a Ready taken back stays back. Before any screen shows,
# so only the gate's own rules are at work.
func _test_reopened_key() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.TREASURE):
		_check("coop gates reopen: the rig starts", false)
		_stop(rig)
		return
	var key: Vector2i = NetRelay.open_gate(SceneRouter.Screen.TREASURE)
	rig.settle()
	var client_gate: ScreenGate = ScreenGate.new(SceneRouter.Screen.TREASURE, null, rig.relay)
	client_gate.set_ready(true)
	rig.settle()
	var listed: bool = _ready_seats() == PackedInt32Array([CLIENT])
	var again: Vector2i = NetRelay.open_gate(SceneRouter.Screen.TREASURE)
	rig.settle()
	var resent: bool = _ready_seats() == PackedInt32Array([CLIENT])
	client_gate.set_ready(false)
	rig.settle()
	NetRelay.open_gate(SceneRouter.Screen.TREASURE)
	rig.settle()
	var stayed_back: bool = _ready_seats().is_empty()
	_check("coop gates reopen: the same key again resends a client's Ready, not a take-back", (
			key != ReadyGate.NO_KEY and again == key and client_gate.get_key() == key
			and listed and resent and stayed_back
	), "key %s/%s, listed %s, resent %s, stayed back %s" % [
		key, again, listed, resent, stayed_back,
	])
	client_gate.close()
	_stop(rig)


# The battle's end gate takes the start gate's key (no campaign fact between), the start gate
# closed first (BUG-073's path): a client's ScreenGate made after the close, Ready before the end
# gate opens, sends its Ready to it once heard; one made after it opened sends it at once.
func _test_end_gate_key() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("coop gates end key: the rig starts", false)
		return
	var start: Vector2i = NetRelay.open_gate(SceneRouter.Screen.GAMEPLAY)
	rig.settle()
	NetRelay.close_gate()
	rig.settle()
	var early: ScreenGate = ScreenGate.new(SceneRouter.Screen.GAMEPLAY, null, rig.relay)
	early.set_ready(true)
	var held: bool = early.get_key() == ReadyGate.NO_KEY
	var end: Vector2i = NetRelay.open_gate(SceneRouter.Screen.GAMEPLAY)
	rig.settle()
	var early_sent: bool = _ready_seats() == PackedInt32Array([CLIENT])
	early.close()
	NetRelay.close_gate()
	rig.settle()
	NetRelay.open_gate(SceneRouter.Screen.GAMEPLAY)
	rig.settle()
	var late: ScreenGate = ScreenGate.new(SceneRouter.Screen.GAMEPLAY, null, rig.relay)
	late.set_ready(true)
	rig.settle()
	var late_sent: bool = _ready_seats() == PackedInt32Array([CLIENT])
	_check("coop gates end key: a client's Ready reaches the end gate opened at the start's key", (
			start != ReadyGate.NO_KEY and end == start and held and early_sent and late_sent
	), "start %s, end %s, held %s, early %s, late %s" % [
		start, end, held, early_sent, late_sent,
	])
	late.close()
	_stop(rig)


# BUG-070: turned round, the client's own Treasure, Armory and Guildhall, each with its roll still
# to come, send no roll command (a command sent there does settle, so none means none went); the
# host's own visit to each rolls once, with nothing refused.
func _test_client_rolls() -> void:
	var visits: Array[Array] = [
		[CampaignGraph.NodeType.TREASURE, SceneRouter.Screen.TREASURE, TREASURE_PATH],
		[CampaignGraph.NodeType.ARMORY, SceneRouter.Screen.ARMORY, ARMORY_PATH],
		[CampaignGraph.NodeType.GUILDHALL, SceneRouter.Screen.GUILDHALL, GUILDHALL_PATH],
	]
	var client_sent: PackedStringArray = []
	var host_rolled: PackedStringArray = []
	var is_rigged: bool = true
	for visit: Array in visits:
		var type: CampaignGraph.NodeType = visit[0]
		var screen: SceneRouter.Screen = visit[1]
		var path: String = visit[2]
		var label: String = _roll_label(type)
		var rig: Rig = _start_turned()
		if rig == null or not Fixture.enter(_run(), type) or _is_rolled(type):
			is_rigged = false
			_stop_turned(rig)
			continue
		_settled.clear()
		NetRelay.command_settled.connect(_on_net_relay_command_settled)
		rig.screen = (load(path) as PackedScene).instantiate()
		_root.add_child(rig.screen)
		rig.settle()
		var on_entry: int = _settled.size()
		CampaignService.submit_command(_roll_of(type))
		rig.settle()
		NetRelay.command_settled.disconnect(_on_net_relay_command_settled)
		client_sent.append("%s %d+%d" % [label, on_entry, _settled.size() - on_entry])
		_stop_turned(rig)
		rig = _start()
		if rig == null or not _enter(rig, type) or _is_rolled(type):
			is_rigged = false
			_stop(rig)
			continue
		_host_labels.clear()
		_host_refusals = 0
		var session: CampaignSession = CampaignService.session
		session.campaign_batch_resolved.connect(_on_host_campaign_batch_resolved)
		session.command_rejected.connect(_on_host_command_rejected)
		_open(rig, screen, path)
		session.campaign_batch_resolved.disconnect(_on_host_campaign_batch_resolved)
		session.command_rejected.disconnect(_on_host_command_rejected)
		host_rolled.append("%s %d (%d refused)%s" % [
			label, _host_labels.count(label), _host_refusals,
			"" if _is_rolled(type) else ", none shown",
		])
		_stop(rig)
	var expected_client: PackedStringArray = []
	var expected_host: PackedStringArray = []
	for visit: Array in visits:
		var type: CampaignGraph.NodeType = visit[0]
		var label: String = _roll_label(type)
		expected_client.append("%s 0+1" % [label])
		expected_host.append("%s 1 (0 refused)" % [label])
	_check("coop gates rolls: a client's Treasure, Armory and Guildhall send no roll command", (
			is_rigged and client_sent == expected_client
	), "rigged %s; sent on entry + by hand: %s" % [is_rigged, client_sent])
	_check("coop gates rolls: the host's own visit to each still rolls once", (
			is_rigged and host_rolled == expected_host
	), "rigged %s; %s" % [is_rigged, host_rolled])


# Camp: once both seats chose, both Ready take the team to the map.
func _test_camp() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.CAMP):
		_check("coop gates camp: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.CAMP, CAMP_PATH)
	for seat: int in [HOST, CLIENT]:
		CampaignService.submit_command(FeastCommand.new(seat, ""))
	rig.settle()
	_press(screen.call(&"get_leave_button") as Button)
	var waited: bool = not _run().is_on_map()
	_client_ready(rig, true)
	_check("coop gates camp: both seats' Ready leave the Camp, routed once", (
			waited and _run().is_on_map() and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
			and rig.recorder.routes == [SceneRouter.Screen.CAMPAIGN_MAP]
	), str(rig.recorder.routes))
	_stop(rig)


# Armory: the host is done shopping; the client's seat is removed mid-gate, which opens it.
func _test_removed_mid_gate() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.ARMORY):
		_check("coop gates removal: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.ARMORY, ARMORY_PATH)
	_press(screen.call(&"get_leave_button") as Button)
	var waited: bool = not _run().is_on_map() and _ready_seats() == PackedInt32Array([HOST])
	CampaignService.forfeit_seat(CLIENT, true)
	NetRelay._gate_follow_seat(CLIENT, SeatDirectory.State.REMOVED)
	rig.settle()
	_check("coop gates removal: a seat removed mid-gate lets the host's Ready through", (
			waited and _run().is_on_map()
			and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
	), "waited %s, on map %s" % [waited, _run().is_on_map()])
	_stop(rig)


func _test_guildhall() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.GUILDHALL):
		_check("coop gates guildhall: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.GUILDHALL, GUILDHALL_PATH)
	_client_ready(rig, true)
	var waited: bool = not _run().is_on_map()
	# The client readied first, so the host's press lets the team through; its route is delivered.
	_press(screen.call(&"get_leave_button") as Button)
	rig.settle()
	_check("coop gates guildhall: done shopping on both seats leaves, routed once", (
			waited and _run().is_on_map()
			and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
			and rig.recorder.routes == [SceneRouter.Screen.CAMPAIGN_MAP]
	), "waited %s, on map %s, client %s" % [waited, _run().is_on_map(), rig.recorder.routes])
	_stop(rig)


# The quiet road: Continue is Ready, its hint reads Ready, and both leave.
func _test_placeholder() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter(rig, CampaignGraph.NodeType.UNKNOWN):
		_check("coop gates placeholder: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.NODE_PLACEHOLDER, PLACEHOLDER_PATH)
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	var context: StringName = hints.context
	_press(screen.call(&"get_continue_button") as Button)
	var waited: bool = not _run().is_on_map()
	_client_ready(rig, true)
	_check("coop gates placeholder: Continue reads Ready in the hints; both seats leave", (
			context == &"NODE_COOP" and waited and _run().is_on_map()
			and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
	), "hints %s, waited %s" % [context, waited])
	_stop(rig)


# A combat's results with the host's item pick still open: Ready asks to skip it and nothing is
# skipped before the confirm (BUG-057); confirmed, the pick is skipped and the seat Ready; with
# the client Ready the host leaves.
func _test_results() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter_results(rig, CampaignGraph.NodeType.STANDARD, true):
		_check("coop gates results: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.COMBAT_RESULTS, RESULTS_PATH)
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	overlay._enter(VictoryOverlay.Stage.REWARDS)
	var primary: Button = overlay.get_primary_button()
	_press(primary)
	var confirm: LeaveConfirmDialog = overlay.get_confirm_dialog()
	var asked: bool = (
			confirm.visible and confirm.get_question().begins_with("Skip your unclaimed rewards")
			and _pick_open(HOST) and _ready_seats().is_empty()
	)
	confirm.get_leave_button().pressed.emit()
	var skipped: bool = not _pick_open(HOST) and _ready_seats() == PackedInt32Array([HOST])
	_client_ready(rig, true)
	_check("coop gates results: Ready asks first; the skip waits for the confirm, then readies", (
			asked and skipped
	), "asked %s (%s), skipped %s, ready %s" % [
		asked, confirm.get_question(), skipped, _ready_seats(),
	])
	_check("coop gates results: both seats Ready leave the results, routed once", (
			_run().is_on_map() and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
			and rig.recorder.routes == [SceneRouter.Screen.CAMPAIGN_MAP]
	), str(rig.recorder.routes))
	_stop(rig)


# The Boss's results: End run is each seat's Ready; once both are, the host ends the run as won
# and routes every machine to Results (BUG-056).
func _test_boss_end() -> void:
	var rig: Rig = _start()
	if rig == null or not _enter_results(rig, CampaignGraph.NodeType.BOSS, false):
		_check("coop gates boss: the rig starts", false)
		_stop(rig)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.COMBAT_RESULTS, RESULTS_PATH)
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	overlay._enter(VictoryOverlay.Stage.REWARDS)
	var primary: Button = overlay.get_primary_button()
	var label: String = (primary as ReadyToggle).solo_text
	_press(primary)
	var waited: bool = (
			CampaignService.session != null and _ready_seats() == PackedInt32Array([HOST])
	)
	_client_ready(rig, true)
	var ended: ArchiveRecord = SaveService.take_ended_run()
	_check("coop gates boss: End run waits for both seats, then ends the run for everyone", (
			label == "End run" and waited and CampaignService.session == null
			and ended != null and ended.won
	), "label %s, waited %s, ended %s" % [label, waited, ended != null])
	_check("coop gates boss: every machine goes to Results, once", (
			_take_route() == SceneRouter.Screen.RESULTS
			and rig.recorder.routes == [SceneRouter.Screen.RESULTS]
	), str(rig.recorder.routes))
	_stop(rig)


# The starting heirloom: a resolved pick is the seat's Ready; the status lists each seat from the
# gate; once the client has picked and readied, the host takes the team to the map.
func _test_starting_heirloom() -> void:
	var rig: Rig = _start(true)
	if rig == null:
		_check("coop gates heirloom: the rig starts", false)
		return
	_resolve_offer(HOST)
	rig.resync()
	var screen: Node = _open(rig, SceneRouter.Screen.STARTING_HEIRLOOM, HEIRLOOM_PATH)
	var status: TeamReadyStatus = screen.call(&"get_ready_status")
	var lines: PackedStringArray = status.get_lines()
	var waited: bool = (
			_ready_seats() == PackedInt32Array([HOST]) and not SceneRouter.is_route_loading()
	)
	_resolve_offer(CLIENT)
	_client_ready(rig, true)
	_check("coop gates heirloom: the pick is Ready, shown from the gate; the team goes on", (
			waited
			and lines == PackedStringArray(["You · Ready", "Player 2 · Choosing"])
			and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
			and rig.recorder.routes == [SceneRouter.Screen.CAMPAIGN_MAP]
	), "lines %s, waited %s, client %s" % [lines, waited, rig.recorder.routes])
	_stop(rig)


# The map: both seats vote, which draws nothing; Ready is each seat's Ready at the map's gate; once
# both are, the host draws, the drawn node shows for its moment with no route yet, and the
# moment's end enters the node's battle, its gate opened first.
func _test_map_draw() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("coop gates draw: the rig starts", false)
		return
	var screen: Node = _open(rig, SceneRouter.Screen.CAMPAIGN_MAP, MAP_PATH)
	var session: CampaignSession = CampaignService.session
	var node: int = -1
	for next: int in session.run.next_nodes():
		if session.run.graph.type_of(next) == CampaignGraph.NodeType.STANDARD:
			node = next
	for seat: int in [HOST, CLIENT]:
		CampaignService.submit_command(RouteVoteCommand.for_session(session, seat, node))
	rig.settle()
	var voting: bool = not screen.call(&"is_drawing") and session.run.is_on_map()
	var status: RouteVoteStatus = screen.call(&"get_vote_status")
	_press(status.get_continue_button())
	var waited: bool = (
			_ready_seats() == PackedInt32Array([HOST]) and not SceneRouter.is_route_loading()
			and session.run.is_on_map()
	)
	_client_ready(rig, true)
	var drawing: bool = screen.call(&"is_drawing") and session.run.node == node
	var held: bool = not SceneRouter.is_route_loading()
	screen.call(&"end_draw_moment")
	rig.settle()
	_check("coop gates draw: Ready is each seat's at the vote; the host draws, then routes once", (
			node >= 0 and voting and waited and drawing and held
			and _take_route() == SceneRouter.Screen.GAMEPLAY
			and rig.recorder.routes == [SceneRouter.Screen.GAMEPLAY]
			and NetRelay.gate_state().key.y == SceneRouter.Screen.GAMEPLAY
	), "voting %s, waited %s, drawing %s, held %s, client %s" % [
		voting, waited, drawing, held, rig.recorder.routes,
	])
	_stop(rig)


# Loading: a bar per player from the gate (the client's at its load, then Done); both Ready go on.
func _test_loading() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("coop gates loading: the rig starts", false)
		return
	rig.relay.set_shown_screen(NetRelayScript.NO_SCREEN)
	var screen: Node = _open(rig, SceneRouter.Screen.LOADING, LOADING_PATH, false)
	var status: TeamReadyStatus = screen.call(&"get_status")
	rig.relay.report_load(SceneRouter.Screen.LOADING, 0.5)
	rig.settle()
	var loading: PackedStringArray = status.get_lines()
	var fraction: float = status.progress_of(CLIENT)
	rig.relay.set_shown_screen(SceneRouter.Screen.LOADING)
	rig.settle()
	var done: PackedStringArray = status.get_lines()
	_press(screen.call(&"get_continue_button") as Button)
	_client_ready(rig, true)
	_check("coop gates loading: each machine's bar from the gate, then both Ready go on", (
			loading == PackedStringArray(["You · Done", "Player 2 · Loading 50%"])
			and fraction == 0.5
			and done == PackedStringArray(["You · Done", "Player 2 · Done"])
			and _take_route() == SceneRouter.Screen.CAMPAIGN_MAP
	), "%s at %s, then %s" % [loading, fraction, done])
	_stop(rig)


# The loading overlay: a gate for another screen shows a bar per player until both load; one for
# the screen already shown (the battle's end) doesn't show it.
func _test_overlay() -> void:
	var rig: Rig = _start()
	var overlay: LoadingOverlay = _loading_overlay()
	if rig == null or overlay == null:
		_check("coop gates overlay: the rig and overlay are there", false)
		_stop(rig)
		return
	SceneRouter.current_screen = SceneRouter.Screen.CAMPAIGN_MAP
	NetRelay.set_shown_screen(SceneRouter.Screen.CAMPAIGN_MAP)
	rig.relay.set_shown_screen(SceneRouter.Screen.CAMPAIGN_MAP)
	NetRelay.open_gate(SceneRouter.Screen.TREASURE)
	rig.settle()
	var shown: bool = overlay.is_showing() and overlay.get_status().get_lines().size() == SEAT_COUNT
	NetRelay.set_shown_screen(SceneRouter.Screen.TREASURE)
	rig.relay.set_shown_screen(SceneRouter.Screen.TREASURE)
	rig.settle()
	var hidden: bool = not overlay.is_showing()
	NetRelay.close_gate()
	SceneRouter.current_screen = SceneRouter.Screen.TREASURE
	rig.relay.set_shown_screen(NetRelayScript.NO_SCREEN)
	NetRelay.open_gate(SceneRouter.Screen.TREASURE)
	rig.settle()
	_check("coop gates overlay: shown while a hand-off loads, hidden once loaded or in place", (
			shown and hidden and not overlay.is_showing()
	), "shown %s, hidden %s, in place %s" % [shown, hidden, overlay.is_showing()])
	_stop(rig)


# Solo: Leave with the chest closed asks as before and leaves at once; no gate opens.
func _test_solo() -> void:
	var kept: Array = [SceneRouter.current_screen, SceneRouter.previous_screen]
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(1)
	var err: Error = SaveService.start_new_solo_run(RUN_SEED)
	var session: CampaignSession = CampaignService.session
	var entered: bool = (
			session != null and Fixture.enter(session.run, CampaignGraph.NodeType.TREASURE)
	)
	if err != OK or not entered:
		_check("coop gates solo: a solo run starts", false, error_string(err))
		_end_run(CampaignData.Mode.SOLO)
		return
	session.run.seat_run(HOST).pending_offers.erase(StartingOffer.OFFER_KEY)
	var screen: Node = (load(TREASURE_PATH) as PackedScene).instantiate()
	_root.add_child(screen)
	var confirm: LeaveConfirmDialog = screen.call(&"get_confirm_dialog")
	_press(screen.call(&"get_leave_button") as Button)
	var question: String = confirm.get_question()
	confirm.get_leave_button().pressed.emit()
	_check("coop gates solo: Leave asks as before and leaves at once, with no gate", (
			question.begins_with("Leave without taking") and session.run.is_on_map()
			and not NetRelay.gate_state().is_open()
	), "%s; on map %s" % [question, session.run.is_on_map()])
	screen.free()
	SceneRouter.goto_screen(SceneRouter.Screen.LOADING)
	SceneRouter.current_screen = kept[0]
	SceneRouter.previous_screen = kept[1]
	_end_run(CampaignData.Mode.SOLO)


# The rig: a two-seat multiplayer run (starting offers erased unless keep_offers), the host on the
# tree's API so the NetRelay autoload is the host, the client on a loopback branch with its relay,
# a route recorder named as the router, and its mirror built; a fake lobby so routes go out.
func _start(keep_offers: bool = false) -> Rig:
	var session: CampaignSession = _start_run(keep_offers)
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


# The rig turned round: the tree's API a loopback client holding the client's seat, so a screen
# opened here is the client's, and the host a harness branch whose relay seats nobody, so every
# command the client sends settles refused there and changes nothing. The run is this process's
# own, as no mirror is built: the screens read it, and CampaignService sends what they submit.
func _start_turned() -> Rig:
	var session: CampaignSession = _start_run(false)
	if session == null:
		return null
	var rig: Rig = Rig.new()
	rig.kept_screen = SceneRouter.current_screen
	rig.kept_previous = SceneRouter.previous_screen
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
	rig.relay = NetRelayScript.new()
	rig.relay.name = RELAY_NAME
	rig.harness.branch(0).add_child(rig.relay)
	var seats: Dictionary[int, int] = {
		HOST: LoopbackNetwork.HOST_ID, CLIENT: rig.api.get_unique_id(),
	}
	NetRelay.seats = _directory_of(seats)
	rig.kept_lobby = SteamNetwork.current_lobby_id
	if rig.api.get_unique_id() == LoopbackNetwork.HOST_ID or not CampaignService.set_local_seat(
			CLIENT
	):
		_stop_turned(rig)
		return null
	return rig


# As _stop(), for a rig from _start_turned(): the tree's client peer goes before the host's branch,
# and nothing polls it after, so no machine here hears its host lost.
func _stop_turned(rig: Rig) -> void:
	if rig == null:
		_end_run(CampaignData.Mode.MULTIPLAYER)
		return
	if is_instance_valid(rig.screen):
		rig.screen.free()
	var client_peer: MultiplayerPeer = rig.api.multiplayer_peer
	rig.api.multiplayer_peer = rig.kept_peer
	if client_peer != null:
		client_peer.close()
	rig.harness.stop()
	if rig.is_admission_held:
		rig.api.connected_to_server.connect(SteamNetwork._on_multiplayer_connected_to_server)
	NetRelay.seats = null
	SteamNetwork.current_lobby_id = rig.kept_lobby
	SceneRouter.current_screen = rig.kept_screen
	SceneRouter.previous_screen = rig.kept_previous
	_end_run(CampaignData.Mode.MULTIPLAYER)


func _stop(rig: Rig) -> void:
	if rig == null:
		_end_run(CampaignData.Mode.MULTIPLAYER)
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
	_end_run(CampaignData.Mode.MULTIPLAYER)


# Puts the run inside a node of type, its mirror rebuilt from the host's state.
func _enter(rig: Rig, type: CampaignGraph.NodeType) -> bool:
	if rig == null or not Fixture.enter(_run(), type):
		return false
	rig.resync()
	return true


# The run at the results of a node of type, each seat with a combat report; with item_pick, the
# host's item pick open. The mirror is rebuilt from the host's state.
func _enter_results(rig: Rig, type: CampaignGraph.NodeType, item_pick: bool) -> bool:
	if rig == null or not Fixture.enter(_run(), type):
		return false
	_run().flow.stage = RunFlow.Stage.RESULTS
	for seat: int in [HOST, CLIENT]:
		var grades: CombatGrades = CombatGrades.new()
		_run().seat_run(seat).pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
			"grades": grades.capture(), "xp": [], "level_ups": [], "stats": {},
		}
	if item_pick:
		var pick: ItemPick = ItemPick.new()
		var weapons: Array[ItemDefinition] = ItemPick.items_for(
				ItemPick.Slot.WEAPON, EffectCatalog.index()
		)
		var weapon: ItemDefinition = weapons[0]
		var item_id: String = CampaignService.session.ids.next_item_id(weapon.id)
		pick.offers.append(ItemPick.Offer.new(weapon.id, item_id))
		pick.store(_run().seat_run(HOST))
	rig.resync()
	return true


# Opens the host's screen at path for screen, its gate opened as the route there opens it; with
# both_shown, the client shows it too.
func _open(rig: Rig, screen: SceneRouter.Screen, path: String, both_shown: bool = true) -> Node:
	RunScreen.open_arrival(screen)
	rig.screen = (load(path) as PackedScene).instantiate()
	_root.add_child(rig.screen)
	NetRelay.set_shown_screen(screen)
	if both_shown:
		rig.relay.set_shown_screen(screen)
	rig.settle()
	return rig.screen


# The client's Ready at the gate it heard, delivered.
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


# The host's own route for everyone under way, taken off the router before it swaps the scene:
# its screen, or NO_ROUTE for none.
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


func _chest_open(seat: int) -> bool:
	return TreasureChest.is_open(_run().seat_run(seat))


func _pick_open(seat: int) -> bool:
	var pick: ItemPick = ItemPick.pending(_run().seat_run(seat))
	return pick != null and not pick.is_resolved


func _resolve_offer(seat: int) -> void:
	var seat_run: SeatRun = _run().seat_run(seat)
	var offer: StartingOffer = StartingOffer.pending(seat_run)
	if offer == null:
		return
	offer.is_resolved = true
	offer.store(seat_run)


# The command that rolls the node of type's offers (Treasure, Armory or Guildhall), for the run now.
func _roll_of(type: CampaignGraph.NodeType) -> CampaignCommand:
	var session: CampaignSession = CampaignService.session
	match type:
		CampaignGraph.NodeType.TREASURE:
			return OpenTreasureCommand.for_session(session)
		CampaignGraph.NodeType.ARMORY:
			return OpenArmoryCommand.for_session(session)
	return OpenGuildhallCommand.for_session(session)


func _roll_label(type: CampaignGraph.NodeType) -> String:
	match type:
		CampaignGraph.NodeType.TREASURE:
			return OpenTreasureCommand.new(HOST).get_label()
		CampaignGraph.NodeType.ARMORY:
			return OpenArmoryCommand.new(HOST).get_label()
	return OpenGuildhallCommand.new(HOST).get_label()


# Whether the node of type's offers are rolled: every seat's chest, or the shared stock.
func _is_rolled(type: CampaignGraph.NodeType) -> bool:
	match type:
		CampaignGraph.NodeType.TREASURE:
			for seat: int in [HOST, CLIENT]:
				if TreasureChest.pending(_run().seat_run(seat)) == null:
					return false
			return true
		CampaignGraph.NodeType.ARMORY:
			return ArmoryStock.pending(_run()) != null
	return GuildhallStock.pending(_run()) != null


func _loading_overlay() -> LoadingOverlay:
	for child: Node in CampaignService.get_children():
		if child is LoadingOverlay:
			return child as LoadingOverlay
	return null


# A two-seat multiplayer run through SaveService; null, undone, when it doesn't start.
func _start_run(keep_offers: bool) -> CampaignSession:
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
	if not keep_offers:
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


func _directory_of(peers_by_seat: Dictionary[int, int]) -> SeatDirectory:
	var directory: SeatDirectory = SeatDirectory.new()
	for seat: int in peers_by_seat:
		directory.add_seat(seat, FIRST_STEAM_ID + seat, peers_by_seat[seat])
	return directory


func _on_client_relay_gate_changed(
		_key: Vector2i,
		_ready_seats: PackedInt32Array,
		_loaded_seats: PackedInt32Array,
		_progress_by_seat: Dictionary[int, float],
		names: Dictionary[int, String],
) -> void:
	_client_heard_closed.append(names.is_empty())


func _on_net_relay_command_settled(_token: int, reason: String) -> void:
	_settled.append(reason)


func _on_host_campaign_batch_resolved(batch: CampaignBatch) -> void:
	if batch != null and not batch.is_rejected():
		_host_labels.append(batch.label)


func _on_host_command_rejected(_seat: int, _arrival: int, _reason: String) -> void:
	_host_refusals += 1


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# One case's peers and what it changed to put back: the tree's API and its peer, the harness
# with the client's relay, mirror and route recorder, the host's screen, the lobby id, the
# router's screens and, turned round, SteamNetwork's admission request held back.
class Rig:
	extends RefCounted

	var api: MultiplayerAPI = null
	var kept_peer: MultiplayerPeer = null
	var is_admission_held: bool = false
	var kept_lobby: int = 0
	var kept_screen: SceneRouter.Screen = SceneRouter.Screen.START
	var kept_previous: SceneRouter.Screen = SceneRouter.Screen.START
	var harness: NetHarness = null
	var relay: NetRelayScript = null
	var mirror: ClientMirror = null
	var recorder: RouteRecorder = null
	var screen: Node = null

	# One loopback step, then a poll of the client branch and of the host's API.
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

	# The client's mirror asks for the host's run again, as after a change made outside commands.
	func resync() -> void:
		mirror.start()
		settle()
