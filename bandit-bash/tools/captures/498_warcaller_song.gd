# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     498_warcaller_song.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## UL15's two follow-ups, each staged on a seeded solo run standing in for the run in
## CampaignService, as 497's are, which saves nothing: a Standard combat's first enemy given the
## Warcaller's coming song, War Song then Blade Ward, its chip pointed at (the description's "Sing"
## row after its action) and not (the song dot on its chip among the others), the phase banner
## hidden, as it covers the top row; then a won Key
## combat's Results at Rewards, its heirloom picker open on the card, the hint bar's up and down
## moves shot by keyboard and by an Xbox pad. The run comes back after, so the next group starts on
## the map as 497 left it.[br]
## Needs: the map, as the hover and key tag shots leave it (497_hover_and_key_tags).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The Warcaller's two songs, as EnemyIntent.buff_name carries them.
const SONGS: Array[String] = ["War Song", "Blade Ward"]

# VictoryOverlay.Stage's Rewards can't be named (the overlay's script names autoloads).
const STAGE_REWARDS: int = 4

# KeyHeirloomPicker's script, which names an autoload, so the group finds it by path.
const PICKER_SCRIPT: String = "res://ui/campaign/victory/key_heirloom_picker.gd"

const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the Warcaller song shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _song_shots()
	node(^"CampaignService").set(&"session", solo)
	await _hint_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# A solo battle, started: the first enemy's own intent carries each song in turn, its chip pointed
# at, then the board's intents with none pointed at, its chip's song dot showing.
func _song_shots() -> void:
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
	note("Warcaller song: the phase banner hidden, as it covers the top row")
	var session: CombatSession = view.get_session()
	var actor: String = session.state.units_of(ENEMY)[0]
	note("Warcaller song: %s's own intent staged with each song" % [
		BattleText.name_of(session, actor),
	])
	controller.move_cursor(session.state.tile_of(actor))
	for song: String in SONGS:
		controller.intent_display.show_intents(
				_sung(session, actor, song), view.tile_to_position
		)
		controller.intent_display.point_at(actor)
		await frames(SETTLE_FRAMES)
		await capture("warcaller_song_%s" % [song.to_snake_case()])
	controller.intent_display.point_at("")
	await frames(SETTLE_FRAMES)
	await capture("warcaller_song_mark")
	staged.close()


# session's current intents, actor's carrying song as EnemyIntent.buff_name would.
static func _sung(session: CombatSession, actor: String, song: String) -> IntentViewModel:
	var model: IntentViewModel = IntentViewModel.build(session, session.intents, false)
	var entry: IntentViewModel.Entry = model.entry_of(actor)
	if entry != null:
		entry.song_line = IntentViewModel.SONG_LINE % [song]
		entry.buff_name = song
	return model


# A won Key combat's Results, staged at Rewards; its row opens the picker with the card focused,
# shot with the hints by keyboard, then by an Xbox pad.
func _hint_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	var heirloom: HeirloomDefinition = _key_heirloom()
	if heirloom == null or staged == null:
		fail("no key heirloom, or the staged run couldn't start")
		if staged != null:
			staged.close()
		return
	if not _stage_node(staged.run, CampaignGraph.NodeType.KEY):
		note("the staged map has no Key combat, so the picker's hints aren't shot")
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
	note("key heirloom hints: a won Key combat's Results staged, unsaved, offering %s" % [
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
	if _shown_picker(scene()) == null:
		note("no key heirloom picker showed, so its hints aren't shot")
	await fade_capture("key_heirloom_hints_keys")
	_set_family("xbox", 0)
	await frames(SETTLE_FRAMES)
	await capture("key_heirloom_hints_pad")
	_set_family("keyboard", -1)
	await frames(SETTLE_FRAMES)
	staged.close()


# Tells the device adapters the family in use, as the addon does when a device is pressed.
func _set_family(device: String, index: int) -> void:
	var helper: Node = node(HELPER_PATH) if tree.root.has_node(HELPER_PATH) else null
	if helper != null:
		helper.emit_signal(&"device_changed", device, index)


# The first heirloom in catalog order a Key combat can draw; null when none.
static func _key_heirloom() -> HeirloomDefinition:
	for resource: Resource in EffectCatalog.index().all_of(EffectCatalog.Kind.HEIRLOOM):
		var heirloom: HeirloomDefinition = resource as HeirloomDefinition
		if heirloom != null and not heirloom is CurseDefinition and HeirloomDraw.TIERS.has(
				heirloom.tier
		):
			return heirloom
	return null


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


# Puts run inside the first node of type reached from floor 1, breadth first, as 460, 496 and 497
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
