# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_profile_icons.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The weapon profile icons (WeaponTypes) on a seeded solo run standing in for the run in
## CampaignService, which saves nothing, as 499_stance_detail stages it: a Standard combat begun,
## the cursor on a player unit (the tokens' tabs and the HUD unit panel's weapon line), then on an
## enemy, the player unit's detail (its gear cards), and the pause menu's board key (the profile
## tiles). Each shot names its unit's held profile in a NOTE. The run comes back after, so the group
## ends on the map. Runs after 499_zzzzzzzzzz_armory_guildhall by name, before
## 499_zzzzzzzzzz_unit_detail.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the profile icon shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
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
	var session: CombatSession = battle.get_session(0)
	var player: String = first_player(session)
	var enemies: PackedStringArray = session.state.units_of(CombatFact.CombatSide.ENEMY)
	await _hover_shot(controller, session, player, "profile_icons_player_panel")
	if not enemies.is_empty():
		await _hover_shot(controller, session, enemies[0], "profile_icons_enemy_panel")
	if controller.request_unit_detail(player):
		await frames(SETTLE_FRAMES)
		await capture("profile_icons_gear_cards")
		controller.step_back()
		await frames(SETTLE_FRAMES)
	else:
		fail("the player unit's detail didn't open")
	var pause: Node = scene().get_node(^"PauseMenu")
	pause.call(&"open")
	pause.call(&"open_board_key")
	await frames(SETTLE_FRAMES)
	if not pause.call(&"is_board_key_open"):
		fail("the pause menu's board key didn't open")
	await capture("profile_icons_board_key")
	pause.call(&"close")
	await frames(SETTLE_FRAMES)
	staged.close()


# The cursor on unit_id's tile, so the HUD's unit panel shows it, noted with its held profile.
func _hover_shot(
		controller: BattleController, session: CombatSession, unit_id: String, shot: String
) -> void:
	var tile: Vector2i = session.state.tile_of(unit_id)
	if not controller.move_cursor(tile):
		fail("the cursor couldn't reach %s" % [unit_id])
		return
	var held: WeaponProfile.Profile = session.state.weapon_profile_of(
			session.state.equipped_weapon_id(unit_id)
	)
	note("%s: %s holds a %s weapon" % [shot, unit_id, WeaponProfile.name_of(held)])
	await frames(SETTLE_FRAMES)
	await capture(shot)


# A new seeded solo run on the Mercenary faction, its starting offer cleared; null if it fails.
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 499_stance_detail
# does. False when the map has none.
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
