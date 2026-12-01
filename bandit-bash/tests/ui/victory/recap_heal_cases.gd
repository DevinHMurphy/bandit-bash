# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     recap_heal_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The Combat ended heals in the victory sequence, read from a staged report whose heals name a
## real heirloom (Iron Heart), one missing from the catalog, and real unit ids: the model's heal
## lines per unit, named from the catalog or by id; the recap rows' "+N HP · <name>" lines, one per
## heirloom, none on a unit that wasn't healed, each icon pulsing as the recap opens; a lost map's
## model and its LostMapHeals line ("<name>: your units heal, N HP in all"), hidden with none; and
## a resume, the seat's economy through JSON, showing the same lines. Never names the overlay,
## whose script names autoloads.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/victory"

const RECAP_SCENE: PackedScene = preload("res://ui/campaign/victory/victory_recap_stage.tscn")
const LOST_SCENE: PackedScene = preload("res://ui/campaign/victory/lost_map_heals.tscn")

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const RUN_SEED: int = 0x0C27
const MERCENARY: String = "mercenary"

# A real heirloom, and an id in no catalog, which shows as itself.
const IRON_HEART: String = "iron_heart"
const MISSING: String = "test_missing_heirloom"

# The staged heals: the first unit gains 9 from Iron Heart and 2 from the missing one, the second
# 3 from Iron Heart, the third nothing.
const FIRST_HEAL: int = 9
const MISSING_HEAL: int = 2
const SECOND_HEAL: int = 3

var _check: Callable
var _root: Window = null
var _rules: CombatRewardRules = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where scenes are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_rules = CombatRewardRules.load_default()
	_catalog = EffectCatalog.index()
	var iron_heart: HeirloomDefinition = null if _catalog == null else _catalog.heirloom(IRON_HEART)
	_ok("heals: the rules, the catalog and Iron Heart load", (
			_rules != null and iron_heart != null and _catalog.heirloom(MISSING) == null
	))
	if _rules == null or iron_heart == null:
		return
	_test_won(iron_heart)
	_test_lost(iron_heart)


# A won seat's report with heals: the model's lines, the recap rows, and the same after a resume.
func _test_won(iron_heart: HeirloomDefinition) -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var units: Array[UnitInstance] = [seat_run.army[0], seat_run.army[1], seat_run.army[2]]
	_store_report(seat_run, units, {
		IRON_HEART: {
			units[0].instance_id: FIRST_HEAL, units[1].instance_id: SECOND_HEAL,
		},
		MISSING: {units[0].instance_id: MISSING_HEAL},
	})
	var model: CombatResultsModel = CombatResultsModel.build(session, 0, _catalog, _rules)
	var heals: Array[CombatResultsModel.HealLine] = []
	if model != null and not model.xp_lines.is_empty():
		heals = model.xp_lines[0].heals
	_ok("model: a unit's heals, one per heirloom in order, named from the catalog or by id", (
			heals.size() == 2
			and heals[0].heirloom_id == IRON_HEART
			and heals[0].name == iron_heart.display_name
			and heals[0].icon == iron_heart.icon
			and heals[0].amount == FIRST_HEAL
			and heals[1].name == MISSING
			and heals[1].icon == null
			and heals[1].amount == MISSING_HEAL
			and model.xp_lines[2].heals.is_empty()
	), "%d heals" % [heals.size()])
	var expected: Array[PackedStringArray] = [
		PackedStringArray([
			"+%d HP · %s" % [FIRST_HEAL, iron_heart.display_name],
			"+%d HP · %s" % [MISSING_HEAL, MISSING],
		]),
		PackedStringArray(["+%d HP · %s" % [SECOND_HEAL, iron_heart.display_name]]),
		PackedStringArray(),
	]
	var stage: VictoryRecapStage = RECAP_SCENE.instantiate()
	_root.add_child(stage)
	var shown: Array[PackedStringArray] = _recap_texts(stage, model)
	var rows: Array[UnitRecapRow] = stage.get_rows()
	var first_icon: HeirloomIcon = (
			null if rows.is_empty() or rows[0].get_heal_lines().is_empty()
			else rows[0].get_heal_lines()[0].get_icon()
	)
	_ok("recap: a healed unit's row reads +N HP · <name> per heirloom; an unhealed one none", (
			shown.size() >= 3 and shown.slice(0, 3) == expected
	), str(shown))
	_ok("recap: each heal icon shows its heirloom's symbol and pulses as the recap opens", (
			first_icon != null
			and first_icon.get_symbol() == iron_heart.icon
			and first_icon.is_pulsing()
			and rows[0].get_heal_lines().size() == 2
			and rows[0].get_heal_lines()[1].get_icon().is_pulsing()
	))
	var restored: Error = seat_run.restore_economy(_json(seat_run.capture_economy()))
	var resumed: CombatResultsModel = CombatResultsModel.build(session, 0, _catalog, _rules)
	var resumed_shown: Array[PackedStringArray] = _recap_texts(stage, resumed)
	_ok("resume: the report through JSON shows the same lines", (
			restored == OK and resumed_shown == shown
	), str(resumed_shown))
	(seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] as Dictionary).erase("heals")
	var older: Array[PackedStringArray] = _recap_texts(
			stage, CombatResultsModel.build(session, 0, _catalog, _rules)
	)
	var none_shown: bool = not older.is_empty()
	for texts: PackedStringArray in older:
		none_shown = none_shown and texts.is_empty()
	_ok("recap: a report without heals shows none", none_shown, str(older))
	stage.free()


# A lost map's heals: the model's totals and the LostMapHeals line, the same after a resume, and
# hidden with none.
func _test_lost(iron_heart: HeirloomDefinition) -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	session.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.LOST_MAP_HEALS_KEY] = {
		IRON_HEART: {
			seat_run.army[0].instance_id: FIRST_HEAL, seat_run.army[1].instance_id: SECOND_HEAL,
		},
	}
	var model: CombatResultsModel = CombatResultsModel.build(session, 0, _catalog, _rules)
	_ok("lost: the model is lost, with one heal line totalling the units' HP", (
			model != null
			and model.is_lost
			and model.lost_map_heals.size() == 1
			and model.lost_map_heals[0].amount == FIRST_HEAL + SECOND_HEAL
			and model.lost_map_heals[0].name == iron_heart.display_name
	))
	var heals: LostMapHeals = LOST_SCENE.instantiate()
	_root.add_child(heals)
	var line: String = "%s: your units heal, %d HP in all" % [
		iron_heart.display_name, FIRST_HEAL + SECOND_HEAL,
	]
	var texts: PackedStringArray = []
	if model != null:
		heals.show_heals(model.lost_map_heals)
		texts = heals.get_texts()
	_ok("lost: the screen's line names the heirloom and the total, its icon pulsing", (
			heals.visible
			and texts == PackedStringArray([line])
			and heals.get_lines()[0].get_icon().is_pulsing()
	), str(texts))
	var restored: Error = seat_run.restore_economy(_json(seat_run.capture_economy()))
	var resumed: CombatResultsModel = CombatResultsModel.build(session, 0, _catalog, _rules)
	if resumed != null:
		heals.show_heals(resumed.lost_map_heals)
	_ok("lost: after a resume the line is the same", (
			restored == OK and resumed != null and heals.get_texts() == PackedStringArray([line])
	), str(heals.get_texts()))
	seat_run.pending_offers.erase(CampaignRunState.LOST_MAP_HEALS_KEY)
	var plain: CombatResultsModel = CombatResultsModel.build(session, 0, _catalog, _rules)
	if plain != null:
		heals.show_heals(plain.lost_map_heals)
	_ok("lost: with no heals the line is hidden", (
			plain != null and plain.is_lost and plain.lost_map_heals.is_empty()
			and not heals.visible
	))
	heals.free()


# Shows model on stage and returns each row's heal texts, in row order.
func _recap_texts(stage: VictoryRecapStage, model: CombatResultsModel) -> Array[PackedStringArray]:
	var texts: Array[PackedStringArray] = []
	if model == null:
		return texts
	stage.show_recap(model)
	for row: UnitRecapRow in stage.get_rows():
		texts.append(row.get_heal_texts())
	return texts


func _session() -> CampaignSession:
	var session: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, RUN_SEED, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: MERCENARY}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			session.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			_catalog,
			factions,
			session.ids
	)
	session.run = start.run
	return session


# A won combat's report in seat_run's pending offers: no gold, an award of 10 XP for each of units
# in order, no level-ups or stats, and heals as given.
func _store_report(seat_run: SeatRun, units: Array[UnitInstance], heals: Dictionary) -> void:
	var xp_data: Array = []
	for unit: UnitInstance in units:
		var award: XpAward = XpAward.new()
		award.unit_id = unit.instance_id
		award.total = 10
		award.shared = 10
		xp_data.append(award.capture())
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": xp_data, "level_ups": [], "heals": heals,
	}


func _json(data: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	return parsed if parsed is Dictionary else {}


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
