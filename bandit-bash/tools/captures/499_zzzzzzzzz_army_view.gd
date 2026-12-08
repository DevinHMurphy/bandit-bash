# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzz_army_view.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The tabbed army view (the Army and CoopSwaps boards) on seeded runs standing in for the run in
## CampaignService, as 490_coop_map's do, which saves nothing: in 2 and 4 seats on the map, Gear
## beside its tabs (a Pouch item and a trinket staged to show the placeholder mark), Team, and
## Swaps in each state (none, sent, declined, offered, swapped; at 4 seats several at once); solo,
## Gear with 8 units; at a Camp, an item being moved with the carrying banner and outlines. Every
## swap is staged on the session as its command would resolve. The run comes back after, on its
## map, so 500 starts as before. Runs after 499_zzzzzzzz_treasure_camp by name.[br]
## Needs: the map, as 499_zzzzzzzz_treasure_camp leaves it.

# SceneRouter.Screen values the base doesn't list (see the base's class doc).
const SCREEN_CAMP: int = 15

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

const SEAT_COUNTS: Array[int] = [2, 4]

# The army size staged for the 8-unit shot, the archers that fill it, and the source both are
# logged under.
const LARGE_ARMY: int = 8
const FILL_TYPE: String = "archer"
const STAGED_SOURCE: String = "capture"

# A Pouch item and a trinket with no art of their own yet, staged for the placeholder mark.
const POUCH_ITEM: String = "adept_anchovy"
const TRINKET: String = "band_of_fortune"

var _made: CampaignSession = null
var _catalog: EffectCatalog.Index = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the army view shots need the map (screen %d)" % [router_screen()])
		return true
	_catalog = EffectCatalog.index()
	var solo: CampaignSession = campaign()
	note("army view shots: seeded runs stand in for the solo run, for the host")
	for count: int in SEAT_COUNTS:
		_made = _new_run(count)
		if _made == null:
			continue
		_use(_made)
		await _coop(count)
		_made.close()
	await _gear_eight()
	await _carrying()
	_use(solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


# On the co-op map: Gear, Team, then every swap state on Swaps.
func _coop(count: int) -> void:
	var prefix: String = "army_coop%d_" % [count]
	var host: int = CampaignData.HOST_SEAT
	var seat_run: SeatRun = _made.run.seat_run(host)
	_give_pouch(seat_run, seat_run.army[0])
	_add_to_convoy(seat_run, TRINKET)
	note("%sgear: a %s in the first unit's Pouch and a %s in the convoy" % [
		prefix, POUCH_ITEM, TRINKET,
	])
	await goto(SCREEN_MAP, prefix + "map")
	(scene().call(&"get_army_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	var army: ArmyView = scene().call(&"get_army_view")
	if not army.visible:
		fail("the army button didn't open the army view")
		return
	await capture(prefix + "gear")
	army.show_tab(ArmyView.Tab.TEAM)
	await frames(SETTLE_FRAMES)
	await capture(prefix + "team")
	army.show_tab(ArmyView.Tab.SWAPS)
	await frames(SETTLE_FRAMES)
	await capture(prefix + "swaps_none")
	var mine: PackedStringArray = _swappable(host)
	var theirs: PackedStringArray = _swappable(1)
	if mine.size() < 2 or theirs.is_empty():
		fail("the host or its teammate has too few units to swap")
		army.close()
		return
	if count > 2:
		await _four_seats(prefix, mine, army)
	_made.submit(ProposeSwapCommand.new(host, mine[0], 1, theirs[0]))
	await frames(SETTLE_FRAMES)
	await capture(prefix + "swaps_sent")
	_made.submit(AnswerSwapCommand.new(1, host, false, mine[0], theirs[0]))
	await frames(SETTLE_FRAMES)
	await capture(prefix + "swaps_declined")
	_made.submit(ProposeSwapCommand.new(1, theirs[0], host, mine[0]))
	await frames(SETTLE_FRAMES)
	await capture(prefix + "swaps_offered")
	_made.submit(AnswerSwapCommand.new(host, 1, true, theirs[0], mine[0]))
	await frames(SETTLE_FRAMES)
	await capture(prefix + "swaps_swapped")
	army.show_tab(ArmyView.Tab.GEAR)
	await frames(SETTLE_FRAMES)
	await capture(prefix + "gear_swapped")
	army.close()
	await frames(SETTLE_FRAMES)


# At 4 seats, three cards at once: the host's offer to Player 4 declined, Player 3's offer to the
# host, and the host's offer to Player 2 sent; then the run's swaps put back for the 2-seat states.
func _four_seats(prefix: String, mine: PackedStringArray, army: ArmyView) -> void:
	var host: int = CampaignData.HOST_SEAT
	var fourth: PackedStringArray = _swappable(3)
	var third: PackedStringArray = _swappable(2)
	var second: PackedStringArray = _swappable(1)
	if fourth.is_empty() or third.is_empty():
		fail("a teammate has no unit to swap")
		return
	_made.submit(ProposeSwapCommand.new(host, mine[0], 3, fourth[0]))
	_made.submit(AnswerSwapCommand.new(3, host, false, mine[0], fourth[0]))
	_made.submit(ProposeSwapCommand.new(2, third[0], host, mine[1]))
	_made.submit(ProposeSwapCommand.new(host, mine[0], 1, second[0]))
	await frames(SETTLE_FRAMES)
	await capture(prefix + "swaps_mixed")
	_made.submit(WithdrawSwapCommand.new(host, 1))
	_made.submit(WithdrawSwapCommand.new(2, host))
	army.refresh_swaps()


# Solo on the map: Gear with 8 units, the army grown and filled with archers.
func _gear_eight() -> void:
	_made = _new_run(1)
	if _made == null:
		return
	var seat_run: SeatRun = _made.run.seat_run(0)
	var grow: int = LARGE_ARMY - RunOperations.max_army_size(seat_run, _catalog)
	RunOperations.grow_army(_made.run, 0, grow, _catalog, STAGED_SOURCE, STAGED_SOURCE)
	while seat_run.army.size() < RunOperations.max_army_size(seat_run, _catalog):
		var joining: RecruitOffer = RecruitOffer.make(_catalog, FILL_TYPE, "", 1, _made.ids)
		if joining == null:
			fail("no %s to fill the army with" % [FILL_TYPE])
			return
		RunOperations.recruit(_made.run, 0, joining, STAGED_SOURCE)
	note("army_gear_8: the army grown to %d and filled with %ss" % [
		seat_run.army.size(), FILL_TYPE,
	])
	_use(_made)
	await goto(SCREEN_MAP, "army_solo_map")
	(scene().call(&"get_army_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("army_gear_8")
	(scene().call(&"get_army_view") as ArmyView).close()
	await frames(SETTLE_FRAMES)


# At a Camp: a convoy weapon of the second unit's default type picked up from the convoy, focus on
# it as a click leaves it, the banner naming it and the slots it can go to outlined.
func _carrying() -> void:
	_made = _new_run(1)
	if _made == null:
		return
	if not _stage_node(_made.run, CampaignGraph.NodeType.CAMP):
		fail("the seeded map has no Camp")
		return
	var seat_run: SeatRun = _made.run.seat_run(0)
	var weapon: WeaponDefinition = seat_run.army[1].default_weapon(_catalog)
	if weapon == null:
		fail("the second unit has no default weapon to stage")
		return
	var item_id: String = _add_to_convoy(seat_run, weapon.id)
	_give_pouch(seat_run, seat_run.army[0])
	note("army_carrying: a %s staged in the convoy and picked up" % [weapon.display_name])
	_use(_made)
	await goto(SCREEN_CAMP, "army_camp")
	(scene().call(&"get_army_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	var army: ArmyView = scene().call(&"get_army_view")
	for row: ConvoyItemRow in army.get_convoy_panel().get_rows():
		if row.item_id == item_id:
			row.get_item_button().grab_focus()
			row.get_item_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	if army.get_carrying() != item_id:
		fail("the staged weapon wasn't picked up")
	await capture("army_carrying")
	army.close()
	await frames(SETTLE_FRAMES)


# Makes made the session in CampaignService, seen by the host's seat.
func _use(made: CampaignSession) -> void:
	node(^"CampaignService").set(&"session", made)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)


# A new run of count seats on RUN_SEED, as CampaignService builds one, every starting offer put
# aside so the map opens; null, with a FAIL line, when it can't be built.
func _new_run(count: int) -> CampaignSession:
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
		fail("a %d-seat run couldn't be built: %s" % [count, start.problems])
		return null
	made.run = start.run
	for seat: int in seats:
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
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


# Seat's units a swap may name, in army order.
func _swappable(seat: int) -> PackedStringArray:
	var found: PackedStringArray = []
	for unit: UnitInstance in _made.run.seat_run(seat).army:
		if UnitSwap.unit_problem(_made.run, seat, unit.instance_id).is_empty():
			found.append(unit.instance_id)
	return found


# A new POUCH_ITEM in unit's Pouch and seat_run's items.
func _give_pouch(seat_run: SeatRun, unit: UnitInstance) -> void:
	var item_id: String = _made.ids.next_item_id(POUCH_ITEM)
	seat_run.items[item_id] = ItemInstance.new(item_id, POUCH_ITEM)
	unit.pouch_id = item_id


# A new item of definition_id in seat_run's convoy; returns its id.
func _add_to_convoy(seat_run: SeatRun, definition_id: String) -> String:
	var item_id: String = _made.ids.next_item_id(definition_id)
	seat_run.items[item_id] = ItemInstance.new(item_id, definition_id)
	seat_run.convoy.append(item_id)
	return item_id
