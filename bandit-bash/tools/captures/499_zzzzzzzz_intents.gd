# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzz_intents.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The intents on the December 6 frame (CIntents, CIntentIcons; RF-081, feature 19), on a seeded
## solo run's Standard combat standing in for the run in CampaignService, as 498's does, which
## saves nothing: the chips and numbered lines with no description; a chip pointed at; the
## description opened by intent_info with the cursor on an enemy, its hint on the bar; a move
## preview's chips, one changed; then, staged on the display over the first enemy, a Use object's
## description led by the chest, the darkness's rule, and a singing enemy on each top-row corner
## (BUG-106: chip and song dot inside the map); and every token's item slots shown beside the
## chips. The phase banner is hidden, as it covers the top row; staged shots are noted. The run
## comes back after, on its map, so 500 starts as before.
## Runs after the 499_zzzzzzz_ groups by name.[br]
## Needs: the map, as 499_zzzzzzz_event_states leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The staged song, and the darkness's rule as the enemy AI words it.
const SONG: String = "War Song"
const DARKNESS_RULE: String = "Nearest foe"

const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the intent shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _intent_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _intent_shots() -> void:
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
	# The phase start's banner covers the map's top row, where the enemies' chips stand.
	(scene().call(&"get_hud") as BattleHud).get_phase_banner().visible = false
	note("intent shots: the phase banner hidden, as it covers the top row")
	var session: CombatSession = view.get_session()
	if session.intents == null or session.intents.enemies.is_empty():
		fail("the staged battle plans no intents")
		staged.close()
		return
	await _live_shots(session, view, controller)
	await _staged_shots(session, view, controller)
	staged.close()


# The session's own intents: none pointed at, one pointed at, one opened by intent_info, then a
# move preview's.
func _live_shots(session: CombatSession, view: BattleView, controller: BattleController) -> void:
	var display: IntentDisplay = controller.intent_display
	var enemies: Array[EnemyIntent] = session.intents.enemies
	var first: String = enemies[0].unit_id
	var second: String = enemies[mini(1, enemies.size() - 1)].unit_id
	controller.move_cursor(_empty_tile(session))
	await frames(SETTLE_FRAMES)
	await capture("intents_chips")
	display.point_at(first)
	await frames(SETTLE_FRAMES)
	await capture("intents_pointed")
	display.point_at("")
	controller.move_cursor(session.state.tile_of(second))
	controller.toggle_intent_info()
	await frames(SETTLE_FRAMES)
	await capture("intents_info_toggled")
	controller.toggle_intent_info()
	# Off every enemy, so every preview line shows, not only the cursor's enemy's.
	controller.move_cursor(_empty_tile(session))
	var changed: PackedStringArray = [first]
	note("intents_preview: the session's intents drawn as a move preview's, %s's changed" % [
		BattleText.name_of(session, first),
	])
	display.show_intents(
			IntentViewModel.build(session, session.intents, true, changed), view.tile_to_position
	)
	await frames(SETTLE_FRAMES)
	await capture("intents_preview")
	controller.move_cursor(_empty_tile(session))
	await frames(SETTLE_FRAMES)


# The display staged over the first enemy: a Use object, the darkness's rule, a singing enemy on
# each top-row corner, then the session's intents with every token's item slots shown.
func _staged_shots(session: CombatSession, view: BattleView, controller: BattleController) -> void:
	var display: IntentDisplay = controller.intent_display
	var actor: String = session.intents.enemies[0].unit_id
	var model: IntentViewModel = IntentViewModel.build(session, session.intents, false)
	var entry: IntentViewModel.Entry = model.entry_of(actor)
	note("intents_use_object, intents_darkness_rule, intents_song_*: staged on %s's entry" % [
		BattleText.name_of(session, actor),
	])
	entry.kind = EnemyIntent.Kind.USE_OBJECT
	entry.action_line = "Loot the chest"
	entry.object_kind = MapLayout.ObjectKind.CHEST
	display.show_intents(model, view.tile_to_position)
	display.point_at(actor)
	await frames(SETTLE_FRAMES)
	await capture("intents_use_object")
	entry.kind = EnemyIntent.Kind.ATTACK
	entry.object_kind = IntentViewModel.NO_OBJECT
	entry.action_line = IntentViewModel.ATTACK_LINE % [
		BattleText.name_of(session, session.state.units_of(PLAYER)[0]),
	]
	entry.rule_text = DARKNESS_RULE
	entry.rule_id = ContentIds.TARGET_NEAREST_FOE
	entry.is_darkness_rule = true
	display.show_intents(model, view.tile_to_position)
	display.point_at(actor)
	await frames(SETTLE_FRAMES)
	await capture("intents_darkness_rule")
	display.point_at("")
	var rect: Rect2i = session.layout.get_rect()
	var corners: Dictionary[String, Vector2i] = {
		"top_left": rect.position,
		"top_right": Vector2i(rect.end.x - 1, rect.position.y),
	}
	for corner: String in corners:
		var sung: IntentViewModel = IntentViewModel.new()
		var singer: IntentViewModel.Entry = model.entry_of(actor)
		singer.enemy_tile = corners[corner]
		singer.buff_name = SONG
		singer.song_line = IntentViewModel.SONG_LINE % [SONG]
		sung.entries.append(singer)
		display.show_intents(sung, view.tile_to_position)
		await frames(SETTLE_FRAMES)
		await capture("intents_song_%s" % [corner])
	var layer: UnitInfoLayer = view.get_info_layer()
	var was_shown: bool = layer.is_items_shown()
	layer.set_items_shown(true)
	display.show_intents(
			IntentViewModel.build(session, session.intents, false), view.tile_to_position
	)
	await frames(SETTLE_FRAMES)
	await capture("intents_item_slots")
	layer.set_items_shown(was_shown)
	await frames(SETTLE_FRAMES)


# A tile on the map with no unit on it.
static func _empty_tile(session: CombatSession) -> Vector2i:
	var rect: Rect2i = session.layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var tile: Vector2i = Vector2i(x, y)
			if session.state.occupant_at(tile).is_empty():
				return tile
	return rect.position


# A solo session seeded run_seed with a fresh run, its starting offers skipped, as 498's.
static func _new_solo(run_seed: int) -> CampaignSession:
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 498 does. False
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
