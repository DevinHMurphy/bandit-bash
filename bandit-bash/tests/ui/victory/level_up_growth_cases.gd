# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     level_up_growth_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## Each gained stat's growth % beside its points on the victory card's level-up line (RF-086), on a
## run built in memory: the model writes each growth the unit has to read, as unit detail reads it
## ([method UnitInstance.growth], shown for a stat its type grows or with any growth), and the
## card's gains line shows it once its level is reached. A stat with no growth to read, and a
## unit the run no longer holds, show the gain alone.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/victory"

const Fixture = preload("res://tests/campaign/node_fixture.gd")
const ROW_SCENE: PackedScene = preload("res://ui/campaign/victory/unit_recap_row.tscn")

const RUN_SEED: int = 0x6A33

# The XP the leveled unit earned, one level's worth.
const LEVEL_UP_XP: int = 100

# A unit id no roster holds.
const GONE_ID: String = "unit_gone"

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null
var _rules: CombatRewardRules = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the card is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_rules = CombatRewardRules.load_default()
	_test_gains_text()
	_test_model_and_card()


# The text helper alone: a growth beside each stat that has one, none beside the rest.
func _test_gains_text() -> void:
	var gains: Dictionary[int, int] = {CombatValue.Stat.HP: 1, CombatValue.Stat.MGT: 2}
	var growths: Dictionary[int, int] = {CombatValue.Stat.HP: 70}
	_check.call("growth text: each stat with a growth shows it after its points", (
			CombatResultsModel.gains_text(gains, growths) == "HP +1 (70%), MGT +2"
	), CombatResultsModel.gains_text(gains, growths))
	_check.call("growth text: with no growths, the gains alone", (
			CombatResultsModel.gains_text(gains) == "HP +1, MGT +2"
	), CombatResultsModel.gains_text(gains))


# A run's report with one unit's level-up and one for a unit the run doesn't hold: the model's
# lines, then the card's gains line once its level is reached.
func _test_model_and_card() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = made.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[0]
	var unit_type: UnitTypeDefinition = unit.definition(_catalog)
	var plain: int = _plain_stat(unit, unit_type)
	var hp_growth: int = unit.growth(_catalog, CombatValue.Stat.HP)
	var mgt_growth: int = unit.growth(_catalog, CombatValue.Stat.MGT)
	_check.call("setup: the unit grows HP and MGT and has a stat with no growth to read", (
			unit_type != null and unit_type.growths.has(CombatValue.Stat.HP)
			and unit_type.growths.has(CombatValue.Stat.MGT) and plain >= 0
	), "plain stat %d" % [plain])
	if unit_type == null or plain < 0:
		made.close()
		return
	var gains: Dictionary[int, int] = {CombatValue.Stat.HP: 1, CombatValue.Stat.MGT: 1, plain: 1}
	_stage(made, unit, gains)
	var model: CombatResultsModel = CombatResultsModel.build(made, 0, _catalog, _rules)
	var lines: Dictionary[String, String] = {}
	if model != null:
		for line: CombatResultsModel.LevelUpLine in model.level_up_lines:
			lines[line.unit_id] = line.gains
	var expected: String = CombatResultsModel.gains_text(gains, {
		CombatValue.Stat.HP: hp_growth, CombatValue.Stat.MGT: mgt_growth,
	})
	var with_growth: String = "HP +1 (%d%%), MGT +1 (%d%%)" % [hp_growth, mgt_growth]
	var shown: String = lines.get(unit.instance_id, "")
	var gone: String = lines.get(GONE_ID, "")
	_check.call("growth model: a level-up line shows each grown stat's growth %, as unit detail", (
			shown == expected and expected.begins_with(with_growth)
	), shown)
	_check.call("growth model: a stat with no growth to read shows its points alone", (
			shown.ends_with("%s +1" % [CombatValue.Stat.find_key(plain)])
	), shown)
	_check.call("growth model: a unit the run no longer holds shows the gains alone", (
			gone == "HP +1"
	), gone)
	_test_card(model, unit.instance_id, expected)
	made.close()


# The unit's card shows the model's line, growth and all, once the level is reached.
func _test_card(model: CombatResultsModel, unit_id: String, expected: String) -> void:
	var row: UnitRecapRow = ROW_SCENE.instantiate()
	_root.add_child(row)
	var leveled: Array[CombatResultsModel.LevelUpLine] = []
	var shown: CombatResultsModel.XpLine = null
	if model != null:
		for line: CombatResultsModel.LevelUpLine in model.level_up_lines:
			if line.unit_id == unit_id:
				leveled.append(line)
		for line: CombatResultsModel.XpLine in model.xp_lines:
			if line.unit_id == unit_id:
				shown = line
	if shown != null:
		row.show_line(shown, model.xp_per_level, leveled)
		row.show_reached()
	_check.call("growth card: the gains line shows each stat's growth % beside its points", (
			shown != null and row.get_gains_text() == "Level 2: %s" % [expected]
	), row.get_gains_text())
	_root.remove_child(row)
	row.free()


# The first stat unit's type never grows and unit has no growth in: none of it shows.
# -1 when every stat has one.
func _plain_stat(unit: UnitInstance, unit_type: UnitTypeDefinition) -> int:
	if unit_type == null:
		return -1
	for stat: int in CombatValue.Stat.values():
		if not unit_type.growths.has(stat) and unit.growth(_catalog, stat) == 0:
			return stat
	return -1


# The run at its results with unit at level 2 from one level-up of gains, and a second level-up
# for a unit the run doesn't hold.
func _stage(made: CampaignSession, unit: UnitInstance, gains: Dictionary[int, int]) -> void:
	var seat_run: SeatRun = made.run.seat_run(0)
	seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
	made.run.flow.stage = RunFlow.Stage.RESULTS
	unit.level = 2
	var award: XpAward = XpAward.new()
	award.unit_id = unit.instance_id
	award.total = LEVEL_UP_XP
	award.personal = LEVEL_UP_XP
	var reached: LevelUp = LevelUp.new()
	reached.unit_id = unit.instance_id
	reached.level = 2
	reached.gains = gains
	var gone: LevelUp = LevelUp.new()
	gone.unit_id = GONE_ID
	gone.level = 2
	gone.gains = {CombatValue.Stat.HP: 1}
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(),
		"xp": [award.capture()],
		"level_ups": [reached.capture(), gone.capture()],
		"stats": {},
	}
