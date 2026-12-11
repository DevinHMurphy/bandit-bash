# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     505_search_picks.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The map-search picks (RF-089, BUG-125) on an unsaved seeded solo run standing in for the run in
## CampaignService, as 503's and 504's do: a won Standard combat's Results with its item pick and
## a weapon rack's and a house's search picks rolled as the battle's end rolls them; Rewards
## listing each row named for its source, then the rack's and the house's pickers, each with its
## first card focused as it opens. Nothing is taken: a take is a command, which saves, and the staged
## run has no save. The throwaway run's screen comes back after, as 504 leaves it.[br]
## Needs: the map or the Main Menu, as 504_one_screen_victory leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The seed of the staged picks' stream; any fixed value keeps the shots the same run to run.
const PICK_SEED: int = 0x5EA2C

# The throwaway run, put back in CampaignService after the shots.
var _shot_run: CampaignSession = null


func run() -> bool:
	_shot_run = campaign()
	var home: int = _home_screen()
	if router_screen() != home:
		fail("the search pick shots need the map or the Main Menu (screen %d)" % [router_screen()])
		return true
	await _search_shots()
	return router_screen() == home


# Rewards with the item pick and two search picks, then each search pick's picker.
func _search_shots() -> void:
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
	await frames(SETTLE_FRAMES)
	var overlay: VictoryOverlay = scene().call(&"get_overlay") if scene() != null else null
	if overlay == null:
		fail("the Results screen shows no victory sequence")
		await _back_home(staged)
		return
	# A press ends the play on Rewards.
	overlay.skip()
	await frames(SETTLE_FRAMES)
	await fade_capture("search_pick_rewards")
	for source: SearchPick.Source in [SearchPick.Source.WEAPON_RACK, SearchPick.Source.HOUSE]:
		await _picker_shot(overlay, source)
	await _back_home(staged)


# Opens the Rewards row of source's search pick, shoots its picker with the first card focused,
# and backs out.
func _picker_shot(overlay: VictoryOverlay, source: SearchPick.Source) -> void:
	var source_id: String = SearchPick.SOURCE_IDS[source]
	var row: RewardRow = null
	for each: RewardRow in overlay.get_rewards_stage().get_rows():
		var reward: SearchPickReward = each.get_reward() as SearchPickReward
		if reward != null and reward.source == source:
			row = each
	if row == null:
		fail("the Rewards list no %s search pick" % [source_id])
		return
	row.pressed.emit()
	await frames(SETTLE_FRAMES)
	var picker: ItemRewardPicker = overlay.get_picker() as ItemRewardPicker
	if picker == null:
		fail("the %s search pick's row opened no item picker" % [source_id])
		return
	await fade_capture("search_pick_%s" % [source_id])
	picker.get_back_button().pressed.emit()
	await frames(SETTLE_FRAMES)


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


# A won Standard combat's report, its item pick, and a rack's and a house's search picks for the
# first weapon an army unit wields and the first consumable a house holds, all rolled from one
# PICK_SEED stream. False, with a FAIL line, when the catalog lacks either.
func _stage_results(staged: CampaignSession) -> bool:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var rules: CombatRewardRules = CombatRewardRules.load_default()
	var seat_run: SeatRun = staged.run.seat_run(0)
	var weapon_id: String = ""
	for weapon: ItemDefinition in SearchPick.candidates_for(
			SearchPick.Source.WEAPON_RACK, catalog
	):
		if weapon_id.is_empty() and not ItemUsableBy.wielders(weapon, seat_run, catalog).is_empty():
			weapon_id = weapon.id
	var houses: Array[ItemDefinition] = SearchPick.candidates_for(SearchPick.Source.HOUSE, catalog)
	if weapon_id.is_empty() or houses.is_empty() or rules == null:
		fail("the catalog has no weapon the army wields or no house consumable to stage")
		return false
	staged.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var stream: RngStream = RngStream.new(PICK_SEED)
	var standard: CombatMapDefinition.CombatType = CombatMapDefinition.CombatType.STANDARD
	var item_pick: ItemPick = ItemPick.roll(stream, standard, seat_run, rules, catalog, staged.ids)
	if item_pick != null:
		item_pick.store(seat_run)
	var picks: Array[SearchPick] = []
	for found: Array in [
		[weapon_id, SearchPick.Source.WEAPON_RACK], [houses[0].id, SearchPick.Source.HOUSE],
	]:
		var search: SearchPick = SearchPick.roll(
				stream, found[0] as String, found[1] as SearchPick.Source, standard, seat_run,
				rules, catalog, staged.ids
		)
		if search != null:
			picks.append(search)
	SearchPick.store_all(seat_run, picks)
	note("search pick shots: an unsaved seeded run %X, a rack's %s and a house's %s" % [
		RUN_SEED, weapon_id, houses[0].id,
	])
	return picks.size() == 2


# A new solo run on RUN_SEED, as CampaignService builds one, its starting offer gone (503's).
func _new_solo() -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, RUN_SEED, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			EffectCatalog.index(),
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


# Puts run inside the first node of type reached from floor 1, breadth first (503's).
static func _stage_node(run: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
	var routes: Array[PackedInt32Array] = []
	for start: int in run.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run.graph.type_of(last) == type:
			run.visited = route
			run.floor_number = route.size()
			run.node = last
			run.flow.stage = RunFlow.Stage.NODE
			return true
		for child: int in run.graph.children_of(last):
			var longer: PackedInt32Array = route.duplicate()
			longer.append(child)
			routes.append(longer)
	return false
