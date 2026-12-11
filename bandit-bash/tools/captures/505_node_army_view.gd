# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     505_node_army_view.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The level-up line's growth % (RF-086) and the army view on the results, Treasure and the event
## screen (RF-098), each on an unsaved seeded solo run standing in for the run in CampaignService,
## as 504's do: a won Standard combat's Rewards with two units levelling up (their gains with
## growth %), the army view open over it by U and a unit's Details over that; the Treasure chest
## with its Army button, then the view open; the Dark Goblet's options with Army, then the view
## open. Nothing is sent through the service: the staged chest is rolled on the staged run itself,
## and the view only opens. The throwaway run's screen comes back after, as 504 leaves it.[br]
## Needs: the map or the Main Menu, as 504_one_screen_victory leaves it.

# SceneRouter.Screen values the script can't name (see the base).
const SCREEN_EVENT: int = 13
const SCREEN_TREASURE: int = 14

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# How many units level up, from the first, and their award: a level's worth and a little.
const LEVELED: int = 2
const LEVEL_UP_XP: int = 150

# Every other unit's award: under a level.
const STEADY_XP: int = 30

const DARK_GOBLET: String = "dark_goblet"

# The run in CampaignService when the group starts, put back after each staged one.
var _shot_run: CampaignSession = null
var _catalog: EffectCatalog.Index = null


func run() -> bool:
	_shot_run = campaign()
	_catalog = EffectCatalog.index()
	var home: int = _home_screen()
	if router_screen() != home:
		fail("the army view shots need the map or the Main Menu (screen %d)" % [router_screen()])
		return true
	await _results_shots()
	await _treasure_shots()
	await _event_shots()
	return router_screen() == home


# Rewards with two level-ups' growth %, then the army view over them and a unit's Details.
func _results_shots() -> void:
	var staged: CampaignSession = _new_solo()
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		await _back_home(staged)
		return
	_stage_results(staged)
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	var overlay: VictoryOverlay = scene().call(&"get_overlay") if scene() != null else null
	if overlay == null:
		fail("the Results screen shows no victory sequence")
		await _back_home(staged)
		return
	overlay.skip()
	await frames(SETTLE_FRAMES)
	await fade_capture("victory_growth_rewards")
	_press_key(KEY_U)
	await frames(SETTLE_FRAMES)
	var army: ArmyView = overlay.get_army_view()
	if not army.visible:
		fail("U didn't open the army view over the Results")
		await _back_home(staged)
		return
	await capture("victory_army_view")
	army.open_detail(staged.run.seat_run(0).army[0].instance_id)
	await frames(SETTLE_FRAMES)
	await capture("victory_army_detail")
	army.close_detail()
	army.close()
	await frames(SETTLE_FRAMES)
	await _back_home(staged)


# The shut chest with Army in its buttons, then the view open over it.
func _treasure_shots() -> void:
	var staged: CampaignSession = _new_solo()
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.TREASURE):
		fail("the staged solo run couldn't reach a Treasure node")
		await _back_home(staged)
		return
	var rolled: CampaignBatch = staged.submit(OpenTreasureCommand.for_session(staged))
	if rolled == null or rolled.is_rejected():
		fail("the staged chest wasn't rolled")
		await _back_home(staged)
		return
	note("node army view: an unsaved seeded run %X at a Treasure node, its chest rolled" % [
		RUN_SEED,
	])
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_TREASURE)
	await frames(SETTLE_FRAMES)
	await capture("treasure_army_button")
	await _open_army_shot("treasure_army_view")
	await _back_home(staged)


# The Dark Goblet's options with Army beside them, then the view open over them.
func _event_shots() -> void:
	var goblet: EventDefinition = EventPool.load_default().event(DARK_GOBLET)
	var staged: CampaignSession = _new_solo()
	if goblet == null or staged == null or not _stage_event(staged, goblet):
		fail("the Dark Goblet couldn't be opened on a staged run")
		await _back_home(staged)
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_EVENT)
	await frames(SETTLE_FRAMES)
	await capture("event_army_button")
	await _open_army_shot("event_army_view")
	await _back_home(staged)


# U on the shown screen, a shot of its army view, then Esc.
func _open_army_shot(shot_name: String) -> void:
	_press_key(KEY_U)
	await frames(SETTLE_FRAMES)
	var army: ArmyView = scene().call(&"get_army_view") if scene() != null else null
	if army == null or not army.visible:
		fail("U didn't open the army view for %s" % [shot_name])
		return
	await capture(shot_name)
	_press_key(KEY_ESCAPE)
	await frames(SETTLE_FRAMES)


# The throwaway run back in CampaignService and its screen shown; staged closed once the screen
# holding a link to it is gone.
func _back_home(staged: CampaignSession) -> void:
	node(^"CampaignService").set(&"session", _shot_run)
	node(^"SceneRouter").call(&"goto_screen", _home_screen())
	await frames(SETTLE_FRAMES)
	if staged != null:
		staged.close()


# The map while the throwaway run lasts, else the Main Menu (504's _home_screen).
func _home_screen() -> int:
	if _shot_run != null and _shot_run.run != null:
		return SCREEN_MAP
	return SCREEN_MAIN_MENU


# A won combat's report: every unit earned XP, the first LEVELED reaching level 2 with HP and MGT;
# a weapon pick open.
func _stage_results(staged: CampaignSession) -> void:
	var seat_run: SeatRun = staged.run.seat_run(0)
	staged.run.flow.stage = RunFlow.Stage.RESULTS
	var xp: Array = []
	var level_ups: Array = []
	var stats: Dictionary = {}
	for i: int in seat_run.army.size():
		var unit: UnitInstance = seat_run.army[i]
		var award: XpAward = XpAward.new()
		award.unit_id = unit.instance_id
		award.total = LEVEL_UP_XP if i < LEVELED else STEADY_XP
		award.shared = award.total
		unit.level = 2 if i < LEVELED else 1
		unit.xp = LEVEL_UP_XP - 100 if i < LEVELED else STEADY_XP
		xp.append(award.capture())
		if i < LEVELED:
			var reached: LevelUp = LevelUp.new()
			reached.unit_id = unit.instance_id
			reached.level = 2
			reached.gains = {CombatValue.Stat.HP: 1, CombatValue.Stat.MGT: 1}
			level_ups.append(reached.capture())
		stats[unit.instance_id] = {
			"kills": i % 3, "damage_dealt": 4 + i * 2, "damage_taken": 3 + i, "healed": 0,
		}
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": xp, "level_ups": level_ups, "stats": stats,
	}
	var pick: ItemPick = ItemPick.new()
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.WEAPON, _catalog).slice(0, 3):
		pick.offers.append(ItemPick.Offer.new(item.id, staged.ids.next_item_id(item.display_name)))
	pick.store(seat_run)
	note("node army view: Results on an unsaved seeded run %X, %d levelling up" % [
		RUN_SEED, LEVELED,
	])


# Puts staged inside a floor 1 node made an Unknown one rolled as an event, and opens event there
# from a pool of it alone (504's form). Returns whether it opened.
func _stage_event(staged: CampaignSession, event: EventDefinition) -> bool:
	var run_state: CampaignRunState = staged.run
	var first: int = run_state.graph.nodes_on_floor(1)[0]
	run_state.graph.set_node_type(first, CampaignGraph.NodeType.UNKNOWN)
	run_state.visited.append(first)
	run_state.floor_number = run_state.visited.size()
	run_state.node = first
	run_state.flow.stage = RunFlow.Stage.NODE
	run_state.flow.unknown = UnknownResolution.EVENT
	var batch: CampaignBatch = staged.submit(EventNode.open(
			staged, EventPool.new([event]), _catalog, CombatRewardRules.load_default()
	))
	if batch == null or batch.is_rejected():
		fail("%s didn't open: %s" % [
			event.id, "no batch" if batch == null else batch.rejected_reason,
		])
		return false
	note("node army view: %s open on an unsaved seeded run %X" % [event.id, RUN_SEED])
	return true


# A new solo run on RUN_SEED, as CampaignService builds one, its starting offer gone (504's form).
func _new_solo() -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, RUN_SEED, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			_catalog,
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		made.close()
		return null
	made.run = start.run
	made.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts run inside the first node of type reached from floor 1, breadth first (504's form). False
# when the map has none.
static func _stage_node(run_state: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
	var routes: Array[PackedInt32Array] = []
	for start: int in run_state.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run_state.graph.type_of(last) == type:
			run_state.visited = route
			run_state.floor_number = route.size()
			run_state.node = last
			run_state.flow.stage = RunFlow.Stage.NODE
			return true
		for child: int in run_state.graph.children_of(last):
			var longer: PackedInt32Array = route.duplicate()
			longer.append(child)
			routes.append(longer)
	return false


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		tree.root.push_input(event, true)
