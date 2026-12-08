# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzz_event_states.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The event state boards 450 to 459 don't reach, over the game's events (data/events/), each on
## a seeded run standing in for the run in CampaignService, as 458's does, which saves nothing:
## the Clockwork Hermit's Pick a unit; the Festival of Embers' vial onto a full Pouch, then its
## replace step; the Ghastly Library's rune with every slot full; the Dark Goblet's outcome with a
## sample outcome line (feature 8, a placeholder until the wording pass); the Bandit Toll's Fight
## alone; the Mercenary Camp's volunteer into an army of 8; and the Toll's vote and the Goblet's
## team rows in 3 and 4 seats. Staged states are noted. The run comes back after, on its map, so
## 500 starts as before. Runs after 499_zzzzzz_map_tokens by name.[br]
## Needs: the map, as 499_zzzzzz_map_tokens leaves it.

# SceneRouter.Screen.EVENT (the script can't name the autoload; see the base).
const SCREEN_EVENT: int = 13

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The events shot, and the options pressed (their index in data/events/).
const HERMIT: String = "clockwork_hermit"
const AUGMENT: int = 1
const FESTIVAL: String = "festival_of_embers"
const EMBERS: int = 1
const LIBRARY: String = "ghastly_library"
const INFUSION: int = 2
const DARK_GOBLET: String = "dark_goblet"
const POUR: int = 2
const BANDIT_TOLL: String = "bandit_toll"
const FIGHT: int = 1
const MERCENARY_CAMP: String = "mercenary_camp"
const VOLUNTEER: int = 1

# Gold staged so Augment Unit's price is met. Units: gold.
const STAGED_GOLD: int = 300

# The Pouch item staged on the first soldier, so the vial meets a full Pouch.
const POUCH_ID: String = "potion"

# The army size staged for the 8-unit board, the archers that fill it, and the source both are
# logged under.
const LARGE_ARMY: int = 8
const FILL_TYPE: String = "archer"
const STAGED_SOURCE: String = "capture"

# The sample outcome line (feature 8): every event's own comes with the wording pass.
const SAMPLE_OUTCOME: String = "PLACEHOLDER: the event's line once this option is taken (TX2)."

# The seat counts of the larger co-op boards.
const TEAM_SIZES: Array[int] = [3, 4]

var _solo: CampaignSession = null
var _events: EventPool = null
var _catalog: EffectCatalog.Index = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the event state shots need the map (screen %d)" % [router_screen()])
		return true
	_events = EventPool.load_default()
	_catalog = EffectCatalog.index()
	_solo = campaign()
	note("event state shots: seeded runs seeded %X stand in for the solo run" % [RUN_SEED])
	await _pick_unit()
	await _full_pouch()
	await _rune_discard()
	await _outcome_line()
	await _outcome_fight()
	await _recruit_eight()
	for count: int in TEAM_SIZES:
		await _team_sizes(count)
	node(^"CampaignService").set(&"session", _solo)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


# EventPickUnit: Augment Unit's saved chooser, its first unit focused.
func _pick_unit() -> void:
	var made: CampaignSession = _shown(HERMIT, 1)
	if made == null:
		return
	made.run.seat_run(0).gold = STAGED_GOLD
	note("%s: %d gold staged for Augment Unit" % [HERMIT, STAGED_GOLD])
	made.submit(EventNode.open_chooser(made, 0, AUGMENT, _pool(HERMIT), _catalog))
	await goto(SCREEN_EVENT, "event_pick_unit")


# EventPlace: the vial onto a full Pouch, then the replace step for the Potion held there.
func _full_pouch() -> void:
	var made: CampaignSession = _shown(FESTIVAL, 1)
	if made == null:
		return
	var holder: UnitInstance = _soldier(made.run.seat_run(0))
	_give_pouch(made, holder, POUCH_ID)
	note("%s: a %s staged in a soldier's Pouch" % [FESTIVAL, POUCH_ID])
	await goto(SCREEN_EVENT, "event_options_festival")
	var panel: EventPanel = scene().call(&"get_panel")
	panel.get_cards()[EMBERS].pressed.emit()
	await frames(SETTLE_FRAMES)
	if panel.get_step() != EventPanel.Step.PLACEMENT:
		fail("the vial's placement didn't open: %s" % [panel.get_status_text()])
		return
	await capture("event_place_full_pouch")
	var replacing: Button = null
	for button: Button in panel.get_placement_panel().get_choice_buttons():
		var row: UnitPickRow = button as UnitPickRow
		if row != null and row.entry.preview.begins_with("Replaces ") and not button.disabled:
			replacing = button
			break
	if replacing == null:
		fail("no choice replaces the Potion on the full Pouch")
		return
	replacing.pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("event_place_replace")


# EventRuneDiscard: the library's rune with every slot full.
func _rune_discard() -> void:
	var made: CampaignSession = _shown(LIBRARY, 1)
	if made == null:
		return
	_fill_runes(made, made.run.seat_run(0))
	note("%s: every rune slot staged full" % [LIBRARY])
	await goto(SCREEN_EVENT, "event_options_library")
	var panel: EventPanel = scene().call(&"get_panel")
	panel.get_cards()[INFUSION].pressed.emit()
	await frames(SETTLE_FRAMES)
	if panel.get_step() != EventPanel.Step.RUNE:
		fail("the rune discard didn't open: %s" % [panel.get_status_text()])
		return
	await capture("event_rune_discard")


# EventOutcomeLines: Pour It Away taken, its outcome led by a sample outcome line.
func _outcome_line() -> void:
	var goblet: EventDefinition = _events.event(DARK_GOBLET)
	if goblet == null:
		fail("the outcome line shot needs %s in data/events/" % [DARK_GOBLET])
		return
	var sampled: EventDefinition = goblet.duplicate(true) as EventDefinition
	sampled.options[POUR].outcome_text = SAMPLE_OUTCOME
	note("%s: a copy with a sample outcome line on Pour It Away" % [DARK_GOBLET])
	var pool: EventPool = EventPool.new([sampled])
	var made: CampaignSession = _session(1)
	if made == null or not _stage(made, sampled):
		return
	_use(made, 0)
	made.submit(EventNode.choose(made, 0, POUR, null, pool, _catalog))
	node(^"SceneRouter").call(&"goto_screen", SCREEN_EVENT)
	await frames(SETTLE_FRAMES)
	# The screen shows the game's pool, which holds the goblet without the line: reopened on
	# the copy's.
	scene().call(&"reopen", pool, _catalog)
	await frames(SETTLE_FRAMES)
	await capture("event_outcome_line")


# EventOutcomeFight: the toll's Fight taken alone, its Leave become Fight.
func _outcome_fight() -> void:
	var made: CampaignSession = _shown(BANDIT_TOLL, 1)
	if made == null:
		return
	made.submit(EventNode.choose(made, 0, FIGHT, null, _pool(BANDIT_TOLL), _catalog))
	await goto(SCREEN_EVENT, "event_outcome_fight")


# EventRecruit8: the volunteer into an army grown to 8 and full, which unit leaves.
func _recruit_eight() -> void:
	var made: CampaignSession = _shown(MERCENARY_CAMP, 1)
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
	note("%s: the army grown to %d and filled with %ss" % [
		MERCENARY_CAMP, seat_run.army.size(), FILL_TYPE,
	])
	await goto(SCREEN_EVENT, "event_options_camp")
	var panel: EventPanel = scene().call(&"get_panel")
	panel.get_cards()[VOLUNTEER].pressed.emit()
	await frames(SETTLE_FRAMES)
	if panel.get_step() != EventPanel.Step.LEAVING:
		fail("the volunteer's leaving step didn't open: %s" % [panel.get_status_text()])
		return
	await capture("event_recruit_8")


# CoopEvent in count seats: the toll's vote with every teammate but the last voted, then the
# goblet with seat 1 chosen and the rest still choosing, each seen by seat 0.
func _team_sizes(count: int) -> void:
	var voting: CampaignSession = _shown(BANDIT_TOLL, count)
	if voting != null:
		for seat: int in range(1, count - 1):
			voting.submit(EventNode.vote(voting, seat, FIGHT, _pool(BANDIT_TOLL), _catalog))
		await goto(SCREEN_EVENT, "coop_event_vote_%d" % [count])
	var alone: CampaignSession = _shown(DARK_GOBLET, count)
	if alone != null:
		alone.submit(EventNode.choose(alone, 1, POUR, null, _pool(DARK_GOBLET), _catalog))
		await goto(SCREEN_EVENT, "coop_event_alone_%d" % [count])


# A seeded run of count seats with event_id open at its first node, made the session shown to
# seat 0; null, with a FAIL line, when it can't be.
func _shown(event_id: String, count: int) -> CampaignSession:
	var event: EventDefinition = _events.event(event_id)
	if event == null:
		fail("the event state shots need %s in data/events/" % [event_id])
		return null
	var made: CampaignSession = _session(count)
	if made == null or not _stage(made, event):
		return null
	_use(made, 0)
	return made


# The pool of event_id alone, as the screens draw it.
func _pool(event_id: String) -> EventPool:
	return EventPool.new([_events.event(event_id)])


# Makes made the session in CampaignService, seen by seat.
func _use(made: CampaignSession, seat: int) -> void:
	node(^"CampaignService").set(&"session", made)
	node(^"CampaignService").call(&"set_local_seat", seat)


# A new run of count seats on RUN_SEED, as CampaignService builds one, every starting offer put
# aside; null, with a FAIL line, when it can't be built.
func _session(count: int) -> CampaignSession:
	var seats: PackedInt32Array = []
	var factions: Dictionary[int, String] = {}
	for seat: int in count:
		seats.append(seat)
		factions[seat] = FACTION
	var mode: CampaignData.Mode = (
			CampaignData.Mode.SOLO if count == 1 else CampaignData.Mode.MULTIPLAYER
	)
	var made: CampaignSession = CampaignSession.new(mode, RUN_SEED, seats)
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			_catalog,
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		fail("a %d-seat run for the event states couldn't be built: %s" % [count, start.problems])
		return null
	made.run = start.run
	for seat: int in made.seats:
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts made inside a floor 1 node made an Unknown one rolled as an event, and opens event there
# from a pool of it alone. Returns whether it opened.
func _stage(made: CampaignSession, event: EventDefinition) -> bool:
	var run: CampaignRunState = made.run
	var first: int = run.graph.nodes_on_floor(1)[0]
	run.graph.set_node_type(first, CampaignGraph.NodeType.UNKNOWN)
	run.visited.append(first)
	run.floor_number = run.visited.size()
	run.node = first
	run.flow.stage = RunFlow.Stage.NODE
	run.flow.unknown = UnknownResolution.EVENT
	var batch: CampaignBatch = made.submit(EventNode.open(
			made, EventPool.new([event]), _catalog, CombatRewardRules.load_default()
	))
	if batch == null or batch.is_rejected():
		fail("%s didn't open: %s" % [
			event.id, "no batch" if batch == null else batch.rejected_reason,
		])
		return false
	return true


# Fills every rune slot of seat_run with a rune of the catalog, in id order.
func _fill_runes(made: CampaignSession, seat_run: SeatRun) -> void:
	var runes: Array[Resource] = _catalog.all_of(EffectCatalog.Kind.RUNE)
	if runes.is_empty():
		note("the catalog holds no runes, so the slots stay as they were")
		return
	for index: int in seat_run.rune_slots.size():
		var rune: RuneDefinition = runes[index % runes.size()] as RuneDefinition
		seat_run.rune_slots[index] = SeatRun.RuneSlot.new(made.ids.next_rune_id(rune.id), rune.id)


# Gives unit a new item_id item in its Pouch; a NOTE for no unit.
func _give_pouch(made: CampaignSession, unit: UnitInstance, item_id: String) -> void:
	if unit == null:
		note("no soldier to give a %s, so the Pouch isn't full" % [item_id])
		return
	var item: ItemInstance = ItemInstance.new(made.ids.next_item_id(item_id), item_id)
	made.run.seat_run(0).items[item.instance_id] = item
	ItemPlacement.put_item(unit, Loadout.Slot.POUCH, item.instance_id)


# The seat's living unit that isn't the commander, first in roster order; null for none.
func _soldier(seat_run: SeatRun) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			return unit
	return null
