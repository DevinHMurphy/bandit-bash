# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_hud_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The co-op battle HUD's follow-ups for the ui/input suite, on real 2- and 4-seat host battles
## on the gameplay screen: the event log per viewed map (a teammate's map shows its own history
## since Begin, never the seat's lines; switching back restores the seat's log as it was; a fact
## on a map not viewed reaches only that map's log; the filters carry across switches); and
## [FastForwardWait] (holding on a map a teammate has units on names that teammate until their
## hold there comes, again once it goes, and hides when this player lets go; a hold on a map with
## none of this player's units decides alone and shows nothing). Autoloads are reached as nodes.
## Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"

# Any Steam ids: the first is the host's, one per seat.
const STEAM_BASE: int = 76561198000000001

# A hold longer than any case, so the battle's end never routes inside one.
const LONG_HOLD: float = 600.0

const FAST_FORWARD: int = NetRelayScript.NoticeKind.FAST_FORWARD
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const WAIT: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _relay: Node = null
var _screen: BattleScreen = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")
	_relay = root.get_node(^"NetRelay")


## Runs every case, each on its own run. Call only with a test user folder.
func run() -> void:
	_test_log_per_map()
	_test_fast_forward_wait()


# Each map keeps its own log: the seat's wait shows on its map only, a teammate's map shows its
# own lines when viewed, and the seat's log comes back as it was, filters kept.
func _test_log_per_map() -> void:
	var tag: String = "coop event log"
	var run: CampaignSession = _start(2, false)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var own: CombatSession = battle.session_of_seat(0)
	var mate: CombatSession = battle.session_of_seat(1)
	var event_log: EventLog = _screen.get_hud().get_event_log()
	var own_waited: bool = _wait(own, 0)
	var own_texts: PackedStringArray = event_log.get_texts()
	# The maps are alike and both logs start with Begin's lines; the teammate's wait with another
	# unit tells the two apart.
	var mate_waited: bool = _wait(mate, 1, true)
	var own_after_mate: PackedStringArray = event_log.get_texts()
	_check.call("%s: a teammate's map's facts never reach the seat's log" % [tag], (
			own_waited
			and mate_waited
			and _waits_in(own_texts) == 1
			and own_after_mate == own_texts
			and event_log.is_tracking(own)
			and event_log.is_tracking(mate)
	), "own %s, after %s" % [own_texts, own_after_mate])
	var filters: EventLogFilterRow = event_log.get_filter_row()
	filters.set_group_shown(EventLogWriter.Group.COMBAT, false)
	var mask: int = filters.get_shown_mask()
	var moved: bool = _screen.view_map(mate.session_id)
	BattleViewCases.settle(_screen.get_view())
	var mate_texts: PackedStringArray = event_log.get_texts()
	_check.call("%s: a teammate's map shows its own history, filters kept" % [tag], (
			moved
			and _waits_in(mate_texts) == 1
			and mate_texts != own_texts
			and filters.get_shown_mask() == mask
			and event_log.is_following()
	), "moved %s, mate %s" % [moved, mate_texts])
	var back: bool = _screen.view_map(own.session_id)
	BattleViewCases.settle(_screen.get_view())
	var own_back: PackedStringArray = event_log.get_texts()
	_check.call("%s: switching back restores the seat's log as it was" % [tag], (
			back and own_back == own_texts and filters.get_shown_mask() == mask
	), "back %s, %s" % [back, own_back])
	var mate_again: bool = _wait(mate, 1)
	var own_still: PackedStringArray = event_log.get_texts()
	_screen.view_map(mate.session_id)
	BattleViewCases.settle(_screen.get_view())
	var mate_more: PackedStringArray = event_log.get_texts()
	_check.call("%s: a fact on a map not viewed reaches that map's log only" % [tag], (
			mate_again
			and own_still == own_texts
			and _waits_in(mate_more) == 2
			and mate_more.slice(0, mate_texts.size()) == mate_texts
	), "own %s, mate %s" % [own_still, mate_more])
	filters.set_group_shown(EventLogWriter.Group.COMBAT, true)
	_finish()


# Seat 0 holds on its map, where seat 1's swapped unit stands: the line names Player 2 until
# seat 1 holds there too, again when it lets go, and hides when seat 0 lets go. On seat 2's map,
# with none of seat 0's units, a hold decides alone and shows nothing.
func _test_fast_forward_wait() -> void:
	var tag: String = "coop fast-forward wait"
	var run: CampaignSession = _start(4, true)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var own: CombatSession = battle.session_of_seat(0)
	var hud: BattleHud = _screen.get_hud()
	var wait: FastForwardWait = hud.get_fast_forward_wait()
	var view: BattleView = _screen.get_view()
	var shared: bool = PhaseRunner.seats_with_units(own) == PackedInt32Array([0, 1])
	var idle: String = _read_wait(hud)
	# Fast forward is read only while playback runs.
	_play_on(own)
	_hold(true)
	var held: String = _read_wait(hud)
	var held_slow: bool = not view.is_fast_forward()
	_check.call("%s: a hold the teammate doesn't share names them" % [tag], (
			shared
			and idle.is_empty()
			and held == "Fast-forward: waiting for Player 2"
			and wait.get_seats() == PackedInt32Array([1])
			and held_slow
	), "shared %s, idle '%s', held '%s'" % [shared, idle, held])
	_teammate(1, own.session_id, true)
	var both: String = _read_wait(hud)
	var both_fast: bool = view.is_fast_forward()
	_teammate(1, own.session_id, false)
	var dropped: String = _read_wait(hud)
	_hold(false)
	var released: String = _read_wait(hud)
	_check.call("%s: clears with the teammate's hold, returns when it goes, hides on release" % [
		tag,
	], (
			both.is_empty() and both_fast and not wait.visible
			and dropped == held
			and released.is_empty() and not wait.visible
	), "both '%s', dropped '%s', released '%s'" % [both, dropped, released])
	var alone: CombatSession = battle.session_of_seat(2)
	BattleViewCases.settle(view)
	var moved: bool = _screen.view_map(alone.session_id)
	_play_on(alone)
	_hold(true)
	var alone_text: String = _read_wait(hud)
	_check.call("%s: a hold where this player has no units shows nothing" % [tag], (
			moved and alone_text.is_empty() and view.is_fast_forward()
	), "moved %s, '%s'" % [moved, alone_text])
	_hold(false)
	BattleViewCases.settle(view)
	_finish()


# A multiplayer run of seat_count seats past its starting offers, inside its first floor-1
# Standard combat, its battle begun and the gameplay screen open on it; with a swap, seat 0's
# first unit trades places with seat 1's. Null when any step failed.
func _start(seat_count: int, with_swap: bool) -> CampaignSession:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", 1)
	var steam_ids: PackedInt64Array = []
	for seat: int in seat_count:
		steam_ids.append(STEAM_BASE + seat)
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
	var request: CampaignSession.BattleRequest = run.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		return null
	for seat: int in run.seats:
		request.opening_swap[seat] = false
	if _service.call(&"begin_battle", request) != OK:
		return null
	_screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_screen.end_banner_time = LONG_HOLD
	_root.add_child(_screen)
	_screen.get_coop().send_offer_delay = 0.0
	BattleViewCases.settle(_screen.get_view())
	return run


# Closes the screen and the save file and deletes the test saves; a run still on is abandoned.
func _finish() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	_screen = null
	if _saves.call(&"has_multiplayer_campaign"):
		_saves.call(&"abandon_run", CampaignData.Mode.MULTIPLAYER)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# Sends a wait for seat's first unit on map that can still act (its last, is_last), through the
# service as the screen would, and settles the board. Returns whether a batch came back.
func _wait(map: CombatSession, seat: int, is_last: bool = false) -> bool:
	var units: PackedStringArray = map.state.units_of(PLAYER)
	if is_last:
		units.reverse()
	for unit_id: String in units:
		if map.state.seat_of(unit_id) != seat or not TurnInputModel.can_act(map, unit_id):
			continue
		var batches: Array = _service.call(
				&"submit_combat", UnitTurnCommand.new(seat, unit_id, WAIT), map.session_id
		)
		BattleViewCases.settle(_screen.get_view())
		return not batches.is_empty()
	return false


# How many of texts are a unit's wait ("<name> waits", EventLogWriter's line).
func _waits_in(texts: PackedStringArray) -> int:
	var count: int = 0
	for text: String in texts:
		if text.ends_with(" waits"):
			count += 1
	return count


# The wait line after a HUD frame; empty while hidden.
func _read_wait(hud: BattleHud) -> String:
	hud.notification(Node.NOTIFICATION_PROCESS)
	return hud.get_fast_forward_wait().get_text()


# Queues an attack between session's first enemy and first player unit, so its board plays.
func _play_on(session: CombatSession) -> void:
	var facts: Array[CombatFact] = [CombatFact.new(
			CombatFact.Kind.ATTACK_MADE,
			session.state.units_of(CombatFact.CombatSide.ENEMY)[0],
			session.state.units_of(CombatFact.CombatSide.PLAYER)[0],
	)]
	session.playback.enqueue(facts)


# Presses or lets go of fast_forward through the viewport, as the key does.
func _hold(is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"fast_forward"
	event.pressed = is_down
	_root.push_input(event)


# seat's hold notice for the map session_id, as the relay hands it on.
func _teammate(seat: int, session_id: int, is_held: bool) -> void:
	_relay.emit_signal(&"notice_received", seat, FAST_FORWARD, [session_id, is_held])


# The first unit of seat's army that isn't its commander; empty when there is none.
func _army_unit(run: CampaignRunState, seat: int) -> String:
	var seat_run: SeatRun = run.seat_run(seat)
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			return unit.instance_id
	return ""
