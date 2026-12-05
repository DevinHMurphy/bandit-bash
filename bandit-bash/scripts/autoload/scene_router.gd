# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     scene_router.gd
# Author:
# Created:  October 9, 2026
# Modified: December 4, 2026
# ==============================================================================

extends Node
## Screen switching for the whole game. Autoload [code]SceneRouter[/code]: callers ask for a
## [enum Screen], never a path. Every screen but the battle shows in the [ScreenHost], the current
## scene out of battle, which swaps them with motion ([method get_screen_node]: the one shown); the
## battle is a scene change, a new screen host built after it. The RPC lives here: an autoload has
## the same NodePath on every peer from boot, so a route can't race a scene's loading.[br]
## [b]Moves for everyone[/b] are the co-op host's alone ([method goto_screen_for_everyone]), held
## while the run is paused; one to the screen showing changes nothing. Each peer loads one on a
## thread, the old screen frozen, telling NetRelay its progress and when the screen takes input
## ([method is_screen_ready]: as its enter starts). A client never routes: one out of step with its
## run asks for the run and opens again once the run reaches it. [b]Invites:[/b] an accepted one
## opens a save file if none is open and goes to the lobby; in a solo run, after Save & Quit
## ([signal invite_confirmation_requested]). A client that can't get its host back: Main Menu.

## This machine just entered [param screen].
signal screen_changed(screen: Screen)

## An invite arrived during a solo run. The pause menu asks the player to Save & Quit and join
## ([method accept_pending_invite]) or to ignore it.
signal invite_confirmation_requested()

# Screen flow. Most edges are authored as NavButton exports inside each screen scene, not here.
#   Precondition: boot.tscn opens MAIN_MENU once, after opening the last selected save file, or
#                  SAVE_SELECT when none can be opened; no other screen is entered before that.
#   START       -> the Main Menu's scene: kept as a value (saved and sent), routed to MAIN_MENU's
#   SAVE_SELECT -> MAIN_MENU (a save file opened, or B with one open; save_select_screen.gd), quit
#   MAIN_MENU   -> LOADING (Continue Run), NEW_RUN, LOBBY (multiplayer), OPTIONS, SAVE_SELECT
#                  (Change save, B), quit
#   NEW_RUN     -> LOADING (after the run's first save with the commander picked there;
#                  new_run_screen.gd), MAIN_MENU. The faction picker is skipped: the MVP has one.
#   OPTIONS     -> back to whichever screen opened it (only MAIN_MENU links to it)
#   LOBBY       -> LOADING (everyone, host's Start or Resume), MAIN_MENU
#   LOADING     -> the run's screen by its stage (RunScreen.of), on the host's or solo's Continue:
#                  STARTING_HEIRLOOM, CAMPAIGN_MAP, GAMEPLAY, TREASURE, CAMP, ARMORY, GUILDHALL,
#                  EVENT, NODE_PLACEHOLDER or COMBAT_RESULTS; GAMEPLAY with no run
#   STARTING_HEIRLOOM -> CAMPAIGN_MAP (everyone, once every seat's heirloom is taken: the first
#                  node comes after; a seat that has taken one waits on the screen meanwhile)
#   CAMPAIGN_MAP     -> GAMEPLAY (a combat node chosen), TREASURE, CAMP, ARMORY, GUILDHALL; an
#                       Unknown node by what it became (RunScreen.go rolls it first): GAMEPLAY,
#                       TREASURE, ARMORY, GUILDHALL or EVENT, NODE_PLACEHOLDER with no event to draw
#   TREASURE, CAMP   -> CAMPAIGN_MAP (Leave, once the chest or the choice is settled)
#   ARMORY, GUILDHALL -> CAMPAIGN_MAP (Leave, at any time: buying is optional)
#   NODE_PLACEHOLDER -> CAMPAIGN_MAP (Continue leaves the node)
#   EVENT            -> CAMPAIGN_MAP (Leave, once chosen), GAMEPLAY (Fight: a surprise combat)
#   GAMEPLAY    -> COMBAT_RESULTS (a solo battle won, after its victory sequence; a co-op
#                  battle's end, everyone, each machine its own seat's), RESULTS (the run ended,
#                  or no run; everyone); a solo run elsewhere is sent to its stage's screen at once
#   COMBAT_RESULTS -> CAMPAIGN_MAP (Continue leaves the node), RESULTS (End run, after the Boss)
#   RESULTS     -> LOADING (everyone, next round), MAIN_MENU
#   STARTING_HEIRLOOM, CAMPAIGN_MAP, TREASURE, CAMP, ARMORY, GUILDHALL, EVENT, NODE_PLACEHOLDER,
#                  COMBAT_RESULTS, GAMEPLAY -> MAIN_MENU (pause menu)
#   any screen  -> LOBBY on an accepted invite (accept_pending_invite); during a solo run only
#                  after the player chose Save & Quit
#   LOADING and every in-run screen -> MAIN_MENU on a client whose host left and that couldn't
#                  get back (session_ended); LOBBY or the screen it held -> the run's screen on a
#                  client that rejoined a run in progress (CampaignService, on its next sync)
# "Everyone" edges go through goto_screen_for_everyone(): the host's moves everyone, once the run
# isn't paused, each peer loading the screen on a thread; a client's moves nobody (it asks the
# host for the run and waits for its route); solo falls back to local, loaded at once.
# Entering START, SAVE_SELECT or MAIN_MENU ends any lobby session, so Leave Match also leaves the
# lobby. SAVE_SELECT leaves the open save file open; opening another closes it first.
# There is no way to MAIN_MENU without an open save file: boot or SAVE_SELECT opens one first.
# RESULTS is the run's end (won or lost) and the multiplayer round placeholder; it offers both
# exits. A combat's own results are COMBAT_RESULTS.
## Every screen in the game.
##
## APPEND ONLY with explicit values: an exported [enum Screen] serializes as a plain int in .tscn
## files, so inserting mid-enum silently renumbers every saved value after it.
enum Screen {
	START = 0,
	LOBBY = 1,
	LOADING = 2,
	GAMEPLAY = 3,
	RESULTS = 4,
	MAIN_MENU = 5,
	OPTIONS = 6,
	SAVE_SELECT = 7,
	NEW_RUN = 8,
	CAMPAIGN_MAP = 9,
	COMBAT_RESULTS = 10,
	NODE_PLACEHOLDER = 11,
	STARTING_HEIRLOOM = 12,
	EVENT = 13,
	TREASURE = 14,
	CAMP = 15,
	ARMORY = 16,
	GUILDHALL = 17,
}

## [enum Screen] -> scene path. Every [enum Screen] value needs an entry.
const SCREEN_PATHS: Dictionary[Screen, String] = {
	Screen.START: "res://ui/screens/main_menu.tscn",
	Screen.LOBBY: "res://ui/screens/lobby_screen.tscn",
	Screen.LOADING: "res://ui/screens/loading_gate.tscn",
	Screen.GAMEPLAY: "res://ui/battle/gameplay.tscn",
	Screen.RESULTS: "res://ui/screens/results_screen.tscn",
	Screen.MAIN_MENU: "res://ui/screens/main_menu.tscn",
	Screen.OPTIONS: "res://ui/screens/options_screen.tscn",
	Screen.SAVE_SELECT: "res://ui/screens/save_select_screen.tscn",
	Screen.NEW_RUN: "res://ui/screens/new_run_screen.tscn",
	Screen.CAMPAIGN_MAP: "res://ui/campaign/campaign_map_screen.tscn",
	Screen.COMBAT_RESULTS: "res://ui/campaign/combat_results_screen.tscn",
	Screen.NODE_PLACEHOLDER: "res://ui/campaign/node_placeholder_screen.tscn",
	Screen.STARTING_HEIRLOOM: "res://ui/campaign/starting_heirloom_screen.tscn",
	Screen.EVENT: "res://ui/campaign/events/event_screen.tscn",
	Screen.TREASURE: "res://ui/campaign/treasure_screen.tscn",
	Screen.CAMP: "res://ui/campaign/camp_screen.tscn",
	Screen.ARMORY: "res://ui/campaign/armory_screen.tscn",
	Screen.GUILDHALL: "res://ui/campaign/guildhall_screen.tscn",
}

## The [ScreenHost] scene every screen but [constant Screen.GAMEPLAY] is shown in.
const HOST_SCENE_PATH: String = "res://ui/host/screen_host.tscn"

## The environment variable that, set to [code]1[/code] in a debug build, turns
## [code]Motion.instant[/code] on as the first screen host is built, so a swap ends in one frame.
## [code]tools/run_tests.sh[/code] sets it for every suite and the peers a suite launches.
const INSTANT_MOTION_VARIABLE: String = "BANDIT_BASH_INSTANT_MOTION"

# The screens a run is played on, where an invite asks to Save & Quit first and a lost host sends
# a client back to the menu.
const _RUN_SCREENS: Array[Screen] = [
	Screen.GAMEPLAY,
	Screen.CAMPAIGN_MAP,
	Screen.COMBAT_RESULTS,
	Screen.NODE_PLACEHOLDER,
	Screen.STARTING_HEIRLOOM,
	Screen.EVENT,
	Screen.TREASURE,
	Screen.CAMP,
	Screen.ARMORY,
	Screen.GUILDHALL,
]

## How long a route's threaded load may report the same progress before this machine logs one
## warning naming the screen, its path, the loader's status and the progress. The load goes on:
## a plain load of the same path would only join it.[br]
## [b]Units:[/b] seconds. [b]0.0:[/b] never warns.
# 15 s: over twice the slowest whole route load measured with 40 instances loading at
# once (6.5 s); no basis in the vision or Godot_FE.
@export_range(0.0, 120.0, 0.5, "suffix:s") var stall_warning_seconds: float = 15.0

## Screen this machine is showing. [constant Screen.START] until the first [method goto_screen].
var current_screen: Screen = Screen.START
## Screen shown before [member current_screen], used by [method go_back].
var previous_screen: Screen = Screen.START

# Host: a move for everyone asked while the run was paused, sent once it isn't (_process()); the
# latest one asked wins. Dropped with the session or a screen change here.
var _has_held_route: bool = false
var _held_route: Screen = Screen.START

# Client: the screen showing is out of step with the run, which asked the host for state. It
# opens again once the run reaches it (_process()), or the host's route moves it on.
var _is_waiting_for_run: bool = false

# A route for everyone loading on a thread (_load_route()): its screen and path, empty while none
# loads; and the screen showing meanwhile, frozen, with the process mode it had.
var _loading_screen: Screen = Screen.START
var _loading_path: String = ""
var _frozen: Node = null
var _frozen_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

# Paths of route loads given up while they ran (a newer route won, or a local move), one entry per
# request: each load_threaded_request() holds its resource until its own load_threaded_get(), so
# each is collected once its load is done (_collect_abandoned()), never waited for.
var _abandoned_paths: PackedStringArray = []

# Whether the screen showing has entered since the last switch: the host's screen its slot
# (ScreenHost.screen_entered), the battle the tree (SceneTree.scene_changed).
var _is_scene_entered: bool = false

# The screen host built last: the current scene, or about to be once a scene change to it lands.
# Null in battle, and once anything else became the current scene.
var _host: ScreenHost = null
var _host_scene: PackedScene = null
# Whether INSTANT_MOTION_VARIABLE was read: once, as the first host is built.
var _has_read_instant_motion: bool = false

# The route load's progress as last read, since when it has stood at it, and whether the stall
# was logged (_watch_stall()); reset by each route load.
var _stall_progress: float = -1.0
var _stall_since_msec: int = 0
var _has_warned_stall: bool = false

# The loader's calls for route loads: a status read filling the progress array as
# ResourceLoader.load_threaded_get_status() does, the collection of a request, and the plain load
# a failed one falls back to. The cases swap in their own to stage a stall or a failure.
var _read_load_status: Callable = Callable(ResourceLoader, &"load_threaded_get_status")
var _collect_load: Callable = Callable(ResourceLoader, &"load_threaded_get")
var _load_now: Callable = Callable(ResourceLoader, &"load")


func _ready() -> void:
	set_process(false)
	SteamNetwork.invite_received.connect(_on_steam_network_invite_received)
	SteamNetwork.session_ended.connect(_on_steam_network_session_ended)
	get_tree().scene_changed.connect(_on_tree_scene_changed)


# Runs only while a route is held or loads, a client screen waits for its run, or an abandoned
# load is still to collect.
func _process(_delta: float) -> void:
	if is_route_loading():
		_poll_route()
	if _has_held_route:
		_send_held_route()
	if _is_waiting_for_run:
		_open_once_reached()
	_collect_abandoned()
	set_process(
			_has_held_route or _is_waiting_for_run or is_route_loading()
			or not _abandoned_paths.is_empty()
	)


## Switches to [param screen] on this machine only, loading it at once, the screen already showing
## included (it loads again: a rejoined client's rebuilt mirror needs that). A route for everyone
## still loading gives way to it. It shows at the frame's end, in the screen host, or by a scene
## change for the battle and for the first host screen after it.
##
## Entering [constant Screen.START], [constant Screen.SAVE_SELECT] or [constant Screen.MAIN_MENU]
## also leaves any lobby.
func goto_screen(screen: Screen) -> void:
	if not SCREEN_PATHS.has(screen):
		push_error(
				"SceneRouter: no scene registered for screen %s." % [Screen.find_key(screen)]
		)
		return
	_stop_route_load()
	var path: String = SCREEN_PATHS[screen]
	var scene: PackedScene = ResourceLoader.load(path) as PackedScene
	if scene == null:
		push_error("SceneRouter: %s failed to load." % [path])
		return
	var err: Error = _show(screen, scene)
	if err != OK:
		push_error("SceneRouter: showing %s failed - %s" % [path, error_string(err)])
		return
	_enter(screen)


## Switches every connected peer, this machine included, to [param screen]; a peer already on it
## stays as it is. Only the host's call moves anyone, and while the run is paused it waits for the
## run to resume. A client's moves nobody: its run says [param screen] while it shows another, so
## it asks the host for the run and waits (see the class doc). With no active session it is a
## plain local switch, so solo play uses the same call.
func goto_screen_for_everyone(screen: Screen) -> void:
	if not SteamNetwork.has_active_session():
		goto_screen(screen)
		return
	if not multiplayer.is_server():
		_wait_for_run(screen)
		return
	if NetRelay.is_paused():
		_hold_route(screen)
		return
	_route_everyone(screen)


## Returns to [member previous_screen]. Used by screens reachable from more than one place.
func go_back() -> void:
	goto_screen(previous_screen)


## Whether the screen showing takes input: its scene has entered the tree since the last switch,
## no route for everyone is loading over it, and, on a client, its run has reached it. NetRelay
## hears each change, and its Loaded for a ready gate waits for it.
func is_screen_ready() -> bool:
	return _is_scene_entered and not is_route_loading() and not _is_waiting_for_run


## Whether a route for everyone is loading on a thread here: this machine has been moved on,
## though [member current_screen] is still the screen it leaves until the swap.
func is_route_loading() -> bool:
	return not _loading_path.is_empty()


## The root node of the screen shown: the screen host's screen (the entering one during a swap,
## never the one leaving), else the tree's current scene (the battle). Null between a scene change
## and the frame's end it lands at. Read the shown screen here, not from
## [member SceneTree.current_scene], which is the host out of battle.
func get_screen_node() -> Node:
	var scene: Node = get_tree().current_scene
	if scene is ScreenHost:
		var host: ScreenHost = scene
		return host.get_screen()
	return scene


## The screen host while it is the current scene or is becoming it; null in battle.
func get_host() -> ScreenHost:
	return _host if _is_host_live() else null


## Acts on the pending invite: opens a save file if none is open (plan, row 27), then goes to the
## lobby, which joins the invited lobby. Does nothing without a pending invite.
##
## If no save file can be opened, the invite is dropped and logged.
func accept_pending_invite() -> void:
	if SteamNetwork.pending_invite_lobby_id == 0:
		return
	if not SaveService.has_open_save_file():
		var save_number: int = SaveService.get_invite_save_number()
		var err: Error = ERR_UNAVAILABLE
		if save_number != SaveService.NO_SAVE_FILE:
			err = SaveService.open_save_file(save_number)
		if err != OK:
			SteamNetwork.take_pending_invite()
			NetLog.error(
					NetLog.Category.SCENE,
					"Dropping the invite: no save file could be opened (%s)." % [error_string(err)]
			)
			return
	goto_screen(Screen.LOBBY)


func _on_steam_network_invite_received(_lobby_id: int) -> void:
	# ASSUMPTION: an invite arriving while already in a lobby is ignored rather than leaving the
	# current session; the player can leave and accept again.
	if SteamNetwork.has_active_session():
		SteamNetwork.take_pending_invite()
		NetLog.warn(NetLog.Category.SCENE, "Ignoring an invite while already in a lobby.")
		return
	if _RUN_SCREENS.has(current_screen) and SaveService.campaign != null:
		invite_confirmation_requested.emit()
		return
	accept_pending_invite()


# A client whose host left mid-match has nowhere to be but the menu. The lobby screen handles its
# own case, so LOBBY isn't listed.
func _on_steam_network_session_ended() -> void:
	if (
			current_screen == Screen.LOADING or current_screen == Screen.RESULTS
			or _RUN_SCREENS.has(current_screen)
	):
		goto_screen(Screen.MAIN_MENU)


# Host: every peer to screen, the host by the same RPC.
func _route_everyone(screen: Screen) -> void:
	NetLog.info(NetLog.Category.SCENE, "Routing everyone to %s." % [Screen.find_key(screen)])
	_networked_goto_screen.rpc(screen)


# Host: screen waits for the run to resume; a later ask replaces it.
func _hold_route(screen: Screen) -> void:
	NetLog.info(
			NetLog.Category.SCENE,
			"Holding the route to %s until the run resumes." % [Screen.find_key(screen)]
	)
	_has_held_route = true
	_held_route = screen
	set_process(true)


# Host: the held route goes once the run isn't paused; one outlived by its session is dropped.
func _send_held_route() -> void:
	if not SteamNetwork.has_active_session() or not multiplayer.is_server():
		_has_held_route = false
		return
	if NetRelay.is_paused():
		return
	_has_held_route = false
	_route_everyone(_held_route)


# Client: the run says screen, not the one showing. Routing from here would loop whenever this
# mirror and the host's run disagree, so it moves nobody: it asks for the run (CampaignService)
# and waits for the host's route, or for the run to reach the screen showing.
func _wait_for_run(screen: Screen) -> void:
	var asked: bool = CampaignService.request_sync()
	NetLog.info(NetLog.Category.SCENE, "Waiting for the host's route: the run says %s; %s." % [
		Screen.find_key(screen),
		"asked the host for the run" if asked else "no run to ask for yet",
	])
	_is_waiting_for_run = true
	_report_shown()
	set_process(true)


# Client: once the run reaches the screen showing, that screen opens again, built for the run;
# it bailed out when it opened out of step. Any other stage waits for the host's route.
func _open_once_reached() -> void:
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null or RunScreen.of(session) != current_screen:
		return
	NetLog.info(
			NetLog.Category.SCENE,
			"The run reached %s; opening it again." % [Screen.find_key(current_screen)]
	)
	goto_screen(current_screen)


# This machine is on screen now, its scene swapped in (it enters the tree at the frame's end).
func _enter(screen: Screen) -> void:
	previous_screen = current_screen
	current_screen = screen
	_has_held_route = false
	_is_waiting_for_run = false
	_is_scene_entered = false
	_report_shown()
	NetLog.info(NetLog.Category.SCENE, "Entered screen %s." % [Screen.find_key(screen)])

	# ASSUMPTION: START and MAIN_MENU are outside any match, so entering them ends the lobby.
	# SAVE_SELECT ending it is confirmed by the save system plan.
	if screen == Screen.START or screen == Screen.SAVE_SELECT or screen == Screen.MAIN_MENU:
		SteamNetwork.leave_lobby()

	screen_changed.emit(screen)


# NetRelay's shown screen: the one showing once it takes input (is_screen_ready()), else none.
func _report_shown() -> void:
	var shown: int = NetRelay.NO_SCREEN
	if is_screen_ready():
		shown = current_screen
	NetRelay.set_shown_screen(shown)


# Every peer's route for everyone: screen's scene loads on a thread, so this machine keeps talking
# and tells NetRelay its progress; the screen showing stays, frozen so the team's old screen takes
# no input, until the swap (_poll_route()). A request the loader refuses loads at once instead.
# project.godot lets the worker pool run one low-priority task at a time. With more, a second pool
# thread can take a scene preloaded by a script this load compiles, and 4.7.1 can deadlock the two
# (godotengine/godot#120827): the load stalls for good, GDScript's cache stays locked, and a plain
# load of the same path would freeze the main thread too. A stall is only logged (_watch_stall()).
func _load_route(screen: Screen) -> void:
	if not SCREEN_PATHS.has(screen):
		push_error(
				"SceneRouter: no scene registered for screen %s." % [Screen.find_key(screen)]
		)
		return
	_stop_route_load()
	var path: String = SCREEN_PATHS[screen]
	var err: Error = ResourceLoader.load_threaded_request(path)
	if err != OK:
		push_warning("SceneRouter: %s can't load on a thread - %s; loading it now." % [
			path, error_string(err),
		])
		goto_screen(screen)
		return
	_loading_screen = screen
	_loading_path = path
	_stall_progress = -1.0
	_stall_since_msec = Time.get_ticks_msec()
	_has_warned_stall = false
	# The host's route is the move a client out of step waited for.
	_is_waiting_for_run = false
	_freeze_shown()
	_report_shown()
	NetLog.info(NetLog.Category.SCENE, "Loading %s for the route." % [Screen.find_key(screen)])
	set_process(true)


# The route's load so far: its progress to NetRelay while it loads, watched for a stall, then the
# swap to its scene, the frozen screen going with the change. A failed load is collected first
# (_collect_failed()), so its plain load starts afresh instead of joining it; if that fails too,
# the error is logged and the screen showing thaws, NetRelay told nothing more, as when
# goto_screen() fails. A load the loader doesn't know loads at once (goto_screen()).
func _poll_route() -> void:
	var progress: Array = []
	var status: ResourceLoader.ThreadLoadStatus = _read_load_status.call(_loading_path, progress)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var fraction: float = _stall_progress
		if not progress.is_empty():
			fraction = progress[0]
			NetRelay.report_load(_loading_screen, fraction)
		_watch_stall(fraction, status)
		return
	var screen: Screen = _loading_screen
	var path: String = _loading_path
	var scene: PackedScene = null
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		scene = _collect_load.call(path) as PackedScene
		# Collected: nothing is left for _stop_route_load() to give up.
		_loading_path = ""
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		_collect_failed(path)
		_loading_path = ""
		push_warning("SceneRouter: %s failed to load on a thread; loading it now." % [path])
		scene = _load_now.call(path) as PackedScene
		if scene == null:
			push_error("SceneRouter: %s failed on a thread and at once; staying on %s." % [
				path, Screen.find_key(current_screen),
			])
			_stop_route_load()
			return
	if scene == null:
		push_warning("SceneRouter: %s didn't load on a thread (status %d); loading it now." % [
			path, status,
		])
		goto_screen(screen)
		return
	_loading_path = ""
	var err: Error = _show(screen, scene)
	if err != OK:
		push_error("SceneRouter: showing %s failed - %s" % [path, error_string(err)])
		_stop_route_load()
		_report_shown()
		return
	# The frozen screen leaves with the swap: the host retires it, a scene change frees it.
	_frozen = null
	_enter(screen)


# Once per route load: a warning when its progress has stood at fraction for stall_warning_seconds.
# It doesn't route again: a plain load of the path would join the same stalled load (_load_route()).
func _watch_stall(fraction: float, status: ResourceLoader.ThreadLoadStatus) -> void:
	var now: int = Time.get_ticks_msec()
	if fraction != _stall_progress:
		_stall_progress = fraction
		_stall_since_msec = now
		return
	var still: float = (now - _stall_since_msec) / 1000.0
	if _has_warned_stall or stall_warning_seconds <= 0.0 or still < stall_warning_seconds:
		return
	_has_warned_stall = true
	NetLog.warn(NetLog.Category.SCENE, (
			"The route's load of %s (%s) has made no progress for %.1f s: status %d, progress %s."
			+ " It goes on loading."
	) % [Screen.find_key(_loading_screen), _loading_path, still, status, fraction])


# Stops following a route's load, if one is under way, and thaws the screen it froze. A load still
# running or done but not collected is given up, to be collected by _collect_abandoned(); a failed
# one is collected now, as a plain load of its path may follow at once (goto_screen()).
func _stop_route_load() -> void:
	if not _loading_path.is_empty():
		var status: ResourceLoader.ThreadLoadStatus = _read_load_status.call(_loading_path, [])
		if status == ResourceLoader.THREAD_LOAD_FAILED:
			_collect_failed(_loading_path)
		elif (
				status == ResourceLoader.THREAD_LOAD_IN_PROGRESS
				or status == ResourceLoader.THREAD_LOAD_LOADED
		):
			_abandoned_paths.append(_loading_path)
			set_process(true)
	_loading_path = ""
	if is_instance_valid(_frozen):
		_frozen.process_mode = _frozen_mode
	_frozen = null


# Collects each abandoned load that is done, loaded or failed, dropping what it loaded; one still
# running waits for a later frame, so the main thread never blocks on it. One the loader no longer
# knows is dropped.
func _collect_abandoned() -> void:
	var waiting: PackedStringArray = []
	for path: String in _abandoned_paths:
		var status: ResourceLoader.ThreadLoadStatus = _read_load_status.call(path, [])
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			waiting.append(path)
		elif (
				status == ResourceLoader.THREAD_LOAD_LOADED
				or status == ResourceLoader.THREAD_LOAD_FAILED
		):
			_collect_load.call(path)
	_abandoned_paths = waiting


# Collects a failed load's request, then every abandoned one, which takes any other request of its
# path: requests of one path share one loader task, and Godot 4.7.1 keeps a failed task registered
# until all of them are collected, joining any plain load of the path to it meanwhile
# (resource_loader.cpp, load_threaded_get() and _load_start()).
func _collect_failed(path: String) -> void:
	_collect_load.call(path)
	_collect_abandoned()


# The screen shown, not the host around it: the host's chrome keeps running during the load.
func _freeze_shown() -> void:
	var shown: Node = get_screen_node()
	if shown == null:
		return
	_frozen = shown
	_frozen_mode = shown.process_mode
	shown.process_mode = Node.PROCESS_MODE_DISABLED


# Shows scene, screen's, at the frame's end: the battle by a scene change from the host; any other
# in the live screen host, or, with none (at boot, after a battle), in a new one that a scene
# change brings in. Returns the scene change's error; OK when the host takes it.
func _show(screen: Screen, scene: PackedScene) -> Error:
	if screen == Screen.GAMEPLAY:
		var battle_err: Error = get_tree().change_scene_to_packed(scene)
		if battle_err == OK:
			_host = null
		return battle_err
	if _is_host_live():
		_host.show_screen(scene)
		return OK
	var host: ScreenHost = _build_host()
	if host == null:
		return ERR_CANT_CREATE
	host.show_screen(scene)
	var err: Error = get_tree().change_scene_to_node(host)
	if err != OK:
		host.free()
		return err
	_host = host
	return OK


# The last host built is in use: the current scene, or out of the tree with the scene change to
# it still to land (the current scene is none until then).
func _is_host_live() -> bool:
	if not is_instance_valid(_host) or _host.is_queued_for_deletion():
		return false
	var scene: Node = get_tree().current_scene
	return scene == _host or (scene == null and not _host.is_inside_tree())


func _build_host() -> ScreenHost:
	_read_instant_motion()
	if _host_scene == null:
		_host_scene = ResourceLoader.load(HOST_SCENE_PATH) as PackedScene
	var host: ScreenHost = null
	if _host_scene != null:
		host = _host_scene.instantiate() as ScreenHost
	if host == null:
		push_error("SceneRouter: %s isn't a ScreenHost scene." % [HOST_SCENE_PATH])
		return null
	host.screen_entered.connect(_on_screen_host_screen_entered.bind(host))
	return host


# Debug builds only, so a player's environment can never turn the motion off.
func _read_instant_motion() -> void:
	if _has_read_instant_motion:
		return
	_has_read_instant_motion = true
	if OS.is_debug_build() and OS.get_environment(INSTANT_MOTION_VARIABLE) == "1":
		Motion.instant = true


# The scene goto_screen() or a route swapped in has entered the tree: it takes input from now,
# unless a client's screen found itself out of step with its run in its _ready(). A screen host
# entering the tree isn't its screen entering: the host says so itself.
func _on_tree_scene_changed() -> void:
	if get_tree().current_scene is ScreenHost:
		return
	_is_scene_entered = true
	_report_shown()


# The host's screen entered its slot, its enter starting: it takes input from now, as a scene
# entering the tree does. A host replaced since says nothing.
func _on_screen_host_screen_entered(_screen: Node, host: ScreenHost) -> void:
	if host != _host:
		return
	_is_scene_entered = true
	_report_shown()


# Every peer, the host by call_local, so it takes the same dispatch path as the clients instead of
# jumping a full round trip ahead of them. A route to the screen already showing, or already
# loading, changes nothing, so a choice under way there is never lost to a reload; one to the
# screen showing while another loads stops that load. Any other loads on a thread.
@rpc("authority", "reliable", "call_local")
func _networked_goto_screen(screen: Screen) -> void:
	if is_route_loading() and screen == _loading_screen:
		NetLog.info(NetLog.Category.SCENE, "Already loading %s; the route changes nothing." % [
			Screen.find_key(screen),
		])
		return
	if screen == current_screen:
		NetLog.info(
				NetLog.Category.SCENE,
				"Already on %s; the route changes nothing." % [Screen.find_key(screen)]
		)
		if is_route_loading():
			_stop_route_load()
			_report_shown()
		return
	_load_route(screen)
