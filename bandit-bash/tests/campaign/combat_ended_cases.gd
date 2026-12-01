# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_ended_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## Heirloom effects that run at a combat's end ([method CampaignRunState.apply_battle]), for
## tests/campaign/run_all.gd, on real runs and maps with a heirloom staged in a copy of the real
## catalog in Blood Mead's shape (Combat ended, Your Unit, heal every Your Unit 9 HP). Each living
## unit of the owner heals 9, capped at max HP, after a win and a loss, each fact naming the
## heirloom and the HP healed; a fallen unit stays fallen. In co-op the owner's commander back at
## critical HP and its unit sent to a teammate's map heal, the teammate's units don't. Cursed Blood
## halves it as it halves the Feast. Nothing else changes, Overflowing Cup included. It runs once a
## battle: not for an unfinished one, nor twice across a failed save or a quit around the end. A
## seat with no such heirloom, or an effect shape the campaign can't run, changes nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RUN_SEED: int = 0x0C08
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# The staged heirloom in Blood Mead's shape, and its heal.
const MEAD_ID: String = "test_combat_ended_mead"
const MEAD_HEAL: float = 9.0
# A staged heirloom whose Combat ended effect gives Block, which the campaign can't run.
const BLOCK_ID: String = "test_combat_ended_block"
const CURSED_BLOOD: String = "cursed_blood"
const OVERFLOWING_CUP: String = "overflowing_cup"

# A unit's HP in battle when it should gain the whole heal.
const LOW_HP: int = 1
# How far below max HP the capped unit ends its battle: less than the heal.
const SHORT_BY: int = 3

var _report: Callable
var _pools: CombatMapPools = null
var _catalog: EffectCatalog.Index = null
var _staged: EffectCatalog.Index = null
var _rules: CombatRewardRules = null


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_pools = CombatMapPools.load_default()
	_catalog = EffectCatalog.index()
	_staged = _catalog_with_staged()
	_rules = CombatRewardRules.load_default()
	_test_solo(true)
	_test_solo(false)
	_test_coop_reach()
	_test_curse()
	_test_nothing_else_fires()
	_test_unfinished_battle()
	_test_resume()
	_test_no_heirloom()
	_test_unsupported_shape()


# Solo: the commander at 1 HP gains 9, a unit 3 short gains 3 and is full, a unit at full gains
# nothing and records nothing, a fallen unit stays fallen; each heal's fact names the heirloom.
func _test_solo(won: bool) -> void:
	var label: String = "solo %s" % ["won" if won else "lost"]
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = made.run.seat_run(0)
	seat_run.add_heirloom(MEAD_ID)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("%s: the battle begins" % [label], false)
		made.close()
		return
	var map: CombatSession = battle.session_of_seat(0)
	var commander: String = seat_run.commander_id
	var short: String = _unit_of(made.run, 0, 0)
	var full: String = _unit_of(made.run, 0, 1)
	var fallen: String = _unit_of(made.run, 0, 2)
	map.state.unit(commander).hp = LOW_HP
	map.state.unit(short).hp = _max_hp(seat_run.unit(short)) - SHORT_BY
	map.state.defeat(map.engine, fallen, "")
	_end(map, PLAYER if won else ENEMY)
	var first: int = made.run.fact_log.size()
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle(), _staged)
	made.end_battle()
	if next == null:
		_check("%s: the result applies" % [label], false)
		made.close()
		return
	var after: SeatRun = next.seat_run(0)
	var heals: Dictionary[String, int] = _heals(next, first, MEAD_ID)
	# A won seat's level-up after the heal may raise a hurt unit's HP further, never lower it.
	var commander_hp: int = after.unit(commander).hp
	var healed_commander: bool = (
			commander_hp >= LOW_HP + int(MEAD_HEAL) if won
			else commander_hp == LOW_HP + int(MEAD_HEAL)
	)
	_check("%s: each living unit heals 9, its fact naming the heirloom and the HP healed" % [
		label,
	], healed_commander and _healed(heals, commander) == int(MEAD_HEAL), "%d, facts %s" % [
		commander_hp, heals,
	])
	_check("%s: capped at max HP: 3 short heals 3 and is full; at full, nothing recorded" % [
		label,
	], (
			after.unit(short).hp == UnitInstance.FULL_HP
			and _healed(heals, short) == SHORT_BY
			and not heals.has(full)
			and heals.size() == 2
	), str(heals))
	var dead: UnitInstance = after.unit(fallen)
	_check("%s: a fallen unit stays fallen" % [label], (
			dead != null and after.fallen.has(dead) and dead.hp == 0 and not heals.has(fallen)
	))
	made.close()


# Two seats swap a unit; seat 0 owns the heirloom. Its commander falls and its other unit falls on
# its lost map; its sent unit ends at 1 HP on seat 1's won map. Seat 1's visitor and commander end
# at 1 HP.
func _test_coop_reach() -> void:
	var made: CampaignSession = _swapped()
	var run: CampaignRunState = made.run
	run.seat_run(0).add_heirloom(MEAD_ID)
	var swap: UnitSwap = run.flow.swaps[0]
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("co-op: the battle begins", false)
		made.close()
		return
	var own_map: CombatSession = battle.session_of_seat(0)
	var their_map: CombatSession = battle.session_of_seat(1)
	var commander: String = run.seat_run(0).commander_id
	var their_commander: String = run.seat_run(1).commander_id
	var fallen: String = _unit_of(run, 0, 1)
	their_map.state.unit(swap.unit_a).hp = LOW_HP
	own_map.state.unit(swap.unit_b).hp = LOW_HP
	their_map.state.unit(their_commander).hp = LOW_HP
	own_map.state.defeat(own_map.engine, commander, "")
	own_map.state.defeat(own_map.engine, fallen, "")
	_end(own_map, ENEMY)
	_end(their_map, PLAYER)
	var result: CampaignSession.BattleResult = made.collect_battle()
	var first: int = run.fact_log.size()
	var next: CampaignRunState = _apply(run, made, result, _staged)
	made.end_battle()
	if next == null:
		_check("co-op: the result applies", false)
		made.close()
		return
	var mine: SeatRun = next.seat_run(0)
	var theirs: SeatRun = next.seat_run(1)
	var heals: Dictionary[String, int] = _heals(next, first, MEAD_ID)
	var critical: int = maxi(1, ValueBreakdown.round_to_int(
			result.units[commander].max_hp * _rules.fallen_commander_hp_percent / 100.0,
			ValueBreakdown.Rounding.HALF_UP
	))
	_check("co-op: the owner's commander back at critical HP gains 9", (
			mine.unit(commander).hp == critical + int(MEAD_HEAL)
			and _healed(heals, commander) == int(MEAD_HEAL)
	), "%d, critical %d" % [mine.unit(commander).hp, critical])
	_check("co-op: the owner's unit sent to a teammate's map gains 9", (
			mine.unit(swap.unit_a).hp == LOW_HP + int(MEAD_HEAL)
			and _healed(heals, swap.unit_a) == int(MEAD_HEAL)
	), str(mine.unit(swap.unit_a).hp))
	_check("co-op: the teammate's units gain nothing, its visitor on the owner's map included", (
			theirs.unit(swap.unit_b).hp == LOW_HP
			and theirs.unit(their_commander).hp >= LOW_HP
			and _heals_of_seat(next, first, 1) == 0
	), "%d / %d" % [theirs.unit(swap.unit_b).hp, theirs.unit(their_commander).hp])
	var dead: UnitInstance = mine.unit(fallen)
	_check("co-op: the owner's fallen unit stays fallen", (
			dead != null and mine.fallen.has(dead) and dead.hp == 0 and not heals.has(fallen)
	))
	made.close()


# With Cursed Blood (healing received 50%) the heal is 9 × 50%, halves up: 5, as the Feast scales.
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
	_end(battle.session_of_seat(0), ENEMY)
	var first: int = made.run.fact_log.size()
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle(), _staged)
	made.end_battle()
	var halved: int = ValueBreakdown.round_to_int(
			MEAD_HEAL * 0.5, ValueBreakdown.Rounding.HALF_UP
	)
	var unit: UnitInstance = null if next == null else next.seat_run(0).unit(commander)
	_check("curse: Cursed Blood halves it, halves up, and the fact records the HP healed", (
			unit != null
			and unit.hp == LOW_HP + halved
			and _healed(_heals(next, first, MEAD_ID), commander) == halved
			and is_equal_approx(
					RunOperations.healing_received_percent(next.seat_run(0), unit, _staged), 50.0
			)
	), "%d (+%d expected)" % [-1 if unit == null else unit.hp, halved])
	made.close()


# Outside a combat no Healed trigger fires: the same lost battle applied with and without the
# heal differs only in HP and its HP_CHANGED facts; Overflowing Cup gives nothing, no unit gains a
# delta, and no fact names an effect.
func _test_nothing_else_fires() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = made.run.seat_run(0)
	seat_run.add_heirloom(MEAD_ID)
	seat_run.add_heirloom(OVERFLOWING_CUP)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("no Healed: the battle begins", false)
		made.close()
		return
	var short: String = _unit_of(made.run, 0, 0)
	battle.session_of_seat(0).state.unit(short).hp = _max_hp(seat_run.unit(short)) - SHORT_BY
	_end(battle.session_of_seat(0), ENEMY)
	var result: CampaignSession.BattleResult = made.collect_battle()
	var first: int = made.run.fact_log.size()
	# The real catalog has no staged heirloom, so its copy runs nothing.
	var plain: CampaignRunState = _apply(made.run, made, result, _catalog)
	var healed: CampaignRunState = _apply(made.run, made, result, _staged)
	made.end_battle()
	if plain == null or healed == null:
		_check("no Healed: the result applies", false)
		made.close()
		return
	var plain_kinds: Array[CampaignFact.Kind] = _kinds(plain, first)
	var extra: Array[CampaignFact.Kind] = _kinds(healed, first).slice(plain_kinds.size())
	var named_effect: bool = false
	for fact: CampaignFact in healed.fact_log.slice(first):
		named_effect = named_effect or not fact.source_effect_id.is_empty()
	var same_rest: bool = (
			healed.seat_run(0).capture_heirlooms() == plain.seat_run(0).capture_heirlooms()
			and _deltas(healed.seat_run(0)) == _deltas(plain.seat_run(0))
	)
	_check("no Healed: only the heal and its HP_CHANGED differ; nothing fires from it", (
			_kinds(healed, first).slice(0, plain_kinds.size()) == plain_kinds
			and extra == [CampaignFact.Kind.HP_CHANGED]
			and not named_effect
			and same_rest
			and healed.seat_run(0).unit(short).hp == UnitInstance.FULL_HP
	), "%s / %s" % [plain_kinds, extra])
	made.close()


# A co-op battle with one map still on isn't finished: it heals nothing.
func _test_unfinished_battle() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	made.run.seat_run(0).add_heirloom(MEAD_ID)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("unfinished: the battle begins", false)
		made.close()
		return
	var commander: String = made.run.seat_run(0).commander_id
	battle.session_of_seat(0).state.unit(commander).hp = LOW_HP
	_end(battle.session_of_seat(0), PLAYER)
	var result: CampaignSession.BattleResult = made.collect_battle()
	var first: int = made.run.fact_log.size()
	var next: CampaignRunState = _apply(made.run, made, result, _staged)
	_check("unfinished: a battle not yet finished heals nothing", (
			not result.is_finished
			and next != null
			and next.seat_run(0).unit(commander).hp == LOW_HP
			and _heals(next, first, MEAD_ID).is_empty()
	))
	made.end_battle()
	made.close()


# The battle's end is saved in one write with the run it changed. Quit before it: Continue holds
# the run from before the end, and the end applies once, as without the quit. A failed save puts
# the run back unhealed, and the end applied again heals once. Quit after it: Continue holds the
# healed HP.
func _test_resume() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = made.run.seat_run(0)
	seat_run.add_heirloom(MEAD_ID)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("resume: the battle begins", false)
		made.close()
		return
	var commander: String = seat_run.commander_id
	battle.session_of_seat(0).state.unit(commander).hp = LOW_HP
	_end(battle.session_of_seat(0), ENEMY)
	var result: CampaignSession.BattleResult = made.collect_battle()
	var kept: CampaignRunState = made.run
	var saved_before: CampaignRunState = Fixture.through_json(kept)
	var applied: CampaignRunState = _apply(kept, made, result, _staged)
	var retried: CampaignRunState = _apply(kept, made, result, _staged)
	var continued: CampaignRunState = (
			null if saved_before == null else _apply(saved_before, made, result, _staged)
	)
	made.end_battle()
	if applied == null or retried == null or continued == null:
		_check("resume: every apply succeeds", false)
		made.close()
		return
	var saved_after: CampaignRunState = Fixture.through_json(applied)
	var healed: int = LOW_HP + int(MEAD_HEAL)
	_check("resume: a quit before the end is saved, then Continue: it heals once", (
			continued.seat_run(0).unit(commander).hp == healed
			and _healed(_heals(continued, 0, MEAD_ID), commander) == int(MEAD_HEAL)
			and _heals(continued, 0, MEAD_ID).size() == 1
	), str(continued.seat_run(0).unit(commander).hp))
	_check("resume: a failed save keeps the run unhealed; the end applied again heals once", (
			kept.seat_run(0).unit(commander).hp != healed
			and applied.seat_run(0).unit(commander).hp == healed
			and retried.seat_run(0).unit(commander).hp == healed
	), "%d / %d / %d" % [
		kept.seat_run(0).unit(commander).hp,
		applied.seat_run(0).unit(commander).hp,
		retried.seat_run(0).unit(commander).hp,
	])
	_check("resume: a quit after the end is saved, then Continue: the healed HP is kept", (
			saved_after != null and saved_after.seat_run(0).unit(commander).hp == healed
	))
	made.close()


# A seat with no Combat ended heirloom is unchanged.
func _test_no_heirloom() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("no heirloom: the battle begins", false)
		made.close()
		return
	var commander: String = made.run.seat_run(0).commander_id
	battle.session_of_seat(0).state.unit(commander).hp = LOW_HP
	_end(battle.session_of_seat(0), ENEMY)
	var first: int = made.run.fact_log.size()
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle(), _staged)
	made.end_battle()
	_check("no heirloom: a seat with none is unchanged", (
			next != null
			and next.seat_run(0).unit(commander).hp == LOW_HP
			and _heals_of_seat(next, first, 0) == 0
	))
	made.close()


# A Combat ended effect giving Block can't run on the campaign: reported and skipped.
func _test_unsupported_shape() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	made.run.seat_run(0).add_heirloom(BLOCK_ID)
	var battle: CombatEncounter = _begin(made)
	if battle == null:
		_check("unsupported: the battle begins", false)
		made.close()
		return
	var commander: String = made.run.seat_run(0).commander_id
	battle.session_of_seat(0).state.unit(commander).hp = LOW_HP
	_end(battle.session_of_seat(0), ENEMY)
	var first: int = made.run.fact_log.size()
	var next: CampaignRunState = _apply(made.run, made, made.collect_battle(), _staged)
	made.end_battle()
	_check("unsupported: a Combat ended effect the campaign can't run is skipped", (
			next != null
			and next.seat_run(0).unit(commander).hp == LOW_HP
			and _heals_of_seat(next, first, 0) == 0
	))
	made.close()


# The real catalog with the staged heirlooms added: MEAD_ID (heal every Your Unit 9 HP) and
# BLOCK_ID (every Your Unit gains 9 Block), both Combat ended, scope Your Unit.
func _catalog_with_staged() -> EffectCatalog.Index:
	var index: EffectCatalog.Index = EffectCatalog.Index.new()
	for id: String in _catalog.ids():
		index.add(_catalog.path_of(id), _catalog.definition(id))
	for row: Array in [
		[MEAD_ID, GainResource.Pool.HP], [BLOCK_ID, GainResource.Pool.BLOCK],
	]:
		var every: AllOfScope = AllOfScope.new()
		every.scope = EffectTerms.Scope.YOUR_UNIT
		var amount: Constant = Constant.new()
		amount.value = MEAD_HEAL
		var gain: GainResource = GainResource.new()
		gain.pool = row[1] as GainResource.Pool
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


# A new two-seat run on the map with seat 0's first unit swapped for seat 1's.
func _swapped() -> CampaignSession:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	var mine: String = _unit_of(made.run, 0)
	var theirs: String = _unit_of(made.run, 1)
	made.submit(ProposeSwapCommand.new(0, mine, 1, theirs))
	made.submit(AnswerSwapCommand.new(1, 0, true, mine, theirs))
	return made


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
		run: CampaignRunState,
		made: CampaignSession,
		result: CampaignSession.BattleResult,
		catalog: EffectCatalog.Index
) -> CampaignRunState:
	return run.apply_battle(result, made.ids, made.reward_rolls(result), _rules, catalog)


# The HP healed by source_id among run's facts from index first on, by unit id.
func _heals(run: CampaignRunState, first: int, source_id: String) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for fact: CampaignFact in run.fact_log.slice(first):
		if fact.kind == CampaignFact.Kind.HP_CHANGED and fact.definition_id == source_id:
			found[fact.actor_id] = _healed(found, fact.actor_id) + fact.amount
	return found


# The HP heals records for unit_id; 0 when none.
func _healed(heals: Dictionary[String, int], unit_id: String) -> int:
	return heals[unit_id] if heals.has(unit_id) else 0


# How many HP_CHANGED facts of seat run recorded from index first on.
func _heals_of_seat(run: CampaignRunState, first: int, seat: int) -> int:
	var count: int = 0
	for fact: CampaignFact in run.fact_log.slice(first):
		if fact.kind == CampaignFact.Kind.HP_CHANGED and fact.seat == seat:
			count += 1
	return count


# The kinds of run's facts from index first on, in order.
func _kinds(run: CampaignRunState, first: int) -> Array[CampaignFact.Kind]:
	var found: Array[CampaignFact.Kind] = []
	for fact: CampaignFact in run.fact_log.slice(first):
		found.append(fact.kind)
	return found


# Each unit's stat and growth delta counts, army then fallen, as text to compare.
func _deltas(seat_run: SeatRun) -> PackedStringArray:
	var found: PackedStringArray = []
	for unit: UnitInstance in seat_run.army + seat_run.fallen:
		found.append("%s %d %d" % [
			unit.instance_id, unit.stat_deltas.size(), unit.growth_deltas.size(),
		])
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
