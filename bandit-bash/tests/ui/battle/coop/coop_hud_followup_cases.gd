# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_hud_followup_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The co-op battle HUD's second follow-ups for the ui/input suite, on real 2-seat host battles on
## the gameplay screen: the seat's own map's event log starts as a teammate's map's does on its
## first view, with Begin's spawns and then the Turn 1 header; and during the opening swap, with
## nothing playing, a held fast-forward is not read, so no [FastForwardWait] line shows over the
## [SwapWindow], and the line keeps its own place once the window closes. Autoloads are reached
## as nodes. Runs only with a test user folder, as it writes saves.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"
const HUD_SCENE: String = "res://ui/battle/hud/battle_hud.tscn"

# Any Steam ids: the first is the host's, one per seat.
const STEAM_BASE: int = 76561198000000001

# A hold longer than any case, so the battle's end never routes inside one.
const LONG_HOLD: float = 600.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER

# EventLogWriter's spawn line: "<name> appears at (x, y)".
const SPAWN_MARK: String = " appears at ("

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _screen: BattleScreen = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case, each on its own run. Call only with a test user folder.
func run() -> void:
	_test_own_log_start()
	_test_wait_clear_of_swap()


# The screen begins the battle itself, as the host's does, this seat's opening swap off: its own
# log starts with Begin's spawns, then the Turn 1 header, as a teammate's map's does when first
# viewed (coop_hud_cases.gd), with no resumed note.
func _test_own_log_start() -> void:
	var tag: String = "coop own log start"
	var run: CampaignSession = _start(false, false, false)
	if run == null:
		_check.call("%s: the run reaches its battle" % [tag], false)
		_finish()
		return
	var texts: PackedStringArray = _screen.get_hud().get_event_log().get_texts()
	_check.call("%s: the screen began the battle" % [tag], run.encounter != null)
	_check.call("%s: Begin's spawns, then the Turn 1 header" % [tag], (
			_spawns_then_turn_one(texts)
			and not texts.has(EventLogWriter.RESUMED_TEXT)
	), str(texts))
	_finish()


# Seat 0 in its opening swap on its map, which seat 1's swapped unit shares, holds fast-forward
# with nothing playing: the press isn't read (fast-forward is read only during playback and a
# walk), so no wait line shows; once seat 0 presses Start and the window closes, the line is at the
# scene's place.
func _test_wait_clear_of_swap() -> void:
	var tag: String = "coop wait and swap window"
	var run: CampaignSession = _start(true, true, true)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var own: CombatSession = run.encounter.session_of_seat(0)
	var hud: BattleHud = _screen.get_hud()
	var wait: FastForwardWait = hud.get_fast_forward_wait()
	var swap: SwapWindow = _screen.get_controller().swap_window
	var screen_rect: Rect2 = Rect2(Vector2.ZERO, _root.get_visible_rect().size)
	_hold(true)
	var held: String = _read_wait(hud)
	var wait_rect: Rect2 = wait.get_global_rect()
	var swap_rect: Rect2 = swap.get_global_rect()
	_check.call("%s: a hold with nothing playing isn't read, so no wait line shows" % [tag], (
			swap.is_visible_in_tree()
			and held.is_empty()
			and (not wait.is_visible_in_tree() or not wait_rect.intersects(swap_rect))
			and screen_rect.encloses(wait_rect)
	), "swap %s at %s, wait '%s' at %s" % [swap.visible, swap_rect, held, wait_rect])
	var start: StartCommand = TurnInputModel.start_command(own, 0)
	if start != null:
		_service.call(&"submit_combat", start, own.session_id)
	BattleViewCases.settle(_screen.get_view())
	var after: String = _read_wait(hud)
	var home: float = _scene_wait_top()
	_check.call("%s: with the window closed the line is back at its place" % [tag], (
			start != null
			and not swap.is_visible_in_tree()
			and after == held
			and is_equal_approx(wait.position.y, home)
	), "start %s, swap %s, wait '%s' at %s (scene %s)" % [
		start != null, swap.visible, after, wait.position.y, home,
	])
	_hold(false)
	_finish()


# Whether texts open with one spawn line or more, every line before the first header a spawn,
# and that header is the Turn 1 player phase's.
func _spawns_then_turn_one(texts: PackedStringArray) -> bool:
	var header: String = EventLogWriter.PHASE_HEADER_FORMAT % [
		1, EventLogWriter.PHASE_NAMES[PLAYER],
	]
	var at: int = texts.find(header)
	if at < 1:
		return false
	for i: int in at:
		if not texts[i].contains(SPAWN_MARK):
			return false
	return true


# The wait line's top as the HUD scene places it, read from a copy outside the tree.
func _scene_wait_top() -> float:
	var copy: Control = (load(HUD_SCENE) as PackedScene).instantiate() as Control
	var placed: Control = copy.get_node(^"FastForwardWait") as Control
	var top: float = placed.offset_top if placed != null else NAN
	copy.free()
	return top


# A multiplayer run of 2 seats past its starting offers, inside its first floor-1 Standard combat,
# and the gameplay screen open on it; with_swap, seat 0's first unit trades places with seat 1's.
# is_begun: the battle is begun first, every seat's opening swap as with_window says, so the screen
# shows a battle already on; else the screen begins it, this seat's swap setting with_window (the
# test save file's, deleted after). Null when a step failed.
func _start(with_swap: bool, with_window: bool, is_begun: bool) -> CampaignSession:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", 1)
	(_saves.get(&"settings") as SettingsData).is_opening_swap_on = with_window
	var steam_ids: PackedInt64Array = [STEAM_BASE, STEAM_BASE + 1]
	_saves.call(&"start_new_multiplayer_run", steam_ids)
	var run: CampaignSession = _service.get(&"session")
	if run == null or run.run == null:
		return null
	for seat: int in run.seats:
		run.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	if with_swap:
		var mine: String = _army_unit(run.run, 0)
		var theirs: String = _army_unit(run.run, 1)
		_service.call(&"submit_command", ProposeSwapCommand.new(0, mine, 1, theirs))
		_service.call(&"submit_command", AnswerSwapCommand.new(1, 0, true, mine, theirs))
	for node: int in run.run.next_nodes():
		if run.run.graph.type_of(node) != CampaignGraph.NodeType.STANDARD:
			continue
		for seat: int in run.seats:
			_service.call(&"submit_command", RouteVoteCommand.for_session(run, seat, node))
		_service.call(&"submit_command", RouteDrawCommand.for_session(run))
		break
	if run.run.flow.stage != RunFlow.Stage.NODE:
		return null
	if is_begun and not _begin(run, with_window):
		return null
	_screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_screen.end_banner_time = LONG_HOLD
	_root.add_child(_screen)
	_screen.get_coop().send_offer_delay = 0.0
	BattleViewCases.settle(_screen.get_view())
	return run


# Begins run's battle through the service, every seat's opening swap as with_window says. False
# when it couldn't.
func _begin(run: CampaignSession, with_window: bool) -> bool:
	var request: CampaignSession.BattleRequest = run.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		return false
	for seat: int in run.seats:
		request.opening_swap[seat] = with_window
	return _service.call(&"begin_battle", request) == OK


# Closes the screen and the save file and deletes the test saves; a run still on is abandoned.
func _finish() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	_screen = null
	if _saves.call(&"has_multiplayer_campaign"):
		_saves.call(&"abandon_run", CampaignData.Mode.MULTIPLAYER)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The wait line after a HUD frame; empty while hidden.
func _read_wait(hud: BattleHud) -> String:
	hud.notification(Node.NOTIFICATION_PROCESS)
	return hud.get_fast_forward_wait().get_text()


# Presses or lets go of fast_forward through the viewport, as the key does.
func _hold(is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"fast_forward"
	event.pressed = is_down
	_root.push_input(event)


# The first unit of seat's army that isn't its commander; empty when there is none.
func _army_unit(run: CampaignRunState, seat: int) -> String:
	var seat_run: SeatRun = run.seat_run(seat)
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			return unit.instance_id
	return ""
