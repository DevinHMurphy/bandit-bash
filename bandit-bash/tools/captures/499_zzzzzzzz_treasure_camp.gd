# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzz_treasure_camp.gd
# Author:
# Created:  December 7, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The Treasure, Camp and starting heirloom boards 220, 460 and 466 don't reach, each on a seeded
## run standing in for the run in CampaignService, as 499_zzzzzzz_event_states does, which saves
## nothing: a chest shut, opened, then taken (TreasureOpen); a Legendary on its card once opened,
## then where it goes; the Camp's
## Feast previewing its heal on wounded units, then the Camp once Feast is chosen; an army of 8 in
## the Camp's panel; the starting offer with every card refused and Skip; Veteran Company's unit
## pick and Ancestral Weapon's weapon pick. Staged states are noted. The run comes back after, on
## its map, so 500 starts as before. Runs after 499_zzzzzzz_event_states by name.[br]
## Needs: the map, as 499_zzzzzzz_event_states leaves it.

# SceneRouter.Screen values the base doesn't list (see the base's class doc).
const SCREEN_TREASURE: int = 14
const SCREEN_CAMP: int = 15

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The gold staged in the shot chests. Units: gold.
const CHEST_GOLD: int = 41

# The share of its HP each wounded unit is staged at for the Feast's preview.
const WOUNDED_SHARE: float = 0.5

# The army size staged for the 8-unit board, the archers that fill it, and the source both are
# logged under.
const LARGE_ARMY: int = 8
const FILL_TYPE: String = "archer"
const STAGED_SOURCE: String = "capture"

# The heirlooms of the refused offer, and the two whose next step is shot.
const REFUSED_OFFER: PackedStringArray = [
	"veteran_company", "mercenary_contract", "ancestral_weapon",
]
const UPGRADE_HEIRLOOM: String = "veteran_company"
const WEAPON_HEIRLOOM: String = "ancestral_weapon"

# How many seeds are searched for an offer holding a heirloom.
const SEEDS: int = 300

var _solo: CampaignSession = null
var _catalog: EffectCatalog.Index = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the treasure and camp state shots need the map (screen %d)" % [router_screen()])
		return true
	_catalog = EffectCatalog.index()
	_solo = campaign()
	note("treasure and camp state shots: seeded runs stand in for the solo run")
	await _treasure_open()
	await _treasure_legendary()
	await _camp_feast()
	await _camp_army_eight()
	await _starting_refused()
	await _starting_next(UPGRADE_HEIRLOOM, "starting_unit_pick")
	await _starting_next(WEAPON_HEIRLOOM, "starting_weapon_pick")
	node(^"CampaignService").set(&"session", _solo)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


# A Rare chest with an heirloom and gold: shut on entry, opened by its Open button, then taken
# by a second press (TreasureOpen).
func _treasure_open() -> void:
	var made: CampaignSession = _shown(RUN_SEED, CampaignGraph.NodeType.TREASURE)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var heirlooms: PackedStringArray = HeirloomDraw.candidates(
			seat_run, _catalog, PackedStringArray([ContentIds.HEIRLOOM_RARE]), false
	)
	if heirlooms.is_empty():
		fail("no Rare heirloom to stage in the chest")
		return
	var chest: TreasureChest = TreasureChest.new()
	chest.tier = ContentIds.HEIRLOOM_RARE
	chest.gold = CHEST_GOLD
	chest.heirloom_id = heirlooms[0]
	chest.store(seat_run)
	note("treasure_open: a Rare chest staged with %s and %d gold" % [heirlooms[0], CHEST_GOLD])
	await goto(SCREEN_TREASURE, "treasure_shut")
	var open: Button = scene().call(&"get_open_button")
	open.pressed.emit()
	await frames(SETTLE_FRAMES)
	await fade_capture("treasure_revealed")
	open.pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("treasure_open")


# Treasure with a Legendary: opened, the chest on its item card, then Take asking where it goes.
func _treasure_legendary() -> void:
	var made: CampaignSession = _shown(RUN_SEED, CampaignGraph.NodeType.TREASURE)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var legendaries: Array[ItemDefinition] = TreasureChest.usable_legendaries(seat_run, _catalog)
	if legendaries.is_empty():
		fail("no Legendary the army can use to stage in the chest")
		return
	var chest: TreasureChest = TreasureChest.new()
	chest.tier = ContentIds.HEIRLOOM_RARE
	chest.item = ItemPick.Offer.new(
			legendaries[0].id, made.ids.next_item_id(legendaries[0].display_name)
	)
	chest.store(seat_run)
	note("treasure_legendary: a Rare chest staged with %s" % [legendaries[0].display_name])
	node(^"SceneRouter").call(&"goto_screen", SCREEN_TREASURE)
	await frames(SETTLE_FRAMES)
	var open: Button = scene().call(&"get_open_button")
	open.pressed.emit()
	await frames(SETTLE_FRAMES)
	await fade_capture("treasure_legendary")
	open.pressed.emit()
	await frames(SETTLE_FRAMES)
	var panel: PlacementPanel = scene().call(&"get_placement_panel")
	if not panel.visible:
		fail("Take on the Legendary didn't ask where it goes")
		return
	await capture("treasure_place")


# Camp: Feast focused with the soldiers wounded, its heal previewed on their bars; then the Camp
# once the Feast is chosen.
func _camp_feast() -> void:
	var made: CampaignSession = _shown(RUN_SEED, CampaignGraph.NodeType.CAMP)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			unit.hp = maxi(roundi(EventOutcome.max_hp(unit, _catalog) * WOUNDED_SHARE), 1)
	note("camp_feast_preview: every soldier staged at half HP")
	node(^"SceneRouter").call(&"goto_screen", SCREEN_CAMP)
	await frames(SETTLE_FRAMES)
	(scene().call(&"get_feast_card") as Button).grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("camp_feast_preview")
	node(^"CampaignService").call(&"submit_command", FeastCommand.new(0))
	await frames(SETTLE_FRAMES)
	await capture("camp_chosen")


# Camp8: the army grown to 8 and filled, every card in the panel.
func _camp_army_eight() -> void:
	var made: CampaignSession = _shown(RUN_SEED, CampaignGraph.NodeType.CAMP)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var grow: int = LARGE_ARMY - RunOperations.max_army_size(seat_run, _catalog)
	RunOperations.grow_army(made.run, 0, grow, _catalog, STAGED_SOURCE, STAGED_SOURCE)
	while seat_run.army.size() < RunOperations.max_army_size(seat_run, _catalog):
		var joining: RecruitOffer = RecruitOffer.make(_catalog, FILL_TYPE, "", 1, made.ids)
		if joining == null:
			fail("no %s to fill the army with" % [FILL_TYPE])
			return
		RunOperations.recruit(made.run, 0, joining, STAGED_SOURCE)
	note("camp_army_8: the army grown to %d and filled with %ss" % [
		seat_run.army.size(), FILL_TYPE,
	])
	await goto(SCREEN_CAMP, "camp_army_8")


# StartingHeirloom refused: an offer no seat can take (the army down to its commander), Skip shown.
func _starting_refused() -> void:
	var made: CampaignSession = _session(RUN_SEED)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var offer: StartingOffer = StartingOffer.new()
	for heirloom_id: String in REFUSED_OFFER:
		offer.options.append(StartingOffer.Option.new(heirloom_id))
	offer.store(seat_run)
	for unit: UnitInstance in seat_run.army.duplicate():
		if unit.instance_id != seat_run.commander_id:
			seat_run.army.erase(unit)
			seat_run.fallen.append(unit)
	note("starting_refused: the army staged down to its commander under %s" % [
		", ".join(REFUSED_OFFER),
	])
	_use(made)
	await goto(SCREEN_STARTING_HEIRLOOM, "starting_refused")


# The step after heirloom_id's card: the first seed offering it, its card pressed.
func _starting_next(heirloom_id: String, shot_name: String) -> void:
	for offset: int in SEEDS:
		var made: CampaignSession = _session(RUN_SEED + offset)
		if made == null:
			return
		var index: int = _offer_index(made, heirloom_id)
		if index < 0:
			made.close()
			continue
		_use(made)
		node(^"SceneRouter").call(&"goto_screen", SCREEN_STARTING_HEIRLOOM)
		await frames(SETTLE_FRAMES)
		var view: StartingOfferView = scene().call(&"get_view")
		view.get_cards()[index].pressed.emit()
		await frames(SETTLE_FRAMES)
		await capture(shot_name)
		return
	fail("no seed of %d offers %s" % [SEEDS, heirloom_id])


# The place of heirloom_id in made's seat 0 starting offer; -1 when it isn't offered.
func _offer_index(made: CampaignSession, heirloom_id: String) -> int:
	var offer: StartingOffer = StartingOffer.pending(made.run.seat_run(0))
	if offer == null:
		return -1
	for index: int in offer.options.size():
		if offer.options[index].heirloom_id == heirloom_id:
			return index
	return -1


# A seeded solo run with its starting offer put aside, inside its first node of type, made the
# session shown; null, with a FAIL line, when it can't be.
func _shown(run_seed: int, type: CampaignGraph.NodeType) -> CampaignSession:
	var made: CampaignSession = _session(run_seed)
	if made == null:
		return null
	made.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	if not _stage_node(made.run, type):
		fail("the seeded map has no %s node" % [CampaignGraph.NodeType.find_key(type)])
		return null
	_use(made)
	return made


# Makes made the session in CampaignService, seen by the host's seat.
func _use(made: CampaignSession) -> void:
	node(^"CampaignService").set(&"session", made)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)


# A new solo run on run_seed, as CampaignService builds one, its starting offer rolled; null,
# with a FAIL line, when it can't be built.
func _session(run_seed: int) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, run_seed, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			_catalog,
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		fail("a run for the treasure and camp states couldn't be built: %s" % [start.problems])
		return null
	made.run = start.run
	return made


# Puts run inside the first node of type reached from its map's floor 1, one node per floor, as
# choosing each would (the screens route by the run's stage). Returns false for a map with none.
func _stage_node(run: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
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
