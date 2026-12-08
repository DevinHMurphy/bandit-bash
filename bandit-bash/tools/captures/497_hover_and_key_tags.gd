# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     497_hover_and_key_tags.gd
# Author:
# Created:  November 29, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## BF18's two fixes, each staged on a seeded solo run standing in for the run in CampaignService,
## as 496's are, which saves nothing: the enemy hover tooltip with a long two-line text, staged on
## an enemy at each of the board's four edges and four corners, kept inside the map area clear of
## the HUD's columns (BUG-063); then a won Key combat's Results at Rewards, its heirloom picker
## opened on the key-drawable heirloom with the most keywords, its tags open by key focus and by a
## mouse hover (BUG-062). The run comes back after, so the next group starts on the map as 496
## left it.[br]
## Needs: the map, as the playtest UI fix shots leave it (496_playtest_ui_fixes).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# SceneRouter.Screen's Results is the base's SCREEN_COMBAT_RESULTS; VictoryOverlay.Stage's Rewards
# can't be named (the overlay's script names autoloads).
const STAGE_REWARDS: int = 4

# KeyHeirloomPicker's script, which names an autoload, so the group finds it by path.
const PICKER_SCRIPT: String = "res://ui/campaign/victory/key_heirloom_picker.gd"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the hover and key tag shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _edge_shots()
	node(^"CampaignService").set(&"session", solo)
	await _key_tag_shots(solo)
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# A solo battle, started: the first enemy's intent staged on each edge and corner tile in turn,
# its chip pointed at so its description shows.
func _edge_shots() -> void:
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
	var session: CombatSession = view.get_session()
	var actor: String = session.state.units_of(ENEMY)[0]
	note("hover at the board's edges: %s's intent staged on each edge and corner tile" % [
		BattleText.name_of(session, actor),
	])
	controller.move_cursor(session.state.tile_of(actor))
	var shown: IntentViewModel = controller.intent_display.get_model()
	var base: IntentViewModel.Entry = null if shown == null else shown.entry_of(actor)
	var tiles: Dictionary[String, Vector2i] = _edge_tiles(session.layout.get_rect())
	for place: String in tiles:
		controller.intent_display.show_intents(
				staged_model(session, actor, tiles[place], base), view.tile_to_position
		)
		controller.intent_display.point_at(actor)
		await frames(SETTLE_FRAMES)
		await capture("intent_hover_edge_%s" % [place.replace(" ", "_")])
	staged.close()


# A won Key combat's Results, staged at Rewards with the most keyworded heirloom offered; its row
# opens the picker with the card focused, then a keyword on the card is hovered.
func _key_tag_shots(solo: CampaignSession) -> void:
	var heirloom: HeirloomDefinition = _most_keyworded_heirloom()
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if heirloom == null or staged == null:
		fail("no key heirloom carries keywords, or the staged run couldn't start")
		if staged != null:
			staged.close()
		return
	if not _stage_node(staged.run, CampaignGraph.NodeType.KEY):
		note("the staged map has no Key combat, so the key heirloom tags aren't shot")
		staged.close()
		return
	var seat_run: SeatRun = staged.run.seat_run(0)
	staged.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var offer: KeyHeirloom = KeyHeirloom.new()
	offer.heirloom_id = heirloom.id
	offer.store(seat_run)
	note("key heirloom tags: a won Key combat's Results staged, unsaved, offering %s" % [
		heirloom.display_name,
	])
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	var overlay: Node = null
	if scene() != null and scene().has_method(&"get_overlay"):
		overlay = scene().call(&"get_overlay") as Node
	if overlay == null:
		fail("the staged Key combat's Results showed no victory sequence")
		staged.close()
		return
	overlay.call(&"skip")
	while (overlay.call(&"get_stage") as int) < STAGE_REWARDS:
		(overlay.call(&"get_primary_button") as Button).pressed.emit()
		await tree.process_frame
	await frames(SETTLE_FRAMES)
	var stage: VictoryRewardsStage = overlay.call(&"get_rewards_stage")
	var rows: Array[RewardRow] = stage.get_rows()
	if rows.is_empty():
		fail("the staged Rewards list no row")
		staged.close()
		return
	rows[rows.size() - 1].pressed.emit()
	await frames(SETTLE_FRAMES)
	await fade_capture("key_heirloom_tags_focused")
	var picker: Control = _shown_picker(scene())
	if picker != null:
		(picker.call(&"get_back_button") as Button).grab_focus()
		await frames(SETTLE_FRAMES)
		var text: EffectText = _first_keyworded_text(picker.call(&"get_card") as Control)
		if text != null:
			text.meta_hover_started.emit(text.get_keyword_ids()[0])
			await frames(SETTLE_FRAMES)
			await capture("key_heirloom_tags_hovered")
			text.meta_hover_ended.emit(text.get_keyword_ids()[0])
	else:
		note("no key heirloom picker showed, so its hovered tags aren't shot")
	node(^"CampaignService").set(&"session", solo)
	staged.close()


# The middle tile of each of rect's four edges and its four corners, by name.
static func _edge_tiles(rect: Rect2i) -> Dictionary[String, Vector2i]:
	var last: Vector2i = rect.end - Vector2i.ONE
	var middle: Vector2i = rect.position + Vector2i(rect.size.x >> 1, rect.size.y >> 1)
	var tiles: Dictionary[String, Vector2i] = {
		"top": Vector2i(middle.x, rect.position.y),
		"bottom": Vector2i(middle.x, last.y),
		"left": Vector2i(rect.position.x, middle.y),
		"right": Vector2i(last.x, middle.y),
		"top left": rect.position,
		"top right": Vector2i(last.x, rect.position.y),
		"bottom left": Vector2i(rect.position.x, last.y),
		"bottom right": last,
	}
	return tiles


## One acting enemy, [param actor], staged on [param tile] with no line drawn: an advance and a
## defeat line naming the player's units, wider than most real descriptions; its name, and its
## target rule from [param base], the board's own intent for it (none when null). The ui/display
## suite checks the description it shows.
static func staged_model(
		session: CombatSession, actor: String, tile: Vector2i, base: IntentViewModel.Entry
) -> IntentViewModel:
	var names: PackedStringArray = []
	for id: String in session.state.units_of(PLAYER):
		names.append(BattleText.name_of(session, id))
	var entry: IntentViewModel.Entry = IntentViewModel.Entry.new()
	entry.enemy_id = actor
	entry.enemy_name = BattleText.name_of(session, actor)
	entry.kind = EnemyIntent.Kind.ADVANCE
	entry.action_line = IntentViewModel.ADVANCE_LINE % [names[0]]
	entry.defeat_line = IntentViewModel.DEFEAT_LINE % [", ".join(names)]
	entry.action_text = "\n".join(PackedStringArray([entry.action_line, entry.defeat_line]))
	entry.enemy_tile = tile
	if base != null:
		entry.rule_text = base.rule_text
		entry.rule_id = base.rule_id
		entry.holds_post = base.holds_post
		entry.is_darkness_rule = base.is_darkness_rule
	var model: IntentViewModel = IntentViewModel.new()
	model.entries.append(entry)
	return model


# The heirloom a Key combat can draw with the most distinct keywords, the first in catalog order on
# a tie; null when none has one.
static func _most_keyworded_heirloom() -> HeirloomDefinition:
	var best: HeirloomDefinition = null
	var best_count: int = 0
	for resource: Resource in EffectCatalog.index().all_of(EffectCatalog.Kind.HEIRLOOM):
		var heirloom: HeirloomDefinition = resource as HeirloomDefinition
		if heirloom == null or heirloom is CurseDefinition:
			continue
		if not HeirloomDraw.TIERS.has(heirloom.tier):
			continue
		var ids: PackedStringArray = []
		for piece: PackedStringArray in EffectTerms.split_marked(
				"\n".join(heirloom.describe_marked())
		):
			if not piece[0].is_empty() and not ids.has(piece[0]):
				ids.append(piece[0])
		if ids.size() > best_count:
			best = heirloom
			best_count = ids.size()
	return best


# The key heirloom picker showing under root, found by its script; null when none does.
static func _shown_picker(root: Node) -> Control:
	if root == null:
		return null
	for node: Node in root.find_children("*", "Control", true, false):
		var script: Script = node.get_script() as Script
		var picker: Control = node as Control
		if script != null and script.resource_path == PICKER_SCRIPT and picker.is_visible_in_tree():
			return picker
	return null


static func _first_keyworded_text(card: Control) -> EffectText:
	for node: Node in card.find_children("*", "RichTextLabel", true, false):
		var text: EffectText = node as EffectText
		if text != null and not text.get_keyword_ids().is_empty():
			return text
	return null


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick.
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 460 and 496 do.
# False when the map has none.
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
