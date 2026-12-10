# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     fallen_gear_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## A fallen unit's items at the combat's end, for tests/campaign/run_all.gd, on a real run won on
## M1 through [method CampaignRunState.apply_battle]: its weapon, trinket and Pouch item go to the
## convoy even past its cap, each with an ITEM_EQUIPPED fact naming no unit; a unit fallen before,
## as an older save keeps it, is swept at the next combat end; one on its default weapon moves
## nothing; the living keep their gear. The run handed in is never changed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const NodeFixture = preload("res://tests/campaign/node_fixture.gd")

const RUN_SEED: int = 0x3F9A12C077E1A
const M1_ID: String = "m1_greybox"

const POUCH_ITEM: String = "adept_anchovy"
const TRINKET: String = "band_of_fortune"
const FILLER: String = "lucky_coin"

var _report: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_report = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_fall_overfills_convoy()
	_test_old_fallen_swept()
	_test_default_moves_nothing()


func _test_fall_overfills_convoy() -> void:
	var session: CampaignSession = _at_combat()
	var run: CampaignRunState = session.run
	var seat_run: SeatRun = run.seat_run(0)
	var faller: UnitInstance = seat_run.army[2]
	var survivor: UnitInstance = seat_run.army[1]
	var held: PackedStringArray = _equip_all(session, faller)
	var kept: String = NodeFixture.give_pouch(seat_run, survivor, POUCH_ITEM, session.ids)
	var capacity: int = ItemPlacement.convoy_capacity(seat_run, _catalog)
	while seat_run.convoy.size() < capacity:
		NodeFixture.add_to_convoy(seat_run, FILLER, session.ids)
	var before: String = JSON.stringify(seat_run.capture_roster())
	var result: CampaignSession.BattleResult = _won_result(run)
	result.units[faller.instance_id] = _outcome(0, true)
	var next: CampaignRunState = _apply(run, result, session)
	if next == null:
		_check("fallen gear: the battle applies", false)
		return
	var after: SeatRun = next.seat_run(0)
	var fallen: UnitInstance = after.unit(faller.instance_id)
	var all_in: bool = true
	for item_id: String in held:
		all_in = all_in and after.convoy.has(item_id) and after.items.has(item_id)
	_check("fallen gear: the fallen unit's weapon, trinket and Pouch item go to a full convoy", (
			held.size() == 3 and all_in
			and fallen != null and after.fallen.has(fallen)
			and fallen.item_ids().is_empty()
			and after.convoy.size() == capacity + held.size()
			and ItemPlacement.is_convoy_full(after, _catalog)
			and JSON.stringify(seat_run.capture_roster()) == before
	), "convoy %d / %d" % [after.convoy.size(), capacity])
	_check("fallen gear: the living keep their gear", (
			after.unit(survivor.instance_id).pouch_id == kept and not after.convoy.has(kept)
	))
	var moved: PackedStringArray = []
	var named_right: bool = true
	for fact: CampaignFact in next.fact_log.slice(run.fact_log.size()):
		if fact.kind != CampaignFact.Kind.ITEM_EQUIPPED:
			continue
		moved.append(fact.actor_id)
		named_right = named_right and fact.target_id.is_empty() and fact.seat == 0 and (
				fact.definition_id == after.items[fact.actor_id].definition_id
		)
	moved.sort()
	held.sort()
	_check("fallen gear: each move is an ITEM_EQUIPPED fact naming no unit", (
			moved == held and named_right
	), str(moved))


func _test_old_fallen_swept() -> void:
	var session: CampaignSession = _at_combat()
	var run: CampaignRunState = session.run
	var seat_run: SeatRun = run.seat_run(0)
	var old: UnitInstance = seat_run.army[2]
	var pouch: String = NodeFixture.give_pouch(seat_run, old, POUCH_ITEM, session.ids)
	seat_run.army.erase(old)
	old.hp = 0
	seat_run.fallen.append(old)
	var next: CampaignRunState = _apply(run, _won_result(run), session)
	if next == null:
		_check("fallen gear (older save): the battle applies", false)
		return
	var after: SeatRun = next.seat_run(0)
	_check("fallen gear (older save): a unit fallen before is swept at the next combat end", (
			after.convoy.has(pouch) and after.unit(old.instance_id).pouch_id.is_empty()
	), str(after.convoy))


func _test_default_moves_nothing() -> void:
	var session: CampaignSession = _at_combat()
	var run: CampaignRunState = session.run
	var seat_run: SeatRun = run.seat_run(0)
	var faller: UnitInstance = seat_run.army[2]
	var convoy: int = seat_run.convoy.size()
	var result: CampaignSession.BattleResult = _won_result(run)
	result.units[faller.instance_id] = _outcome(0, true)
	var next: CampaignRunState = _apply(run, result, session)
	if next == null:
		_check("fallen gear (default): the battle applies", false)
		return
	var equipped: int = 0
	for fact: CampaignFact in next.fact_log.slice(run.fact_log.size()):
		if fact.kind == CampaignFact.Kind.ITEM_EQUIPPED:
			equipped += 1
	_check("fallen gear (default): a fall on the default weapon moves nothing", (
			faller.item_ids().is_empty()
			and next.seat_run(0).convoy.size() == convoy and equipped == 0
	), "%d facts" % [equipped])


# A new solo run with no starting offer, inside its first floor's first node.
func _at_combat() -> CampaignSession:
	var session: CampaignSession = NodeFixture.session(RUN_SEED)
	session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	session.submit(ChooseNodeCommand.new(0, session.run.graph.nodes_on_floor(1)[0]))
	return session


# Gives unit a weapon it wields, a trinket and a Pouch item; returns their ids.
func _equip_all(session: CampaignSession, unit: UnitInstance) -> PackedStringArray:
	var seat_run: SeatRun = session.run.seat_run(0)
	var weapon: WeaponDefinition = unit.default_weapon(_catalog)
	var ids: PackedStringArray = [
		NodeFixture.give_weapon(seat_run, unit, weapon.id, session.ids),
		NodeFixture.give_pouch(seat_run, unit, POUCH_ITEM, session.ids),
	]
	var trinket: String = session.ids.next_item_id(TRINKET)
	seat_run.items[trinket] = ItemInstance.new(trinket, TRINKET)
	ItemPlacement.put_item(unit, Loadout.Slot.EQUIPMENT, trinket)
	ids.append(trinket)
	return ids


func _apply(
		run: CampaignRunState, result: CampaignSession.BattleResult, session: CampaignSession
) -> CampaignRunState:
	return run.apply_battle(
			result, session.ids, session.reward_rolls(result), CombatRewardRules.load_default(),
			_catalog
	)


# A won result for the run's current node on M1, naming no seat's map, so it pays no reward.
func _won_result(run: CampaignRunState) -> CampaignSession.BattleResult:
	var result: CampaignSession.BattleResult = CampaignSession.BattleResult.new()
	result.floor_number = run.floor_number
	result.node = run.node
	result.map_id = M1_ID
	result.pool_ids = PackedStringArray([M1_ID])
	result.is_finished = true
	result.is_won = true
	return result


func _outcome(hp: int, is_fallen: bool) -> CampaignSession.UnitOutcome:
	var outcome: CampaignSession.UnitOutcome = CampaignSession.UnitOutcome.new()
	outcome.seat = 0
	outcome.hp = hp
	outcome.is_fallen = is_fallen
	return outcome


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
