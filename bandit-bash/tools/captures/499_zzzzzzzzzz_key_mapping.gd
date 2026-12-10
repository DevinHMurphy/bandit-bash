# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_key_mapping.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## Combat options' Key mapping tab (CCombatOptionsKeys), on a seeded solo run's Standard combat
## standing in for the run in CampaignService, as 499_zzzzzzzzz_battle_options' does, which saves
## nothing: the tab on Keyboard and on Controller, a row listening, End Turn moved onto G swapping
## with Find objective, and the Reset question. Every change stays in Combat options' copy, which
## closing the menu drops. Then End Turn on G and Attack on B are applied, as Apply would save
## them in the throwaway save file, for the battle's hint bar and a unit's menu letters; the
## defaults are saved back after. The run comes back after, on its map. Runs after
## 499_zzzzzzzzzz_forecast by name, before 499_zzzzzzzzzz_motion.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the key mapping shots need the map (screen %d)" % [router_screen()])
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
	await _key_shots()
	await _rebound_shots(view.get_session(), controller)
	staged.close()


# The tab on each family, a row listening, a swap and the Reset question; the menu closes after,
# dropping the copy they changed.
func _key_shots() -> void:
	var pause: Node = scene().get_node(^"PauseMenu")
	pause.call(&"open")
	await frames(SETTLE_FRAMES)
	pause.call(&"open_combat_options")
	await frames(SETTLE_FRAMES)
	var options: CombatOptions = pause.call(&"get_combat_options")
	if options == null or not pause.call(&"is_combat_options_open"):
		fail("the pause menu's Combat options didn't open")
		pause.call(&"close")
		return
	options.get_tab_strip().step(1)
	await frames(SETTLE_FRAMES)
	var page: KeyMappingPage = options.get_key_page()
	if not page.is_visible_in_tree():
		fail("the Key mapping tab didn't show")
	await capture("key_mapping_keyboard")
	page.set_family(KeyBindings.Family.CONTROLLER)
	page.focus_first()
	await frames(SETTLE_FRAMES)
	await capture("key_mapping_controller")
	page.set_family(KeyBindings.Family.KEYBOARD)
	var attack: KeyRebindRow = page.get_row(&"menu_attack")
	attack.grab_focus()
	page.start_listening(attack)
	await frames(SETTLE_FRAMES)
	if not page.is_listening():
		fail("Attack's row didn't listen")
	await capture("key_mapping_listen")
	page.cancel_listening()
	var end_turn: KeyRebindRow = page.get_row(&"end_turn")
	end_turn.grab_focus()
	page.start_listening(end_turn)
	await frames(1)
	_press_key(KEY_G)
	await frames(SETTLE_FRAMES)
	if not options.get_status_text().begins_with("End turn is now G;"):
		fail("End Turn onto G didn't swap: '%s'" % [options.get_status_text()])
	note("key_mapping_swap: End Turn moved onto G, unapplied; motion instant, so no flash shows")
	await capture("key_mapping_swap")
	options.get_reset_button().grab_focus()
	page.ask_reset()
	await frames(SETTLE_FRAMES)
	if not page.is_asking():
		fail("the Reset question didn't open")
	await capture("key_mapping_reset")
	page.get_reset_dialog().get_cancel_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	pause.call(&"close")
	await frames(SETTLE_FRAMES)


# End Turn on G and Attack on B saved as Apply saves them: the hint bar's End turn, then the first
# acting unit's menu letters; the defaults saved back after.
func _rebound_shots(session: CombatSession, controller: BattleController) -> void:
	var saves: Node = node(^"SaveService")
	var rebound: SettingsData = (saves.get(&"settings") as SettingsData).copy()
	rebound.keyboard_bindings = {&"end_turn": "key:G", &"menu_attack": "key:B"}
	if saves.call(&"save_settings", rebound) != OK:
		fail("the rebound settings couldn't be saved")
		return
	await frames(SETTLE_FRAMES)
	var hints: ControlHintBar = (scene().call(&"get_hud") as BattleHud).hint_bar
	if hints == null or not hints.get_text().contains("G End turn"):
		fail("the hint bar doesn't show End turn on G")
	await capture("key_mapping_rebound_hints")
	var unit_id: String = TurnInputModel.acting_units(session, 0)[0]
	var tile: Vector2i = session.state.tile_of(unit_id)
	controller.move_cursor(tile)
	controller.confirm_tile(tile)
	controller.confirm_tile(tile)
	await frames(SETTLE_FRAMES)
	await capture("key_mapping_rebound_menu")
	while controller.step_back():
		pass
	var restored: SettingsData = (saves.get(&"settings") as SettingsData).copy()
	restored.keyboard_bindings.clear()
	saves.call(&"save_settings", restored)
	await frames(SETTLE_FRAMES)


# A press and release of key on the window, as a player's.
func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		tree.root.push_input(event)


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
