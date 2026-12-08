# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzz_battle_options.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The battle's pause and its options (CPause, CCombatOptions, CBanners; feature 12), on a seeded
## solo run's Standard combat standing in for the run in CampaignService, as 499_zzzzzzzz_intents'
## does, which saves nothing: the pause menu in the battle's look; Combat options at its top and
## scrolled to its Battle rows; the co-op host's Save & Quit question at 520 (staged as a host,
## noted); the all-controls overlay; then each phase and result banner held. The run comes back
## after, on its map. Runs after 499_zzzzzzzz_treasure_camp by name, before
## 499_zzzzzzzzz_menu_gaps.[br]
## Needs: the map, as 499_zzzzzzzz_treasure_camp leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# PauseMenu.Role's HOST: the menu's script names autoloads, so the group can't name it.
const ROLE_HOST: int = 1

# How long a banner plays before its shot: past its 250 ms rise, inside its 900 ms hold.
# Units: seconds of real time.
const BANNER_WAIT: float = 0.5


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the battle options shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _battle_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _battle_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("the staged battle couldn't begin")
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
	var banner: PhaseBanner = (scene().call(&"get_hud") as BattleHud).get_phase_banner()
	banner.visible = false
	await _pause_shots()
	await _overlay_shot()
	await _banner_shots(banner)
	staged.close()


# The pause menu in the battle's look, Combat options at its top and at its foot, and a host's
# question.
func _pause_shots() -> void:
	var pause: Node = scene().get_node(^"PauseMenu")
	pause.call(&"open")
	await frames(SETTLE_FRAMES)
	await capture("battle_options_pause")
	pause.call(&"open_combat_options")
	await frames(SETTLE_FRAMES)
	if not pause.call(&"is_combat_options_open"):
		fail("the pause menu's Combat options didn't open")
	await capture("battle_options_general")
	var options: Control = pause.call(&"get_combat_options")
	var scroll: ScrollContainer = options.get_node(^"%Scroll")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await frames(SETTLE_FRAMES)
	await capture("battle_options_general_battle")
	pause.call(&"close")
	await frames(SETTLE_FRAMES)
	note("battle_options_host_question: the solo menu opened as a co-op host for its question")
	pause.call(&"open_as", ROLE_HOST)
	await frames(SETTLE_FRAMES)
	var save_quit: Button = pause.get_node(^"%SaveQuitButton")
	save_quit.pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("battle_options_host_question")
	pause.call(&"close")
	await frames(SETTLE_FRAMES)


# The all-controls overlay, as F1 opens it.
func _overlay_shot() -> void:
	var overlay: Node = scene().get_node(^"AllControls")
	overlay.call(&"open")
	await frames(SETTLE_FRAMES)
	if not overlay.call(&"is_open"):
		fail("the all-controls overlay didn't open")
	await capture("battle_options_all_controls")
	overlay.call(&"close")
	await frames(SETTLE_FRAMES)


# Each banner held past its rise: the player's and enemy's phases, the Darkness, Victory, Defeat.
# Motion's instant, which the captures keep on, is off meanwhile, or a phase's banner would end
# before its shot.
func _banner_shots(banner: PhaseBanner) -> void:
	note("battle_options_banner_*: each banner shown on the staged board, none played; motion on")
	var motion: Node = node(^"Motion")
	motion.set(&"instant", false)
	var shows: Dictionary[String, Callable] = {
		"player": banner.show_phase.bind(PLAYER, 2),
		"enemy": banner.show_phase.bind(ENEMY, 2),
		"darkness": banner.show_darkness,
		"victory": banner.show_result.bind(true),
		"defeat": banner.show_result.bind(false),
	}
	for kind: String in shows:
		shows[kind].call()
		await tree.create_timer(BANNER_WAIT).timeout
		await capture("battle_options_banner_%s" % [kind])
	motion.set(&"instant", true)
	banner.visible = false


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


# Puts run inside the first node of type reached from floor 1, breadth first, as 497 does. False
# when the map has none.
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
