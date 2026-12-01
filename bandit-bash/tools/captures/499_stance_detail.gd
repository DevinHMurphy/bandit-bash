# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_stance_detail.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The unit detail of an upgraded unit, its max Stance row after HP naming the upgrade ("+1
## Archer+"), on a seeded solo run standing in for the run in CampaignService, which saves
## nothing, as 499_sapper_and_sticks' is: its Archer (else its first unit that isn't the commander)
## is upgraded before a Standard combat begins. The run comes back after, so the next group starts
## on the map as 499_sapper_and_sticks left it. Runs after 499_sapper_and_sticks by name, before
## 500.[br]
## Needs: the map, as the Sapper shots leave it (499_sapper_and_sticks).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The unit type upgraded for the shot where the army has one.
const UPGRADED_TYPE: String = "archer"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the Stance detail shot needs the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _detail_shot()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _detail_shot() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var upgraded: UnitInstance = _upgrade_one(staged.run.seat_run(0))
	if upgraded == null:
		fail("the staged army has no unit to upgrade")
		staged.close()
		return
	note("Stance detail: %s staged as upgraded on an unsaved seeded run %X" % [
		upgraded.unit_type_id, RUN_SEED,
	])
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	var battle: CombatEncounter = null if request == null else staged.begin_battle(request)
	if battle == null:
		fail("the staged Standard combat couldn't begin")
		staged.close()
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	if controller.request_unit_detail(upgraded.instance_id):
		await frames(SETTLE_FRAMES)
		await capture("unit_detail_stance_upgraded")
		controller.step_back()
		await frames(SETTLE_FRAMES)
	else:
		fail("the upgraded unit's detail didn't open")
	staged.close()


# Upgrades seat_run's Archer, else its first unit that isn't the commander; that unit, or null.
func _upgrade_one(seat_run: SeatRun) -> UnitInstance:
	var chosen: UnitInstance = null
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id == seat_run.commander_id:
			continue
		if chosen == null or unit.unit_type_id == UPGRADED_TYPE:
			chosen = unit
		if unit.unit_type_id == UPGRADED_TYPE:
			break
	if chosen != null:
		chosen.is_upgraded = true
	return chosen


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_sapper_and_sticks' form).
func _new_solo(run_seed: int) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, run_seed, PackedInt32Array([0])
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 460 and 496-499
# do. False when the map has none.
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
