# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_recruit_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The Key combat's recruit pick for tests/campaign/run_all.gd, on real runs from the real catalog:
## a won Key combat offers 3 recruits of different types at the army's level, never a basic, a
## commander or a negative prefix, drawn after the item pick and the heirloom from the seat's
## REWARD stream, and a Standard combat offers none; a short pool offers fewer and an empty one
## none; taking one (free, by the pick's source), skipping, and taking into a full army through the
## Guildhall's hand-over; every refusal; Leave waiting for it; a quit and Continue with it open,
## and a save from before the pick leaving freely; co-op, each seat its own pick, through the wire
## and checked on the host.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RUN_SEED: int = 4242
const M1_ID: String = "m1_greybox"
# Seeds of the offers rolled straight from a stream, to check what every offer holds.
const OFFER_SEEDS: int = 300

var _report: Callable
var _catalog: EffectCatalog.Index = null
var _rules: CombatRewardRules = null


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_catalog = EffectCatalog.index()
	_rules = CombatRewardRules.load_default()
	_check("key recruit: the catalog and reward rules load", _catalog != null and _rules != null)
	if _catalog == null or _rules == null:
		return
	_test_offered_on_key_only()
	_test_draw_order()
	_test_every_offer()
	_test_short_pool()
	_test_take_and_skip()
	_test_full_army()
	_test_refusals()
	_test_leave_and_resume()
	_test_restore_refused()
	_test_coop()


func _test_offered_on_key_only() -> void:
	var session: CampaignSession = _won_key(1)
	var seat_run: SeatRun = session.run.seat_run(0) if session != null else null
	var offer: KeyRecruit = KeyRecruit.pending(seat_run) if seat_run != null else null
	_check("offer: a won Key combat offers a recruit pick beside its report, open", (
			offer != null
			and not offer.is_resolved
			and offer.taken == KeyRecruit.NOT_TAKEN
			and seat_run.pending_offers.has(CampaignRunState.COMBAT_REPORT_KEY)
			and seat_run.pending_offers.has(KeyHeirloom.OFFER_KEY)
	))
	if offer == null:
		return
	var types: PackedStringArray = []
	var level: int = RecruitOffer.level_for(seat_run)
	var is_level: bool = true
	for recruit: RecruitOffer in offer.recruits:
		if not types.has(recruit.unit.unit_type_id):
			types.append(recruit.unit.unit_type_id)
		is_level = is_level and recruit.unit.level == level
	_check("offer: 3 recruits of different types, at the army's level, joining no one yet", (
			offer.recruits.size() == KeyRecruit.COUNT
			and types.size() == KeyRecruit.COUNT
			and is_level
			and seat_run.unit(offer.recruits[0].unit.instance_id) == null
	), "%s at %d" % [types, level])
	var standard: CampaignSession = Fixture.session(RUN_SEED)
	Fixture.enter(standard.run, CampaignGraph.NodeType.STANDARD)
	var plain: CampaignSession.BattleResult = _won_result(
			standard.run, CombatMapDefinition.CombatType.STANDARD
	)
	var after: CampaignRunState = standard.run.apply_battle(
			plain, standard.ids, standard.reward_rolls(plain), _rules, _catalog
	)
	_check("offer: a Standard combat offers no recruit pick", (
			after != null and KeyRecruit.pending(after.seat_run(0)) == null
	))


# The pick's draws follow the item pick's and the heirloom's on the seat's REWARD stream: the same
# draws made by hand on a fresh run of the same seed give the same types and prefixes.
func _test_draw_order() -> void:
	var session: CampaignSession = _won_key(1)
	var offer: KeyRecruit = (
			KeyRecruit.pending(session.run.seat_run(0)) if session != null else null
	)
	var by_hand: CampaignSession = Fixture.session(RUN_SEED)
	Fixture.enter(by_hand.run, CampaignGraph.NodeType.KEY)
	var result: CampaignSession.BattleResult = _won_result(
			by_hand.run, CombatMapDefinition.CombatType.KEY
	)
	var stream: RngStream = by_hand.reward_rolls(result).reward[0]
	var seat_run: SeatRun = by_hand.run.seat_run(0)
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	ItemPick.roll(stream, CombatMapDefinition.CombatType.KEY, seat_run, _rules, _catalog, ids)
	KeyHeirloom.roll(stream, seat_run, _catalog, false)
	var drawn: KeyRecruit = KeyRecruit.roll(stream, seat_run, _catalog, ids)
	_check("order: the pick is drawn after the item pick and the heirloom, on the same stream", (
			offer != null and drawn != null and _shown(offer) == _shown(drawn)
	), "%s / %s" % [
		_shown(offer) if offer != null else "none", _shown(drawn) if drawn != null else "none",
	])


func _test_every_offer() -> void:
	var seat_run: SeatRun = Fixture.session(RUN_SEED).run.seat_run(0)
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var wrong: PackedStringArray = []
	var seen: Dictionary[String, bool] = {}
	for roll_seed: int in OFFER_SEEDS:
		var offer: KeyRecruit = KeyRecruit.roll(RngStream.new(roll_seed), seat_run, _catalog, ids)
		if offer == null or offer.recruits.size() != KeyRecruit.COUNT:
			wrong.append("seed %d offered %s" % [roll_seed, offer])
			continue
		var types: Dictionary[String, bool] = {}
		for recruit: RecruitOffer in offer.recruits:
			var unit_type: UnitTypeDefinition = _catalog.unit_type(recruit.unit.unit_type_id)
			types[recruit.unit.unit_type_id] = true
			seen[recruit.unit.unit_type_id] = true
			if unit_type == null or unit_type.is_basic or unit_type.is_commander:
				wrong.append("seed %d: %s" % [roll_seed, recruit.unit.unit_type_id])
			if Guildhall.prefix_tier(recruit.unit.prefix_id, _catalog) < 0:
				wrong.append("seed %d: %s" % [roll_seed, recruit.unit.prefix_id])
			if not recruit.items.is_empty():
				wrong.append("seed %d: %s holds items" % [roll_seed, recruit.unit.instance_id])
		if types.size() != KeyRecruit.COUNT:
			wrong.append("seed %d repeats a type" % [roll_seed])
	_check("offers: never a basic, a commander, a negative prefix, a repeat or an item", (
			wrong.is_empty()
	), ", ".join(wrong.slice(0, 5)))
	var pool: PackedStringArray = RecruitOffer.pool(_catalog)
	_check("offers: every recruitable type comes up", seen.size() == pool.size(), (
			"%d of %d" % [seen.size(), pool.size()]
	))


func _test_short_pool() -> void:
	var seat_run: SeatRun = Fixture.session(RUN_SEED).run.seat_run(0)
	var two: EffectCatalog.Index = _index_of([
		_unit_type("alpha"), _unit_type("beta"), _unit_type("plain", true),
		_unit_type("lord", false, true),
	])
	var short: KeyRecruit = KeyRecruit.roll(
			RngStream.new(3), seat_run, two, InstanceIdAllocator.new()
	)
	var types: PackedStringArray = []
	if short != null:
		for recruit: RecruitOffer in short.recruits:
			types.append(recruit.unit.unit_type_id)
	types.sort()
	_check("short pool: two recruitable types offer those two, no basic or commander", (
			types == PackedStringArray(["alpha", "beta"])
	), str(types))
	var none: EffectCatalog.Index = _index_of([_unit_type("plain", true)])
	var used: RngStream = RngStream.new(5)
	var empty: KeyRecruit = KeyRecruit.roll(used, seat_run, none, InstanceIdAllocator.new())
	_check("short pool: an empty pool offers no pick and draws nothing", (
			empty == null and used.pick_index(1000) == RngStream.new(5).pick_index(1000)
	))


func _test_take_and_skip() -> void:
	var session: CampaignSession = _won_key(1)
	if session == null:
		_check("take: a won Key combat", false)
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	_make_room(seat_run)
	var offer: KeyRecruit = KeyRecruit.pending(seat_run)
	var gold: int = seat_run.gold
	var size: int = seat_run.army.size()
	var has_room: bool = size < RunOperations.max_army_size(seat_run, _catalog)
	var joining: String = offer.recruits[1].unit.instance_id
	var taken: CampaignBatch = session.submit(KeyRecruitCommand.new(0, 1))
	var twice: CampaignBatch = session.submit(KeyRecruitCommand.new(0, 0))
	var after: KeyRecruit = KeyRecruit.pending(seat_run)
	var joined: UnitInstance = seat_run.unit(joining)
	_check("take: the recruit joins last, free, recording its arrival by the pick", (
			has_room
			and not taken.is_rejected()
			and Fixture.kinds(taken) == [CampaignFact.Kind.UNIT_RECRUITED]
			and taken.facts[0].definition_id == KeyRecruit.SOURCE_ID
			and seat_run.army.size() == size + 1
			and seat_run.army[size] == joined
			and joined != null
			and joined.unit_type_id == offer.recruits[1].unit.unit_type_id
			and joined.prefix_id == offer.recruits[1].unit.prefix_id
			and seat_run.gold == gold
			and Fixture.is_whole(seat_run)
	), taken.rejected_reason)
	_check("take: once only; the pick is resolved with the one taken", (
			twice.is_rejected() and after.is_resolved and after.taken == 1
	), twice.rejected_reason)

	var skipping: CampaignSession = _won_key(1)
	var skipper: SeatRun = skipping.run.seat_run(0)
	var army_before: int = skipper.army.size()
	var skipped: CampaignBatch = skipping.submit(KeyRecruitCommand.new(0))
	var resolved: KeyRecruit = KeyRecruit.pending(skipper)
	_check("skip: records nothing, adds no one, resolves the pick", (
			not skipped.is_rejected()
			and skipped.facts.is_empty()
			and skipper.army.size() == army_before
			and resolved.is_resolved
			and resolved.taken == KeyRecruit.NOT_TAKEN
			and not KeyRecruit.is_open(skipper)
	), skipped.rejected_reason)


func _test_full_army() -> void:
	var session: CampaignSession = _won_key(1)
	if session == null:
		_check("full: a won Key combat", false)
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	_fill_army(session, seat_run)
	var offer: KeyRecruit = KeyRecruit.pending(seat_run)
	var leaving: UnitInstance = seat_run.army[1]
	var weapon: WeaponDefinition = leaving.default_weapon(_catalog)
	var item_id: String = Fixture.give_weapon(seat_run, leaving, weapon.id, session.ids)
	var no_one: CampaignBatch = session.submit(KeyRecruitCommand.new(0, 0))
	var commander: CampaignBatch = session.submit(
			KeyRecruitCommand.new(0, 0, seat_run.commander_id)
	)
	var unsettled: CampaignBatch = session.submit(
			KeyRecruitCommand.new(0, 0, leaving.instance_id)
	)
	_check("full: a full army must name a unit, never the commander, and settle its items", (
			seat_run.army.size() == RunOperations.max_army_size(seat_run, _catalog)
			and no_one.is_rejected()
			and commander.is_rejected()
			and unsettled.is_rejected()
			and KeyRecruit.is_open(seat_run)
	), "%s / %s / %s" % [
		no_one.rejected_reason, commander.rejected_reason, unsettled.rejected_reason,
	])
	var taking: KeyRecruitCommand = KeyRecruitCommand.new(0, 0, leaving.instance_id)
	taking.hand_over[item_id] = Guildhall.HandOver.CONVOY
	var size: int = seat_run.army.size()
	var joining: String = offer.recruits[0].unit.instance_id
	var replaced: CampaignBatch = session.submit(taking)
	var kinds: Array[CampaignFact.Kind] = Fixture.kinds(replaced)
	var last: CampaignFact = (
			replaced.facts[replaced.facts.size() - 1] if not replaced.facts.is_empty() else null
	)
	_check("full: the hand-over replaces the unit, its weapon to the convoy, the recruit joins", (
			not replaced.is_rejected()
			and kinds.has(CampaignFact.Kind.UNIT_DISMISSED)
			and last != null
			and last.kind == CampaignFact.Kind.UNIT_RECRUITED
			and last.definition_id == KeyRecruit.SOURCE_ID
			and seat_run.army.size() == size
			and seat_run.unit(leaving.instance_id) == null
			and seat_run.unit(joining) != null
			and seat_run.convoy.has(item_id)
			and Fixture.is_whole(seat_run)
	), replaced.rejected_reason)


func _test_refusals() -> void:
	var session: CampaignSession = _won_key(1)
	if session == null:
		_check("refusals: a won Key combat", false)
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	_make_room(seat_run)
	var out_of_range: CampaignBatch = session.submit(KeyRecruitCommand.new(0, KeyRecruit.COUNT))
	var room_named: CampaignBatch = session.submit(
			KeyRecruitCommand.new(0, 0, seat_run.army[1].instance_id)
	)
	var skip_naming: CampaignBatch = session.submit(
			KeyRecruitCommand.new(0, KeyRecruitCommand.SKIP, seat_run.army[1].instance_id)
	)
	_check("refusals: no such recruit, a unit named with room left, a skip naming a unit", (
			out_of_range.is_rejected() and room_named.is_rejected() and skip_naming.is_rejected()
			and KeyRecruit.is_open(seat_run)
	), "%s / %s / %s" % [
		out_of_range.rejected_reason, room_named.rejected_reason, skip_naming.rejected_reason,
	])
	var on_map: CampaignSession = Fixture.session(RUN_SEED)
	var standard: CampaignSession = Fixture.session(RUN_SEED)
	Fixture.enter(standard.run, CampaignGraph.NodeType.STANDARD)
	var plain: CampaignSession.BattleResult = _won_result(
			standard.run, CombatMapDefinition.CombatType.STANDARD
	)
	standard.run = standard.run.apply_battle(
			plain, standard.ids, standard.reward_rolls(plain), _rules, _catalog
	)
	_check("refusals: off a combat's results, and with no pick", (
			on_map.submit(KeyRecruitCommand.new(0)).is_rejected()
			and standard.submit(KeyRecruitCommand.new(0)).is_rejected()
	))


func _test_leave_and_resume() -> void:
	var session: CampaignSession = _won_key(1)
	if session == null:
		_check("leave: a won Key combat", false)
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	_settle_others(session, 0)
	var early: CampaignBatch = session.submit(LeaveNodeCommand.new(0))
	var offer: KeyRecruit = KeyRecruit.pending(seat_run)
	var resumed: CampaignRunState = Fixture.through_json(session.run)
	var reopened: KeyRecruit = (
			KeyRecruit.pending(resumed.seat_run(0)) if resumed != null else null
	)
	_check("leave: Leave waits for the pick; a quit and Continue keeps the same open pick", (
			early.is_rejected()
			and reopened != null
			and KeyRecruit.is_open(resumed.seat_run(0))
			and JSON.stringify(reopened.capture()) == JSON.stringify(offer.capture())
	), early.rejected_reason)
	if resumed == null:
		return
	session.run = resumed
	var joining: String = reopened.recruits[2].unit.instance_id
	var leaving: String = _last_unit(resumed.seat_run(0))
	var taken: CampaignBatch = session.submit(KeyRecruitCommand.new(0, 2, leaving))
	var left: CampaignBatch = session.submit(LeaveNodeCommand.new(0))
	_check("leave: the continued run takes from it into its full army, then Leave clears it", (
			not taken.is_rejected()
			and resumed.seat_run(0).unit(joining) != null
			and resumed.seat_run(0).unit(leaving) == null
			and not left.is_rejected()
			and not resumed.seat_run(0).pending_offers.has(KeyRecruit.OFFER_KEY)
	), "%s / %s" % [taken.rejected_reason, left.rejected_reason])

	# A save from before the pick: the Key combat's results with no pick in its pending offers.
	var older: CampaignSession = _won_key(1)
	older.run.seat_run(0).pending_offers.erase(KeyRecruit.OFFER_KEY)
	_settle_others(older, 0)
	var old_run: CampaignRunState = Fixture.through_json(older.run)
	older.run = old_run
	var old_left: CampaignBatch = (
			older.submit(LeaveNodeCommand.new(0)) if old_run != null else null
	)
	_check("leave: a Key combat saved before the pick leaves without one", (
			old_left != null and not old_left.is_rejected()
	), old_left.rejected_reason if old_left != null else "no run")


func _test_restore_refused() -> void:
	var session: CampaignSession = _won_key(1)
	var good: Dictionary = KeyRecruit.pending(session.run.seat_run(0)).capture()
	var no_recruits: Dictionary = good.duplicate(true)
	no_recruits["recruits"] = []
	var taken_open: Dictionary = good.duplicate(true)
	taken_open["taken"] = 0
	var out_of_range: Dictionary = good.duplicate(true)
	out_of_range["is_resolved"] = true
	out_of_range["taken"] = 3
	var not_bool: Dictionary = good.duplicate(true)
	not_bool["is_resolved"] = 1
	var bad_recruit: Dictionary = good.duplicate(true)
	(bad_recruit["recruits"] as Array)[0] = {"unit": "unit:1"}
	var refused: bool = true
	for data: Dictionary in [no_recruits, taken_open, out_of_range, not_bool, bad_recruit]:
		refused = refused and KeyRecruit.restore(data) == null
	var through: KeyRecruit = KeyRecruit.restore(Fixture.json(good))
	_check("restore: a pick round-trips through JSON; every malformed one is refused", (
			refused and through != null
			and JSON.stringify(through.capture()) == JSON.stringify(good)
	))


func _test_coop() -> void:
	var session: CampaignSession = _won_key(2)
	if session == null:
		_check("co-op: a won two-seat Key combat", false)
		return
	var first: KeyRecruit = KeyRecruit.pending(session.run.seat_run(0))
	var second: KeyRecruit = KeyRecruit.pending(session.run.seat_run(1))
	_check("co-op: each seat has its own pick, of its own ids", (
			first != null and second != null
			and first.recruits[0].unit.instance_id != second.recruits[0].unit.instance_id
	))
	if first == null or second == null:
		return
	# Seat 1's commands arrive over the wire; the host fills nothing in and checks each on arrival.
	var teammate_unit: String = session.run.seat_run(0).army[1].instance_id
	var crossed: CampaignBatch = session.submit(_arrived(session, [
		KeyRecruitCommand.WIRE_TYPE, 1, 0, 0, teammate_unit, [],
	]))
	var beyond: CampaignBatch = session.submit(_arrived(session, [
		KeyRecruitCommand.WIRE_TYPE, 1, 0, KeyRecruit.COUNT, "", [],
	]))
	_check("co-op: the host refuses a take naming a teammate's unit, or no such recruit", (
			crossed.is_rejected() and beyond.is_rejected()
			and KeyRecruit.is_open(session.run.seat_run(1))
	), "%s / %s" % [crossed.rejected_reason, beyond.rejected_reason])
	var decoded: CampaignCommand = CampaignCommand.from_wire(_through_json(
			KeyRecruitCommand.new(1, 0, _last_unit(session.run.seat_run(1))).to_wire()
	))
	var filled: CampaignCommand = HostFill.complete(decoded, session)
	var joining: String = second.recruits[0].unit.instance_id
	var taken: CampaignBatch = session.submit(filled)
	var again: CampaignBatch = session.submit(_arrived(session, [
		KeyRecruitCommand.WIRE_TYPE, 1, 0, 1, "", [],
	]))
	_check("co-op: seat 1's take round-trips the wire, resolves on the host, only its own pick", (
			decoded is KeyRecruitCommand
			and filled == decoded
			and not taken.is_rejected()
			and session.run.seat_run(1).unit(joining) != null
			and session.run.seat_run(0).unit(joining) == null
			and KeyRecruit.is_open(session.run.seat_run(0))
			and not KeyRecruit.is_open(session.run.seat_run(1))
			and again.is_rejected()
	), "%s / %s" % [taken.rejected_reason, again.rejected_reason])
	_settle_others(session, 0)
	_settle_others(session, 1)
	var waiting: CampaignBatch = session.submit(LeaveNodeCommand.new(1))
	var skipped: CampaignBatch = session.submit(KeyRecruitCommand.new(0))
	var left: CampaignBatch = session.submit(LeaveNodeCommand.new(1))
	_check("co-op: Leave waits for every seat's pick", (
			waiting.is_rejected() and not skipped.is_rejected() and not left.is_rejected()
	), "%s / %s / %s" % [waiting.rejected_reason, skipped.rejected_reason, left.rejected_reason])


# A run of seat_count seats at the results of a won Key combat on every seat's map; null when
# the map has no Key route or the battle doesn't apply.
func _won_key(seat_count: int) -> CampaignSession:
	var session: CampaignSession = Fixture.session(RUN_SEED, seat_count)
	if not Fixture.enter(session.run, CampaignGraph.NodeType.KEY):
		return null
	var result: CampaignSession.BattleResult = _won_result(
			session.run, CombatMapDefinition.CombatType.KEY
	)
	var won: CampaignRunState = session.run.apply_battle(
			result, session.ids, session.reward_rolls(result), _rules, _catalog
	)
	if won == null or won.flow.stage != RunFlow.Stage.RESULTS:
		return null
	session.run = won
	return session


# A won result for run's node: every seat's army standing at full HP, each seat's map won on
# turn 1.
func _won_result(
		run: CampaignRunState, combat_type: CombatMapDefinition.CombatType
) -> CampaignSession.BattleResult:
	var result: CampaignSession.BattleResult = CampaignSession.BattleResult.new()
	result.floor_number = run.floor_number
	result.node = run.node
	result.map_id = M1_ID
	result.pool_ids = PackedStringArray([M1_ID])
	result.is_finished = true
	result.is_won = true
	for seat: int in run.seat_numbers():
		for unit: UnitInstance in run.seat_run(seat).army:
			var unit_outcome: CampaignSession.UnitOutcome = CampaignSession.UnitOutcome.new()
			unit_outcome.seat = seat
			unit_outcome.hp = UnitInstance.FULL_HP
			result.units[unit.instance_id] = unit_outcome
		var outcome: CampaignSession.SeatOutcome = CampaignSession.SeatOutcome.new()
		outcome.seat = seat
		outcome.is_won = true
		outcome.combat_type = combat_type
		outcome.grade_bonus_percent = 25
		outcome.shared_xp_percent = 100
		outcome.turn = 1
		result.seats[seat] = outcome
	return result


# Skips seat's item pick and gives up its Key heirloom, so only the recruit pick holds the node.
func _settle_others(session: CampaignSession, seat: int) -> void:
	var seat_run: SeatRun = session.run.seat_run(seat)
	var pick: ItemPick = ItemPick.pending(seat_run)
	if pick != null and not pick.is_resolved:
		session.submit(ItemPickCommand.new(seat, ItemPickCommand.SKIP))
	if KeyHeirloom.is_open(seat_run):
		session.submit(KeyHeirloomCommand.new(seat, false))


# Raises seat_run's max army size by 1, so a recruit joins without replacing anyone: a starting
# army fills the faction's max.
func _make_room(seat_run: SeatRun) -> void:
	seat_run.add_value_change(CampaignValue.Key.MAX_ARMY_SIZE, 1.0, "test", "Test")


# The instance id of the last unit in seat_run's army: never its commander, who leads it.
func _last_unit(seat_run: SeatRun) -> String:
	return seat_run.army[seat_run.army.size() - 1].instance_id


# Recruits plain units into seat_run's army until it is full.
func _fill_army(session: CampaignSession, seat_run: SeatRun) -> void:
	var pool: PackedStringArray = RecruitOffer.pool(_catalog)
	var limit: int = RunOperations.max_army_size(seat_run, _catalog)
	while seat_run.army.size() < limit:
		RunOperations.recruit(session.run, seat_run.seat, RecruitOffer.make(
				_catalog, pool[0], UnitPrefixDefinition.NO_PREFIX, 1, session.ids
		), "test")


# The command wire describes, after a trip through JSON, as the host completes it on arrival.
func _arrived(session: CampaignSession, wire: Array) -> CampaignCommand:
	return HostFill.complete(CampaignCommand.from_wire(_through_json(wire)), session)


# data after a trip through JSON; empty when it doesn't come back an Array.
func _through_json(data: Array) -> Array:
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	return parsed as Array if parsed is Array else []


# offer's recruits as "type/prefix" text, in order.
func _shown(offer: KeyRecruit) -> String:
	var shown: PackedStringArray = []
	for recruit: RecruitOffer in offer.recruits:
		shown.append("%s/%s" % [recruit.unit.unit_type_id, recruit.unit.prefix_id])
	return ",".join(shown)


func _unit_type(
		id: String, is_basic: bool = false, is_commander: bool = false
) -> UnitTypeDefinition:
	var unit_type: UnitTypeDefinition = UnitTypeDefinition.new()
	unit_type.id = id
	unit_type.display_name = id.capitalize()
	unit_type.is_basic = is_basic
	unit_type.is_commander = is_commander
	return unit_type


func _index_of(definitions: Array[Resource]) -> EffectCatalog.Index:
	var index: EffectCatalog.Index = EffectCatalog.Index.new()
	for definition: Resource in definitions:
		index.add("res://fixture/%s.tres" % [EffectCatalog.id_of(definition)], definition)
	index.finish()
	return index


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
