# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_all.gd
# Author:
# Created:  November 15, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tests/ui/ui_suite.gd"
## Campaign screens suite: a solo run played through the real screens and the real router, from
## Loading through the starting heirloom offer (by keyboard) to the map, into four nodes and back,
## by keyboard, mouse and pad in turn. The map
## (only the reachable nodes enabled and focusable, the route marked, left and right between the
## choices, the run bar, legend and hints; the run bar's heirlooms on every visit, a staged War
## Ledger's saved count included, reached by H and by R3 and left by Esc and B), the battle
## won and its victory sequence over the board
## (one screen: the play from Grade ended by one press of each device, level-up chips, Rewards,
## the item picker and placement: to the convoy, scrapped, equipped, Back by pad without the pause
## menu; Leave), a quit and Continue before the take replaying it from Grade with the same report
## and, once taken, opening on Rewards with the row gone, an Unknown node that became an event
## (rolled and drawn before it shows, an option taken, Leave; the placeholder if no event can be
## drawn), a Treasure (its chest rolled before it shows, shut, a quit and Continue showing the
## same chest, opened then taken by the device of its turn, its gains sounding once), and the
## Boss's End run reaching the run's end. Pad glyphs show. No control asks for focus outside the
## tree (BUG-017).
## Campaign facts play ([CampaignPlayback]; its cases, playback_cases.gd, run first): the run's
## start once on the first map, each chosen node once with its sound, each level-up chip's own
## fact, sounding level_up. Every map node is 32 units or more, the choice scrolled in view.
##
## Run from the repo root:
## [code]godot --headless --path bandit-bash --script res://tests/ui/campaign/run_all.gd[/code].
## Prints one PASS, FAIL or SKIP line per check and
## [code]--- N passed, M failed, K skipped ---[/code]; exits with code 1 on any failure. It needs
## a test user folder (see the base). Battles are won by recording their end, not played.

# The test report's line on this suite; tools/run_tests.sh reads it from this one line.
const SUITE_DESCRIPTION: String = "Screens by key, mouse, pad; a full run resumed at each stop"


# SceneRouter.Screen values: a suite can't name the autoload (see the base).
const SCREEN_LOADING: int = 2
const SCREEN_GAMEPLAY: int = 3
const SCREEN_RESULTS: int = 4
const SCREEN_MAP: int = 9
const SCREEN_COMBAT_RESULTS: int = 10
const SCREEN_PLACEHOLDER: int = 11
const SCREEN_STARTING: int = 12
const SCREEN_EVENT: int = 13
const SCREEN_TREASURE: int = 14

# The map's scripts, read when the suite runs: they name the Motion autoload, so the suite names
# none of their classes (see the base) and reads their constants through _map_constant().
const VIEW_SCRIPT: String = "res://ui/campaign/campaign_map_view.gd"
const NODE_SCRIPT: String = "res://ui/campaign/map_node_button.gd"

# Key presses the starting heirloom offer may take, sub-choices included, before it counts as stuck.
const STARTING_PRESSES: int = 8

# VictoryOverlay.Stage values and its backdrop's opacity: a suite can't name the overlay, whose
# script names autoloads (see the base).
const STAGE_GRADE: int = 0
const STAGE_RECAP_FILLING: int = 1
const STAGE_REWARDS: int = 4
const STAGE_PICKING: int = 5
const STAGE_CONFIRM_LEAVE: int = 6
const BACKDROP_ALPHA: float = 0.85

# The devices in turn: each node is chosen with the next, each Results, event and placeholder
# answered with the next of its own turn.
const DEVICES: PackedStringArray = ["keyboard", "mouse", "pad"]

# Nodes the walk enters, and how many of them must be combats; at least one other is wanted too.
const NODES_TO_PLAY: int = 5
const COMBATS_WANTED: int = 3

# Frames left after an action for the router's scene change and the screen's deferred focus.
const SETTLE_FRAMES: int = 3

# Frames the whole walk may take before it counts as stuck.
const FRAME_LIMIT: int = 4000

# Frames to wait for a new scene after an action before it counts as not routed.
const ROUTE_LIMIT: int = 60

const CAMPAIGN_CUES_PATH: String = "res://data/audio/maps/campaign_facts.tres"
const LEVEL_UP_CUE: StringName = &"level_up"

# The Input Helper autoload, which tells the device adapters the pad family in use.
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The style guide's floor for anything clickable (ui-style.md). Units: base units.
const MIN_TARGET: float = 32.0

const JOY_A: JoyButton = JOY_BUTTON_A
const JOY_B: JoyButton = JOY_BUTTON_B

# The heirloom staged at the run's start, beside the offer's: War Ledger, its effect and its
# saved campaign count, which every map visit's bar must show.
const STAGED_HEIRLOOM: String = "war_ledger"
const LEDGER_EFFECT: String = "double_damage"
const LEDGER_COUNT: int = 7

var _frame: int = 0
var _wait: int = 0
var _waited_for_route: int = 0
var _is_done: bool = false
var _old_root_size: Vector2i = Vector2i.ZERO

# The scene last acted on: the walk acts once per scene, on the next one the router shows.
var _acted_scene: Node = null

# The map node the mouse clicks once the map has settled; -1 for none.
var _pending_map_click: int = -1

# Every campaign fact played on a run's bus, across quits (each session's bus is watched), and a
# listener on the real campaign map to read which cue each would sound.
var _bus_facts: Array[CampaignFact] = []
var _watched_buses: Array[CampaignBus] = []
var _cue_reader: FactCueListener = null
var _cue_bus: CampaignBus = CampaignBus.new()

# How many victories have checked their level-ups' chips and sound.
var _level_ups_checked: int = 0

# Nodes entered so far, the node the last choice should have entered, and the route planned on
# the first map (_plan_route).
var _entered: int = 0
var _expected_node: int = -1
var _route: PackedInt32Array = []

# Results left so far, whose count picks the next Results' device.
var _results_done: int = 0

# Results' quit and Continue: 0 not yet, 1 quit before the take, 2 taken, 3 quit after it, 4 done.
var _resume_step: int = 0
var _snapshot: PackedStringArray = []

# The victory sequence being played, one step per settle, its device and the stages checked.
var _overlay: Node = null
var _victory_device: String = ""
var _checked_stages: Dictionary[int, bool] = {}
var _is_on_board: bool = false

# The devices that chose a node, answered Results, answered a placeholder and left an event.
var _chose_with: Dictionary[String, bool] = {}
var _results_with: Dictionary[String, bool] = {}
var _placeholder_with: Dictionary[String, bool] = {}
var _event_with: Dictionary[String, bool] = {}

# The Boss case: 0 not begun, 1 its Results shown, 2 the run's end reached.
var _boss_step: int = 0

# The first Treasure's quit and Continue: 0 not yet, 1 quit with the chest open, 2 done; the
# chest as first shown; the devices that answered a Treasure.
var _treasure_step: int = 0
var _treasure_snapshot: String = ""
var _treasure_with: Dictionary[String, bool] = {}

# Every screen the router entered since the walk began, in order.
var _screens_entered: Array[int] = []

# Every grab_focus error the engine logs during the walk (BUG-017).
var _focus_errors: FocusErrorCatcher = FocusErrorCatcher.new()


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_start("Campaign screens tests")
		# Any case files declaring this suite, before the screens.
		_run_case_files()
		if not _has_test_user_dir():
			_skip("campaign screens", "the screens need a test user folder (see the class doc)")
			_finish()
			return false
		_begin_run()
		return false
	if _is_done:
		return false
	if _frame > FRAME_LIMIT:
		_check("walk: the run finished within %d frames" % [FRAME_LIMIT], false, (
				"stuck on screen %d" % [_router().get(&"current_screen")]
		))
		_end()
		return false
	if _wait > 0:
		_wait -= 1
		return false
	var scene: Node = _screen_node()
	if _pending_map_click >= 0 and scene == _acted_scene:
		_click_map_node(scene, _pending_map_click)
		_pending_map_click = -1
		return false
	if is_instance_valid(_overlay) and scene == _acted_scene:
		_wait = SETTLE_FRAMES
		_step_victory()
		return false
	if scene == null or scene == _acted_scene:
		_waited_for_route += 1
		if _waited_for_route > ROUTE_LIMIT:
			_check("walk: every action routed on to a new screen", false, (
					"screen %d after %d frames" % [
						_router().get(&"current_screen"), _waited_for_route,
					]
			))
			_end()
		return false
	_waited_for_route = 0
	_acted_scene = scene
	_wait = SETTLE_FRAMES
	var screen: int = _router().get(&"current_screen")
	match screen:
		SCREEN_LOADING:
			_on_loading(scene)
		SCREEN_STARTING:
			_on_starting(scene)
		SCREEN_MAP:
			_on_map(scene)
		SCREEN_GAMEPLAY:
			_on_battle(scene)
		SCREEN_COMBAT_RESULTS:
			_on_results(scene)
		SCREEN_PLACEHOLDER:
			_on_placeholder(scene)
		SCREEN_EVENT:
			_on_event(scene)
		SCREEN_TREASURE:
			_on_treasure(scene)
		SCREEN_RESULTS:
			_on_run_end(scene)
		_:
			_check("walk: only run screens show", false, "screen %d" % [screen])
			_end()
	return false


# A new solo run, opened through Loading as the New Run screen does.
func _begin_run() -> void:
	GroupClock.lap("new run")
	OS.add_logger(_focus_errors)
	_old_root_size = root.size
	root.size = BASE_SCREEN_SIZE
	var saves: Node = root.get_node(^"SaveService")
	SaveFile.delete_folder("user://saves/")
	saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = saves.call(&"start_new_solo_run", RUN_SEED)
	_check("walk: a new solo run starts", err == OK, error_string(err))
	if err != OK:
		_end()
		return
	var ledger: SeatRun.OwnedHeirloom = _run().seat_run(0).add_heirloom(STAGED_HEIRLOOM)
	ledger.counters[LEDGER_EFFECT] = LEDGER_COUNT
	var service: Node = root.get_node(^"CampaignService")
	_watch_session(service.get(&"session") as CampaignSession)
	service.connect(&"session_started", _watch_session)
	_cue_reader = FactCueListener.new(load(CAMPAIGN_CUES_PATH) as FactCueMap, Callable())
	_cue_reader.bind_campaign(_cue_bus, _node_type_of_run)
	_router().connect(&"screen_changed", _on_router_screen_changed)
	_router().call(&"goto_screen", SCREEN_LOADING)


func _on_router_screen_changed(screen: int) -> void:
	_screens_entered.append(screen)


# Records every fact session's bus plays from now on.
func _watch_session(session: CampaignSession) -> void:
	if session == null or _watched_buses.has(session.bus):
		return
	_watched_buses.append(session.bus)
	session.bus.fact_played.connect(_on_bus_fact_played)


func _on_bus_fact_played(fact: CampaignFact) -> void:
	_bus_facts.append(fact)


# The facts of kind played so far.
func _played(kind: CampaignFact.Kind) -> Array[CampaignFact]:
	var found: Array[CampaignFact] = []
	for fact: CampaignFact in _bus_facts:
		if fact.kind == kind:
			found.append(fact)
	return found


# The type of node_id on the run's map, for the cue reader's combat shape; -1 for none.
func _node_type_of_run(node_id: int) -> int:
	var run: CampaignRunState = _run()
	if run == null or run.graph == null or not run.graph.has_node_id(node_id):
		return -1
	return run.graph.type_of(node_id)


# The node chosen last was played on the bus once per choice, sounding expected: battle_map_enter
# for a combat node, treasure_map_enter for a Treasure, nothing for any other (campaign_facts.tres,
# through the real listener's rules).
func _check_node_chosen(where: String, expected: StringName) -> void:
	var chosen: Array[CampaignFact] = _played(CampaignFact.Kind.NODE_CHOSEN)
	var last: CampaignFact = chosen[chosen.size() - 1] if not chosen.is_empty() else null
	var cue: StringName = _cue_reader.cue_for_campaign(last) if last != null else &""
	_check("%s %d: the choice played once on the run's bus, sounding %s" % [
		where, _entered, expected if not expected.is_empty() else &"nothing",
	], (
			chosen.size() == _entered
			and last != null
			and last.amount == _expected_node
			and cue == expected
	), "%d played; cue %s" % [chosen.size(), cue])


func _on_loading(scene: Node) -> void:
	var button: Button = scene.get_node(^"%ContinueButton")
	_check("loading: Continue has focus, for a pad", button.has_focus())
	_press_key(KEY_ENTER)


# The starting heirloom offer on the real screen, by keyboard: the first heirloom that asks
# nothing more when there is one (so the walk's army stays the faction's), else the first that
# can be taken, then Enter on each sub-choice's first choice until the offer resolves.
func _on_starting(scene: Node) -> void:
	GroupClock.lap("starting heirloom")
	var view: StartingOfferView = scene.call(&"get_view")
	var cards: Array[Button] = view.get_cards()
	_check("starting: three heirlooms are offered, one focused", (
			cards.size() == StartingOffer.OFFER_SIZE and view.focus_first()
	), str(cards.size()))
	var offer: StartingOffer = StartingOffer.pending(_run().seat_run(0))
	var chosen: Button = null
	for index: int in cards.size():
		var definition: StartingHeirloomDefinition = StartingOffer.definition_of(
				offer.options[index], EffectCatalog.index()
		)
		var asks_nothing: bool = (
				definition.bonus == StartingHeirloomDefinition.Bonus.NONE
				or definition.bonus == StartingHeirloomDefinition.Bonus.GOLD
				or definition.bonus == StartingHeirloomDefinition.Bonus.HEIRLOOM
		)
		if not cards[index].disabled and (chosen == null or asks_nothing):
			chosen = cards[index]
			if asks_nothing:
				break
	if chosen != null:
		chosen.grab_focus()
	for _press: int in STARTING_PRESSES:
		if not StartingOffer.is_open(_run().seat_run(0)):
			break
		_press_key(KEY_ENTER)
		# The take leaves for the map at once, taking the view out of the tree.
		if view.is_inside_tree():
			view.focus_first()
	_check("starting: Enter took an heirloom, saved before the map", (
			not StartingOffer.is_open(_run().seat_run(0))
			and _run().seat_run(0).heirloom_ids().size() >= 3
	), str(_run().seat_run(0).heirloom_ids()))


func _on_map(scene: Node) -> void:
	var run: CampaignRunState = _run()
	if _expected_node < 0:
		_check("map: solo went Loading, the offer, the map, each entered once (BUG-052)", (
				_screens_entered == [SCREEN_LOADING, SCREEN_STARTING, SCREEN_MAP]
		), str(_screens_entered))
	if _expected_node >= 0:
		_check("map %d: back on the map after node %d, its floor reached" % [
			_entered, _expected_node,
		], run.is_on_map() and run.node == _expected_node and run.floor_number == _entered)
	if _entered == NODES_TO_PLAY:
		_finish_walk()
		_begin_boss_case()
		return
	var view: Control = scene.call(&"get_map_view")
	var reachable: PackedInt32Array = view.call(&"get_reachable")
	_check_map(scene, view, run)
	var device: String = DEVICES[_entered % DEVICES.size()]
	# A group per node: its choice here, its battle or placeholder, and its Results.
	GroupClock.lap("walk: node %d by %s" % [_entered + 1, device])
	if _route.is_empty():
		_route = _plan_route(run.graph)
	var target: int = 0
	if _entered < _route.size():
		target = maxi(reachable.find(_route[_entered]), 0)
	_expected_node = reachable[target]
	_entered += 1
	_chose_with[device] = true
	match device:
		"keyboard":
			if _entered == 1:
				_press_key(KEY_ESCAPE)
				var opened: bool = paused
				var pause_seed: String = scene.get_node(^"PauseMenu").call(&"get_seed_text")
				_press_key(KEY_ESCAPE)
				_check("map (keys): the pause menu shows the run's seed (RunSeed.format)", (
						pause_seed == "Seed %s" % [RunSeed.format(RUN_SEED)]
				), "'%s'" % [pause_seed])
				_check("map (keys): Esc opens the pause menu; closing it gives focus back", (
						opened and not paused and _node_button(view, reachable[0]).has_focus()
				), "paused %s then %s" % [opened, paused])
				var bar: HeirloomBar = scene.call(&"get_heirloom_bar")
				_press_key(KEY_H)
				var on_bar: bool = bar.get_icons()[0].has_focus()
				var bar_hints: StringName = _hint_context(scene)
				_press_key(KEY_ESCAPE)
				_check("map (keys): H focuses the heirloom bar (HEIRLOOMS hints); Esc comes back", (
						on_bar
						and bar_hints == HeirloomBar.HINT_CONTEXT
						and not paused
						and _node_button(view, reachable[0]).has_focus()
						and _hint_context(scene) == &"MAP"
				), "on bar %s, hints %s, paused %s" % [on_bar, bar_hints, paused])
			if reachable.size() > 1:
				_press_key(KEY_RIGHT)
				var moved: bool = _node_button(view, reachable[1]).has_focus()
				_press_key(KEY_LEFT)
				_check("map (keys): Right and Left move between the reachable nodes", (
						moved and _node_button(view, reachable[0]).has_focus()
				))
			for _step: int in target:
				_press_key(KEY_RIGHT)
			_press_key(KEY_ENTER)
		"mouse":
			# Clicked once the screen has settled: the map scrolls its choices into view on its
			# first layout, which runs after this frame.
			_pending_map_click = _expected_node
		"pad":
			_use_pad()
			var bar: ControlHintBar = _hint_bar(scene)
			bar.refresh()
			_check("map (pad): the hint bar draws pad glyphs", (
					bar.get_markup().contains("[img")
			), bar.get_markup())
			var heirlooms: HeirloomBar = scene.call(&"get_heirloom_bar")
			var focused: Control = scene.get_viewport().gui_get_focus_owner()
			_press_pad(JOY_BUTTON_RIGHT_STICK)
			var on_bar: bool = heirlooms.get_focused_index() >= 0
			_press_pad(JOY_B)
			_check("map (pad): R3 focuses the run bar's heirlooms; B comes back, no pause menu", (
					on_bar
					and not paused
					and scene.get_viewport().gui_get_focus_owner() == focused
			), "on bar %s, paused %s" % [on_bar, paused])
			for _step: int in target:
				_press_pad(JOY_BUTTON_DPAD_RIGHT)
			_check("map (pad): the d-pad moves focus to the node to choose", (
					_node_button(view, _expected_node).has_focus()
			))
			_press_pad(JOY_A)


# The settled map: the node to choose is at least 32 units square and inside the scrolled map's
# visible rect, as every node is 32 or more; then a click on it.
func _click_map_node(scene: Node, node_id: int) -> void:
	var view: Control = scene.call(&"get_map_view")
	var scroll: ScrollContainer = scene.get_node(^"%MapScroll")
	var button: Button = _node_button(view, node_id)
	var smallest: Vector2 = Vector2.INF
	for id: int in _run().graph.node_count():
		var size: Vector2 = _node_button(view, id).size
		smallest = Vector2(minf(smallest.x, size.x), minf(smallest.y, size.y))
	_check("map (mouse): every node is at least %d units square; the choice is in view" % [
		MIN_TARGET,
	], (
			smallest.x >= MIN_TARGET
			and smallest.y >= MIN_TARGET
			and scroll.get_global_rect().encloses(button.get_global_rect())
	), "smallest %s; node %s in %s" % [
		smallest, button.get_global_rect(), scroll.get_global_rect(),
	])
	_click(button.get_global_rect().get_center())


# The map view's button for node_id (CampaignMapView.get_node_button()).
func _node_button(view: Control, node_id: int) -> Button:
	return view.call(&"get_node_button", node_id)


# The constant named constant of the script at path, read at run time, once autoloads exist.
func _map_constant(path: String, constant: String) -> Variant:
	return (load(path) as GDScript).get_script_constant_map()[constant]


# CampaignMapView.TYPE_NAMES: each node type's name.
func _type_names() -> Dictionary:
	return _map_constant(VIEW_SCRIPT, "TYPE_NAMES") as Dictionary


# The map shows the run: reachable nodes enabled and focusable, the others not, the route marked,
# the first choice focused, the header and the hints.
func _check_map(scene: Node, view: Control, run: CampaignRunState) -> void:
	var reachable: PackedInt32Array = view.call(&"get_reachable")
	var expected: PackedInt32Array = run.next_nodes()
	var shown: PackedInt32Array = reachable.duplicate()
	shown.sort()
	var wrong: PackedStringArray = []
	for node_id: int in run.graph.node_count():
		var button: Button = _node_button(view, node_id)
		var is_choice: bool = reachable.has(node_id)
		if button.disabled == is_choice or (button.focus_mode == Control.FOCUS_ALL) != is_choice:
			wrong.append("node %d" % [node_id])
		var visited_mark: int = (_map_constant(NODE_SCRIPT, "Mark") as Dictionary)["VISITED"]
		var mark: int = button.call(&"get_mark")
		if run.visited.has(node_id) and mark < visited_mark:
			wrong.append("route node %d unmarked" % [node_id])
	var host: Node = _host_of(scene)
	var run_bar_node: Node = host.call(&"get_run_bar") if host != null else null
	var run_bar: PackedStringArray = PackedStringArray(["", "", ""])
	if run_bar_node != null:
		run_bar = run_bar_node.call(&"get_texts")
	var bar: ControlHintBar = _hint_bar(scene)
	bar.refresh()
	_check("map %d: only the %d reachable nodes take focus, the route is marked" % [
		_entered, expected.size(),
	], (
			shown == expected
			and not expected.is_empty()
			and wrong.is_empty()
			and _node_button(view, reachable[0]).has_focus()
	), "%s vs %s; %s" % [shown, expected, ", ".join(wrong)])
	var heirlooms: HeirloomBar = scene.call(&"get_heirloom_bar")
	var bar_shown: PackedStringArray = []
	for icon: HeirloomIcon in heirlooms.get_icons():
		bar_shown.append("%s=%s" % [icon.get_view().heirloom_id, icon.get_badge_text()])
	var expected_bar: PackedStringArray = []
	for owned: SeatRun.OwnedHeirloom in run.seat_run(0).heirlooms:
		var badge: String = str(LEDGER_COUNT) if owned.heirloom_id == STAGED_HEIRLOOM else ""
		expected_bar.append("%s=%s" % [owned.heirloom_id, badge])
	_check("map %d: the heirloom bar shows the run's heirlooms, War Ledger's saved count" % [
		_entered,
	], (
			heirlooms.visible
			and bar_shown == expected_bar
			and expected_bar.has("%s=%d" % [STAGED_HEIRLOOM, LEDGER_COUNT])
	), "%s vs %s" % [bar_shown, expected_bar])
	_check("map %d: the run bar shows the floor and gold; the hints show Choose" % [_entered], (
			run_bar[0] == "Campaign map"
			and run_bar[1] == "Floor %d / %d" % [run.floor_number, run.graph.get_floor_count()]
			and run_bar[2] == "Gold %d" % [run.seat_run(0).gold]
			and bar.get_context() == &"MAP"
			and bar.get_text().contains("Choose")
	), "%s; %s; %s" % [run_bar, bar.get_context(), bar.get_text()])
	if _entered == 0:
		var legend: Control = scene.get_node(^"%MapLegend")
		var legend_lines: PackedStringArray = legend.call(&"get_lines")
		_check("map: the legend lists every node type", (
				legend_lines.size() == _type_names().size()
		), ", ".join(legend_lines))
		var started: Array[CampaignFact] = _played(CampaignFact.Kind.RUN_STARTED)
		var cue: StringName = (
				_cue_reader.cue_for_campaign(started[0]) if started.size() == 1 else &""
		)
		_check("map: the run's start has played once by its first map, sounding begin_campaign", (
				started.size() == 1 and cue == &"begin_campaign"
		), "%d played; cue %s" % [started.size(), cue])


# The battle shown is the chosen node's; it is won by recording its end, and the screen routes on.
func _on_battle(scene: Node) -> void:
	var run: CampaignRunState = _run()
	var view: BattleView = scene.call(&"get_view")
	var session: CombatSession = view.get_session()
	_check("battle %d: the chosen combat node's battle begins" % [_entered], (
			session != null and run.node == _expected_node and not run.is_on_map()
	))
	if session == null:
		_end()
		return
	_check_node_chosen("battle", &"battle_map_enter")
	scene.set(&"end_banner_time", 0.0)
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = CombatFact.CombatSide.PLAYER
	session.engine.record(ended)
	for _step: int in 600:
		if view.is_settled():
			break
		view.advance(1.0 / 60.0)
	view.settled.emit()
	var overlay: Node = _find_overlay(scene)
	var hud: CanvasLayer = scene.get_node(^"Hud")
	var screen: int = _router().get(&"current_screen")
	_check("battle %d: the win opens the victory sequence over the board, the HUD hidden" % [
		_entered,
	], (
			overlay != null
			and screen == SCREEN_GAMEPLAY
			and view.visible
			and not hud.visible
			and _run().flow.stage == RunFlow.Stage.RESULTS
	))
	if overlay == null:
		_end()
		return
	_begin_victory(overlay, true)


# The Results screen: the victory sequence reopened from the save, or the Boss's.
func _on_results(scene: Node) -> void:
	_begin_victory(scene.call(&"get_overlay") as Node, false)


# Plays overlay from its next step, by the next Results' device; on_board: over the battle.
func _begin_victory(overlay: Node, on_board: bool) -> void:
	_overlay = overlay
	_is_on_board = on_board
	_checked_stages = {}
	_victory_device = "keyboard" if _boss_step == 1 else DEVICES[_results_done % DEVICES.size()]


# One action on the victory sequence for its stage; a stage's checks run the first time it shows.
func _step_victory() -> void:
	var overlay: Node = _overlay
	var stage: int = overlay.call(&"get_stage")
	var is_first: bool = not _checked_stages.has(stage)
	_checked_stages[stage] = true
	match stage:
		STAGE_GRADE, STAGE_RECAP_FILLING:
			if is_first:
				_check_grade(overlay)
				_check_recap(overlay)
			_skip_play(overlay)
		STAGE_REWARDS:
			_on_rewards(overlay)
		STAGE_PICKING:
			_on_picking(overlay)
		STAGE_CONFIRM_LEAVE:
			_on_confirm(overlay)
		_:
			_check("victory: no unexpected stage", false, str(stage))
			_end()


# The play's start: the grades and the gold collected, Leave out of reach with the PLAY hints;
# over the board the backdrop is bg at 85%, after a resume the board is gone.
func _check_grade(overlay: Node) -> void:
	var model: CombatResultsModel = _model_of(overlay)
	if _boss_step == 1:
		_check("boss: the sequence plays from Grade, Boss defeated", (
				model != null and model.is_boss and _title_of(overlay) == "Boss defeated"
		), _title_of(overlay))
		return
	var lines: PackedStringArray = _grade_lines(overlay)
	var backdrop: ColorRect = overlay.get_node(^"%Backdrop")
	_check("victory %d: the play shows the grades and %d gold, Leave out of reach" % [
		_entered, 0 if model == null else model.grades.gold,
	], (
			model != null
			and not model.is_boss
			and _title_of(overlay) == "Victory"
			and lines.size() >= 4
			and _grade_stage_of(overlay).get_gold() == model.grades.gold
			and _primary(overlay).disabled and not _primary(overlay).has_focus()
			and _overlay_hints(overlay) == &"PLAY"
	), "%s; %s" % [", ".join(lines), _overlay_hints(overlay)])
	_check("victory %d: %s" % [
		_entered, "over the board, bg at 85%" if _is_on_board else "resumed over its backdrop",
	], (
			is_equal_approx(backdrop.color.a, BACKDROP_ALPHA)
			and (_screen_node().has_method(&"get_overlay") != _is_on_board)
	))


# The report beside the grades: a card per standing unit then the fallen, one Standout, every
# unit's stats, the bars filling.
func _check_recap(overlay: Node) -> void:
	if _boss_step == 1:
		return
	var model: CombatResultsModel = _model_of(overlay)
	var rows: Array[UnitRecapRow] = _recap(overlay).get_rows()
	var standouts: int = 0
	var unread: int = 0
	for row: UnitRecapRow in rows:
		standouts += 1 if row.get_tag_text() == "Standout" else 0
		unread += 1 if row.get_stats_text() == UnitRecapRow.NO_STATS else 0
	_check("victory %d: the report: a card per unit with its stats, one Standout, bars filling" % [
		_entered,
	], (
			rows.size() == model.xp_lines.size() + model.fallen_lines.size()
			and rows.size() == _run().seat_run(0).army.size()
			and standouts == (0 if model.standout_name.is_empty() else 1)
			and unread == 0
			and _recap(overlay).visible and _grade_stage_of(overlay).visible
			and _recap(overlay).is_filling()
	), "%d rows, %d standouts, %d unread" % [rows.size(), standouts, unread])


# Ends the play by the device's first press: X, A, or a click on the report's heading. The press
# still acts, and here none does anything else. Every bar then shows its end, each level reached
# its chip, and the rewards are in.
func _skip_play(overlay: Node) -> void:
	var before: int = _quiet_level_ups()
	match _victory_device:
		"keyboard":
			_press_key(KEY_X)
		"pad":
			_use_pad()
			_press_pad(JOY_A)
		_:
			var report: Rect2 = _recap(overlay).get_global_rect()
			_click(report.position + Vector2(report.size.x * 0.5, 12.0))
	var leveled: Dictionary[String, bool] = {}
	for line: CombatResultsModel.LevelUpLine in _model_of(overlay).level_up_lines:
		leveled[line.unit_id] = true
	var at_end: bool = true
	var chips: bool = true
	for row: UnitRecapRow in _recap(overlay).get_rows():
		var line: CombatResultsModel.XpLine = row.get_line()
		if line.award != null:
			at_end = at_end and row.get_xp_bar().get_shown_xp() == line.xp
			at_end = at_end and row.get_xp_bar().get_shown_level() == line.level
		chips = chips and row.is_level_reached() == leveled.has(line.unit_id)
	var stage: int = overlay.call(&"get_stage")
	_check("victory %d (%s): one press ends the play: bars at their end, level chips, Rewards" % [
		_entered, _victory_device,
	], stage == STAGE_REWARDS and at_end and chips, "stage %d, at end %s, chips %s" % [
		stage, at_end, chips,
	])
	_check_level_up_sound(overlay, before)


# Silences every sound, so a level-up voice playing afterwards started with the press, and
# returns how many LEVELED_UP facts have played.
func _quiet_level_ups() -> int:
	var cues: CuePlayer = root.get_node(^"AudioService").call(&"get_cue_player")
	cues.stop_all()
	return _played(CampaignFact.Kind.LEVELED_UP).size()


# After the press: over a won board each level-up played its unit's own LEVELED_UP fact once and
# level_up sounds (the listener's; the overlay plays none); after a resume the log holds no such
# fact, so the chips are silent. No level-up: nothing played.
func _check_level_up_sound(overlay: Node, before: int) -> void:
	var ups: Array[CampaignFact] = _played(CampaignFact.Kind.LEVELED_UP)
	var cues: CuePlayer = root.get_node(^"AudioService").call(&"get_cue_player")
	var voices: int = cues.playing_count(LEVEL_UP_CUE)
	var lines: Array[CombatResultsModel.LevelUpLine] = _model_of(overlay).level_up_lines
	if lines.is_empty():
		_check("victory %d: no level-up, no level-up sound" % [_entered], (
				ups.size() == before and voices == 0
		), "%d facts played, %d voices" % [ups.size() - before, voices])
		return
	_level_ups_checked += 1
	var expected: int = lines.size() if _is_on_board else 0
	var played: PackedStringArray = []
	for fact: CampaignFact in ups.slice(before):
		played.append(fact.actor_id)
	var is_own: bool = true
	for line: CombatResultsModel.LevelUpLine in lines:
		is_own = is_own and (expected == 0 or played.has(line.unit_id))
	_check("victory %d: %d level-up chips sound %s through the listener" % [
		_entered, lines.size(), "their facts" if expected > 0 else "nothing (resumed)",
	], ups.size() == before + expected and (voices > 0) == (expected > 0) and is_own, (
			"%d facts played, %d voices, own %s" % [ups.size() - before, voices, is_own]
	))


# Rewards: the open pick's row, chosen by the device; once taken, the row gone and Leave; the
# Boss's End run; the keyboard's quit after the take, reopening on Rewards.
func _on_rewards(overlay: Node) -> void:
	var model: CombatResultsModel = _model_of(overlay)
	var rows: Array[RewardRow] = _rewards(overlay).get_rows()
	var leave: Button = _primary(overlay)
	if _boss_step == 1:
		_check("boss: Rewards lists nothing and offers End run, focused, with the BOSS hints", (
				rows.is_empty()
				and leave.text == "End run"
				and leave.has_focus()
				and _overlay_hints(overlay) == &"BOSS"
		), "%s; %s" % [leave.text, _overlay_hints(overlay)])
		_boss_step = 2
		_overlay = null
		_press_key(KEY_ENTER)
		return
	if _resume_step == 1:
		# Under instant motion the landing ends at once, so the play may first show its fills.
		_check("victory: a quit before the take and Continue replay it, the same report", (
				(_checked_stages.has(STAGE_GRADE) or _checked_stages.has(STAGE_RECAP_FILLING))
				and _victory_text(overlay) == _snapshot
				and not model.pick.is_resolved
		), "%s, was %s" % [" | ".join(_victory_text(overlay)), " | ".join(_snapshot)])
		_resume_step = 2
	elif _victory_device == "keyboard" and _resume_step == 0 and not rows.is_empty():
		_snapshot = _victory_text(overlay)
		_resume_step = 1
		_overlay = null
		_quit_and_continue()
		return
	if _resume_step == 3:
		_check("victory: after a quit once taken, Continue reopens on Rewards, the row gone", (
				_checked_stages.size() == 1
				and rows.is_empty()
				and model.pick.is_resolved
				and leave.text == "Leave"
				and leave.has_focus()
		), "%d stages seen, %d rows" % [_checked_stages.size(), rows.size()])
		_resume_step = 4
		_leave_victory(leave)
		return
	if not rows.is_empty():
		_choose_reward(overlay, rows)
		return
	_check("victory %d (%s): once taken, the row leaves, its outcome shows, Leave focused" % [
		_entered, _victory_device,
	], (
			model.pick.is_resolved
			and not (overlay.call(&"get_status_text") as String).is_empty()
			and leave.has_focus()
			and _overlay_hints(overlay) == &"REWARDS"
	), "%s; %s" % [(overlay.call(&"get_status_text") as String), _overlay_hints(overlay)])
	if _victory_device == "keyboard" and _resume_step == 2:
		_resume_step = 3
		_overlay = null
		_quit_and_continue()
		return
	_leave_victory(leave)


# The open pick's row: checked, then (by mouse once) Leave asks first and Stay keeps it, then the
# device chooses the row.
func _choose_reward(overlay: Node, rows: Array[RewardRow]) -> void:
	if not _checked_stages.has(STAGE_CONFIRM_LEAVE):
		_check("victory %d: Rewards lists the item pick, its row focused, Leave below" % [
			_entered,
		], (
				rows.size() == 1
				and rows[0].get_title() == "Item pick"
				and rows[0].has_focus()
				and _primary(overlay).text == "Leave"
				and _overlay_hints(overlay) == &"REWARDS"
		), "%d rows; %s" % [rows.size(), _overlay_hints(overlay)])
	if _victory_device == "mouse" and not _checked_stages.has(STAGE_CONFIRM_LEAVE):
		_click(_primary(overlay).get_global_rect().get_center())
		return
	if _victory_device == "pad":
		_check_pad_report(overlay, rows[0])
	_results_with[_victory_device] = true
	match _victory_device:
		"keyboard":
			_press_key(KEY_ENTER)
		"mouse":
			_click(rows[0].get_global_rect().get_center())
		"pad":
			_use_pad()
			_press_pad(JOY_A)


# By pad, left from the reward row reaches the report's first card and right comes back to it.
func _check_pad_report(overlay: Node, row: RewardRow) -> void:
	var cards: Array[UnitRecapRow] = _recap(overlay).get_rows()
	_use_pad()
	_press_pad(JOY_BUTTON_DPAD_LEFT)
	var on_card: bool = not cards.is_empty() and cards[0].has_focus()
	# Right moves along the first line of cards, then out of it to the row.
	for _move: int in 2:
		if row.has_focus():
			break
		_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_check("victory (pad): left from the reward row reaches the report, right comes back", (
			on_card and row.has_focus()
	))


# The leave dialog the mouse's Leave opened: it names the open pick, Stay is focused, and a click
# on Stay keeps the pick.
func _on_confirm(overlay: Node) -> void:
	var dialog: LeaveConfirmDialog = overlay.call(&"get_confirm_dialog")
	var asked: bool = (
			dialog.visible
			and dialog.get_question().contains("Item pick")
			and dialog.get_stay_button().has_focus()
			and _overlay_hints(overlay) == &"CONFIRM"
	)
	_click(dialog.get_stay_button().get_global_rect().get_center())
	_check("victory (mouse): Leave asks first while a reward is open; Stay keeps it", (
			asked
			and (overlay.call(&"get_stage") as int) == STAGE_REWARDS
			and not _model_of(overlay).pick.is_resolved
	), dialog.get_question())


# The item picker: its cards with the first focused, then the device's take.
func _on_picking(overlay: Node) -> void:
	var picker: Control = overlay.call(&"get_picker") as Control
	var cards: Array[RewardCard] = (
			[] as Array[RewardCard] if picker == null
			else _pick_panel(picker).get_offer_cards()
	)
	_check("victory %d: the row opens the item picker, its first card focused, ITEM hints" % [
		_entered,
	], (
			picker != null
			and cards.size() == _model_of(overlay).pick.offers.size()
			and not cards.is_empty()
			and cards[0].has_focus()
			and _overlay_hints(overlay) == &"ITEM"
	), "%d cards; %s" % [cards.size(), _overlay_hints(overlay)])
	if picker == null or cards.is_empty():
		_end()
		return
	_check_pick_moves(picker, overlay, cards)
	match _victory_device:
		"keyboard":
			_take_by_keys(picker, overlay)
		"mouse":
			_take_by_mouse(picker, overlay)
		"pad":
			_take_by_pad(picker, overlay)


# The ITEM hints list every move the picker has: left and right along the row, and up and down,
# as Down from the first card reaches Compare and Up comes back to it; and Compare. Focus ends
# where it began.
func _check_pick_moves(picker: Control, overlay: Node, cards: Array[RewardCard]) -> void:
	var bar: ControlHintBar = overlay.get_node(^"%ControlHintBar")
	bar.refresh()
	var shown: Array[StringName] = bar.get_shown_actions()
	var compare: Button = picker.call(&"get_compare_button")
	_press_key(KEY_DOWN)
	var down_to_compare: bool = compare.has_focus()
	_press_key(KEY_UP)
	var up_to_row: bool = cards[0].has_focus()
	cards[0].grab_focus()
	_check("victory %d: the ITEM hints list the moves and Compare, as the picker moves" % [
		_entered,
	], (
			shown.has(&"ui_up") and shown.has(&"ui_down")
			and shown.has(&"ui_left") and shown.has(&"ui_right") and shown.has(&"compare_item")
			and down_to_compare and up_to_row
	), "shown %s; down to Compare %s, up to the row %s; '%s'" % [
		shown, down_to_compare, up_to_row, bar.get_text(),
	])


# Keyboard: Enter on the first card, Down to Send to the convoy, Enter; a full convoy's first
# item is scrapped to make room.
func _take_by_keys(picker: Control, overlay: Node) -> void:
	var panel: PlacementPanel = (picker.call(&"get_placement_panel") as PlacementPanel)
	var offer_id: String = _model_of(overlay).pick.offers[0].instance_id
	_press_key(KEY_ENTER)
	_check("placement (keys): Enter on a card opens the panel with the PLACE hints", (
			panel.visible
			and panel.get_step() == PlacementPanel.Step.DESTINATION
			and _overlay_hints(overlay) == &"PLACE"
	))
	var index: int = _enabled_index(panel, "Send it to the convoy")
	for _step: int in index:
		_press_key(KEY_DOWN)
	_check("placement (keys): Down reaches Send it to the convoy", (
			index >= 0 and _enabled(panel)[index].has_focus()
	), str(index))
	_press_key(KEY_ENTER)
	if panel.visible and panel.get_step() == PlacementPanel.Step.CONVOY_SCRAP:
		_press_key(KEY_ENTER)
	_check("placement (keys): the item is in the convoy", (
			not panel.visible and _run().seat_run(0).convoy.has(offer_id)
	))


# Mouse: a click on the first card, then on Scrap it.
func _take_by_mouse(picker: Control, overlay: Node) -> void:
	var panel: PlacementPanel = (picker.call(&"get_placement_panel") as PlacementPanel)
	var seat_run: SeatRun = _run().seat_run(0)
	var offer: ItemPick.Offer = _model_of(overlay).pick.offers[0]
	var gold_before: int = seat_run.gold
	var gold: int = ItemPlacement.scrap_value(EffectCatalog.index().item(offer.definition_id))
	_click(_pick_panel(picker).get_offer_cards()[0].get_global_rect().get_center())
	var index: int = _enabled_index(panel, "Scrap it for")
	_check("placement (mouse): a click on a card opens the panel", panel.visible and index >= 0)
	if index < 0:
		return
	_click(_enabled(panel)[index].get_global_rect().get_center())
	_check("placement (mouse): a click on Scrap it pays its gold; the item never joins", (
			not panel.visible
			and seat_run.gold == gold_before + gold
			and not seat_run.items.has(offer.instance_id)
	), "gold %d -> %d (+%d)" % [gold_before, seat_run.gold, gold])


# Pad: the d-pad along the cards, A opens the panel, B backs out without the pause menu, A again,
# then the first unit that can use it equips it (the convoy when none can).
func _take_by_pad(picker: Control, overlay: Node) -> void:
	_use_pad()
	var bar: ControlHintBar = overlay.get_node(^"%ControlHintBar")
	bar.refresh()
	var panel: PlacementPanel = (picker.call(&"get_placement_panel") as PlacementPanel)
	var cards: Array[RewardCard] = _pick_panel(picker).get_offer_cards()
	_check("victory (pad): the hint bar draws pad glyphs", bar.get_markup().contains("[img"))
	if cards.size() > 1:
		_press_pad(JOY_BUTTON_DPAD_RIGHT)
		var moved: bool = cards[1].has_focus()
		_press_pad(JOY_BUTTON_DPAD_LEFT)
		_check("victory (pad): the d-pad moves along the cards", moved and cards[0].has_focus())
	_press_pad(JOY_A)
	var opened: bool = panel.visible
	_press_pad(JOY_B)
	_check("placement (pad): A opens the panel; B closes it, not opening the pause menu", (
			opened and not panel.visible and not paused and cards[0].has_focus()
	), "opened %s, shown %s, paused %s" % [opened, panel.visible, paused])
	_press_pad(JOY_A)
	var index: int = _enabled_index(panel, "Equip on")
	var is_equip: bool = index >= 0
	if not is_equip:
		index = _enabled_index(panel, "Send it to the convoy")
	for _step: int in index:
		_press_pad(JOY_BUTTON_DPAD_DOWN)
	var unit_text: String = _enabled(panel)[index].text
	var offer_id: String = _model_of(overlay).pick.offers[0].instance_id
	_press_pad(JOY_A)
	# A displaced item to the convoy, then a convoy item to scrap: each step's first choice.
	for _step: int in 2:
		if panel.visible:
			_press_pad(JOY_A)
	var holder: String = ""
	for unit: UnitInstance in _run().seat_run(0).army:
		if unit.item_ids().has(offer_id):
			holder = unit.instance_id
	_check("placement (pad): the d-pad and A equip it (%s)" % [unit_text], (
			not holder.is_empty() if is_equip else _run().seat_run(0).convoy.has(offer_id)
	), holder)


# Presses the button by the device: Enter, a click, or A.
func _accept(button: Button) -> void:
	match _victory_device:
		"mouse":
			_click(button.get_global_rect().get_center())
		"pad":
			_press_pad(JOY_A)
		_:
			_press_key(KEY_ENTER)


# Leaves the sequence by the device; the map shows next.
func _leave_victory(leave: Button) -> void:
	_results_done += 1
	_overlay = null
	_accept(leave)


func _on_placeholder(scene: Node) -> void:
	var device: String = DEVICES[(_entered - 1) % DEVICES.size()]
	var button: Button = scene.call(&"get_continue_button")
	var run: CampaignRunState = _run()
	var title: Label = scene.get_node(^"%Title")
	var type_name: String = _type_names()[run.graph.type_of(run.node)]
	_check("placeholder: names the node and focuses Continue", (
			title.text == type_name
			and button.has_focus()
			and _hint_context(scene) == &"NODE"
	), title.text)
	_check_node_chosen("placeholder", &"")
	_placeholder_with[device] = true
	match device:
		"mouse":
			_click(button.get_global_rect().get_center())
		"pad":
			_press_pad(JOY_A)
		_:
			_press_key(KEY_ENTER)


# A Treasure on the route: its chest rolled and saved before it shows, shut, Open focused; the
# first one quits and Continues with the screen open and shows the same chest, shut again. Then
# the device of its turn opens it (the mouse on the chest itself), its contents showing and Take
# in Open's place, and takes it (a Legendary to the convoy), the take sounding item_obtained
# once, and leaves on Continue.
func _on_treasure(scene: Node) -> void:
	var device: String = DEVICES[(_entered - 1) % DEVICES.size()]
	var chest: TreasureChest = TreasureChest.pending(_run().seat_run(0))
	var open_button: Button = scene.call(&"get_open_button")
	var view: ChestView = scene.call(&"get_chest_view")
	if _treasure_step == 1:
		_check("treasure: a quit and Continue with the screen open shows the same chest, shut", (
				chest != null and JSON.stringify(chest.capture()) == _treasure_snapshot
				and open_button.has_focus() and view.is_shut()
		), _treasure_snapshot)
		_treasure_step = 2
	else:
		_check_node_chosen("treasure", &"treasure_map_enter")
		_check("treasure %d: the chest is rolled and saved before it shows; Open focused" % [
			_entered,
		], (
				chest != null and not chest.is_resolved
				and view.get_size_text().begins_with(chest.size_name())
				and view.is_shut() and view.get_look() == ChestView.Look.SHUT
				and view.get_contents().all(func(row: Control) -> bool: return not row.visible)
				and open_button.has_focus() and open_button.text == "Open the chest"
				and _hint_context(scene) == &"CHEST"
		), "%s; %s; %s" % [view.get_size_text(), open_button.text, _hint_context(scene)])
	if _treasure_step == 0:
		_treasure_step = 1
		_treasure_snapshot = JSON.stringify(chest.capture()) if chest != null else ""
		_quit_and_continue()
		return
	_treasure_with[device] = true
	var gains_before: int = _played(CampaignFact.Kind.GAINED).size()
	var panel: PlacementPanel = scene.call(&"get_placement_panel")
	match device:
		"mouse":
			_click(view.get_chest_button().get_global_rect().get_center())
		"pad":
			_use_pad()
			_press_pad(JOY_A)
		_:
			_press_key(KEY_ENTER)
	_check("treasure %d (%s): a first press opens the chest: contents shown, Take, nothing yet" % [
		_entered, device,
	], (
			not view.is_shut() and open_button.text == "Take" and open_button.has_focus()
			and TreasureChest.is_open(_run().seat_run(0))
			and _played(CampaignFact.Kind.GAINED).size() == gains_before
	), open_button.text)
	match device:
		"mouse":
			_click(open_button.get_global_rect().get_center())
		"pad":
			_press_pad(JOY_A)
		_:
			_press_key(KEY_ENTER)
	if panel.visible:
		var convoy: int = _enabled_index(panel, PlacementPanel.CONVOY_ROW)
		_enabled(panel)[maxi(convoy, 0)].grab_focus()
		_press_key(KEY_ENTER)
	var gains: Array[CampaignFact] = _played(CampaignFact.Kind.GAINED).slice(gains_before)
	var cues: Array[StringName] = []
	for fact: CampaignFact in gains:
		cues.append(_cue_reader.cue_for_campaign(fact))
	var expected_gains: int = (0 if chest.heirloom_id.is_empty() else 1) + (
			0 if chest.item == null else 1
	)
	var leave: Button = scene.call(&"get_leave_button")
	_check("treasure %d (%s): the chest is taken, each gain sounding item_obtained once" % [
		_entered, device,
	], (
			not TreasureChest.is_open(_run().seat_run(0))
			and gains.size() == expected_gains
			and cues.count(&"item_obtained") == expected_gains
			and leave.has_focus() and leave.text == "Continue"
	), "%d gains, cues %s; focus %s" % [gains.size(), cues, leave.has_focus()])
	match device:
		"mouse":
			_click(leave.get_global_rect().get_center())
		"pad":
			_press_pad(JOY_A)
		_:
			_press_key(KEY_ENTER)


# Back on the map after every node: each device chose a node and answered Results.
func _finish_walk() -> void:
	_check("walk: %d nodes entered, one floor each" % [NODES_TO_PLAY], (
			_run().floor_number == NODES_TO_PLAY and _run().visited.size() == NODES_TO_PLAY
	))
	_check("walk: keyboard, mouse and pad each chose a node and answered Results", (
			_chose_with.size() == 3 and _results_with.size() == 3 and _resume_step == 4
	), "chose %s; results %s; resume %d" % [
		_chose_with.keys(), _results_with.keys(), _resume_step,
	])
	if _placeholder_with.is_empty() and _event_with.is_empty():
		_skip("event", "the seed's route reached no Unknown that became an event")
	if _treasure_with.is_empty():
		_skip("treasure", "the seed's route reached no Treasure")
	var focus_errors: PackedStringArray = _focus_errors.get_errors()
	_check("walk: no control asked for focus outside the tree (BUG-017, BUG-026)", (
			focus_errors.is_empty()
	), "; ".join(focus_errors))
	if _level_ups_checked == 0:
		_skip("level-up sound", "no victory on the seed's route reached a level-up")


# Puts the run at its Boss's results, as a won Boss battle leaves it (a report, no pick), and
# opens Results.
func _begin_boss_case() -> void:
	GroupClock.lap("boss case and run end")
	var run: CampaignRunState = _run()
	var boss: int = run.graph.nodes_on_floor(run.graph.get_floor_count())[0]
	run.node = boss
	run.flow.stage = RunFlow.Stage.RESULTS
	var grades: CombatGrades = CombatGrades.new()
	grades.base_gold = 100
	grades.gold = 100
	run.seat_run(0).pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": grades.capture(), "xp": [], "level_ups": [],
	}
	_boss_step = 1
	_router().call(&"goto_screen", SCREEN_COMBAT_RESULTS)


func _on_run_end(scene: Node) -> void:
	var title: Label = scene.get_node(^"%Title")
	var leave: Button = scene.get_node(^"%LeaveButton")
	_check("boss: End run archives the run as won and shows the run's end", (
			_boss_step == 2
			and title.text == "Run Won"
			and root.get_node(^"CampaignService").get(&"session") == null
			and leave.has_focus()
			and _hint_context(scene) == &"END"
	), "%s; focus %s; %s" % [title.text, leave.has_focus(), _hint_context(scene)])
	var seed_text: String = scene.call(&"get_seed_text")
	var title_type: StringName = title.theme_type_variation
	_check("run's end: the seed by RunSeed.format, the title styled, Main Menu primary", (
			seed_text == "Seed %s" % [RunSeed.format(RUN_SEED)]
			and title_type == &"TitleLabel"
			and leave.theme_type_variation == &"PrimaryButton"
	), "'%s'; %s; %s" % [seed_text, title_type, leave.theme_type_variation])
	_end()


# Closes the save file and continues the run from it, through Loading, as Save & Quit then
# Continue Run do.
func _quit_and_continue() -> void:
	var saves: Node = root.get_node(^"SaveService")
	saves.call(&"close_save_file")
	saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = saves.call(&"continue_solo_run")
	_check("results: the run continues from its save (%d)" % [_resume_step], (
			err == OK
	), error_string(err))
	_router().call(&"goto_screen", SCREEN_LOADING)


# Tells the adapters a pad is in use, as the addon does when one is pressed.
func _use_pad() -> void:
	var helper: Node = root.get_node_or_null(HELPER_PATH)
	if helper != null:
		helper.emit_signal(&"device_changed", "xbox", 0)


# A press and release of joypad button.
func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		root.push_input(event, true)


# The index among the panel's enabled choices of the first whose text starts with prefix; -1.
func _enabled_index(panel: PlacementPanel, prefix: String) -> int:
	var choices: Array[Button] = _enabled(panel)
	for i: int in choices.size():
		if PlacementPanel.choice_text(choices[i]).begins_with(prefix):
			return i
	return -1


# An Unknown node that became an event: rolled and drawn, both saved, before the screen shows,
# the draw sounding once. The device of its turn takes the first option asking nothing more (no
# pick, placement, recruit or fight), then Leave returns to the map.
func _on_event(scene: Node) -> void:
	var device: String = DEVICES[(_entered - 1) % DEVICES.size()]
	var run: CampaignRunState = _run()
	# Named by type nowhere: EventPanel names the Motion autoload (see the base).
	var panel: Control = scene.call(&"get_panel")
	var event_view: EventView = panel.call(&"get_view")
	var resolved: Array[CampaignFact] = _played(CampaignFact.Kind.UNKNOWN_RESOLVED)
	var drawn: Array[CampaignFact] = _played(CampaignFact.Kind.EVENT_DRAWN)
	var draw_cue: StringName = (
			_cue_reader.cue_for_campaign(drawn[drawn.size() - 1]) if not drawn.is_empty() else &""
	)
	_check_node_chosen("event", &"")
	_check("event %d: the Unknown became an event on entry, drawn and saved before it shows" % [
		_entered,
	], (
			not resolved.is_empty()
			and resolved[resolved.size() - 1].definition_id == UnknownResolution.EVENT
			and resolved[resolved.size() - 1].amount == _expected_node
			and run.flow.unknown == UnknownResolution.EVENT
			and run.events.is_open_at(run.floor_number, run.node)
			and event_view.is_open()
			and drawn.size() == 1 and draw_cue == &"event_map_enter"
	), "%d resolved; %d drawn, cue %s" % [resolved.size(), drawn.size(), draw_cue])
	var card: EventOptionCard = _plain_option(panel)
	if card == null:
		_check("event %d: an option asks nothing more" % [_entered], false)
		_end()
		return
	_event_with[device] = true
	_answer(device, card)
	var leave: Button = panel.call(&"get_leave_button")
	var chosen: int = (panel.call(&"get_view") as EventView).chosen
	_check("event %d (%s): the option resolves at once and Leave shows" % [_entered, device], (
			chosen == card.option_index
			and leave.visible and not leave.disabled and leave.text == "Leave"
	), "chosen %d; leave %s" % [chosen, leave.text])
	# In the frame the outcome shows: the scene change takes the panel out of the tree before its
	# deferred focus runs, which must then do nothing (BUG-026); the focus logger fails otherwise.
	# The containers are sorted first, so a click lands where Leave now sits.
	for _pass: int in 2:
		for node: Node in scene.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	_answer(device, leave)


# The first available option card of panel whose option asks nothing after it is chosen: no
# chooser, nothing rolled to place, no recruit, revive or fight. Null for none.
func _plain_option(panel: Control) -> EventOptionCard:
	var view: EventView = panel.call(&"get_view")
	var cards: Array[EventOptionCard] = panel.call(&"get_cards")
	for card: EventOptionCard in cards:
		if card.disabled or card.option_index < 0 or card.option_index >= view.options.size():
			continue
		var option: EventView.OptionView = view.options[card.option_index]
		var is_plain: bool = (
				option.is_available()
				and option.chooser() == EventOutcome.Chooser.NONE
				and option.rolls.picks.is_empty()
		)
		for outcome: EventOutcome in option.option.outcomes:
			is_plain = is_plain and not (
					outcome is SurpriseCombatOutcome or outcome is ItemGrantOutcome
					or outcome is RuneOutcome or outcome is RecruitOutcome
					or outcome is ReviveOutcome
			)
		if is_plain:
			return card
	return null


# Presses button by device: a click, or focus and the pad's A or Enter.
func _answer(device: String, button: Button) -> void:
	match device:
		"mouse":
			_click(button.get_global_rect().get_center())
		"pad":
			button.grab_focus()
			_use_pad()
			_press_pad(JOY_A)
		_:
			button.grab_focus()
			_press_key(KEY_ENTER)


func _enabled(panel: PlacementPanel) -> Array[Button]:
	var choices: Array[Button] = []
	for button: Button in panel.get_choice_buttons():
		if not button.disabled:
			choices.append(button)
	return choices


# A route of NODES_TO_PLAY nodes from floor 1 with at least COMBATS_WANTED combats and a node that
# isn't one, so every device answers a Results and another node shows (on the seed's route, an
# Unknown that becomes an event), and a Treasure too when one fits; failing that, any such route;
# without one, the route with the most combats.
func _plan_route(graph: CampaignGraph) -> PackedInt32Array:
	var best: PackedInt32Array = []
	var best_combats: int = -1
	var fallback: PackedInt32Array = []
	var routes: Array[PackedInt32Array] = []
	for start: int in graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_back()
		if route.size() < NODES_TO_PLAY:
			for child: int in graph.children_of(route[route.size() - 1]):
				var longer: PackedInt32Array = route.duplicate()
				longer.append(child)
				routes.append(longer)
			continue
		var combats: int = 0
		var treasures: int = 0
		for node_id: int in route:
			combats += 1 if _is_combat(graph.type_of(node_id)) else 0
			treasures += 1 if graph.type_of(node_id) == CampaignGraph.NodeType.TREASURE else 0
		var placeholders: int = route.size() - combats - treasures
		if combats >= COMBATS_WANTED and placeholders > 0 and treasures > 0:
			return route
		if combats >= COMBATS_WANTED and placeholders > 0 and fallback.is_empty():
			fallback = route
		if combats > best_combats:
			best = route
			best_combats = combats
	return fallback if not fallback.is_empty() else best


func _is_combat(type: CampaignGraph.NodeType) -> bool:
	return (
			type == CampaignGraph.NodeType.STANDARD
			or type == CampaignGraph.NodeType.KEY
			or type == CampaignGraph.NodeType.BOSS
	)


# The victory sequence over the battle screen's board; null when none shows.
func _find_overlay(scene: Node) -> Node:
	for child: Node in scene.get_children():
		if child.has_method(&"get_rewards_stage"):
			return child
	return null


# What the sequence shows, as text: the grades, each report card, its level and its bar, the open
# rewards.
func _victory_text(overlay: Node) -> PackedStringArray:
	var text: PackedStringArray = _grade_lines(overlay)
	for row: UnitRecapRow in _recap(overlay).get_rows():
		var bar: XpBar = row.get_xp_bar()
		text.append("%s %s %s %s Lv %d %d" % [
			row.get_line().name, row.get_tag_text(), row.get_stats_text(), row.get_level_text(),
			bar.get_shown_level(), bar.get_shown_xp(),
		])
	for reward: VictoryReward in VictoryRewards.open_of(VictoryRewards.build(_model_of(overlay))):
		text.append(reward.title)
	return text


func _grade_lines(overlay: Node) -> PackedStringArray:
	var stage: VictoryGradeStage = overlay.call(&"get_grade_stage")
	return stage.get_lines()


func _title_of(overlay: Node) -> String:
	var title: String = overlay.call(&"get_title")
	return title


func _pick_panel(picker: Control) -> ItemPickPanel:
	var panel: ItemPickPanel = picker.call(&"get_pick_panel")
	return panel


func _model_of(overlay: Node) -> CombatResultsModel:
	var model: CombatResultsModel = overlay.call(&"get_model")
	return model


func _primary(overlay: Node) -> Button:
	var button: Button = overlay.call(&"get_primary_button")
	return button


func _grade_stage_of(overlay: Node) -> VictoryGradeStage:
	var stage: VictoryGradeStage = overlay.call(&"get_grade_stage")
	return stage


func _recap(overlay: Node) -> VictoryRecapStage:
	var stage: VictoryRecapStage = overlay.call(&"get_recap_stage")
	return stage


func _rewards(overlay: Node) -> VictoryRewardsStage:
	var stage: VictoryRewardsStage = overlay.call(&"get_rewards_stage")
	return stage


func _overlay_hints(overlay: Node) -> StringName:
	var bar: ControlHintBar = overlay.get_node(^"%ControlHintBar")
	bar.refresh()
	return bar.get_context()


# A pull and release of a joypad trigger or stick axis, pushed to pushed (-1.0 to 1.0).
func _press_axis(axis: JoyAxis, pushed: float = 1.0) -> void:
	for value: float in [pushed, 0.0]:
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.device = 0
		event.axis = axis
		event.axis_value = value
		root.push_input(event, true)


func _hint_context(scene: Node) -> StringName:
	var bar: ControlHintBar = _hint_bar(scene)
	bar.refresh()
	return bar.get_context()


# The hint bar drawing scene's hints: its own, or its screen host's.
func _hint_bar(scene: Node) -> ControlHintBar:
	var own: ControlHintBar = scene.get_node_or_null(^"%ControlHintBar") as ControlHintBar
	if own != null:
		return own
	var host: Node = _host_of(scene)
	if host == null:
		return null
	var slot: Node = host.call(&"get_hint_bar")
	return slot.call(&"get_bar") as ControlHintBar


# The screen host scene is shown in, else null. Untyped: this script is parsed before the
# autoloads the host's scripts name exist.
func _host_of(scene: Node) -> Node:
	var node: Node = scene.get_parent()
	while node != null:
		if node.has_method(&"get_run_bar") and node.has_method(&"get_hint_bar"):
			return node
		node = node.get_parent()
	return null


func _run() -> CampaignRunState:
	var session: CampaignSession = root.get_node(^"CampaignService").get(&"session")
	return null if session == null else session.run


func _router() -> Node:
	return root.get_node(^"SceneRouter")


# Drops the run and its save file, gives the root its size back, and finishes.
func _end() -> void:
	_is_done = true
	OS.remove_logger(_focus_errors)
	var saves: Node = root.get_node(^"SaveService")
	saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	var helper: Node = root.get_node_or_null(HELPER_PATH)
	if helper != null:
		helper.emit_signal(&"device_changed", "keyboard", -1)
	if current_scene != null:
		current_scene.queue_free()
	root.size = _old_root_size
	_finish()


# Keeps every grab_focus error the engine logs while it is added with OS.add_logger: a control
# asked for focus while not inside the tree (BUG-017). The engine may call a logger from any
# thread, so the list is locked.
class FocusErrorCatcher:
	extends Logger

	var _errors: PackedStringArray = []
	var _lock: Mutex = Mutex.new()

	func _log_error(
			function: String,
			file: String,
			line: int,
			code: String,
			rationale: String,
			_is_editor_notified: bool,
			_error_type: int,
			_backtraces: Array[ScriptBacktrace]
	) -> void:
		if function != "grab_focus":
			return
		_lock.lock()
		_errors.append("%s (%s:%d)" % [rationale if not rationale.is_empty() else code, file, line])
		_lock.unlock()

	## Every grab_focus error logged while it was added.
	func get_errors() -> PackedStringArray:
		_lock.lock()
		var copy: PackedStringArray = _errors.duplicate()
		_lock.unlock()
		return copy
