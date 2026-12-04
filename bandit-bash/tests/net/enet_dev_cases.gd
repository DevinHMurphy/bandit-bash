# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     enet_dev_cases.gd
# Author:
# Created:  November 23, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## ENet dev transport cases for tests/net/run_all.gd ([code]SteamNetwork[/code]'s debug flags):
## the flags ask for a host or a join in a debug build, and for nothing, with why, in a release
## build or when malformed; the host flag hosts on ENet in the lobby, leaving ends it; the lobby's
## status names the transport and its address under either flag. [b]Pairs:[/b] headless instances
## of this project, two by two, each with its own user folder, driven over ENet by [PairPeer], all
## at once: one plays a battle to its end, every map's hash and relay message matching; two take
## their starting heirlooms on the real screens, host first and client first (the client first
## after commander picks in the lobby): one route and one entry per screen, the first picker
## waiting by name, no client notice, no rejoin read. The host-first pair then plays the staged
## route on [constant RUN_SEED] through the real screens ([constant RUN_SCREENS]), Ready on both
## at every hand-off. Logs stay in [code]user://logs/[/code]; only instances this case started are
## stopped. Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const SteamNetworkScript = preload("res://scripts/autoload/steam_network.gd")
const M1BattleCases = preload("res://tests/enemies/m1_battle_cases.gd")
const Fixture = preload("res://tests/campaign/node_fixture.gd")

const PEER_SCRIPT: String = "res://tests/net/harness/enet_pair_peer.gd"
# Loaded by its case alone: the pair's instances load this file too, and never show a lobby.
const LOBBY_SCENE_PATH: String = "res://ui/screens/lobby_screen.tscn"
const LOCALHOST: String = "127.0.0.1"
const HOST_ARG: String = "--enet-host="
const JOIN_ARG: String = "--enet-join="
# PairPeer's offer mode, and which side takes its starting heirloom first: "host" or "client".
const OFFER_ARG: String = "--pair-offer="
const OFFER_ORDERS: PackedStringArray = ["host", "client"]
# PairPeer's run mode, after the offers: on through the real screens. Only the order named plays
# on, so the suite runs one long pair, not two.
const RUN_ARG: String = "--pair-run"
const RUN_ORDER: String = "host"
# The run pair's host starts on RUN_SEED (SaveService's debug flag): the same route, offers and
# event battle every run, which the driver wins on both maps with no unit sent; a new seed loses
# that floor-5 battle at level 1 about one run in five. A rules or content change can make this
# seed lose: the case then fails every run, naming each map's result, and a new seed is chosen.
const RUN_SEED_ARG: String = "--run-seed="
# A pinned seed wins the event battle, not staged Pouch items (the driver uses none).
const RUN_SEED: String = "3399-FCFA-0BB3-7"
# PairPeer's commander mode: in the lobby, before the run starts, the host picks HOST_PICK and the
# client CLIENT_PICK. Only the order named takes it; the other pairs start on the default.
const COMMANDERS_ARG: String = "--pair-commanders"
const COMMANDERS_ORDER: String = "client"
const HOST_PICK: String = "iron_viper"
const CLIENT_PICK: String = "berserker"
const DEFAULT_COMMANDER: String = "serjeant"
# What an offer pair prints on the map: each seat's commander type, in seat order.
const COMMANDERS_LINE: String = "PAIR COMMANDERS "

# What the instances print: the host's listening line (SteamNetwork's), each instance's end, a
# failure, one line per map with its state hash, and an offer pair's screens entered.
const HOSTING_LINE: String = "Hosting on ENet "
const DONE_LINE: String = "PAIR DONE"
const FAILED_LINE: String = "PAIR FAILED"
const MAP_LINE: String = "PAIR MAP "
const STEP_LINE: String = "PAIR STEP "
const SCREENS_LINE: String = "PAIR SCREENS "
const SEED_LINE: String = "New multiplayer run, seed "
# The waiting line a seat's heirloom screen shows once its own pick is taken.
const WAITING_LINE: String = "PAIR WAITING "
# CampaignService's line for a client that rejoined a run in progress (BUG-058 on a new run).
const REJOIN_LINE: String = "Rejoined the run"
const BATTLE_CASE: String = "enet: two instances on one machine play a battle to its end"
const RUN_CASE: String = (
		"enet: two instances play a run through the real screens, Ready on both at each hand-off"
)
# The screens each side of an offer pair enters, in order, each once.
const OFFER_SCREENS: String = "LOBBY 1, LOADING 1, STARTING_HEIRLOOM 1, CAMPAIGN_MAP 1"
# The screens the host routes everyone to on the way to the map, in order: each once.
const ROUTED_SCREENS: PackedStringArray = ["LOADING", "STARTING_HEIRLOOM", "CAMPAIGN_MAP"]

# The run pair's map from floor 1 on, staged by its host before the client's first sync: a node
# of each kind on one route. The first Unknown draws only events with a Fight, so it opens one
# (its battle and results follow); the second draws from an empty pool, so it stays the
# placeholder. Both Unknowns roll an event (PairPeer._stage_unknown()).
const RUN_ROUTE: Array[CampaignGraph.NodeType] = [
	CampaignGraph.NodeType.TREASURE,
	CampaignGraph.NodeType.CAMP,
	CampaignGraph.NodeType.ARMORY,
	CampaignGraph.NodeType.GUILDHALL,
	CampaignGraph.NodeType.UNKNOWN,
	CampaignGraph.NodeType.UNKNOWN,
]
# The staged route's Unknown that opens its event, by its index in RUN_ROUTE; the other is the
# placeholder.
const EVENT_STOP: int = 4
# The event the first Unknown draws, and its option the team votes for.
const FIGHT_EVENT: String = "bandit_toll"
const FIGHT_OPTION: String = "Fight"
# Every screen the run pair enters, in order, on both machines: each hand-off one entry, so a
# reload or a route loop shows as an extra one.
const RUN_SCREENS: PackedStringArray = [
	"LOBBY", "LOADING", "STARTING_HEIRLOOM", "CAMPAIGN_MAP",
	"TREASURE", "CAMPAIGN_MAP", "CAMP", "CAMPAIGN_MAP", "ARMORY", "CAMPAIGN_MAP",
	"GUILDHALL", "CAMPAIGN_MAP", "EVENT", "GAMEPLAY", "COMBAT_RESULTS", "CAMPAIGN_MAP",
	"NODE_PLACEHOLDER", "CAMPAIGN_MAP",
]
# The screens whose gate lets the team through, in order on the host: each hand-off one.
const RUN_RELEASES: PackedStringArray = [
	"LOADING", "STARTING_HEIRLOOM", "CAMPAIGN_MAP",
	"TREASURE", "CAMPAIGN_MAP", "CAMP", "CAMPAIGN_MAP", "ARMORY", "CAMPAIGN_MAP",
	"GUILDHALL", "CAMPAIGN_MAP", "EVENT", "GAMEPLAY", "COMBAT_RESULTS", "CAMPAIGN_MAP",
	"NODE_PLACEHOLDER",
]
# What a run pair prints: its screens in order, then one line per hand-off.
const RUN_SCREENS_LINE: String = "PAIR RUN SCREENS "
const HANDOFF_LINE: String = "PAIR HANDOFF "
# Probes for a free port before giving up, so no two pairs share one.
const PORT_ATTEMPTS: int = 8

# Limits that only stop a hang. Alone, an instance boots in seconds and the battle ends in about
# 10 s; under a full run's load it can take minutes, so each instance fails on its own first
# (PairPeer's limits) and this case's limit is a backstop past them. START + PAIR, about 330 s,
# plus the rest of the net suite (under a minute) stays inside a SUITE_TIMEOUT of 450 s.
const START_LIMIT_MSEC: int = 30000
const PAIR_LIMIT_MSEC: int = 300000
# Log lines a failure's detail quotes from the end of each instance's log.
const TAIL_LINES: int = 6
# The pause between polls while waiting, so the wait doesn't spin a core.
const POLL_PAUSE_MSEC: int = 50

const NONE: int = SteamNetworkScript._DevRole.NONE
const HOST_ROLE: int = SteamNetworkScript._DevRole.HOST
const JOIN_ROLE: int = SteamNetworkScript._DevRole.JOIN


func run() -> void:
	_test_flags()
	_test_host_in_process()
	_test_lobby_status()
	_test_two_instances()


func _test_flags() -> void:
	# Each: the user arguments, then role, address and port asked for in a debug build.
	var asked: Array = [
		[["--enet-host=7777"], HOST_ROLE, "", 7777],
		[["--enet-host=0"], HOST_ROLE, "", 0],
		[["--enet-join=127.0.0.1:7777"], JOIN_ROLE, "127.0.0.1", 7777],
		[["--run-seed=3F9A-12C0-77E1-A", "--enet-join=localhost:1"], JOIN_ROLE, "localhost", 1],
	]
	var parsed: bool = true
	var released: bool = true
	for each: Array in asked:
		var args: PackedStringArray = each[0]
		var link: SteamNetworkScript._DevLink = SteamNetworkScript._dev_link_of(args, true)
		parsed = (
				parsed
				and link.role == each[1]
				and link.address == each[2]
				and link.port == each[3]
				and link.problem.is_empty()
		)
		var release: SteamNetworkScript._DevLink = SteamNetworkScript._dev_link_of(args, false)
		released = released and release.role == NONE and not release.problem.is_empty()
	_check("enet: the flags ask for a host or a join in a debug build", parsed)
	_check("enet: the flags are ignored in a release build, with a warning", released)

	var malformed: Array = [
		["--enet-host=abc"], ["--enet-host=70000"], ["--enet-host=-1"], ["--enet-host="],
		["--enet-join=7777"], ["--enet-join=:7777"], ["--enet-join=127.0.0.1:0"],
		["--enet-join=127.0.0.1:x"],
		["--enet-host=7777", "--enet-join=127.0.0.1:7777"], ["--enet-host=1", "--enet-host=2"],
	]
	var refused: PackedStringArray = []
	for args: Array in malformed:
		var link: SteamNetworkScript._DevLink = SteamNetworkScript._dev_link_of(
				PackedStringArray(args), true
		)
		if link.role != NONE or link.problem.is_empty():
			refused.append(str(args))
	var quiet: SteamNetworkScript._DevLink = SteamNetworkScript._dev_link_of(
			PackedStringArray(["--run-seed=3F9A-12C0-77E1-A"]), true
	)
	_check("enet: malformed or doubled flags ask for nothing, saying why; others are no flag", (
			refused.is_empty() and quiet.role == NONE and quiet.problem.is_empty()
	), "accepted: %s" % [refused])


# The host flag on the real SteamNetwork: nothing until the lobby, then a session on ENet with
# stand-in ids; leaving ends it; a release build's flag starts nothing.
func _test_host_in_process() -> void:
	const CASE_NAME: String = "enet: entering the lobby with the host flag hosts on ENet"
	if SteamNetwork.current_lobby_id != 0:
		_skip(CASE_NAME, "SteamNetwork is already in a lobby")
		return
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(
			PackedStringArray(["%s0" % [HOST_ARG]]), true
	)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.MAIN_MENU)
	var waits_for_lobby: bool = not SteamNetwork.has_active_session()
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	var members: Array[SteamNetwork.LobbyMember] = SteamNetwork.get_members()
	var hosted: bool = (
			SteamNetwork.has_active_session()
			and SteamNetwork.is_authoritative()
			and SteamNetwork.multiplayer.multiplayer_peer is ENetMultiplayerPeer
			and members.size() == 1
			and members[0].steam_id == MultiplayerPeer.TARGET_PEER_SERVER
			and SteamNetwork.get_lobby_owner() == MultiplayerPeer.TARGET_PEER_SERVER
			and SteamNetwork.get_lobby_members() == [MultiplayerPeer.TARGET_PEER_SERVER]
			and SteamNetwork.get_member_name(MultiplayerPeer.TARGET_PEER_SERVER) == "Player 1"
			and SteamNetwork.get_peer_steam_id(77) == 77
	)
	SteamNetwork.leave_lobby()
	var left: bool = (
			not SteamNetwork.has_active_session()
			and SteamNetwork.multiplayer.multiplayer_peer == null
			and SteamNetwork.get_members().is_empty()
	)
	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(
			PackedStringArray(["%s0" % [HOST_ARG]]), false
	)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	var release_quiet: bool = not SteamNetwork.has_active_session()
	SteamNetwork.leave_lobby()
	SteamNetwork._dev_link = kept
	_check(CASE_NAME, waits_for_lobby and hosted and left and release_quiet, (
			"waits %s, hosted %s, left %s, release quiet %s"
			% [waits_for_lobby, hosted, left, release_quiet]
	))


# The lobby screen's status on the real SteamNetwork: without the flags, as it was (Steam's line
# when Steam is off); hosting, the transport and its port above the lobby's line; joining an ENet
# server here, the host's address while connecting, then above the lobby's line once connected.
func _test_lobby_status() -> void:
	const NONE_CASE: String = "enet: without the flags the lobby's status is as before"
	const HOST_CASE: String = "enet: hosting, the lobby's status names the transport and port"
	const JOIN_CASE: String = "enet: joining, the lobby's status names the host's address"
	const STEAM_OFF_TEXT: String = "Steam is not available. Open Steam, then restart the game."
	const PREFIX: String = "ENet dev transport: "
	var case_names: PackedStringArray = [NONE_CASE, HOST_CASE, JOIN_CASE]
	var scene: PackedScene = load(LOBBY_SCENE_PATH) as PackedScene
	if SteamNetwork.current_lobby_id != 0 or scene == null:
		for case_name: String in case_names:
			_skip(case_name, "SteamNetwork is in a lobby, or %s doesn't load" % [LOBBY_SCENE_PATH])
		return
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	var screen: Control = scene.instantiate() as Control
	_root.add_child(screen)
	var status: Label = screen.get_node("%Status") as Label

	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(PackedStringArray(), true)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	var plain: String = status.text
	var is_plain: bool = (
			not SteamNetwork.has_active_session()
			and not plain.contains(PREFIX)
			and (SteamManager.is_available or plain == STEAM_OFF_TEXT)
	)

	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(
			PackedStringArray(["%s0" % [HOST_ARG]]), true
	)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	var host_port: int = _dev_port()
	var host_lines: PackedStringArray = status.text.split("\n")
	SteamNetwork.leave_lobby()
	var after_host: String = status.text
	_check(NONE_CASE, is_plain and after_host == plain, "before %s, after leaving %s" % [
		plain.c_escape(), after_host.c_escape(),
	])
	_check(HOST_CASE, (
			host_lines.size() == 2
			and host_lines[0] == "%shosting on %s:%d" % [PREFIX, LOCALHOST, host_port]
			and not host_lines[1].is_empty()
			and host_lines[1] != STEAM_OFF_TEXT
	), "port %d: %s" % [host_port, "\\n".join(host_lines)])

	var server: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	server.set_bind_ip(LOCALHOST)
	if server.create_server(0, 1) != OK:
		_skip(JOIN_CASE, "no port can be opened on %s" % [LOCALHOST])
	else:
		var port: int = server.host.get_local_port()
		var where: String = "%s:%d" % [LOCALHOST, port]
		SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(
				PackedStringArray(["%s%s" % [JOIN_ARG, where]]), true
		)
		SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
		var joining: String = status.text
		var connected: bool = _wait(START_LIMIT_MSEC, func() -> bool:
			server.poll()
			SteamNetwork.multiplayer.poll()
			return _dev_port() > 0 and (
					SteamNetwork.multiplayer.multiplayer_peer.get_connection_status()
					== MultiplayerPeer.CONNECTION_CONNECTED
			)
		)
		screen.call("_refresh")
		var joined_lines: PackedStringArray = status.text.split("\n")
		SteamNetwork.leave_lobby()
		server.close()
		_check(JOIN_CASE, (
				joining == "%sjoining %s..." % [PREFIX, where]
				and connected
				and joined_lines.size() == 2
				and joined_lines[0] == "%sjoined %s" % [PREFIX, where]
				and not joined_lines[1].is_empty()
				and status.text == plain
		), "connecting %s, connected %s, joined %s, after leaving %s" % [
			joining.c_escape(), connected, "\\n".join(joined_lines), status.text.c_escape(),
		])
	SteamNetwork._dev_link = kept
	_root.remove_child(screen)
	screen.queue_free()


# The local port of SteamNetwork's ENet peer, or 0 without one: a host's listening port, a
# client's own.
static func _dev_port() -> int:
	var peer: ENetMultiplayerPeer = (
			SteamNetwork.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	)
	if peer == null or peer.host == null:
		return 0
	return peer.host.get_local_port()


# Every pair at once (the class doc): the battle, then an offer pair per OFFER_ORDERS, the
# RUN_ORDER one playing on as the run pair.
func _test_two_instances() -> void:
	var names: PackedStringArray = [BATTLE_CASE]
	for order: String in OFFER_ORDERS:
		names.append(_offer_case_name(order))
	names.append(RUN_CASE)
	var user_variable: String = _user_variable()
	var why: String = ""
	if not _has_test_user_dir():
		why = "needs a test user folder (see run_all.gd's class doc)"
	elif user_variable.is_empty():
		why = "no known user folder variable on %s" % [OS.get_name()]
	var orders: PackedStringArray = [""]
	orders.append_array(OFFER_ORDERS)
	var pairs: Array[Pair] = []
	var taken: PackedInt32Array = []
	for order: String in orders:
		if not why.is_empty():
			break
		var pair: Pair = Pair.new()
		pair.offer_first = order
		pair.is_run = order == RUN_ORDER
		pair.has_commanders = order == COMMANDERS_ORDER
		pair.role = "" if order.is_empty() else "offer_%s_first_" % [order]
		if pair.is_run:
			pair.role = "run_%s_first_" % [order]
		pair.port = _free_port(taken)
		taken.append(pair.port)
		if pair.port <= 0:
			why = "no free port can be opened on %s" % [LOCALHOST]
		pairs.append(pair)
	if not why.is_empty():
		for case_name: String in names:
			_skip(case_name, why)
		return
	var logs: String = OS.get_user_data_dir().path_join("logs")
	var roots: String = OS.get_user_data_dir().path_join("enet_pair")
	DirAccess.make_dir_recursive_absolute(logs)
	for pair: Pair in pairs:
		pair.host = _launch(pair.role + "host", user_variable, roots, logs, pair.flags(true))
	_wait(START_LIMIT_MSEC, func() -> bool:
		for pair: Pair in pairs:
			if pair.host.is_running() and not pair.host.log_text().contains(HOSTING_LINE):
				return false
		return true
	)
	for pair: Pair in pairs:
		pair.is_listening = pair.host.is_running() and pair.host.log_text().contains(HOSTING_LINE)
		if pair.is_listening:
			pair.client = _launch(
					pair.role + "client", user_variable, roots, logs, pair.flags(false)
			)
	var started_msec: int = Time.get_ticks_msec()
	_wait(PAIR_LIMIT_MSEC, func() -> bool:
		var is_done: bool = true
		for pair: Pair in pairs:
			if not pair.has_ended():
				is_done = false
			elif pair.seconds < 0.0:
				pair.seconds = (Time.get_ticks_msec() - started_msec) / 1000.0
		return is_done
	)
	var seconds: float = (Time.get_ticks_msec() - started_msec) / 1000.0
	var ended: Array[bool] = []
	for pair: Pair in pairs:
		ended.append(pair.has_ended())
		pair.stop()
	_check_battle(pairs[0], ended[0], seconds)
	for index: int in range(1, pairs.size()):
		_check_offer(pairs[index], ended[index])
		if pairs[index].is_run:
			_check_run(pairs[index], ended[index])


# The battle pair's case: both ended, every map's hash alike on both, every message arrived.
func _check_battle(pair: Pair, ended: bool, seconds: float) -> void:
	var listening: bool = pair.is_listening
	var host: Instance = pair.host
	var client: Instance = pair.client
	var host_text: String = host.log_text()
	var client_text: String = "" if client == null else client.log_text()
	var host_maps: PackedStringArray = _lines_with(host_text, MAP_LINE)
	var client_maps: PackedStringArray = _lines_with(client_text, MAP_LINE)
	var run_seed: String = _after_last(host_text, SEED_LINE).get_slice(",", 0)
	# Every relay message one side sent the other arrived, kind by kind, both ways.
	var to_client: String = _count_text(host_text, "sent")
	var to_host: String = _count_text(client_text, "sent")
	var counts_match: bool = (
			not to_client.is_empty()
			and to_client == _count_text(client_text, "received")
			and to_host == _count_text(host_text, "received")
	)
	print("      enet pair: %.1f s from the clients' launch, seed %s; logs: %s, %s" % [
		seconds, run_seed, host.log_path, "(no client)" if client == null else client.log_path,
	])
	_check(BATTLE_CASE, (
			listening
			and ended
			and host_text.contains(DONE_LINE)
			and client_text.contains(DONE_LINE)
			and not (host_text + client_text).contains(FAILED_LINE)
			and not (host_text + client_text).contains("SCRIPT ERROR")
			and host_maps.size() == 2
			and host_maps == client_maps
			and host_text.contains("NetRelay: sent sync, ")
			and client_text.contains("NetRelay: received sync, ")
			and counts_match
	), (
			"listening %s, ended %s after %.1f s, seed %s, maps %s / %s; messages to the client"
			+ " %s / %s, to the host %s / %s; steps reached: %s / %s; host's last lines: %s;"
			+ " client's last lines: %s"
	) % [
		listening, ended, seconds, run_seed, host_maps, client_maps,
		to_client, _count_text(client_text, "received"),
		to_host, _count_text(host_text, "received"),
		_after_last(host_text, STEP_LINE), _after_last(client_text, STEP_LINE),
		_tail(host_text), _tail(client_text),
	])


# An offer pair's case (BUG-052, P18 question 1): both sides end on the map with every offer
# taken, each entering each screen once (a reload or a route loop counts more); the host routed
# everyone to Loading, the offer and the map once each; the first picker's screen waited for its
# teammate by name; the client sent no notice (only the host routes, RC1), the host heard none,
# and the client didn't read the new run as a rejoin (BUG-058). Loading waits for every seat, so
# the client shows it too. A run pair's routes count up to its host's screens line: it plays on.
func _check_offer(pair: Pair, ended: bool) -> void:
	var host_text: String = pair.host.log_text()
	var client_text: String = "" if pair.client == null else pair.client.log_text()
	var host_screens: String = _after_last(host_text, SCREENS_LINE + "host ")
	var client_screens: String = _after_last(client_text, SCREENS_LINE + "client ")
	var offer_text: String = host_text
	var settled_at: int = host_text.find(SCREENS_LINE + "host ")
	if settled_at >= 0:
		offer_text = host_text.substr(0, settled_at)
	var routes: PackedInt32Array = []
	for screen: String in ROUTED_SCREENS:
		routes.append(offer_text.count("Routing everyone to %s." % [screen]))
	var sent: int = client_text.count("NetRelay: sent notice")
	var heard: int = host_text.count("NetRelay: received notice")
	var picks: bool = (
			host_text.contains("PAIR PICKED host") and client_text.contains("PAIR PICKED client")
	)
	var first: String = host_text if pair.offer_first == "host" else client_text
	var waited_for: String = "Player 2" if pair.offer_first == "host" else "Player 1"
	var is_waiting: bool = first.contains("%sWaiting for %s." % [WAITING_LINE, waited_for])
	var is_rejoin: bool = client_text.contains(REJOIN_LINE)
	var commanders: String = "%s,%s" % (
			[HOST_PICK, CLIENT_PICK] if pair.has_commanders
			else [DEFAULT_COMMANDER, DEFAULT_COMMANDER]
	)
	var host_commanders: String = _after_last(host_text, COMMANDERS_LINE + "host ")
	var client_commanders: String = _after_last(client_text, COMMANDERS_LINE + "client ")
	print("      enet offer pair, %s first: routes %s; screens %s / %s; logs: %s, %s" % [
		pair.offer_first, routes, host_screens, client_screens, pair.host.log_path,
		"(no client)" if pair.client == null else pair.client.log_path,
	])
	_check(_offer_case_name(pair.offer_first), (
			pair.is_listening
			and ended
			and host_text.contains(DONE_LINE)
			and client_text.contains(DONE_LINE)
			and not (host_text + client_text).contains(FAILED_LINE)
			and not (host_text + client_text).contains("SCRIPT ERROR")
			and host_screens == OFFER_SCREENS
			and client_screens == OFFER_SCREENS
			and routes == PackedInt32Array([1, 1, 1])
			and sent == 0
			and heard == 0
			and picks
			and is_waiting
			and not is_rejoin
			and host_commanders == commanders
			and client_commanders == commanders
	), (
			"listening %s, ended %s; screens: host %s, client %s; routes %s; notices sent %d,"
			+ " heard %d; picks %s; first picker's wait: %s; rejoin read %s; commanders: host"
			+ " %s, client %s (expected %s); steps reached: %s / %s; host's last lines: %s;"
			+ " client's last lines: %s"
	) % [
		pair.is_listening, ended, host_screens, client_screens, routes, sent, heard, picks,
		_after_last(first, WAITING_LINE), is_rejoin, host_commanders, client_commanders,
		commanders, _after_last(host_text, STEP_LINE), _after_last(client_text, STEP_LINE),
		_tail(host_text), _tail(client_text),
	])


# The run pair's case: both machines entered RUN_SCREENS in order, each once a hand-off (no loop,
# no reload), each loading every routed screen once on its thread; the host routed everyone once
# a hand-off, to the same screens, and each gate let the team through once (RUN_RELEASES); at each
# hand-off that changed scene both machines showed the loading overlay and no screen took input
# before both had loaded, and every press waited for both. A line per hand-off is printed for the
# report: its screen, the route, the gate released to leave the screen before, each machine's
# load, and each machine's hand-off line.
func _check_run(pair: Pair, ended: bool) -> void:
	var host_text: String = pair.host.log_text()
	var client_text: String = "" if pair.client == null else pair.client.log_text()
	var expected: String = ", ".join(RUN_SCREENS)
	var host_screens: String = _after_last(host_text, RUN_SCREENS_LINE + "host ")
	var client_screens: String = _after_last(client_text, RUN_SCREENS_LINE + "client ")
	var routes: PackedStringArray = _logged_screens(host_text, "Routing everyone to ", ".")
	var releases: PackedStringArray = _logged_screens(
			host_text, "NetRelay: every seat is through gate ", " at"
	)
	var host_loads: PackedStringArray = _logged_screens(host_text, "Loading ", " for the route.")
	var client_loads: PackedStringArray = _logged_screens(
			client_text, "Loading ", " for the route."
	)
	var host_handoffs: PackedStringArray = _lines_after(host_text, HANDOFF_LINE + "host ")
	var client_handoffs: PackedStringArray = _lines_after(client_text, HANDOFF_LINE + "client ")
	var expected_routes: PackedStringArray = RUN_SCREENS.slice(1)
	var handoffs_ok: bool = (
			host_handoffs.size() == RUN_SCREENS.size()
			and client_handoffs.size() == RUN_SCREENS.size()
	)
	for index: int in mini(host_handoffs.size(), client_handoffs.size()):
		handoffs_ok = (
				handoffs_ok
				and _is_handoff_clean(host_handoffs[index], index)
				and _is_handoff_clean(client_handoffs[index], index)
		)
	# The event battle's result per map on each side: "PAIR MAP <id> <hash> <result>" lines.
	var battle_maps: String = "host %s, client %s" % [
		_lines_with(host_text, MAP_LINE), _lines_with(client_text, MAP_LINE),
	]
	print("      enet run pair, %s first: %.1f s, seed %s; event battle maps: %s; logs: %s, %s" % [
		pair.offer_first, pair.seconds, _after_last(host_text, SEED_LINE).get_slice(",", 0),
		battle_maps, pair.host.log_path,
		"(no client)" if pair.client == null else pair.client.log_path,
	])
	for index: int in RUN_SCREENS.size():
		print((
				"        hand-off %2d %-17s route %d, released %d, loads %d/%d;"
				+ " host %s; client %s"
		) % [
			index, RUN_SCREENS[index],
			_count_at(routes, expected_routes, index - 1),
			_count_at(releases, RUN_RELEASES, index - 2),
			_count_at(host_loads, expected_routes, index - 1),
			_count_at(client_loads, expected_routes, index - 1),
			host_handoffs[index] if index < host_handoffs.size() else "(none)",
			client_handoffs[index] if index < client_handoffs.size() else "(none)",
		])
	_check(RUN_CASE, (
			pair.is_listening
			and ended
			and host_text.contains(DONE_LINE)
			and client_text.contains(DONE_LINE)
			and not (host_text + client_text).contains(FAILED_LINE)
			and not (host_text + client_text).contains("SCRIPT ERROR")
			and host_screens == expected
			and client_screens == expected
			and routes == expected_routes
			and releases == RUN_RELEASES
			and host_loads == expected_routes
			and client_loads == expected_routes
			and handoffs_ok
	), (
			"listening %s, ended %s after %.1f s; screens: host %s, client %s; routes %s;"
			+ " releases %s; loads: host %s, client %s; hand-offs clean %s; event battle maps:"
			+ " %s; steps reached: %s / %s; host's last lines: %s; client's last lines: %s"
	) % [
		pair.is_listening, ended, pair.seconds, host_screens, client_screens, routes, releases,
		host_loads, client_loads, handoffs_ok, battle_maps, _after_last(host_text, STEP_LINE),
		_after_last(client_text, STEP_LINE), _tail(host_text), _tail(client_text),
	])


# Whether a hand-off line (Visit.describe()) at index is clean: its screen is the one
# RUN_SCREENS expects there; no frame let input in before every machine loaded and no press came
# before; and, past Loading (which shows its own bars), the loading overlay showed.
static func _is_handoff_clean(line: String, index: int) -> bool:
	var parts: PackedStringArray = line.split(" ")
	var needs_overlay: bool = index > RUN_SCREENS.find("LOADING")
	return (
			parts.size() >= 2 and parts[0] == RUN_SCREENS[index]
			and line.contains("input held")
			and line.contains("presses waited")
			and (line.contains("overlay shown") or not needs_overlay)
	)


# The report's count at a hand-off: 1 when found holds what expected does at at, else 0 (none
# expected there, such as the lobby's route, or a different one logged).
static func _count_at(found: PackedStringArray, expected: PackedStringArray, at: int) -> int:
	if at < 0 or at >= expected.size() or at >= found.size():
		return 0
	return 1 if found[at] == expected[at] else 0


# The screen name each line of text holding prefix names right after it, up to suffix, in order:
# the host's routes and gate releases.
static func _logged_screens(text: String, prefix: String, suffix: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for line: String in text.split("\n"):
		var at: int = line.find(prefix)
		if at < 0:
			continue
		var rest: String = line.substr(at + prefix.length())
		var end: int = rest.find(suffix)
		found.append(rest if end < 0 else rest.substr(0, end))
	return found


# The rest of each line of text holding part, after it, in order.
static func _lines_after(text: String, part: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for line: String in text.split("\n"):
		var at: int = line.find(part)
		if at >= 0:
			found.append(line.substr(at + part.length()).strip_edges())
	return found


# The offer pair's case name for the side that picks first.
static func _offer_case_name(order: String) -> String:
	return (
			"enet: two instances take their starting heirlooms on the real screens, the %s first"
			+ " (BUG-052)"
	) % [order]


# An instance of this project on PEER_SCRIPT with flags, its user folder under roots/role (through
# user_variable, which Godot builds user:// from) and its log at logs/enet_pair_<role>.log.
func _launch(
		role: String, user_variable: String, roots: String, logs: String, flags: PackedStringArray
) -> Instance:
	var instance: Instance = Instance.new()
	var user_root: String = roots.path_join(role)
	DirAccess.make_dir_recursive_absolute(user_root)
	instance.log_path = logs.path_join("enet_pair_%s.log" % [role])
	var args: PackedStringArray = [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", instance.log_path, "--script", PEER_SCRIPT, "--",
	]
	args.append_array(flags)
	var kept: String = OS.get_environment(user_variable)
	OS.set_environment(user_variable, user_root)
	instance.pid = OS.create_process(OS.get_executable_path(), args)
	OS.set_environment(user_variable, kept)
	return instance


# Polls done every POLL_PAUSE_MSEC until it answers true, at most limit_msec.
func _wait(limit_msec: int, done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + limit_msec
	while Time.get_ticks_msec() < deadline:
		if done.call():
			return true
		OS.delay_msec(POLL_PAUSE_MSEC)
	return done.call()


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# The environment variable Godot builds user:// from here, as tools/run_tests.sh sets it; empty
# where the runner knows none.
static func _user_variable() -> String:
	match OS.get_name():
		"Windows":
			return "APPDATA"
		"Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD":
			return "XDG_DATA_HOME"
		"macOS":
			return "HOME"
	return ""


# A port free on LOCALHOST now and not in taken, from a server bound to any port and closed
# again; 0 when none.
static func _free_port(taken: PackedInt32Array = PackedInt32Array()) -> int:
	for _attempt: int in PORT_ATTEMPTS:
		var probe: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
		probe.set_bind_ip(LOCALHOST)
		if probe.create_server(0, 1) != OK:
			return 0
		var port: int = probe.host.get_local_port()
		probe.close()
		if not taken.has(port):
			return port
	return 0


static func _lines_with(text: String, part: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for line: String in text.split("\n"):
		if line.contains(part):
			found.append(line.strip_edges())
	found.sort()
	return found


# How many relay messages of each kind text's log lines say were sent, or received, as
# "kind n, ..." in kind order; "" with none. One line per message ("NetRelay: sent sync, 84 B,
# to peer 1."), as net_relay.gd logs it.
static func _count_text(text: String, verb: String) -> String:
	var marker: String = "NetRelay: %s " % [verb]
	var counts: Dictionary[String, int] = {}
	for line: String in text.split("\n"):
		var at: int = line.find(marker)
		if at < 0:
			continue
		var kind: String = line.substr(at + marker.length()).get_slice(",", 0)
		counts[kind] = counts.get(kind, 0) + 1
	var kinds: Array[String] = []
	kinds.assign(counts.keys())
	kinds.sort()
	var parts: PackedStringArray = []
	for kind: String in kinds:
		parts.append("%s %d" % [kind, counts[kind]])
	return ", ".join(parts)


# The rest of text's last line holding part, after it, or "(none)": the step an instance
# reached, or the host's run seed.
static func _after_last(text: String, part: String) -> String:
	var at: int = text.rfind(part)
	if at < 0:
		return "(none)"
	return text.substr(at + part.length()).get_slice("\n", 0).strip_edges()


# The last TAIL_LINES lines of text, for a failure's detail, leaving out the backtrace lines
# under warnings and errors.
static func _tail(text: String) -> String:
	var kept: PackedStringArray = []
	for line: String in text.strip_edges().split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.is_empty() or line.begins_with(" ") or line.begins_with("\t"):
			continue
		kept.append(trimmed)
	return " | ".join(kept.slice(maxi(kept.size() - TAIL_LINES, 0)))


# One screen a run-mode instance entered: the screen; whether the loading overlay showed for its
# gate; whether it took input before every machine had loaded its gate, with no overlay over it,
# or was pressed then; its presses; and whether every machine has loaded it (its arrival done).
class Visit:
	extends RefCounted

	var screen: int = SceneRouter.Screen.START
	var is_overlay_shown: bool = false
	var is_input_open_early: bool = false
	var is_pressed_early: bool = false
	var presses: int = 0
	var is_arrived: bool = false

	## The hand-off as its line reads: "TREASURE overlay shown, input held, presses waited, 2
	## presses".
	func describe() -> String:
		return "%s overlay %s, input %s, presses %s, %d presses" % [
			SceneRouter.Screen.find_key(screen),
			"shown" if is_overlay_shown else "none",
			"open early" if is_input_open_early else "held",
			"early" if is_pressed_early else "waited",
			presses,
		]


# One launched instance: its process and its log.
class Instance:
	extends RefCounted

	var pid: int = -1
	var log_path: String = ""

	func is_running() -> bool:
		return pid > 0 and OS.is_process_running(pid)

	## Stops this instance if it still runs: only a process this case started.
	func stop() -> void:
		if is_running():
			OS.kill(pid)

	func log_text() -> String:
		if not FileAccess.file_exists(log_path):
			return ""
		return FileAccess.get_file_as_string(log_path)


# A host and a client playing one run on their own port: its log role prefix, which side takes
# its starting heirloom first in offer mode (empty for the battle), whether it plays on through
# the run, and the seconds from the clients' launch until both had ended (-1 before).
class Pair:
	extends RefCounted

	var role: String = ""
	var offer_first: String = ""
	var is_run: bool = false
	var has_commanders: bool = false
	var port: int = 0
	var host: Instance = null
	var client: Instance = null
	var is_listening: bool = false
	var seconds: float = -1.0

	## The side's flags after [code]--[/code]: host ([param is_host]) or join, offer and run mode.
	func flags(is_host: bool) -> PackedStringArray:
		var given: PackedStringArray = [
			"%s%d" % [HOST_ARG, port] if is_host else "%s%s:%d" % [JOIN_ARG, LOCALHOST, port],
		]
		if not offer_first.is_empty():
			given.append(OFFER_ARG + offer_first)
		if is_run:
			given.append(RUN_ARG)
			if is_host:
				given.append(RUN_SEED_ARG + RUN_SEED)
		if has_commanders:
			given.append(COMMANDERS_ARG)
		return given

	## Whether every instance it launched has stopped.
	func has_ended() -> bool:
		return not host.is_running() and (client == null or not client.is_running())

	## Stops its instances still running.
	func stop() -> void:
		host.stop()
		if client != null:
			client.stop()


## One instance's side of a two-instance run, ticked every frame by
## [code]harness/enet_pair_peer.gd[/code]. The host enters the lobby (which hosts on ENet), waits
## for the client and starts a 2-seat run; the client enters the lobby (which joins).
## [b]Battle:[/b] both vote for floor 1's Standard combat and play it by the M1 driver on every map
## they have units on, sending units to a frozen map once their own is won; when every map ended,
## or the run is lost, each prints its maps and the host ends the battle. [b]Offer[/b]
## ([constant OFFER_ARG]): both take their starting heirlooms on the real screens
## ([method _tick_offer]). [b]Run[/b] ([constant RUN_ARG]): then the staged route, Ready at every
## hand-off ([method _tick_run]); the host plays its event-battle map after the client's.
## [b]Commanders[/b] ([constant COMMANDERS_ARG]): each side picks in the lobby first. Each prints
## its steps, and fails saying where it was when nothing moves for [constant STALL_LIMIT] s or past
## its time limit; the client leaves first.
class PairPeer:
	extends RefCounted

	enum Step {
		BOOT = 0,
		LOBBY = 1,
		SEATED = 2,
		BATTLE = 3,
		PLAY = 4,
		END = 5,
		OFFER = 6,
		RUN = 7,
	}

	## What [method tick] returns: still going, or the instance's exit code.
	const RUNNING: int = -1
	const PASSED: int = 0
	const FAILED: int = 1

	# Seconds with no new step and no new fact on any map before an instance fails: a hang. Under
	# load a command can take seconds, so this is far above the slowest gap seen.
	const STALL_LIMIT: float = 60.0
	# Seconds in all before an instance fails, however it moves: a battle or a run's route that
	# never ends (the route, its battle included, takes about as long as the battle). Under
	# the case's PAIR_LIMIT_MSEC, so the instance reports its own failure first.
	const PEER_LIMIT: float = 270.0
	# Commands refused before the instance gives up: the driver would otherwise send one again.
	const REJECTION_LIMIT: int = 20
	# Seconds the offer step may take before it fails: the loop it looks for never settles. Far
	# above a settle under load (a few scene loads and two commands).
	const OFFER_LIMIT: float = 45.0
	# Seconds the second seat waits after the first's pick before taking its own, and both wait
	# on the map before reporting, so a screen reloading every frame shows in the counts.
	const OFFER_HOLD: float = 1.0
	# Seconds before a press whose effect hasn't shown yet (a command or a Ready on its way) is made
	# again; and between two presses of a results stage's plain button.
	const PRESS_RETRY: float = 3.0
	const PRESS_GAP: float = 0.3

	var _tree: SceneTree = null
	var _is_host: bool = false
	# Offer mode: which side takes its starting heirloom first ("host" or "client"); empty for the
	# battle. Run mode: whether it plays on after the offers.
	var _offer_first: String = ""
	var _is_run: bool = false
	# Commander mode: whether this side picks its commander in the lobby, and whether it has.
	var _has_commanders: bool = false
	var _has_picked_commander: bool = false
	# Run mode: each screen entered, in order (_visits); a gate's overlay seen before its screen
	# showed, by screen; when each press was last made, by its name, this screen; how many presses
	# in all; the clock since the route was walked (-1 before); the loading overlay followed.
	var _visits: Array[Visit] = []
	var _overlay_before: Dictionary[int, bool] = {}
	var _pressed_at: Dictionary[StringName, float] = {}
	var _press_count: int = 0
	var _walked_at: float = -1.0
	var _overlay: LoadingOverlay = null
	# Run mode, host: the event pool's events while a staged Unknown draws from fewer, and the
	# node staged (CampaignGraph.NO_NODE for none).
	var _kept_events: Array[EventDefinition] = []
	var _is_pool_staged: bool = false
	var _staged_node: int = CampaignGraph.NO_NODE
	# Offer mode: whether this side pressed Loading's Continue, took its heirloom and
	# printed its screen's waiting line, and the seconds since the step began, since the first
	# pick was seen, and since both settled on the map (-1 before).
	var _has_continued: bool = false
	var _has_picked: bool = false
	var _has_shown_waiting: bool = false
	var _offer_clock: float = 0.0
	var _first_seen_at: float = -1.0
	var _settled_at: float = -1.0
	# Every screen this side entered, in order, with how many times.
	var _screen_order: Array[int] = []
	var _screen_entries: Dictionary[int, int] = {}
	var _step: Step = Step.BOOT
	var _clock: float = 0.0
	# Seconds since the step or a map's last fact last moved, and what they were then (-1 before
	# the first frame).
	var _stall_clock: float = 0.0
	var _seen_step: int = -1
	var _seen_seq: int = -1
	var _node: int = -1
	var _driver: M1BattleCases = null
	var _is_waiting: bool = false
	var _rejections: int = 0
	var _has_printed: bool = false
	# Whether this side saw the co-op run lost (CombatEncounter.is_run_lost): its end ends the run,
	# which takes the host's session, and a client's mirror with it, so neither is a failure then.
	var _is_run_lost: bool = false

	func _init(tree: SceneTree) -> void:
		_tree = tree
		for arg: String in OS.get_cmdline_user_args():
			_is_host = _is_host or arg.begins_with(HOST_ARG)
			_is_run = _is_run or arg == RUN_ARG
			_has_commanders = _has_commanders or arg == COMMANDERS_ARG
			if arg.begins_with(OFFER_ARG):
				_offer_first = arg.substr(OFFER_ARG.length())
		_driver = M1BattleCases.new(PairPeer._ignore)
		CampaignService.combat_settled.connect(_on_combat_settled)
		SceneRouter.screen_changed.connect(_on_scene_router_screen_changed)

	## Advances by [param delta] seconds; [constant RUNNING] until this side is done.
	func tick(delta: float) -> int:
		_clock += delta
		_note_progress(delta)
		if _stall_clock > STALL_LIMIT:
			return _fail("nothing moved for %.0f s" % [STALL_LIMIT])
		if _clock > PEER_LIMIT:
			return _fail("no end after %.0f s" % [PEER_LIMIT])
		if _rejections > REJECTION_LIMIT:
			return _fail("%d commands refused" % [_rejections])
		# Past the lobby the run is there until this side is done, or a lost run ends; a client
		# whose host left has none (SteamNetwork ends the session, the menus clear it).
		if _step > Step.LOBBY and CampaignService.session == null and not _is_run_lost:
			return _fail("the run's session ended")
		match _step:
			Step.BOOT:
				# SteamNetwork follows the router from its deferred call, done by the first frame.
				if _is_host:
					SaveFile.delete_folder("user://saves/")
					if SaveService.open_save_file(1) != OK:
						return _fail("the host's save file didn't open")
				SceneRouter.goto_screen(SceneRouter.Screen.LOBBY)
				_step = Step.LOBBY
			Step.LOBBY:
				return _tick_host_lobby() if _is_host else _tick_client_lobby()
			Step.SEATED:
				return _tick_seated()
			Step.BATTLE:
				var session: CampaignSession = CampaignService.session
				if session != null and session.encounter != null:
					_step = Step.PLAY
			Step.PLAY:
				return _tick_play()
			Step.END:
				return _tick_end()
			Step.OFFER:
				return _tick_offer(delta)
			Step.RUN:
				return _tick_run()
		return RUNNING

	# Host: once the client is admitted, a 2-seat run. Battle: its offers settled, and the host's
	# vote. Offer: everyone to Loading once the run has started, in the lobby's Start order, so the
	# run's data can reach the client before the route (BUG-058).
	func _tick_host_lobby() -> int:
		if not SteamNetwork.has_active_session() or SteamNetwork.get_members().size() < 2:
			return RUNNING
		var steam_ids: PackedInt64Array = []
		var commanders: PackedStringArray = []
		for member: SteamNetwork.LobbyMember in SteamNetwork.get_members():
			steam_ids.append(member.steam_id)
			commanders.append(SteamNetwork.member_commander(member.steam_id))
		if _has_commanders:
			# Commander mode: the host's pick, then the start waits for the client's to arrive.
			if not _has_picked_commander:
				_has_picked_commander = SteamNetwork.set_commander(HOST_PICK)
			if commanders != PackedStringArray([HOST_PICK, CLIENT_PICK]):
				return RUNNING
		if SaveService.start_new_multiplayer_run(steam_ids, commanders) != OK:
			return _fail("the run didn't start")
		var session: CampaignSession = CampaignService.session
		if not _offer_first.is_empty():
			if _is_run and not _stage_run(session):
				return _fail("the map has no route of %d floors to stage" % [RUN_ROUTE.size()])
			_follow_overlay()
			SceneRouter.goto_screen_for_everyone(SceneRouter.Screen.LOADING)
			_step = Step.OFFER
			return RUNNING
		for seat: int in session.run.seat_numbers():
			session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
		if not _vote(session):
			return _fail("floor 1 has no Standard combat")
		_step = Step.SEATED
		return RUNNING

	# Client: in commander mode, its pick once admitted. Once its mirror holds the run and its
	# seat, its vote.
	func _tick_client_lobby() -> int:
		if _has_commanders and not _has_picked_commander:
			_has_picked_commander = SteamNetwork.set_commander(CLIENT_PICK)
		var session: CampaignSession = CampaignService.session
		if session == null or session.run == null or CampaignService.local_seat() <= 0:
			return RUNNING
		session.command_rejected.connect(_on_session_command_rejected)
		session.combat_encounter_closed.connect(_on_session_combat_encounter_closed)
		if not _offer_first.is_empty():
			_follow_overlay()
			_step = Step.OFFER
			return RUNNING
		if not _vote(session):
			return _fail("floor 1 has no Standard combat")
		_step = Step.SEATED
		return RUNNING

	# Host: once both seats voted it draws the node, as its map screen does once both are Ready;
	# once the draw entered the node, the battle begins. Client: it waits for it.
	func _tick_seated() -> int:
		var session: CampaignSession = CampaignService.session
		if not _is_host:
			_step = Step.BATTLE
			return RUNNING
		var run: CampaignRunState = session.run
		if run.is_on_map() and run.open_route_votes().size() == run.seats.size():
			CampaignService.submit_command(RouteDrawCommand.for_session(session))
		if session.run.flow.stage != RunFlow.Stage.NODE or session.run.node != _node:
			return RUNNING
		var request: CampaignSession.BattleRequest = session.run.battle_request(
				CombatMapPools.load_default(), EffectCatalog.index()
		)
		if request == null or CampaignService.begin_battle(request) != OK:
			return _fail("the battle didn't begin")
		_step = Step.BATTLE
		return RUNNING

	# Every map ended, or the co-op run lost: its hashes, then the host ends the battle. A client
	# whose battle closed before it looked has printed them as it closed. A lost run on a host
	# showing GAMEPLAY is its battle screen's to end, as in play: it ends one at once
	# (CoopBattle reads the loss every frame) and would end it again after the driver (BUG-050).
	# Only the map screen's draw takes the host there, which the pair never shows.
	func _tick_play() -> int:
		var session: CampaignSession = CampaignService.session
		var battle: CombatEncounter = null if session == null else session.encounter
		if battle == null:
			if _has_printed:
				_step = Step.END
			return RUNNING
		var is_over: bool = true
		for map: CombatSession in battle.get_sessions():
			is_over = is_over and map.is_finished
		# ASSUMPTION: a lost co-op run is an end the case passes on, as a lost map was.
		if not is_over and not battle.is_run_lost():
			_act(battle)
			return RUNNING
		_print_maps(battle)
		var is_screens: bool = (
				_is_run_lost and SceneRouter.current_screen == SceneRouter.Screen.GAMEPLAY
		)
		if _is_host and not is_screens and CampaignService.end_battle() == null:
			return _fail("the battle didn't end")
		_step = Step.END
		return RUNNING

	# Each map's session id, state hash, result (won, lost, or in a lost run frozen or still
	# fought), its turn and the player units still on it, once; notes whether the run was lost.
	# Mirrored state, so both sides print the same lines.
	func _print_maps(battle: CombatEncounter) -> void:
		if _has_printed:
			return
		_has_printed = true
		_is_run_lost = battle.is_run_lost()
		for map: CombatSession in battle.get_sessions():
			var result: String = "won" if map.is_won else "lost"
			if not map.is_finished:
				result = "frozen" if battle.is_frozen(map.session_id) else "fought"
			print("%s%d %d %s, turn %d, %d player units left" % [
				MAP_LINE, map.session_id, map.state_hash(), result, map.state.turn,
				map.state.units_of(CombatFact.CombatSide.PLAYER).size(),
			])

	# Host: done once the client left. Client: done at the results with the battle closed, or in a
	# lost run once the battle closed or the mirror went with the run; in offer mode at once.
	func _tick_end() -> int:
		if _is_host:
			if SteamNetwork.get_members().size() > 1:
				return RUNNING
		else:
			var session: CampaignSession = CampaignService.session
			if _is_run_lost:
				if session != null and session.encounter != null:
					return RUNNING
			elif _offer_first.is_empty() and (
					session.encounter != null or session.run.flow.stage != RunFlow.Stage.RESULTS
			):
				return RUNNING
		print("%s %s after %.1f s" % [DONE_LINE, "host" if _is_host else "client", _clock])
		SteamNetwork.leave_lobby()
		return PASSED

	# Offer mode, on the real screens: each side presses Loading's Continue, its Ready at the
	# gate, the host once the client's mirror holds the run (its relay sends the seat's settings
	# only then); once both are through, the host routes everyone. On the starting heirloom
	# screen the first side takes its heirloom at once, the other OFFER_HOLD s after it saw that
	# pick, and the first prints the waiting line its screen shows meanwhile; once this side is on
	# the map with every offer taken, and OFFER_HOLD s later still is, it prints its screens and
	# ends, or in run mode plays on.
	func _tick_offer(delta: float) -> int:
		_offer_clock += delta
		_watch()
		if _offer_clock > OFFER_LIMIT:
			return _fail("the offers didn't settle on the map in %.0f s; screens %s" % [
				OFFER_LIMIT, _screens_text(),
			])
		var session: CampaignSession = CampaignService.session
		var seat: int = CampaignService.local_seat()
		var screen: int = SceneRouter.current_screen
		var scene: Node = SceneRouter.get_screen_node()
		if screen == SceneRouter.Screen.LOADING:
			# Each seat's Continue is its Ready at Loading's gate; the host's waits for its
			# teammate's settings first, so the battle reads them.
			var may_continue: bool = not _is_host or _has_teammate_settings(session, seat)
			if not _has_continued and may_continue:
				var button: Button = (
						null if scene == null else scene.get_node_or_null(^"%ContinueButton")
				)
				if button != null:
					_has_continued = true
					button.pressed.emit()
			return RUNNING
		if _has_picked:
			_note_waiting(scene)
		var is_settled: bool = true
		for other: int in session.run.seat_numbers():
			var is_open: bool = StartingOffer.is_open(session.run.seat_run(other))
			is_settled = is_settled and not is_open
			if other != seat and not is_open and _first_seen_at < 0.0:
				_first_seen_at = _offer_clock
		if is_settled and screen == SceneRouter.Screen.CAMPAIGN_MAP:
			if _settled_at < 0.0:
				_settled_at = _offer_clock
			elif _offer_clock - _settled_at >= OFFER_HOLD:
				print("%s%s %s" % [COMMANDERS_LINE, _side(), _commanders_text(session)])
				print("%s%s %s" % [SCREENS_LINE, _side(), _screens_text()])
				_step = Step.RUN if _is_run else Step.END
			return RUNNING
		_settled_at = -1.0
		var is_first: bool = _is_host == (_offer_first == "host")
		var is_due: bool = is_first or (
				_first_seen_at >= 0.0 and _offer_clock - _first_seen_at >= OFFER_HOLD
		)
		if (
				_has_picked or not is_due or screen != SceneRouter.Screen.STARTING_HEIRLOOM
				or scene == null or not scene.has_method(&"get_view")
				or not StartingOffer.is_open(session.run.seat_run(seat))
		):
			return RUNNING
		if not _pick(scene.call(&"get_view") as StartingOfferView, session, seat):
			return _fail("no starting heirloom of seat %d can be taken" % [seat])
		_has_picked = true
		print("PAIR PICKED %s seat %d at %.1f s" % [_side(), seat, _clock])
		return RUNNING

	# Whether the relay holds the settings of every seat of session's run but seat: a client's
	# arrive once its mirror holds the run.
	func _has_teammate_settings(session: CampaignSession, seat: int) -> bool:
		for other: int in session.run.seat_numbers():
			if other != seat and NetRelay.seat_settings(other).is_empty():
				return false
		return true

	# Run mode, on the real screens: once a screen takes input and every machine has loaded its
	# gate, this seat does what a player would there and presses Ready (_act_on()); the battle's
	# board skips its playback as it goes. Done on the map once the staged route is walked, and
	# OFFER_HOLD s later still there: it prints its screens and hand-offs and ends.
	func _tick_run() -> int:
		_watch()
		var session: CampaignSession = CampaignService.session
		if _is_host:
			_restore_pool(session)
		if _is_run_lost:
			return _fail("the event's battle lost the run, so the route can't go on")
		var screen: int = SceneRouter.current_screen
		var scene: Node = SceneRouter.get_screen_node()
		if (
				session == null or session.run == null or scene == null
				or SceneRouter.is_route_loading() or not SceneRouter.is_screen_ready()
		):
			_walked_at = -1.0
			return RUNNING
		if screen == SceneRouter.Screen.GAMEPLAY:
			_skip_playback(scene)
		# Once every machine has loaded the last map, the hold runs whatever the gate does next:
		# the client leaves at its end, which drops its seat from the host's gate.
		if screen == SceneRouter.Screen.CAMPAIGN_MAP and _is_walked(session.run):
			if not _current_visit().is_arrived:
				return RUNNING
			if _walked_at < 0.0:
				_walked_at = _clock
			elif _clock - _walked_at >= OFFER_HOLD:
				_print_run()
				_step = Step.END
			return RUNNING
		_walked_at = -1.0
		var gate: ReadyGate.GateState = NetRelay.gate_state()
		if gate.is_open() and gate.key.y == screen and not gate.is_all_loaded():
			return RUNNING
		_act_on(screen, scene, session, CampaignService.local_seat())
		return RUNNING

	# What a player does on screen, then the Ready press: the draw's Continue after voting for the
	# staged route's next node; the chest given up through the confirm; Feast cooking nothing;
	# Done shopping; the team's vote for the Fight, then Fight; the placeholder's Continue; the
	# results' stages, then Ready through the confirm. The battle is played by the M1 driver.
	func _act_on(screen: int, scene: Node, session: CampaignSession, seat: int) -> void:
		match screen:
			SceneRouter.Screen.CAMPAIGN_MAP:
				_act_map(scene, session, seat)
			SceneRouter.Screen.TREASURE:
				var confirm: LeaveConfirmDialog = scene.call(&"get_confirm_dialog")
				if confirm.visible:
					_press_once(&"skip", confirm.get_leave_button())
				else:
					_press_ready(&"leave", scene.call(&"get_leave_button") as Button)
			SceneRouter.Screen.CAMP:
				_act_camp(scene, session, seat)
			SceneRouter.Screen.ARMORY, SceneRouter.Screen.GUILDHALL:
				_press_ready(&"leave", scene.call(&"get_leave_button") as Button)
			SceneRouter.Screen.EVENT:
				_act_event(scene, seat)
			SceneRouter.Screen.NODE_PLACEHOLDER:
				_press_ready(&"continue", scene.call(&"get_continue_button") as Button)
			SceneRouter.Screen.GAMEPLAY:
				var battle: CombatEncounter = session.encounter
				if battle == null:
					return
				if battle.is_finished() or battle.is_run_lost():
					_print_maps(battle)
					return
				# The host's own map ends last: the client's ends first and the battle's last
				# batch lands on a map the client isn't viewing, the order BUG-073 stalled.
				if _is_host and _is_teammate_map_fought(battle):
					return
				_act(battle)
			SceneRouter.Screen.COMBAT_RESULTS:
				_act_results(scene.call(&"get_overlay") as VictoryOverlay)

	# The map: this seat's vote for the staged route's next node, by its button, then its Ready;
	# once both are Ready the host draws, and while the drawn node shows the host stages an
	# Unknown drawn.
	func _act_map(scene: Node, session: CampaignSession, seat: int) -> void:
		if scene.call(&"is_drawing"):
			if _is_host:
				_stage_unknown(session)
			return
		var run: CampaignRunState = session.run
		var route: PackedInt32Array = _staged_route(run.graph)
		if run.visited.size() >= route.size():
			return
		var target: int = route[run.visited.size()]
		if run.open_route_votes().get(seat, CampaignGraph.NO_NODE) == target:
			var status: RouteVoteStatus = scene.call(&"get_vote_status")
			_press_ready(&"ready", status.get_continue_button())
			return
		var view: CampaignMapView = scene.call(&"get_map_view")
		_press_once(&"vote", view.get_node_button(target))

	# The Camp: Feast, cooking nothing, then Done.
	func _act_camp(scene: Node, session: CampaignSession, seat: int) -> void:
		if Camp.choice_of(session.run.seat_run(seat)) != Camp.Choice.NONE:
			_press_ready(&"leave", scene.call(&"get_leave_button") as Button)
			return
		var panel: IngredientPanel = scene.call(&"get_ingredient_panel")
		if not panel.is_visible_in_tree():
			_press_once(&"feast", scene.call(&"get_feast_card") as Button)
			return
		var buttons: Array[Button] = panel.get_choice_buttons()
		var cook: Button = null
		for button: Button in buttons:
			if button.text.begins_with("Cook nothing"):
				cook = button
		_press_once(&"cook", cook)

	# The event: this seat's vote for the Fight, the drawn option's card, then Fight (Ready).
	func _act_event(scene: Node, seat: int) -> void:
		var panel: EventPanel = scene.call(&"get_panel")
		var view: EventView = panel.get_view()
		match panel.get_step():
			EventPanel.Step.VOTE:
				if view.votes.has(seat):
					return
				var fight: int = 0
				for index: int in view.event.options.size():
					if view.event.options[index].title == FIGHT_OPTION:
						fight = index
				_press_once(&"vote", _card_of(panel, fight))
			EventPanel.Step.DRAWN:
				_press_once(&"drawn", _card_of(panel, view.drawn))
			EventPanel.Step.OUTCOME:
				_press_ready(&"leave", panel.get_leave_button())

	# The results: each stage's button, then Ready, skipping what is left through the confirm.
	func _act_results(overlay: VictoryOverlay) -> void:
		match overlay.get_stage():
			VictoryOverlay.Stage.CONFIRM_LEAVE:
				_press_once(&"skip", overlay.get_confirm_dialog().get_leave_button())
			VictoryOverlay.Stage.REWARDS:
				_press_ready(&"ready", overlay.get_primary_button())
			VictoryOverlay.Stage.PICKING, VictoryOverlay.Stage.LEAVING:
				pass
			_:
				var stage: StringName = StringName("stage %d" % [overlay.get_stage()])
				_press_once(stage, overlay.get_primary_button(), PRESS_GAP)

	# Run mode, host: whether a map other than this seat's own is still fought (neither ended nor
	# frozen), so the host waits and plays its own map after the client's. Cross-map effects count
	# facts in the host's arrival order, so the two machines' timing would otherwise change both
	# maps' battles. The host's own map ends last, as it does when the client's machine is quicker.
	func _is_teammate_map_fought(battle: CombatEncounter) -> bool:
		var own: CombatSession = battle.session_of_seat(CampaignService.local_seat())
		for map: CombatSession in battle.get_sessions():
			if map != own and not map.is_finished and not battle.is_frozen(map.session_id):
				return true
		return false

	# The battle screen's board skips the playback under way, as a player's skip does, so it
	# settles for the battle's end without playing every move.
	func _skip_playback(scene: Node) -> void:
		if not scene.has_method(&"get_view"):
			return
		var view: BattleView = scene.call(&"get_view")
		if view != null and not view.is_settled():
			view.skip_playback()

	static func _card_of(panel: EventPanel, option: int) -> Button:
		for card: EventOptionCard in panel.get_cards():
			if card.option_index == option:
				return card
		return null

	# Presses a Ready toggle while it isn't Ready, as _press_once().
	func _press_ready(id: StringName, button: Button) -> void:
		var toggle: ReadyToggle = button as ReadyToggle
		if toggle != null and toggle.is_ready():
			return
		_press_once(id, button)

	# Presses button, named id, unless it was pressed under wait seconds ago on this screen (its
	# command or Ready may be on its way). Returns whether it pressed.
	func _press_once(id: StringName, button: BaseButton, wait: float = PRESS_RETRY) -> bool:
		if _pressed_at.has(id) and _clock - _pressed_at[id] < wait:
			return false
		if not _press(button):
			return false
		_pressed_at[id] = _clock
		return true

	# Presses button as a pad or keyboard does: focus, then Enter down and up. False, pressing
	# nothing, when it is missing, hidden or disabled. A press before every machine loaded the
	# screen's gate is marked on the screen's visit.
	func _press(button: BaseButton) -> bool:
		if button == null or not button.is_visible_in_tree() or button.disabled:
			return false
		var visit: Visit = _current_visit()
		var gate: ReadyGate.GateState = NetRelay.gate_state()
		if visit != null:
			visit.presses += 1
			if gate.is_open() and gate.key.y == visit.screen and not gate.is_all_loaded():
				visit.is_pressed_early = true
		_press_count += 1
		button.grab_focus()
		for is_down: bool in [true, false]:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = KEY_ENTER
			event.keycode = KEY_ENTER
			event.pressed = is_down
			_tree.root.push_input(event, true)
		return true

	# Run mode, host: the staged route's nodes take RUN_ROUTE's types, before the client's first
	# sync reads the run (the save follows with the next command). False when the map has no
	# route that long.
	func _stage_run(session: CampaignSession) -> bool:
		var graph: CampaignGraph = session.run.graph
		var route: PackedInt32Array = _staged_route(graph)
		if route.size() < RUN_ROUTE.size():
			return false
		for index: int in route.size():
			graph.set_node_type(route[index], RUN_ROUTE[index])
		return true

	# Host, while the votes' draw shows a staged Unknown the run is in: its roll will be an event
	# (every other chance 0), drawn from FIGHT_EVENT alone at EVENT_STOP, else from no event, so it
	# stays the placeholder. The pool is the game's cached one; _restore_pool() puts it back.
	func _stage_unknown(session: CampaignSession) -> void:
		var run: CampaignRunState = session.run
		var is_unknown: bool = run.graph.type_of(run.node) == CampaignGraph.NodeType.UNKNOWN
		if _staged_node == run.node or not is_unknown or not run.flow.unknown.is_empty():
			return
		_staged_node = run.node
		var odds: Dictionary[String, int] = {}
		for key: String in UnknownResolution.ODDS_ORDER:
			odds[key] = 0
		run.flow.unknown_odds = odds
		var pool: EventPool = EventPool.load_default()
		_kept_events = pool.events.duplicate()
		var drawn: Array[EventDefinition] = []
		if _staged_route(run.graph).find(run.node) == EVENT_STOP:
			for event: EventDefinition in _kept_events:
				if event.id == FIGHT_EVENT:
					drawn.append(event)
		pool.events = drawn
		_is_pool_staged = true

	# Host: the event pool as it was, once the staged Unknown has rolled and opened (or not) its
	# event, or the run is gone.
	func _restore_pool(session: CampaignSession) -> void:
		if not _is_pool_staged:
			return
		if session != null and session.run != null and session.run.flow.unknown.is_empty():
			return
		EventPool.load_default().events = _kept_events
		_is_pool_staged = false

	# The loading overlay CampaignService holds, followed from now: its state is read as each gate
	# changes (after the overlay's own handler, connected first) and every frame (_watch()).
	func _follow_overlay() -> void:
		for child: Node in CampaignService.get_children():
			if child is LoadingOverlay:
				_overlay = child as LoadingOverlay
		NetRelay.gate_changed.connect(_on_net_relay_gate_changed)

	# Every frame of the offer and run steps: the overlay as it stands, and whether the screen
	# shown took input before every machine loaded its gate without the overlay over it.
	func _watch() -> void:
		var gate: ReadyGate.GateState = NetRelay.gate_state()
		if gate.is_open():
			_note_overlay(gate.key)
		var visit: Visit = _current_visit()
		if visit == null or visit.is_arrived:
			return
		if not gate.is_open() or gate.key.y != visit.screen or gate.is_all_loaded():
			visit.is_arrived = SceneRouter.is_screen_ready()
			return
		var is_input_open: bool = (
				SceneRouter.is_screen_ready() and visit.screen != SceneRouter.Screen.LOADING
				and not (is_instance_valid(_overlay) and _overlay.is_showing())
		)
		if is_input_open:
			visit.is_input_open_early = true

	# The overlay shows for the gate key: its screen's visit, still arriving, or the one ahead.
	func _note_overlay(key: Vector2i) -> void:
		if not is_instance_valid(_overlay) or not _overlay.is_showing():
			return
		var visit: Visit = _current_visit()
		if visit != null and visit.screen == key.y and not visit.is_arrived:
			visit.is_overlay_shown = true
		elif key.y != SceneRouter.current_screen or SceneRouter.is_route_loading():
			_overlay_before[key.y] = true

	func _current_visit() -> Visit:
		return null if _visits.is_empty() else _visits[_visits.size() - 1]

	# Whether run has walked the staged route and is back on the map.
	func _is_walked(run: CampaignRunState) -> bool:
		return run.is_on_map() and run.visited.size() >= RUN_ROUTE.size()

	# The run's screens in order, then a line per hand-off (Visit.describe()).
	func _print_run() -> void:
		var screens: PackedStringArray = []
		for visit: Visit in _visits:
			screens.append("%s" % [SceneRouter.Screen.find_key(visit.screen)])
		print("%s%s %s" % [RUN_SCREENS_LINE, _side(), ", ".join(screens)])
		for visit: Visit in _visits:
			print("%s%s %s" % [HANDOFF_LINE, _side(), visit.describe()])

	# The first route from floor 1 that the run pair stages, RUN_ROUTE.size() nodes long: the
	# lowest node on floor 1, then each node's lowest child. Every machine finds the same one.
	static func _staged_route(graph: CampaignGraph) -> PackedInt32Array:
		var route: PackedInt32Array = []
		var floor_one: PackedInt32Array = graph.nodes_on_floor(1).duplicate()
		floor_one.sort()
		if floor_one.is_empty():
			return route
		route.append(floor_one[0])
		while route.size() < RUN_ROUTE.size():
			var children: PackedInt32Array = graph.children_of(route[route.size() - 1]).duplicate()
			if children.is_empty():
				break
			children.sort()
			route.append(children[0])
		return route

	# Prints, once, the waiting line the heirloom screen scene shows while its seat's pick is taken
	# and a teammate's offer is open.
	func _note_waiting(scene: Node) -> void:
		if (
				_has_shown_waiting or scene == null
				or not scene.has_method(&"get_waiting_line")
		):
			return
		var line: Label = scene.call(&"get_waiting_line")
		if line == null or not line.is_visible_in_tree():
			return
		_has_shown_waiting = true
		print("%s%s" % [WAITING_LINE, line.text])

	# Takes seat's starting heirloom on view as a player would: the card of one that asks nothing
	# more, else the first one with a sub-choice the rules accept (never a weapon's placement),
	# sent as the view sends it. False when none can be taken.
	func _pick(view: StartingOfferView, session: CampaignSession, seat: int) -> bool:
		if view == null:
			return false
		var offer: StartingOffer = StartingOffer.pending(session.run.seat_run(seat))
		var cards: Array[Button] = view.get_cards()
		var catalog: EffectCatalog.Index = EffectCatalog.index()
		for index: int in mini(offer.options.size(), cards.size()):
			var definition: StartingHeirloomDefinition = StartingOffer.definition_of(
					offer.options[index], catalog
			)
			var asks_nothing: bool = definition != null and (
					definition.bonus == StartingHeirloomDefinition.Bonus.NONE
					or definition.bonus == StartingHeirloomDefinition.Bonus.GOLD
					or definition.bonus == StartingHeirloomDefinition.Bonus.HEIRLOOM
			)
			if asks_nothing and not cards[index].disabled:
				cards[index].pressed.emit()
				return true
		for index: int in offer.options.size():
			for command: StartingHeirloomCommand in _choices(offer, index, session, seat):
				if command.validate(session.run).is_empty():
					view.command_ready.emit(command)
					return true
		return false

	# Every recruit and unit choice of option index of offer for seat, as commands.
	func _choices(
			offer: StartingOffer, index: int, session: CampaignSession, seat: int
	) -> Array[StartingHeirloomCommand]:
		var commands: Array[StartingHeirloomCommand] = []
		var recruits: Array[int] = [StartingHeirloomCommand.NO_CHOICE]
		for recruit: int in offer.options[index].recruits.size():
			recruits.append(recruit)
		var units: PackedStringArray = [""]
		for unit: UnitInstance in session.run.seat_run(seat).army:
			units.append(unit.instance_id)
		for recruit: int in recruits:
			for unit_id: String in units:
				var command: StartingHeirloomCommand = StartingHeirloomCommand.new(seat, index)
				command.recruit = recruit
				command.unit_id = unit_id
				commands.append(command)
		return commands

	# Each screen this side entered, in the order first entered, with its count: "LOBBY 1, ...".
	func _screens_text() -> String:
		var parts: PackedStringArray = []
		for screen: int in _screen_order:
			parts.append("%s %d" % [SceneRouter.Screen.find_key(screen), _screen_entries[screen]])
		return ", ".join(parts)

	# Each seat's commander type in session's run, in seat order: "iron_viper,berserker". On a
	# client the run is its mirror, so the host's picks arrived inside its campaign.
	func _commanders_text(session: CampaignSession) -> String:
		var types: PackedStringArray = []
		for seat: int in session.run.seat_numbers():
			var seat_run: SeatRun = session.run.seat_run(seat)
			var commander: UnitInstance = seat_run.unit(seat_run.commander_id)
			types.append("?" if commander == null else commander.unit_type_id)
		return ",".join(types)

	# Each screen entered: counted, and a visit begun, with the overlay seen for its gate before it
	# showed; this screen's presses start afresh.
	func _on_scene_router_screen_changed(screen: SceneRouter.Screen) -> void:
		if not _screen_entries.has(screen):
			_screen_order.append(screen)
		_screen_entries[screen] = _screen_entries.get(screen, 0) + 1
		var visit: Visit = Visit.new()
		visit.screen = screen
		visit.is_overlay_shown = _overlay_before.get(screen, false)
		_visits.append(visit)
		_overlay_before.clear()
		_pressed_at.clear()

	func _on_net_relay_gate_changed(
			key: Vector2i,
			_ready_seats: PackedInt32Array,
			_loaded_seats: PackedInt32Array,
			_progress_by_seat: Dictionary[int, float],
			names: Dictionary[int, String],
	) -> void:
		if not names.is_empty():
			_note_overlay(key)

	# This seat's vote for floor 1's Standard combat; false when there is none.
	func _vote(session: CampaignSession) -> bool:
		var route: PackedInt32Array = Fixture.route_to(
				session.run.graph, CampaignGraph.NodeType.STANDARD
		)
		if route.size() != 1:
			return false
		_node = route[0]
		var seat: int = CampaignService.local_seat()
		var vote: RouteVoteCommand = (
				RouteVoteCommand.for_session(session, seat, _node) if _is_host
				else RouteVoteCommand.new(seat, _node)
		)
		CampaignService.submit_command(vote)
		return true

	# The seat's next command, one at a time on a client, on the first map it has to act on (its
	# own, or a teammate's its sent units stand on), else, its map won while one is frozen, a send
	# of every unit it has left there, as the co-op rules require (BUG-046).
	func _act(battle: CombatEncounter) -> void:
		var seat: int = CampaignService.local_seat()
		if _is_waiting:
			return
		var command: Command = null
		var session_id: int = -1
		for map: CombatSession in battle.get_sessions():
			command = _command_on(map, seat)
			if command != null:
				session_id = map.session_id
				break
		if command == null:
			command = _send_to_frozen(battle, seat)
			session_id = battle.session_of_seat(seat).session_id
		if command == null:
			return
		_is_waiting = not _is_host
		for batch: CombatSession.FactBatch in CampaignService.submit_combat(command, session_id):
			if batch.is_rejected():
				_rejections += 1
				print("PAIR REFUSED %s: %s" % [batch.label, batch.rejected_reason])

	# Seat's next command on map: Start in its window, then each unit the driver's turn, then the
	# end of its turn; null when it has nothing to do there.
	func _command_on(map: CombatSession, seat: int) -> Command:
		var state: CombatState = map.state
		if map.is_finished:
			return null
		if state.seats_to_start.has(seat):
			return StartCommand.new(seat)
		if (
				state.phase_side != CombatFact.CombatSide.PLAYER
				or state.is_phase_ended
				or state.ended_seats.has(seat)
				or not PhaseRunner.seats_with_units(map).has(seat)
		):
			return null
		var acting: PackedStringArray = TurnInputModel.acting_units(map, seat)
		if acting.is_empty():
			return EndTurnCommand.new(seat)
		var turn: UnitTurnCommand = _driver._turn_for(map, acting[0])
		turn.seat = seat
		return turn

	# With seat's map won and a map frozen, a send of every unit it has left to that map; else
	# null.
	func _send_to_frozen(battle: CombatEncounter, seat: int) -> Command:
		var own: CombatSession = battle.session_of_seat(seat)
		if own == null or not own.is_finished or not own.is_won:
			return null
		var units: PackedStringArray = []
		var travelling: PackedStringArray = battle.units_in_transit()
		for unit_id: String in own.state.units_of(CombatFact.CombatSide.PLAYER):
			if battle.session_of_unit(unit_id) == own and not travelling.has(unit_id):
				units.append(unit_id)
		for map: CombatSession in battle.get_sessions():
			if not units.is_empty() and battle.is_frozen(map.session_id):
				return SendUnitsCommand.new(seat, units, map.session_id)
		return null

	# Restarts the stall clock when the step, the battle's or the run's facts, the screens entered
	# or this side's presses moved since the last frame, and prints each step entered, so a case
	# whose instance was stopped still knows where it was.
	func _note_progress(delta: float) -> void:
		var seq: int = _seq_total() + _run_seq() + _visits.size() + _press_count
		if _step != _seen_step:
			print("%s%s %s at %.1f s" % [STEP_LINE, _side(), Step.find_key(_step), _clock])
		if _step == _seen_step and seq == _seen_seq:
			_stall_clock += delta
			return
		_seen_step = _step
		_seen_seq = seq
		_stall_clock = 0.0

	# The sum of every map's last fact seq in this instance's battle; 0 without one. A rebuilt
	# mirror may move it either way: any change is movement.
	func _seq_total() -> int:
		var session: CampaignSession = CampaignService.session
		if session == null or session.encounter == null:
			return 0
		var total: int = 0
		for map: CombatSession in session.encounter.get_sessions():
			total += map.last_seq()
		return total

	# The seq of the run's last fact; 0 without a run or a fact.
	func _run_seq() -> int:
		var session: CampaignSession = CampaignService.session
		if session == null or session.run == null or session.run.fact_log.is_empty():
			return 0
		return session.run.fact_log[session.run.fact_log.size() - 1].seq

	# Each map's last fact seq and result (won, lost, frozen or fought), for a failure's detail.
	func _seqs_text() -> String:
		var session: CampaignSession = CampaignService.session
		if session == null or session.encounter == null:
			return "no battle"
		var battle: CombatEncounter = session.encounter
		var parts: PackedStringArray = []
		for map: CombatSession in battle.get_sessions():
			var result: String = "won" if map.is_won else "lost"
			if not map.is_finished:
				result = "frozen" if battle.is_frozen(map.session_id) else "fought"
			parts.append("s%d#%d %s" % [map.session_id, map.last_seq(), result])
		return " ".join(parts)

	# Where this side was, for a failure's detail: its screen, a route still loading there with the
	# loader's status and progress, and the open gate's key, Ready and Loaded seats.
	func _where_text() -> String:
		var text: String = "screen %s" % [SceneRouter.Screen.find_key(SceneRouter.current_screen)]
		if SceneRouter.is_route_loading():
			var progress: Array = []
			var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
					SceneRouter._loading_path, progress
			)
			text += " (route to %s loading: status %d, progress %s)" % [
				SceneRouter.Screen.find_key(SceneRouter._loading_screen), status, progress,
			]
		var gate: ReadyGate.GateState = NetRelay.gate_state()
		if not gate.is_open():
			return text + ", no gate open"
		return text + ", gate %s #%d ready %s loaded %s" % [
			SceneRouter.Screen.find_key(gate.key.y), gate.key.x, gate.ready_seats,
			gate.loaded_seats,
		]

	func _side() -> String:
		return "host" if _is_host else "client"

	func _fail(why: String) -> int:
		print("%s %s: %s, at step %s after %.1f s, %s, maps %s" % [
			FAILED_LINE, _side(), why, Step.find_key(_step), _clock, _where_text(), _seqs_text(),
		])
		SteamNetwork.leave_lobby()
		return FAILED

	func _on_combat_settled(_session_id: int, reason: String) -> void:
		_is_waiting = false
		if not reason.is_empty():
			_rejections += 1
			print("PAIR REFUSED: %s" % [reason])

	# A client's battle closes with every map ended, or the run lost, its state as it was then.
	func _on_session_combat_encounter_closed(encounter: CombatEncounter) -> void:
		var is_over: bool = true
		for map: CombatSession in encounter.get_sessions():
			is_over = is_over and map.is_finished
		if is_over or encounter.is_run_lost():
			_print_maps(encounter)

	func _on_session_command_rejected(seat: int, _arrival: int, reason: String) -> void:
		if seat == CampaignService.local_seat():
			_rejections += 1
			print("PAIR REFUSED campaign: %s" % [reason])

	static func _ignore(_case_name: String, _passed: bool, _detail: String = "") -> void:
		pass
