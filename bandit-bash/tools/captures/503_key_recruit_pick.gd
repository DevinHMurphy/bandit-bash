# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     503_key_recruit_pick.gd
# Author:
# Created:  December 2, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The starting armies' screens, each on an unsaved seeded solo run of the default army standing
## in for the run in CampaignService, as 466's does (nothing is sent, so nothing is saved): a won
## Key combat's Results with a recruit pick of three beside the heirloom (Rewards, the cards by
## key, the unit to replace, the Chopper's hand-over at Best fit, and Leave refused while the pick
## is open); the New Run screen on its default, the Serjeant, its portrait the map sprite; and a
## Camp's Train choice with the basics greyed out saying why. The throwaway run comes back after
## each, on the map, or on the Main Menu once it has ended ([method _home_screen]), so 600 and
## 700 still run after it.[br]
## Needs: the map, as 502_default_weapon leaves it.

# SceneRouter.Screen.CAMP (the script can't name the autoload; see the base).
const SCREEN_CAMP: int = 15

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The recruits staged, the first with the first positive prefix the catalog has, so the card shows
# one; the Chopper's sword and coin, for the hand-over.
const RECRUIT_TYPES: PackedStringArray = ["sellsword", "archer", "ward"]
const CHOPPER: String = "chopper"
const SWORD: String = "arming_sword"
const COIN: String = "lucky_coin"

# The throwaway run, put back in CampaignService after each staged one.
var _shot_run: CampaignSession = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the starting army shots need the map (screen %d)" % [router_screen()])
		return true
	_shot_run = campaign()
	await _pick_shots()
	await goto(SCREEN_NEW_RUN, "new_run_commander_serjeant")
	await _back_home(null)
	await _train_shot()
	return router_screen() == _home_screen()


# Results' Rewards, the pick's cards, the unit to replace and the hand-over; then Back out and
# Leave refused.
func _pick_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.KEY):
		fail("the staged solo run couldn't reach a Key combat")
		await _back_home(staged)
		return
	_stage_results(staged)
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	var overlay: VictoryOverlay = scene().call(&"get_overlay") if scene() != null else null
	if overlay == null:
		fail("the Results screen shows no victory sequence")
		await _back_home(staged)
		return
	for _press: int in 2:
		overlay.get_primary_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("key_recruit_rewards")
	var row: RewardRow = null
	for each: RewardRow in overlay.get_rewards_stage().get_rows():
		if each.get_reward() is KeyRecruitReward:
			row = each
	if row == null:
		fail("the Rewards list no recruit pick")
		await _back_home(staged)
		return
	row.pressed.emit()
	await frames(SETTLE_FRAMES)
	var picker: KeyRecruitPicker = overlay.get_picker() as KeyRecruitPicker
	if picker == null:
		fail("the recruit row opened no picker")
		await _back_home(staged)
		return
	await capture("key_recruit_pick")
	picker.get_pick_panel().get_cards()[0].pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("key_recruit_replace")
	var chopper: Button = null
	for button: Button in picker.get_chooser().get_choice_buttons():
		if EventChooser.text_of(button).begins_with("Chopper"):
			chopper = button
	if chopper == null:
		fail("the unit column lists no Chopper")
	else:
		chopper.pressed.emit()
		await frames(SETTLE_FRAMES)
		await capture("key_recruit_hand_over")
	for _back: int in 3:
		picker.step_back()
	await frames(SETTLE_FRAMES)
	overlay.get_primary_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("key_recruit_leave_refused")
	await _back_home(staged)


# A Camp's Train choice, the Fighter focused, the commander and the basics greyed out.
func _train_shot() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.CAMP):
		fail("the staged solo run couldn't reach a Camp")
		await _back_home(staged)
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_CAMP)
	await frames(SETTLE_FRAMES)
	var train: Button = scene().call(&"get_train_card")
	if train.disabled:
		fail("the Train card is greyed out, so its unit choice can't open")
	else:
		train.pressed.emit()
		await frames(SETTLE_FRAMES)
		await capture("camp_train_basics")
	await _back_home(staged)


# The throwaway run back in CampaignService and its screen shown ([method _home_screen]); staged
# closed once the screen holding a link to it is gone.
func _back_home(staged: CampaignSession) -> void:
	node(^"CampaignService").set(&"session", _shot_run)
	node(^"SceneRouter").call(&"goto_screen", _home_screen())
	await frames(SETTLE_FRAMES)
	if staged != null:
		staged.close()


# The screen between and after the shots: the map while the throwaway run lasts, else the Main
# Menu, which needs no run. A map opened with no run routes on to the battle (RunScreen.of), which
# 600 and 700 can't follow; 500_campaign_after_battle ends the run before this group.
func _home_screen() -> int:
	if _shot_run != null and _shot_run.run != null:
		return SCREEN_MAP
	return SCREEN_MAIN_MENU


# A won Key combat's report, the first heirloom it can draw and a recruit pick of RECRUIT_TYPES
# at the army's level, the Chopper holding SWORD and COIN.
func _stage_results(staged: CampaignSession) -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var seat_run: SeatRun = staged.run.seat_run(0)
	staged.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var heirloom: KeyHeirloom = KeyHeirloom.new()
	heirloom.heirloom_id = HeirloomDraw.candidates(seat_run, catalog, HeirloomDraw.TIERS, false)[0]
	heirloom.store(seat_run)
	var pick: KeyRecruit = KeyRecruit.new()
	for type_id: String in RECRUIT_TYPES:
		var prefix: String = _positive_prefix(catalog) if pick.recruits.is_empty() else ""
		pick.recruits.append(RecruitOffer.make(
				catalog, type_id, prefix, RecruitOffer.level_for(seat_run), staged.ids
		))
	pick.store(seat_run)
	for unit: UnitInstance in seat_run.army:
		if unit.unit_type_id == CHOPPER:
			for item_id: String in [SWORD, COIN]:
				var item: ItemInstance = ItemInstance.new(staged.ids.next_item_id(item_id), item_id)
				seat_run.items[item.instance_id] = item
				ItemPlacement.put_item(
						unit, ItemPlacement.slot_for(catalog.item(item_id)), item.instance_id
				)
	note("recruit pick shots: an unsaved seeded run %X, a recruit pick of %s" % [
		RUN_SEED, ", ".join(RECRUIT_TYPES),
	])


# The id of the first unit prefix of a positive tier, in id order; empty for none.
static func _positive_prefix(catalog: EffectCatalog.Index) -> String:
	var ids: PackedStringArray = []
	for resource: Resource in catalog.all_of(EffectCatalog.Kind.UNIT_PREFIX):
		var prefix: UnitPrefixDefinition = resource as UnitPrefixDefinition
		if prefix != null and prefix.tier > 0:
			ids.append(prefix.id)
	ids.sort()
	return "" if ids.is_empty() else ids[0]


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (466_camp_train_preview's form).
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 466 does. False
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
