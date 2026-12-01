# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_heal_report_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The Combat ended heals saved for the victory screens ([method CampaignRunState.apply_battle]),
## on real runs with heirlooms staged in a copy of the real catalog in Blood Mead's shape (heal
## every Your Unit). A won seat's combat report holds [code]heals[/code]: only units that gained
## HP, the HP gained (capped at max HP, halved by Cursed Blood), keyed by heirloom; a seat whose
## heals gave nothing has no key. A co-op seat whose map was lost holds them under
## [constant CampaignRunState.LOST_MAP_HEALS_KEY], read by its lost results and cleared on leaving.
## Both survive a trip through JSON; a report without the key reads as no heals, an unusable one is
## refused. A co-op client's run rebuilt from the host's capture, as its mirror rebuilds it, gives
## its results models the same heals.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RUN_SEED: int = 0x0C26
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# Two staged heirlooms in Blood Mead's shape: the first heals 9, the second 4.
const MEAD_ID: String = "test_heal_report_mead"
const MEAD_HEAL: int = 9
const SIP_ID: String = "test_heal_report_sip"
const SIP_HEAL: int = 4
const CURSED_BLOOD: String = "cursed_blood"

# A unit's HP in battle when it should gain every heal.
const LOW_HP: int = 1
# How far below max HP the capped unit ends its battle: less than the first heal.
const SHORT_BY: int = 3

# The combat report's heals key, as saved.
const HEALS_KEY: String = "heals"

var _report: Callable
var _pools: CombatMapPools = null
var _staged: EffectCatalog.Index = null
var _rules: CombatRewardRules = null


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_pools = CombatMapPools.load_default()
	_staged = _catalog_with_staged()
	_rules = CombatRewardRules.load_default()
	_test_won_report()
	_test_curse()
	_test_nothing_healed()
	_test_report_shapes()
	_test_lost_map()


# Solo, won, with both heirlooms: the commander at 1 HP gains 9 then 4; a unit 3 short gains 3 from
# the first and nothing from the second; a unit at full gains nothing. The report holds exactly
# that, equal to the facts, and keeps it through JSON.
func _test_won_report() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = made.run.seat_run(0)
	seat_run.add_heirloom(MEAD_ID)
	seat_run.add_heirloom(SIP_ID)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("won report: the battle begins", false)
		made.close()
		return
	var map: CombatSession = battle.session_of_seat(0)
	var commander: String = seat_run.commander_id
	var short: String = _unit_of(made.run, 0, 0)
	var full: String = _unit_of(made.run, 0, 1)
	map.state.unit(commander).hp = LOW_HP
	map.state.unit(short).hp = _max_hp(seat_run.unit(short)) - SHORT_BY
	_end(map, PLAYER)
	var first: int = made.run.fact_log.size()
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle())
	made.end_battle()
	if next == null:
		_check("won report: the result applies", false)
		made.close()
		return
	var report: CampaignRunState.CombatReport = CampaignRunState.read_combat_report(
			next.seat_run(0), _rules
	)
	var heals: Dictionary[String, Dictionary] = {} if report == null else report.heals
	_check("won report: only healed units, the HP each gained, keyed by heirloom in order", (
			heals.keys() == [MEAD_ID, SIP_ID]
			and _heal(heals, MEAD_ID, commander) == MEAD_HEAL
			and _heal(heals, MEAD_ID, short) == SHORT_BY
			and _heal(heals, SIP_ID, commander) == SIP_HEAL
			and _count(heals) == 3
			and _heal(heals, MEAD_ID, full) == 0
	), str(heals))
	var facts: Dictionary[String, Dictionary] = _fact_heals(next, first)
	_check("won report: the saved amounts equal the facts the heals recorded", (
			_count(heals) == _count(facts)
			and _heal(heals, MEAD_ID, commander) == _heal(facts, MEAD_ID, commander)
			and _heal(heals, MEAD_ID, short) == _heal(facts, MEAD_ID, short)
			and _heal(heals, SIP_ID, commander) == _heal(facts, SIP_ID, commander)
	), "%s / %s" % [heals, facts])
	var resumed: CampaignRunState = Fixture.through_json(next)
	var read_back: CampaignRunState.CombatReport = (
			null if resumed == null
			else CampaignRunState.read_combat_report(resumed.seat_run(0), _rules)
	)
	_check("won report: the heals come back the same through JSON, as ints", (
			read_back != null
			and read_back.heals.keys() == heals.keys()
			and _count(read_back.heals) == 3
			and _heal(read_back.heals, MEAD_ID, commander) == MEAD_HEAL
			and _heal(read_back.heals, MEAD_ID, short) == SHORT_BY
			and _heal(read_back.heals, SIP_ID, commander) == SIP_HEAL
			and typeof(read_back.heals[MEAD_ID][commander]) == TYPE_INT
	), "" if read_back == null else str(read_back.heals))
	made.close()


# With Cursed Blood (healing received 50%) the report holds the halved HP, halves up: 5.
func _test_curse() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = made.run.seat_run(0)
	seat_run.add_heirloom(MEAD_ID)
	seat_run.add_heirloom(CURSED_BLOOD)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("curse: the battle begins", false)
		made.close()
		return
	var commander: String = seat_run.commander_id
	battle.session_of_seat(0).state.unit(commander).hp = LOW_HP
	_end(battle.session_of_seat(0), PLAYER)
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle())
	made.end_battle()
	var report: CampaignRunState.CombatReport = (
			null if next == null else CampaignRunState.read_combat_report(next.seat_run(0), _rules)
	)
	var halved: int = ValueBreakdown.round_to_int(
			MEAD_HEAL * 0.5, ValueBreakdown.Rounding.HALF_UP
	)
	_check("curse: the report holds the HP Cursed Blood let through", (
			report != null and _heal(report.heals, MEAD_ID, commander) == halved
	), "" if report == null else str(report.heals))
	made.close()


# A won seat with no heirloom, and one whose heirloom found every unit at full HP: no heals key, so
# the report keeps its shape from before heals.
func _test_nothing_healed() -> void:
	for has_heirloom: bool in [false, true]:
		var label: String = "nothing healed (%s)" % [
			"every unit full" if has_heirloom else "no heirloom",
		]
		var made: CampaignSession = Fixture.session(RUN_SEED)
		if has_heirloom:
			made.run.seat_run(0).add_heirloom(MEAD_ID)
		var battle: CombatEncounter = _begin(made)
		if battle == null:
			_check("%s: the battle begins" % [label], false)
			made.close()
			continue
		_end(battle.session_of_seat(0), PLAYER)
		var next: CampaignRunState = _apply(made.run, made, made.collect_battle())
		made.end_battle()
		var raw: Variant = (
				null if next == null
				else next.seat_run(0).pending_offers.get(CampaignRunState.COMBAT_REPORT_KEY)
		)
		_check("%s: the report has no heals key" % [label], (
				raw is Dictionary and not (raw as Dictionary).has(HEALS_KEY)
				and not next.seat_run(0).pending_offers.has(CampaignRunState.LOST_MAP_HEALS_KEY)
		), str(raw))
		made.close()


# A saved report without heals reads as none; heals in any other shape are refused, as unusable
# stats are.
func _test_report_shapes() -> void:
	var base: Dictionary = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [], "stats": {},
	}
	var without: CampaignRunState.CombatReport = CampaignRunState.CombatReport.restore(
			base, _rules
	)
	var refused: bool = true
	for bad: Variant in [
		"heals", {MEAD_ID: 9}, {MEAD_ID: {"unit:1": 0}}, {MEAD_ID: {"unit:1": 2.5}}, {"": {}},
	]:
		var shaped: Dictionary = base.duplicate(true)
		shaped[HEALS_KEY] = bad
		refused = refused and CampaignRunState.CombatReport.restore(shaped, _rules) == null
	_check("report shapes: no key reads as no heals; an unusable one is refused", (
			without != null and without.heals.is_empty() and refused
	))


# Co-op: both seats hold the first heirloom. Seat 0's map is lost with its commander at 1 HP; seat
# 1's is won with its commander at 1 HP. Seat 0 gets no report and its heals under the lost map
# key; seat 1's report holds its own. Through JSON, and on a client's run rebuilt from the host's
# capture, the results models read the same; leaving the node clears the lost map's key.
func _test_lost_map() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	made.run.seat_run(0).add_heirloom(MEAD_ID)
	made.run.seat_run(1).add_heirloom(MEAD_ID)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("lost map: the battle begins", false)
		made.close()
		return
	var mine: String = made.run.seat_run(0).commander_id
	var theirs: String = made.run.seat_run(1).commander_id
	battle.session_of_seat(0).state.unit(mine).hp = LOW_HP
	battle.session_of_seat(1).state.unit(theirs).hp = LOW_HP
	_end(battle.session_of_seat(0), ENEMY)
	_end(battle.session_of_seat(1), PLAYER)
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle())
	made.end_battle()
	if next == null:
		_check("lost map: the result applies", false)
		made.close()
		return
	made.run = next
	var lost_heals: Dictionary[String, Dictionary] = CampaignRunState.read_lost_map_heals(
			next.seat_run(0)
	)
	_check("lost map: no report; its heals under the lost map key; the winner's in its report", (
			next.flow.stage == RunFlow.Stage.RESULTS
			and not next.seat_run(0).pending_offers.has(CampaignRunState.COMBAT_REPORT_KEY)
			and _heal(lost_heals, MEAD_ID, mine) == MEAD_HEAL
			and _count(lost_heals) == 1
			and not next.seat_run(1).pending_offers.has(CampaignRunState.LOST_MAP_HEALS_KEY)
			and _report_heal(next, 1, theirs) == MEAD_HEAL
	), str(lost_heals))
	var host_lines: PackedStringArray = _model_lines(made)
	var resumed: CampaignRunState = Fixture.through_json(next)
	_check("lost map: the lost map key comes back the same through JSON", (
			resumed != null
			and _heal(CampaignRunState.read_lost_map_heals(resumed.seat_run(0)), MEAD_ID, mine)
					== MEAD_HEAL
	))
	var client: CampaignSession = _client_of(made)
	var client_lines: PackedStringArray = []
	if client != null:
		client_lines = _model_lines(client)
	_check("lost map: a client's run from the host's capture gives its models the same heals", (
			client != null
			and host_lines.size() == 2
			and host_lines[0] == "lost %s %d" % [MEAD_ID, MEAD_HEAL]
			and host_lines[1] == "%s %s %d" % [theirs, MEAD_ID, MEAD_HEAL]
			and client_lines == host_lines
	), "%s / %s" % [host_lines, client_lines])
	LeaveNodeCommand.new(0).resolve(next)
	_check("lost map: leaving the node clears the lost map key", (
			not next.seat_run(0).pending_offers.has(CampaignRunState.LOST_MAP_HEALS_KEY)
			and CampaignRunState.read_lost_map_heals(next.seat_run(0)).is_empty()
	))
	if client != null:
		client.close()
	made.close()


# Each seat's results model of made's run as text: a lost seat's "lost <heirloom> <HP>" per heal,
# a won seat's "<unit> <heirloom> <HP>" per heal on each of its lines.
func _model_lines(made: CampaignSession) -> PackedStringArray:
	var lines: PackedStringArray = []
	for seat: int in made.run.seat_numbers():
		var model: CombatResultsModel = CombatResultsModel.build(made, seat, _staged, _rules)
		if model == null:
			lines.append("seat %d: no model" % [seat])
			continue
		for heal: CombatResultsModel.HealLine in model.lost_map_heals:
			lines.append("lost %s %d" % [heal.heirloom_id, heal.amount])
		for line: CombatResultsModel.XpLine in model.xp_lines + model.fallen_lines:
			for heal: CombatResultsModel.HealLine in line.heals:
				lines.append("%s %s %d" % [line.unit_id, heal.heirloom_id, heal.amount])
	return lines


# A client's session holding made's run as its mirror rebuilds it: the host's map, flow and seat
# sections captured, sent through JSON, restored and attached; null when it doesn't load.
func _client_of(made: CampaignSession) -> CampaignSession:
	var host: RunSaveSections = RunSaveSections.new()
	if host.attach(made) != ERR_DOES_NOT_EXIST:
		return null
	var sent: Dictionary = Fixture.json({
		"map": host.map.capture(),
		"flow": host.flow.capture(),
		"seats": _seat_captures(host, made.seats),
	})
	host.detach()
	var client: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, RUN_SEED, made.seats
	)
	var sections: RunSaveSections = RunSaveSections.new()
	var restored: bool = (
			sections.map.restore(sent["map"] as Dictionary) == OK
			and sections.flow.restore(sent["flow"] as Dictionary) == OK
	)
	for seat: int in made.seats:
		var parts: Dictionary = (sent["seats"] as Dictionary).get(str(seat), {})
		for section: RunSaveSections.SeatSection in sections.seat_sections:
			var data: Variant = parts.get(section.get_key(), null)
			restored = (
					restored and data is Dictionary
					and section.restore(seat, data as Dictionary) == OK
			)
	if not restored or sections.attach(client) != OK:
		client.close()
		return null
	sections.detach()
	return client


# Each seat's sections from host, by seat as a decimal string (JSON keys), then by section key.
func _seat_captures(host: RunSaveSections, seats: PackedInt32Array) -> Dictionary:
	var by_seat: Dictionary = {}
	for seat: int in seats:
		var parts: Dictionary = {}
		for section: RunSaveSections.SeatSection in host.seat_sections:
			parts[section.get_key()] = section.capture(seat)
		by_seat[str(seat)] = parts
	return by_seat


# The real catalog with the two staged heirlooms added, each Combat ended, scope Your Unit, healing
# every Your Unit by its amount.
func _catalog_with_staged() -> EffectCatalog.Index:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var index: EffectCatalog.Index = EffectCatalog.Index.new()
	for id: String in catalog.ids():
		index.add(catalog.path_of(id), catalog.definition(id))
	for row: Array in [[MEAD_ID, MEAD_HEAL], [SIP_ID, SIP_HEAL]]:
		var every: AllOfScope = AllOfScope.new()
		every.scope = EffectTerms.Scope.YOUR_UNIT
		var amount: Constant = Constant.new()
		amount.value = float(row[1] as int)
		var gain: GainResource = GainResource.new()
		gain.pool = GainResource.Pool.HP
		gain.target = every
		gain.amount = amount
		var effect: EffectDefinition = EffectDefinition.new()
		effect.id = "%s_effect" % [row[0]]
		effect.trigger = EffectTerms.Trigger.COMBAT_ENDED
		effect.scope = EffectTerms.Scope.YOUR_UNIT
		effect.operations.append(gain)
		var heirloom: HeirloomDefinition = HeirloomDefinition.new()
		heirloom.id = row[0] as String
		heirloom.display_name = row[0] as String
		heirloom.effects.append(effect)
		index.add("res://tests/campaign/%s.tres" % [row[0]], heirloom)
	index.finish()
	return index


# Moves made's run into its first floor-1 Standard combat node and begins its battle on the
# staged catalog, every seat's opening swap off; null when it can't.
func _begin(made: CampaignSession) -> CombatEncounter:
	var run: CampaignRunState = made.run
	for node: int in run.next_nodes():
		if run.graph.type_of(node) != CampaignGraph.NodeType.STANDARD:
			continue
		Fixture.choose(made, node)
		var request: CampaignSession.BattleRequest = run.battle_request(_pools, _staged)
		if request == null:
			return null
		for seat: int in run.seat_numbers():
			request.opening_swap[seat] = false
		return made.begin_battle(request)
	return null


func _apply(
		run: CampaignRunState, made: CampaignSession, result: CampaignSession.BattleResult
) -> CampaignRunState:
	return run.apply_battle(result, made.ids, made.reward_rolls(result), _rules, _staged)


# The HP heals (a report's heals shape) gave unit_id by heirloom_id; 0 when none.
func _heal(heals: Dictionary[String, Dictionary], heirloom_id: String, unit_id: String) -> int:
	if not heals.has(heirloom_id):
		return 0
	return heals[heirloom_id].get(unit_id, 0) as int


# How many unit entries heals holds, over every heirloom.
func _count(heals: Dictionary[String, Dictionary]) -> int:
	var count: int = 0
	for heirloom_id: String in heals:
		count += heals[heirloom_id].size()
	return count


# The HP seat's report in run says heirloom MEAD_ID gave unit_id; 0 with no report.
func _report_heal(run: CampaignRunState, seat: int, unit_id: String) -> int:
	var report: CampaignRunState.CombatReport = CampaignRunState.read_combat_report(
			run.seat_run(seat), _rules
	)
	return 0 if report == null else _heal(report.heals, MEAD_ID, unit_id)


# The HP_CHANGED facts of run from index first on, in the heals shape.
func _fact_heals(run: CampaignRunState, first: int) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for fact: CampaignFact in run.fact_log.slice(first):
		if fact.kind != CampaignFact.Kind.HP_CHANGED:
			continue
		var by_unit: Dictionary = found.get_or_add(fact.definition_id, {})
		by_unit[fact.actor_id] = (by_unit.get(fact.actor_id, 0) as int) + fact.amount
	return found


# The index-th unit of seat's army that isn't its commander; empty when there is none.
func _unit_of(run: CampaignRunState, seat: int, index: int = 0) -> String:
	var seat_run: SeatRun = run.seat_run(seat)
	var found: int = 0
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id == seat_run.commander_id:
			continue
		if found == index:
			return unit.instance_id
		found += 1
	return ""


func _max_hp(unit: UnitInstance) -> int:
	return unit.stats(_staged).get_int(CombatValue.Key.HP)


# Ends map's combat with winner as the winning side.
func _end(map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	map.engine.record(ended)


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
