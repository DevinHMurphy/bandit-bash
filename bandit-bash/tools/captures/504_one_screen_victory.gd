# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     504_one_screen_victory.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The one-screen victory (RF-096) and the events' keywords (BUG-130), each on an unsaved seeded
## solo run standing in for the run in CampaignService, as 503's do: a won Standard combat's
## Results with an army of 8, two of them levelling up, shot as the play runs (the grades
## landing, the bars filling), once a press has ended it (the level chips, Rewards beside the
## report), and with a report card focused by keys; then the Dark Goblet's options, a card focused
## by keys opening its keyword column. Nothing is chosen: a choice is a command, which saves, and
## the staged run has no save (450's chooser and outcome shots show the marked "You chose" line).
## The throwaway run's screen comes back after, as 503 leaves it.[br]
## Needs: the map or the Main Menu, as 503_key_recruit_pick leaves it.

# SceneRouter.Screen.EVENT (the script can't name the autoload; see the base).
const SCREEN_EVENT: int = 13

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The army staged for the report, the units that fill it, and the source they're logged under.
const LARGE_ARMY: int = 8
const FILL_TYPE: String = "archer"
const STAGED_SOURCE: String = "capture"

# How many units level up, from the first, and their award: level 1 at 0 to level 2 at 50.
const LEVELED: int = 2
const LEVEL_UP_XP: int = 150

# Every other unit's award: under a level, so its bar fills part way.
const STEADY_XP: int = 30

# Frames into the play for its shots: the grades landing, then the bars filling.
const LANDING_FRAMES: int = 12
const FILL_FRAMES: int = 45

# The event shot and its option with keywords (MGT and HP).
const DARK_GOBLET: String = "dark_goblet"
const DRINK: int = 0

# The run in CampaignService when the group starts, put back after each staged one.
var _shot_run: CampaignSession = null
var _catalog: EffectCatalog.Index = null


func run() -> bool:
	_shot_run = campaign()
	_catalog = EffectCatalog.index()
	var home: int = _home_screen()
	if router_screen() != home:
		fail("the one-screen victory shots need the map or the Main Menu (screen %d)" % [
			router_screen(),
		])
		return true
	await _victory_shots()
	await _event_shots()
	return router_screen() == home


# Results with an army of 8: the play running, ended, and a report card focused by keys.
func _victory_shots() -> void:
	var staged: CampaignSession = _new_solo()
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		await _back_home(staged)
		return
	if not _stage_results(staged):
		await _back_home(staged)
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(LANDING_FRAMES)
	var overlay: VictoryOverlay = scene().call(&"get_overlay") if scene() != null else null
	if overlay == null:
		fail("the Results screen shows no victory sequence")
		await _back_home(staged)
		return
	await capture("victory_8_grades_landing")
	await frames(FILL_FRAMES)
	await capture("victory_8_filling")
	overlay.skip()
	await frames(SETTLE_FRAMES)
	await fade_capture("victory_8_rewards")
	var rows: Array[RewardRow] = overlay.get_rewards_stage().get_rows()
	if rows.is_empty():
		fail("the staged Results list no reward")
	else:
		rows[0].grab_focus()
		_press_key(KEY_LEFT)
		await frames(SETTLE_FRAMES)
		await capture("victory_8_report_focus")
	await _back_home(staged)


# The Dark Goblet's options with Drink Deep's keyword column.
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
	var panel: EventPanel = scene().call(&"get_panel")
	panel.get_cards()[DRINK].grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("event_keywords_focus")
	await _back_home(staged)


# The throwaway run back in CampaignService and its screen shown; staged closed once the screen
# holding a link to it is gone.
func _back_home(staged: CampaignSession) -> void:
	node(^"CampaignService").set(&"session", _shot_run)
	node(^"SceneRouter").call(&"goto_screen", _home_screen())
	await frames(SETTLE_FRAMES)
	if staged != null:
		staged.close()


# The map while the throwaway run lasts, else the Main Menu (503's _home_screen).
func _home_screen() -> int:
	if _shot_run != null and _shot_run.run != null:
		return SCREEN_MAP
	return SCREEN_MAIN_MENU


# The army grown to LARGE_ARMY and a won combat's report: every unit fought and earned XP, the
# first LEVELED reaching level 2; a weapon pick open. False, with a FAIL line, when it can't be.
func _stage_results(staged: CampaignSession) -> bool:
	var seat_run: SeatRun = staged.run.seat_run(0)
	var grow: int = LARGE_ARMY - RunOperations.max_army_size(seat_run, _catalog)
	if grow > 0:
		RunOperations.grow_army(staged.run, 0, grow, _catalog, STAGED_SOURCE, STAGED_SOURCE)
	while seat_run.army.size() < LARGE_ARMY:
		var joining: RecruitOffer = RecruitOffer.make(_catalog, FILL_TYPE, "", 1, staged.ids)
		if joining == null:
			fail("no %s to fill the army with" % [FILL_TYPE])
			return false
		RunOperations.recruit(staged.run, 0, joining, STAGED_SOURCE)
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
		award.is_standout = i == 0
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
	note("one-screen victory: an unsaved seeded run %X, an army of %d, %d levelling up" % [
		RUN_SEED, seat_run.army.size(), LEVELED,
	])
	return true


# Puts staged inside a floor 1 node made an Unknown one rolled as an event, and opens event there
# from a pool of it alone (499_zzzzzzz_event_states' form). Returns whether it opened.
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
	note("event keywords: %s open on an unsaved seeded run %X" % [event.id, RUN_SEED])
	return true


# A new solo run on RUN_SEED, as CampaignService builds one, its starting offer gone (503's form).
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


# Puts run inside the first node of type reached from floor 1, breadth first (503's form). False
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
