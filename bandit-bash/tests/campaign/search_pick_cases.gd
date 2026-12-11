# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     search_pick_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## Search picks ([SearchPick], [SearchPickCommand]) on real solo and 2-seat runs and battles, each
## against a twin battle with nothing found: a rack's weapon pick and a house's consumable pick (the
## find first, then rolled offers of the source's kind, all different), a house's gold paid with no
## pick, several searches in order with the item pick and rare offset untouched, a full convoy's
## take refused to the convoy but placed by scrapping, a skip, Leave waiting on every pick, a quit
## and resume mid-pick, co-op seats getting their own map's picks only (the command over the wire
## too), and shelves, chests and a Boss's finds reaching the run as before.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RUN_SEED: int = 0x0B39
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const HOUSE_GOLD: int = 17
const HOUSE_ITEM: String = "adept_anchovy"
const RACK_WEAPON: String = "mage_blade"
const INGREDIENT: String = "bastion_crab"
const CHEST_ITEM: String = "buckler"
const RUNE: String = "aegis"

var _pools: CombatMapPools = null
var _catalog: EffectCatalog.Index = null
var _rules: CombatRewardRules = null
var _report: Callable


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_pools = CombatMapPools.load_default()
	_catalog = EffectCatalog.index()
	_rules = CombatRewardRules.load_default()
	_test_rack()
	_test_house()
	_test_house_gold()
	_test_several()
	_test_full_convoy()
	_test_skip_and_leave()
	_test_resume()
	_test_coop()
	_test_shelves_and_chest()
	_test_boss()


# A rack's find becomes a weapon pick: the found weapon first, then weapons rolled to the reward
# pick's count, all different; nothing enters the convoy or records GAINED until taken.
func _test_rack() -> void:
	var twin: CampaignRunState = _won_battle(1, {})
	var looted: CampaignRunState = _won_battle(1, {0: {0: [_find("weapon", RACK_WEAPON)]}})
	var picks: Array[SearchPick] = _picks(looted, 0)
	var pick: ItemPick = picks[0].pick if picks.size() == 1 else null
	_check("UR32 rack: a searched rack adds a weapon pick, its weapon first", (
			pick != null
			and picks[0].source == SearchPick.Source.WEAPON_RACK
			and pick.slot == ItemPick.Slot.WEAPON
			and pick.offers.size() == _rules.offer_count
			and pick.offers[0].definition_id == RACK_WEAPON
			and _is_all_kind(pick, EffectCatalog.Kind.WEAPON)
			and _is_all_different(pick)
			and not pick.is_resolved
	), _describe(picks))
	_check("UR32 rack: the find waits in the pick, not the convoy", (
			looted != null and twin != null
			and looted.seat_run(0).convoy == twin.seat_run(0).convoy
			and _gained(looted).is_empty()
	))


# A house's consumable becomes a pick of consumables from the house's own pool, its find first.
func _test_house() -> void:
	var looted: CampaignRunState = _won_battle(1, {0: {0: [_find("consumable", HOUSE_ITEM)]}})
	var picks: Array[SearchPick] = _picks(looted, 0)
	var pick: ItemPick = picks[0].pick if picks.size() == 1 else null
	var house_ids: PackedStringArray = []
	for definition: ItemDefinition in SearchPick.candidates_for(SearchPick.Source.HOUSE, _catalog):
		house_ids.append(definition.id)
	var others_in_pool: bool = pick != null
	if pick != null:
		for index: int in range(1, pick.offers.size()):
			others_in_pool = others_in_pool and house_ids.has(pick.offers[index].definition_id)
	_check("UR32 house: a house's consumable adds a pick of the house's consumables", (
			pick != null
			and picks[0].source == SearchPick.Source.HOUSE
			and pick.slot == ItemPick.Slot.POUCH
			and pick.offers.size() == _rules.offer_count
			and pick.offers[0].definition_id == HOUSE_ITEM
			and others_in_pool
			and _is_all_different(pick)
	), _describe(picks))


# A house's gold is paid at once and adds no pick.
func _test_house_gold() -> void:
	var twin: CampaignRunState = _won_battle(1, {})
	var looted: CampaignRunState = _won_battle(
			1, {0: {0: [{"kind": "gold", "amount": HOUSE_GOLD}]}}
	)
	_check("UR32 house: gold is paid at once, with no pick", (
			looted != null and twin != null
			and looted.seat_run(0).gold == twin.seat_run(0).gold + HOUSE_GOLD
			and not looted.seat_run(0).pending_offers.has(SearchPick.OFFER_KEY)
	))


# Three searches: three picks in the order searched, while the combat's item pick and the seat's
# rare offset are the twin's, since the search picks draw last and leave the offset alone.
func _test_several() -> void:
	var twin: CampaignRunState = _won_battle(1, {})
	var loot: Array = [
		_find("consumable", HOUSE_ITEM),
		_find("weapon", RACK_WEAPON),
		{"kind": "gold", "amount": HOUSE_GOLD},
		_find("consumable", HOUSE_ITEM),
	]
	var looted: CampaignRunState = _won_battle(1, {0: {0: loot}})
	var picks: Array[SearchPick] = _picks(looted, 0)
	var sources: Array[SearchPick.Source] = []
	for each: SearchPick in picks:
		sources.append(each.source)
	var expected: Array[SearchPick.Source] = [
		SearchPick.Source.HOUSE, SearchPick.Source.WEAPON_RACK, SearchPick.Source.HOUSE,
	]
	var item_pick: ItemPick = null if looted == null else ItemPick.pending(looted.seat_run(0))
	var twin_pick: ItemPick = null if twin == null else ItemPick.pending(twin.seat_run(0))
	_check("UR32 several: each search adds its own pick, in the order searched", (
			sources == expected
	), str(sources))
	_check("UR32 several: the item pick and the rare offset are the twin battle's", (
			item_pick != null and twin_pick != null
			and JSON.stringify(item_pick.capture()) == JSON.stringify(twin_pick.capture())
			and looted.seat_run(0).rare_offset == twin.seat_run(0).rare_offset
	))


# With a full convoy, a take to the convoy is refused and changes nothing; taking it by scrapping
# pays its scrap value, so nothing found is lost without the player's choice.
func _test_full_convoy() -> void:
	var looted: CampaignRunState = _won_battle(
			1, {0: {0: [_find("weapon", RACK_WEAPON)]}}, true
	)
	if looted == null:
		_check("UR32 full convoy: the battle ran", false)
		return
	var seat_run: SeatRun = looted.seat_run(0)
	var before: String = _economy(looted)
	var refused: CampaignBatch = looted.resolve(SearchPickCommand.new(0, 0, 0))
	var unchanged: bool = _economy(looted) == before
	var gold_before: int = seat_run.gold
	var scrap: ItemPlacement = ItemPlacement.new(ItemPlacement.Destination.SCRAP)
	var scrapped: CampaignBatch = looted.resolve(SearchPickCommand.new(0, 0, 0, scrap))
	var pick: ItemPick = _picks(looted, 0)[0].pick
	_check("UR32 full convoy: a take to a full convoy is refused and changes nothing", (
			refused.is_rejected() and unchanged
	), refused.rejected_reason)
	_check("UR32 full convoy: taking it by scrapping pays and settles the pick", (
			not scrapped.is_rejected()
			and seat_run.gold > gold_before
			and pick.is_resolved and pick.taken == 0
	), scrapped.rejected_reason)


# A skip settles a pick with nothing gained; Leave waits until every search pick is settled, then
# clears them.
func _test_skip_and_leave() -> void:
	var looted: CampaignRunState = _won_battle(
			1, {0: {0: [_find("weapon", RACK_WEAPON), _find("consumable", HOUSE_ITEM)]}}
	)
	if looted == null:
		_check("UR32 skip: the battle ran", false)
		return
	looted.resolve(ItemPickCommand.new(0, ItemPickCommand.SKIP))
	var convoy: PackedStringArray = looted.seat_run(0).convoy.duplicate()
	var skipped: CampaignBatch = looted.resolve(SearchPickCommand.new(0, 0))
	var early_leave: CampaignBatch = looted.resolve(LeaveNodeCommand.new(0))
	var again: CampaignBatch = looted.resolve(SearchPickCommand.new(0, 0))
	var taken: CampaignBatch = looted.resolve(SearchPickCommand.new(0, 1, 0))
	var picks: Array[SearchPick] = _picks(looted, 0)
	_check("UR32 skip: a skipped search pick is settled with nothing gained", (
			not skipped.is_rejected() and skipped.facts.is_empty()
			and picks.size() == 2
			and picks[0].pick.is_resolved and picks[0].pick.taken == ItemPick.NOT_TAKEN
			and again.is_rejected()
	), skipped.rejected_reason)
	_check("UR32 skip: Leave waits on an open search pick", early_leave.is_rejected())
	_check("UR32 skip: a take goes to the convoy with GAINED", (
			not taken.is_rejected()
			and looted.seat_run(0).convoy.size() == convoy.size() + 1
			and Fixture.kinds(taken).has(CampaignFact.Kind.GAINED)
	), taken.rejected_reason)
	var left: CampaignBatch = looted.resolve(LeaveNodeCommand.new(0))
	_check("UR32 skip: once all are settled Leave goes, clearing the picks", (
			not left.is_rejected()
			and not looted.seat_run(0).pending_offers.has(SearchPick.OFFER_KEY)
	), left.rejected_reason)


# A quit mid-pick: every section through JSON gives back the same picks, one settled and one open,
# and the open one is taken on the continued run as on the first.
func _test_resume() -> void:
	var looted: CampaignRunState = _won_battle(
			1, {0: {0: [_find("weapon", RACK_WEAPON), _find("consumable", HOUSE_ITEM)]}}
	)
	if looted == null:
		_check("UR32 resume: the battle ran", false)
		return
	looted.resolve(SearchPickCommand.new(0, 0))
	var resumed: CampaignRunState = Fixture.through_json(looted)
	var same: bool = (
			resumed != null
			and JSON.stringify(_picks(resumed, 0).map(_capture))
					== JSON.stringify(_picks(looted, 0).map(_capture))
	)
	var first: CampaignBatch = looted.resolve(SearchPickCommand.new(0, 1, 1))
	var second: CampaignBatch = (
			null if resumed == null else resumed.resolve(SearchPickCommand.new(0, 1, 1))
	)
	_check("UR32 resume: a quit mid-pick gives back the same picks", same)
	_check("UR32 resume: the continued run takes the open pick as the first did", (
			second != null
			and not first.is_rejected() and not second.is_rejected()
			and _describe(_picks(resumed, 0)) == _describe(_picks(looted, 0))
			and resumed.seat_run(0).convoy == looted.seat_run(0).convoy
	), "%s / %s" % [
		"" if second == null else second.rejected_reason, first.rejected_reason,
	])


# Two seats, both maps won: seat 1's unit searched a rack on seat 0's map, which goes to seat 0;
# seat 1's own map gave a house's consumable. Each seat has only its own map's pick, and a
# command for it survives the wire.
func _test_coop() -> void:
	var looted: CampaignRunState = _won_battle(2, {
		0: {1: [_find("weapon", RACK_WEAPON)]},
		1: {1: [_find("consumable", HOUSE_ITEM)]},
	}, false, true)
	var zero: Array[SearchPick] = _picks(looted, 0)
	var one: Array[SearchPick] = _picks(looted, 1)
	_check("UR32 co-op: each seat gets the picks from its own map only", (
			zero.size() == 1 and zero[0].source == SearchPick.Source.WEAPON_RACK
			and one.size() == 1 and one[0].source == SearchPick.Source.HOUSE
	), "%s / %s" % [_describe(zero), _describe(one)])
	var sent: SearchPickCommand = SearchPickCommand.new(
			1, 0, 2, ItemPlacement.new(ItemPlacement.Destination.SCRAP)
	)
	var read: CampaignCommand = CampaignCommand.from_wire(
			JSON.parse_string(JSON.stringify(sent.to_wire())) as Array
	)
	var arrived: SearchPickCommand = read as SearchPickCommand
	_check("UR32 co-op: a search pick command crosses the wire whole", (
			arrived != null
			and arrived.seat == 1 and arrived.search_index == 0 and arrived.index == 2
			and arrived.placement.destination == ItemPlacement.Destination.SCRAP
			and HostFill.NOTHING_TO_FILL.has(SearchPickCommand.WIRE_TYPE)
	))
	if looted == null:
		return
	var other_seat: CampaignBatch = looted.resolve(SearchPickCommand.new(1, 1))
	_check("UR32 co-op: a seat can't settle a pick it doesn't have", other_seat.is_rejected())


# A food shelf's ingredient and a chest's item go to the convoy, a book shelf's rune to a slot,
# each with GAINED, and none adds a pick.
func _test_shelves_and_chest() -> void:
	var twin: CampaignRunState = _won_battle(1, {})
	var loot: Array = [
		_find("ingredient", INGREDIENT),
		_find("rune", RUNE),
		{"kind": "item", "rarity": "common", MapObjects.CONTENTS_ID_KEY: CHEST_ITEM},
	]
	var looted: CampaignRunState = _won_battle(1, {0: {0: loot}})
	_check("UR32 shelves: shelves and chests reach the run as before, with no pick", (
			looted != null and twin != null
			and looted.seat_run(0).convoy.size() == twin.seat_run(0).convoy.size() + 2
			and _gained(looted) == PackedStringArray([INGREDIENT, RUNE, CHEST_ITEM])
			and not looted.seat_run(0).pending_offers.has(SearchPick.OFFER_KEY)
	), str(_gained(looted)))


# After a Boss, which offers no picks, a house's and a rack's finds go to the convoy as before.
func _test_boss() -> void:
	var loot: Array = [_find("consumable", HOUSE_ITEM), _find("weapon", RACK_WEAPON)]
	var looted: CampaignRunState = _won_battle(
			1, {0: {0: loot}}, false, false, CampaignGraph.NodeType.BOSS
	)
	_check("UR32 boss: a Boss's finds go to the convoy, with no pick", (
			looted != null
			and not looted.seat_run(0).pending_offers.has(SearchPick.OFFER_KEY)
			and _gained(looted) == PackedStringArray([HOUSE_ITEM, RACK_WEAPON])
	), str(_gained(looted)))


# A new run of seat_count seats on RUN_SEED whose first battle at a node of node_type ends with
# seat 0's map won (every other map won too with is_all_won, else failed), with found (by seat
# whose map, then by looting seat: the loot) put on its maps first; with is_convoy_full, seat 0's
# convoy is filled first. Returns the run with the result applied; null when the battle couldn't
# begin.
func _won_battle(
		seat_count: int,
		found: Dictionary,
		is_convoy_full: bool = false,
		is_all_won: bool = false,
		node_type: CampaignGraph.NodeType = CampaignGraph.NodeType.STANDARD
) -> CampaignRunState:
	var made: CampaignSession = Fixture.session(RUN_SEED, seat_count)
	for seat: int in made.run.seat_numbers():
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	if is_convoy_full:
		var seat_run: SeatRun = made.run.seat_run(0)
		while not ItemPlacement.is_convoy_full(seat_run, _catalog):
			Fixture.add_to_convoy(seat_run, HOUSE_ITEM, made.ids)
	var battle: CombatEncounter = _begin(made, node_type)
	if battle == null:
		made.close()
		return null
	for seat: int in found:
		var map: CombatSession = battle.session_of_seat(seat)
		var by_looter: Dictionary = found[seat]
		for looter: int in by_looter:
			var taken: Array = by_looter[looter]
			map.state.map.found[looter] = taken.duplicate(true)
	for seat: int in made.run.seat_numbers():
		_end(battle.session_of_seat(seat), PLAYER if seat == 0 or is_all_won else ENEMY)
	var result: CampaignSession.BattleResult = made.collect_battle()
	var next: CampaignRunState = made.run.apply_battle(
			result, made.ids, made.reward_rolls(result), _rules, _catalog
	)
	made.end_battle()
	made.close()
	return next


# Moves made's run into a node of node_type and begins its battle, every seat's opening swap off:
# a Standard one chosen from floor 1, anything else entered directly. Null when it can't.
func _begin(made: CampaignSession, node_type: CampaignGraph.NodeType) -> CombatEncounter:
	var run: CampaignRunState = made.run
	if node_type == CampaignGraph.NodeType.STANDARD:
		for node: int in run.next_nodes():
			if run.graph.type_of(node) == CampaignGraph.NodeType.STANDARD:
				Fixture.choose(made, node)
				break
	elif not Fixture.enter(run, node_type):
		return null
	if run.node == CampaignGraph.NO_NODE:
		return null
	var request: CampaignSession.BattleRequest = run.battle_request(_pools, _catalog)
	if request == null:
		return null
	for seat: int in run.seat_numbers():
		request.opening_swap[seat] = false
	return made.begin_battle(request)


# A container's find of kind, naming definition_id.
func _find(kind: String, definition_id: String) -> Dictionary:
	return {"kind": kind, MapObjects.CONTENTS_ID_KEY: definition_id}


# seat's search picks in run; empty for a null run.
func _picks(run: CampaignRunState, seat: int) -> Array[SearchPick]:
	var none: Array[SearchPick] = []
	if run == null or run.seat_run(seat) == null:
		return none
	return SearchPick.pending(run.seat_run(seat))


# Whether every offer of pick is an item of kind.
func _is_all_kind(pick: ItemPick, kind: EffectCatalog.Kind) -> bool:
	var ids: PackedStringArray = []
	for definition: ItemDefinition in ItemPools.items_of(_catalog, [kind]):
		ids.append(definition.id)
	for offer: ItemPick.Offer in pick.offers:
		if not ids.has(offer.definition_id):
			return false
	return true


# Whether pick's offers are all of different items, with different instance ids.
func _is_all_different(pick: ItemPick) -> bool:
	var definitions: Dictionary[String, bool] = {}
	var instances: Dictionary[String, bool] = {}
	for offer: ItemPick.Offer in pick.offers:
		definitions[offer.definition_id] = true
		instances[offer.instance_id] = true
	return definitions.size() == pick.offers.size() and instances.size() == pick.offers.size()


# Seat 0's economy section as JSON text; empty for a null run.
func _economy(run: CampaignRunState) -> String:
	return "" if run == null else JSON.stringify(run.seat_run(0).capture_economy())


# A search pick's capture, for Array.map.
func _capture(each: SearchPick) -> Dictionary:
	return each.capture()


# The picks as text, for failure details.
func _describe(picks: Array[SearchPick]) -> String:
	return JSON.stringify(picks.map(_capture))


# The content ids of the GAINED facts run recorded for loot (no source effect), in order.
func _gained(run: CampaignRunState) -> PackedStringArray:
	var ids: PackedStringArray = []
	if run == null:
		return ids
	var watched: PackedStringArray = [HOUSE_ITEM, RACK_WEAPON, INGREDIENT, CHEST_ITEM, RUNE]
	for fact: CampaignFact in run.fact_log:
		if fact.kind == CampaignFact.Kind.GAINED and fact.source_effect_id.is_empty():
			if watched.has(fact.definition_id):
				ids.append(fact.definition_id)
	return ids


# Ends map's combat with winner as the winning side.
func _end(map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	map.engine.record(ended)


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
