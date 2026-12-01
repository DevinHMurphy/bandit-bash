# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_log_frame_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The event log's frame in a co-op map owner's seat colour, for the ui/input suite, on real host
## battles and a solo one: a teammate's map gives the frame its owner's EventLogPanelSeatN, seats
## 0 to 3 (seat 0's map viewed as seat 1); a switch between two teammates' maps changes it; the
## player's own map, an unbind and solo give EventLogPanel back, and a rebind the seat again; the
## seat changes nothing inside the frame (header, filters, lines), open or collapsed. Autoloads
## are reached as nodes. Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"

# Any Steam ids: the first is the host's, one per seat.
const STEAM_BASE: int = 76561198000000001

# Any seed; the solo run's.
const SOLO_SEED: int = 0x51A7E

# A hold longer than any case, so the battle's end never routes inside one.
const LONG_HOLD: float = 600.0

# The frame's own type, and its seat types' prefix (then the seat).
const OWN_TYPE: StringName = &"EventLogPanel"
const SEAT_TYPE: String = "EventLogPanelSeat"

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
	_test_teammates()
	_test_seat_zero()
	_test_collapsed_and_rebind()
	_test_solo()


# Four seats, viewed as the host: seats 1, 2 and 3's maps in turn give the frame each owner's type
# and change nothing inside it; the own map gives EventLogPanel back.
func _test_teammates() -> void:
	var tag: String = "log frame: teammates"
	var run: CampaignSession = _start(4, 0)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var event_log: EventLog = _screen.get_hud().get_event_log()
	var own_type: StringName = event_log.get_frame().theme_type_variation
	var types: PackedStringArray = []
	var changed_inside: PackedStringArray = []
	for seat: int in [1, 2, 3]:
		_view(battle.session_of_seat(seat))
		types.append(event_log.get_frame().theme_type_variation)
		var inside: String = _inside_change(event_log, seat)
		if not inside.is_empty():
			changed_inside.append("seat %d: %s" % [seat, inside])
	_check.call("%s: seats 1 to 3's maps each take their owner's EventLogPanelSeatN" % [tag], (
			own_type == OWN_TYPE
			and types == PackedStringArray([
				SEAT_TYPE + "1", SEAT_TYPE + "2", SEAT_TYPE + "3",
			])
	), "own %s, %s" % [own_type, types])
	_check.call("%s: a switch between two teammates' maps changes it" % [tag], (
			types.size() == 3 and types[0] == SEAT_TYPE + "1" and types[1] == SEAT_TYPE + "2"
	), "%s" % [types])
	_check.call("%s: the header, filters and lines keep their looks" % [tag], (
			changed_inside.is_empty()
	), "; ".join(changed_inside))
	_view(battle.session_of_seat(0))
	_check.call("%s: the player's own map takes EventLogPanel back" % [tag], (
			event_log.get_frame().theme_type_variation == OWN_TYPE
	), event_log.get_frame().theme_type_variation)
	_finish()


# Two seats, viewed as seat 1: its own map keeps EventLogPanel, the host's map takes seat 0's.
func _test_seat_zero() -> void:
	var tag: String = "log frame: seat 0"
	var run: CampaignSession = _start(2, 1)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var event_log: EventLog = _screen.get_hud().get_event_log()
	var own_map: bool = _screen.get_view().get_session() == battle.session_of_seat(1)
	var own_type: StringName = event_log.get_frame().theme_type_variation
	_view(battle.session_of_seat(0))
	var host_type: StringName = event_log.get_frame().theme_type_variation
	_check.call("%s: seat 1's own map keeps EventLogPanel, the host's takes seat 0's" % [tag], (
			own_map and own_type == OWN_TYPE and host_type == StringName(SEAT_TYPE + "0")
	), "own map shown %s, own %s, host's %s" % [own_map, own_type, host_type])
	_finish()


# Collapsed on a teammate's map the frame keeps the seat and the header its look, and on the own
# map its own type; an unbind gives the own type back, and a rebind on the teammate's map (as a
# client's resync binds again) the seat.
func _test_collapsed_and_rebind() -> void:
	var tag: String = "log frame: collapsed and rebound"
	var run: CampaignSession = _start(3, 0)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var hud: BattleHud = _screen.get_hud()
	var event_log: EventLog = hud.get_event_log()
	var mate: CombatSession = battle.session_of_seat(2)
	_view(mate)
	event_log.set_open(false)
	var collapsed_type: StringName = event_log.get_frame().theme_type_variation
	var collapsed_inside: String = _inside_change(event_log, 2)
	var toggle_type: StringName = event_log.get_toggle().theme_type_variation
	var frame_shown: bool = event_log.get_frame().is_visible_in_tree()
	_view(battle.session_of_seat(0))
	var own_collapsed: StringName = event_log.get_frame().theme_type_variation
	var stayed_collapsed: bool = not event_log.is_open()
	event_log.set_open(true)
	_check.call("%s: collapsed, the seat's frame around the header, the own map's own" % [tag], (
			frame_shown
			and stayed_collapsed
			and collapsed_type == StringName(SEAT_TYPE + "2")
			and collapsed_inside.is_empty()
			and toggle_type == &"EventLogToggle"
			and own_collapsed == OWN_TYPE
	), "shown %s, %s, %s, toggle %s, own %s (collapsed %s)" % [
		frame_shown, collapsed_type, collapsed_inside, toggle_type, own_collapsed,
		stayed_collapsed,
	])
	_view(mate)
	hud.unbind()
	var unbound: StringName = event_log.get_frame().theme_type_variation
	hud.bind(mate, _screen.get_controller(), _screen.get_view())
	var rebound: StringName = event_log.get_frame().theme_type_variation
	_check.call("%s: an unbind gives EventLogPanel back, a rebind the seat again" % [tag], (
			unbound == OWN_TYPE and rebound == StringName(SEAT_TYPE + "2")
	), "unbound %s, rebound %s" % [unbound, rebound])
	_finish()


# A solo battle: the frame keeps EventLogPanel.
func _test_solo() -> void:
	var tag: String = "log frame: solo"
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", 1)
	var err: Error = _saves.call(&"start_new_solo_run", SOLO_SEED)
	var run: CampaignSession = _service.get(&"session")
	if err != OK or run == null or run.run == null:
		_check.call("%s: a solo run starts" % [tag], false)
		_finish()
		return
	run.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	_service.call(&"submit_command", ChooseNodeCommand.new(0, run.run.graph.nodes_on_floor(1)[0]))
	_open_screen()
	var hud: BattleHud = _screen.get_hud()
	var event_log: EventLog = hud.get_event_log()
	_check.call("%s: the frame keeps EventLogPanel" % [tag], (
			event_log.visible
			and hud.get_owner_seat() == -1
			and event_log.get_frame().theme_type_variation == OWN_TYPE
	), "shown %s, seat %d, %s" % [
		event_log.visible, hud.get_owner_seat(), event_log.get_frame().theme_type_variation,
	])
	_finish()


# What the frame's seat changes inside it, on the map shown: each control under the frame drawn
# with no seat and then with seat, by its theme type and its text colour. Empty: nothing.
func _inside_change(event_log: EventLog, seat: int) -> String:
	event_log.show_seat(-1)
	var plain: PackedStringArray = _inside_look(event_log)
	event_log.show_seat(seat)
	var seated: PackedStringArray = _inside_look(event_log)
	if plain == seated and not plain.is_empty():
		return ""
	return "%d controls, then %d; %s" % [plain.size(), seated.size(), "; ".join(seated)]


# Each control under the frame (the frame itself aside): its path, theme type and, for text,
# its drawn text colour.
func _inside_look(event_log: EventLog) -> PackedStringArray:
	var looks: PackedStringArray = []
	var frame: PanelContainer = event_log.get_frame()
	for found: Node in frame.find_children("*", "Control", true, false):
		var control: Control = found as Control
		if control == null:
			continue
		var colour: Color = Color.TRANSPARENT
		if control is Button or control is Label:
			colour = control.get_theme_color(&"font_color")
		elif control is RichTextLabel:
			colour = control.get_theme_color(&"default_color")
		looks.append("%s %s %s" % [
			frame.get_path_to(control), control.theme_type_variation, colour.to_html(),
		])
	return looks


func _view(map: CombatSession) -> void:
	_screen.view_map(map.session_id)
	BattleViewCases.settle(_screen.get_view())


# A multiplayer run of seat_count seats past its starting offers, inside its first floor-1
# Standard combat, its battle begun and the gameplay screen open on it for viewer's seat (this
# machine's, set_local_seat). Null when any step failed.
func _start(seat_count: int, viewer: int) -> CampaignSession:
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
	if not _service.call(&"set_local_seat", viewer):
		return null
	_open_screen()
	return run


func _open_screen() -> void:
	_screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_screen.end_banner_time = LONG_HOLD
	_root.add_child(_screen)
	_screen.get_coop().send_offer_delay = 0.0
	BattleViewCases.settle(_screen.get_view())


# Closes the screen and the save file and deletes the test saves; a run still on is abandoned.
func _finish() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	_screen = null
	if _service.get(&"session") != null:
		_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	if _saves.call(&"has_multiplayer_campaign"):
		_saves.call(&"abandon_run", CampaignData.Mode.MULTIPLAYER)
	if _saves.call(&"has_solo_campaign"):
		_saves.call(&"abandon_run", CampaignData.Mode.SOLO)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
