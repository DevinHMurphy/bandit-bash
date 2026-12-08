# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     496_playtest_ui_fixes.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The playtest UI fixes, each staged on a seeded solo run standing in for the run in
## CampaignService, as 489's co-op battle is, which saves nothing: the starting heirloom offer with
## a card's keyword tags open under it by key focus, on the first and the middle card (each from a
## seed whose offer has a keyworded card there), and by a mouse hover; unit detail over the
## opening swap, for a player unit, a picked unit's candidate and an enemy; then the battle
## started, each enemy's chip pointed at, and one intent of every kind the enemy AI makes staged on
## the intent display against the battle's own units and objects, its chip pointed at. The run
## comes back after, so 500 starts on the map as 495 left it.[br]
## Needs: the map, as the co-op waiting UI shots leave it (495_coop_ready_ui).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# Seeds searched, from RUN_SEED, for an offer with a keyworded card in a given place. Only one
# starting heirloom's text has a keyword, so no offer has two keyworded cards.
const OFFER_SEEDS: int = 300

# The cards whose tags are shot: the first and the middle of the row.
const TAGGED_PLACES: Array[int] = [0, 1]

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the playtest fix shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _tag_shots(solo)
	node(^"CampaignService").set(&"session", solo)
	await _battle_shots(solo)
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# For the first and the middle card in turn, the starting heirloom offer of a seed whose card in
# that place carries keywords, the card focused by key, its tags open under it; after the first,
# a mouse hover on a keyword of that card.
func _tag_shots(solo: CampaignSession) -> void:
	for place: int in TAGGED_PLACES:
		var staged: CampaignSession = null
		var run_seed: int = RUN_SEED
		for offset: int in OFFER_SEEDS:
			var made: CampaignSession = _new_solo(RUN_SEED + offset, true)
			if made != null and _offer_keyworded(made, [place]):
				staged = made
				run_seed = RUN_SEED + offset
				break
			if made != null:
				made.close()
		var where: String = "first" if place == 0 else "middle"
		if staged == null:
			fail("no seed's starting offer has keywords on its %s card" % [where])
			continue
		note("starting_heirloom_tags_%s: seed %X's offer, unsaved, its %s card focused by key" % [
			where, run_seed, where,
		])
		await _tag_shot(solo, staged, place, where)


# staged's starting offer opened, its card at place focused and shot; when place is the first, a
# mouse hover on that card's first keyword too. Closes staged and puts solo back.
func _tag_shot(solo: CampaignSession, staged: CampaignSession, place: int, where: String) -> void:
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_STARTING_HEIRLOOM)
	await frames(SETTLE_FRAMES)
	if router_screen() != SCREEN_STARTING_HEIRLOOM:
		fail("the staged offer opened screen %d" % [router_screen()])
		node(^"CampaignService").set(&"session", solo)
		staged.close()
		return
	var view: StartingOfferView = scene().call(&"get_view")
	var cards: Array[Button] = view.get_cards()
	cards[place].grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("starting_heirloom_tags_%s" % [where])
	if place == 0:
		cards[place].release_focus()
		var text: EffectText = _first_keyworded_text(cards[place])
		if text != null:
			text.meta_hover_started.emit(text.get_keyword_ids()[0])
			await frames(SETTLE_FRAMES)
			await capture("starting_heirloom_tags_hovered")
			text.meta_hover_ended.emit(text.get_keyword_ids()[0])
	node(^"CampaignService").set(&"session", solo)
	staged.close()


# A solo battle before Start: unit detail over the swap window, then the battle started and the
# hover text of every enemy and of one staged intent of each kind.
func _battle_shots(solo: CampaignSession) -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED, false)
	if staged == null or not _enter_standard(staged.run):
		fail("the staged solo run couldn't reach a Standard combat")
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("the staged battle couldn't begin")
		staged.close()
		return
	node(^"CampaignService").set(&"session", staged)
	note("swap detail and hover text: a solo run seeded %X, its battle begun unsaved" % [RUN_SEED])
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	await frames(SETTLE_FRAMES)
	await _swap_detail_shots(view, controller)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	await _hover_shots(view, controller)
	node(^"CampaignService").set(&"session", solo)
	staged.close()


func _swap_detail_shots(view: BattleView, controller: BattleController) -> void:
	var session: CombatSession = view.get_session()
	var swapper: String = ""
	for unit_id: String in session.state.units_of(PLAYER):
		if not TurnInputModel.swap_partners(session, unit_id).is_empty():
			swapper = unit_id
			break
	if swapper.is_empty():
		note("no unit has a swap partner, so the swap detail shots are skipped")
		return
	controller.move_cursor(session.state.tile_of(swapper))
	if controller.request_unit_detail():
		await frames(SETTLE_FRAMES)
		await capture("swap_unit_detail")
		controller.step_back()
		await frames(SETTLE_FRAMES)
	controller.confirm_tile(session.state.tile_of(swapper))
	var partner: Vector2i = TurnInputModel.swap_partners(session, swapper)[0].tile
	controller.move_cursor(partner)
	if controller.request_unit_detail():
		await frames(SETTLE_FRAMES)
		await capture("swap_picked_candidate_detail")
		controller.step_back()
		await frames(SETTLE_FRAMES)
	controller.step_back()
	var enemy: String = session.state.units_of(ENEMY)[0]
	if controller.request_unit_detail(enemy):
		await frames(SETTLE_FRAMES)
		await capture("swap_enemy_detail")
		controller.step_back()
		await frames(SETTLE_FRAMES)


# Each enemy the session plans for, the cursor on it and its chip pointed at so its description
# shows, one shot per plan kind; then one staged intent of each kind on the display, the first
# enemy's chip pointed at.
func _hover_shots(view: BattleView, controller: BattleController) -> void:
	var session: CombatSession = view.get_session()
	var display: IntentDisplay = controller.intent_display
	var shot_kinds: PackedStringArray = []
	for intent: EnemyIntent in session.intents.enemies:
		var kind: String = (EnemyPlan.Kind.find_key(intent.plan.kind) as String).to_lower()
		if shot_kinds.has(kind):
			continue
		shot_kinds.append(kind)
		controller.move_cursor(session.state.tile_of(intent.unit_id))
		display.point_at(intent.unit_id)
		await frames(SETTLE_FRAMES)
		await capture("intent_hover_%s" % [kind])
	display.point_at("")
	var actor: String = session.state.units_of(ENEMY)[0]
	var foe: String = session.state.units_of(PLAYER)[0]
	var ally: String = session.state.units_of(ENEMY)[1]
	var objects: Dictionary[MapLayout.ObjectKind, String] = {}
	for object_id: String in session.state.map.objects:
		var object_kind: MapLayout.ObjectKind = session.state.map.objects[object_id].kind
		if not objects.has(object_kind):
			objects[object_kind] = object_id
	var staged: Array[Array] = [
		["attack", EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK, foe],
		["heal", EnemyIntent.Kind.HEAL, EnemyPlan.Kind.STAFF, ally],
		["advance", EnemyIntent.Kind.ADVANCE, EnemyPlan.Kind.ADVANCE, foe],
		["regroup", EnemyIntent.Kind.GUARD, EnemyPlan.Kind.REGROUP, ""],
		["wait", EnemyIntent.Kind.GUARD, EnemyPlan.Kind.WAIT, ""],
		["signature", EnemyIntent.Kind.SIGNATURE, EnemyPlan.Kind.ATTACK, foe],
	]
	for object_kind: MapLayout.ObjectKind in objects:
		var plan_kind: EnemyPlan.Kind = EnemyPlan.Kind.USE_OBJECT
		var icon: EnemyIntent.Kind = EnemyIntent.Kind.USE_OBJECT
		if object_kind in [MapLayout.ObjectKind.POWDER_KEG, MapLayout.ObjectKind.WOODEN_DEBRIS,
				MapLayout.ObjectKind.STONE_DEBRIS]:
			plan_kind = EnemyPlan.Kind.ATTACK
			icon = EnemyIntent.Kind.ATTACK
		elif object_kind in [MapLayout.ObjectKind.DOOR, MapLayout.ObjectKind.PASSAGE]:
			continue
		var object_name: String = (MapLayout.ObjectKind.find_key(object_kind) as String).to_lower()
		staged.append(["object_%s" % [object_name], icon, plan_kind, objects[object_kind]])
	note("staged intents on the display, one of each kind, over %s" % [
		BattleText.name_of(session, actor),
	])
	controller.move_cursor(session.state.tile_of(actor))
	for row: Array in staged:
		var icon: EnemyIntent.Kind = row[1]
		var plan_kind: EnemyPlan.Kind = row[2]
		var target: String = row[3]
		var intents: Intents = Intents.new()
		intents.enemies.append(_staged_intent(actor, icon, plan_kind, target))
		var model: IntentViewModel = IntentViewModel.build(session, intents, false)
		display.show_intents(model, view.tile_to_position)
		display.point_at(actor)
		await frames(SETTLE_FRAMES)
		await capture("intent_hover_staged_%s" % [row[0]])
	display.point_at("")


func _staged_intent(
		actor: String, kind: EnemyIntent.Kind, plan_kind: EnemyPlan.Kind, target: String
) -> EnemyIntent:
	var plan: EnemyPlan = EnemyPlan.new()
	plan.actor_id = actor
	plan.kind = plan_kind
	plan.target_id = target
	var intent: EnemyIntent = EnemyIntent.new()
	intent.unit_id = actor
	intent.kind = EnemyIntent.Kind.ATTACK if kind == EnemyIntent.Kind.SIGNATURE else kind
	intent.plan = plan
	intent.target_id = target
	if kind == EnemyIntent.Kind.SIGNATURE:
		var tiles: Array[Vector2i] = []
		intent.show_signature("War Horn", tiles)
	return intent


func _offer_keyworded(session: CampaignSession, places: Array[int]) -> bool:
	var offer: StartingOffer = StartingOffer.pending(session.run.seat_run(0))
	if offer == null:
		return false
	for place: int in places:
		if place >= offer.options.size():
			return false
		var definition: HeirloomDefinition = StartingOffer.definition_of(
				offer.options[place], EffectCatalog.index()
		)
		if definition == null or not "\n".join(definition.describe_marked()).contains("[kw="):
			return false
	return true


func _first_keyworded_text(card: Control) -> EffectText:
	for node: Node in card.find_children("*", "RichTextLabel", true, false):
		var text: EffectText = node as EffectText
		if text != null and not text.get_keyword_ids().is_empty():
			return text
	return null


# A new solo run on run_seed, as CampaignService builds one; its starting offer left open when
# keeps_offer, else gone, as after the pick.
func _new_solo(run_seed: int, keeps_offer: bool) -> CampaignSession:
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
	if not keeps_offer:
		made.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts run inside the first Standard combat reached from floor 1, breadth first, as 489 does.
# False when the map has none.
func _enter_standard(run: CampaignRunState) -> bool:
	var routes: Array[PackedInt32Array] = []
	for start: int in run.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run.graph.type_of(last) == CampaignGraph.NodeType.STANDARD:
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
