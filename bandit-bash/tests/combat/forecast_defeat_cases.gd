# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_defeat_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## [CombatForecast.UnitOutcome]'s HP after for a defeated unit, for tests/combat/run_all.gd
## (BUG-074): a powder keg broken by its own reaction to a hit reads 0, defeated, its change
## "HP -10, defeated", its panel row and board flash 10 → 0; a unit killed by damage alone still
## reads 0; a breakable that survives a hit keeps its real HP; and the keg exchange's forecast
## equals what the command resolves to.
##
## Boards are small and plain, built with the map suite's [code]ObjectWorld[/code]. The attacker
## holds its Simple sword (5 damage) with Might 3, so each hit deals 8; a tier 1 keg has 10 HP and
## splashes 10.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "combat"

# A preloaded script used as a type (gdscript.md, Naming): its ObjectWorld has no class name.
const ObjectCases = preload("res://tests/map/object_cases.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK
const KEG: MapLayout.ObjectKind = MapLayout.ObjectKind.POWDER_KEG
const WOODEN: MapLayout.ObjectKind = MapLayout.ObjectKind.WOODEN_DEBRIS

const PLAIN_ROWS: Array[String] = [
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
]

# The attacker's tile and the tile it attacks, side by side.
const ATTACKER_TILE: Vector2i = Vector2i(2, 1)
const TARGET_TILE: Vector2i = Vector2i(3, 1)
# Beside the target on the far side, inside a keg's blast there.
const FAR_TILE: Vector2i = Vector2i(4, 1)

# HP for a unit that takes a keg's splash whole.
const TOUGH_HP: int = 40
# HP for a unit one hit (8) kills.
const WEAK_HP: int = 5

# The object a world's first spot places.
const FIRST_OBJECT: String = "object:0"

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_keg_broken_by_its_reaction()
	_test_killed_by_damage()
	_test_breakable_survives()
	_test_keg_forecast_equals_execution()


# The BUG-074 repro: a 5-damage sword (8 with Might) on a 10 HP keg leaves it 2 HP, and its own
# reaction breaks it. The forecast reads it at 0 and defeated, and every reader of that number
# shows 10 → 0.
func _test_keg_broken_by_its_reaction() -> void:
	var world: ObjectCases.ObjectWorld = _keg_world()
	var command: UnitTurnCommand = world.unit_turn("p1", ATTACK, FIRST_OBJECT)
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine(), command
	)
	var keg: CombatForecast.UnitOutcome = forecast.unit(FIRST_OBJECT)
	var hit: int = forecast.attacks[0].damage if not forecast.attacks.is_empty() else -1
	_ok("keg reaction: the hit leaves it HP, its reaction breaks it", (
			forecast.is_legal and hit > 0 and hit < 10
	), "legal %s, hit %d" % [forecast.is_legal, hit])
	_same("keg reaction: HP after 0, defeated", _outcome_text(keg), "object:0 10>0 defeated")
	_same("keg reaction: its change reads HP -10, defeated", (
			"" if keg == null else keg.describe_change()
	), "object:0 HP -10, defeated")
	_ok("keg reaction: is_changed", keg != null and keg.is_changed())
	var model: ForecastViewModel = ForecastViewModel.build(world.session, command)
	var row: ForecastViewModel.Row = model.row("HP")
	var flash: ForecastViewModel.Flash = model.flash_of(FIRST_OBJECT)
	_ok("keg reaction: the panel and the board's flash show 10 → 0", (
			row != null
			and row.target.begins_with("10 → 0")
			and flash != null
			and flash.hp_before == 10
			and flash.hp_after == 0
	), "row '%s', flash %s" % [
		"none" if row == null else row.target,
		"none" if flash == null else "%d → %d" % [flash.hp_before, flash.hp_after],
	])
	_quiet("keg reaction", world, forecast)


# A unit killed by damage alone reaches 0 HP before its defeat, and still reads 0.
func _test_killed_by_damage() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [])
	_add(world, "p1", PLAYER, ATTACKER_TILE, TOUGH_HP, "sword")
	_add(world, "e1", ENEMY, TARGET_TILE, WEAK_HP)
	world.open()
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine(), world.unit_turn("p1", ATTACK, "e1")
	)
	var killed: CombatForecast.UnitOutcome = forecast.unit("e1")
	_same("killed by damage: HP after 0, defeated", _outcome_text(killed), "e1 5>0 defeated")
	_same("killed by damage: its change reads HP -5, defeated", (
			"" if killed == null else killed.describe_change()
	), "e1 HP -5, defeated")
	_quiet("killed by damage", world, forecast)


# Kegs break on any hit (their reaction fires on Hit taken and Damage taken), so the breakable
# that survives a hit is wooden debris: 25 HP, one 8-damage hit. Its HP after is its real HP, the
# one the attack leaves it, not 0.
func _test_breakable_survives() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[TARGET_TILE, WOODEN],
	])
	_add(world, "p1", PLAYER, ATTACKER_TILE, TOUGH_HP, "sword")
	world.open()
	var command: UnitTurnCommand = world.unit_turn("p1", ATTACK, FIRST_OBJECT)
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine(), command
	)
	var debris: CombatForecast.UnitOutcome = forecast.unit(FIRST_OBJECT)
	var batch: CombatSession.FactBatch = world.send(command)
	var resolved: bool = batch != null and not batch.is_rejected()
	var after: int = world.state().get_hp(FIRST_OBJECT)
	_ok("survives: not defeated, its HP after the attack's own", (
			debris != null
			and not debris.is_defeated
			and debris.hp_after > 0
			and debris.hp_after < debris.hp_before
			and resolved
			and world.state().has_unit(FIRST_OBJECT)
			and debris.hp_after == after
	), "%s; resolved %s at %d" % [_outcome_text(debris), resolved, after])
	_quiet("survives", world, forecast)


# The keg exchange resolved for real: every unit the forecast lists ends as it said (a defeated
# one off the map, the others at their HP, Block, Stance and tile), the keg among them at 0.
func _test_keg_forecast_equals_execution() -> void:
	var world: ObjectCases.ObjectWorld = _keg_world()
	var command: UnitTurnCommand = world.unit_turn("p1", ATTACK, FIRST_OBJECT)
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine(), command
	)
	var predicted: PackedStringArray = []
	for outcome: CombatForecast.UnitOutcome in forecast.units:
		predicted.append(_after_text(
				outcome.unit_id, outcome.is_defeated, outcome.hp_after, outcome.block_after,
				outcome.stance_after, outcome.tile_after
		))
	var batch: CombatSession.FactBatch = world.send(command)
	var resolved: bool = batch != null and not batch.is_rejected()
	var state: CombatState = world.state()
	var actual: PackedStringArray = []
	for outcome: CombatForecast.UnitOutcome in forecast.units:
		var gone: bool = not state.has_unit(outcome.unit_id)
		actual.append(_after_text(
				outcome.unit_id, gone, 0 if gone else state.get_hp(outcome.unit_id),
				state.get_block(outcome.unit_id), state.get_stance(outcome.unit_id),
				state.tile_of(outcome.unit_id)
		))
	_ok("keg execution: resolved", resolved, "" if batch == null else batch.rejected_reason)
	_same("keg execution: the forecast is what resolved", " | ".join(actual), (
			" | ".join(predicted)
	))
	_ok("keg execution: the keg and both units in its blast are listed", (
			predicted.size() == 3 and " | ".join(predicted).contains("object:0 defeated hp 0")
	), " | ".join(predicted))
	_quiet("keg execution", world, forecast)


# A tier 1 keg beside the sword-holding p1, with e1 on its far side: both in its blast.
func _keg_world() -> ObjectCases.ObjectWorld:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[TARGET_TILE, KEG, -1, -1, 1],
	])
	_add(world, "p1", PLAYER, ATTACKER_TILE, TOUGH_HP, "sword")
	_add(world, "e1", ENEMY, FAR_TILE, TOUGH_HP)
	world.open()
	return world


func _add(
		world: ObjectCases.ObjectWorld,
		unit_id: String,
		side: CombatFact.CombatSide,
		tile: Vector2i,
		hp: int,
		weapon: String = ""
) -> void:
	var no_tags: Array[String] = []
	world.add_unit(unit_id, side, tile, weapon, no_tags, CombatGrid.MovementType.DEFAULT, "", hp)


# "<id> <hp before>><hp after>[ defeated]"; "none" for a null outcome.
func _outcome_text(outcome: CombatForecast.UnitOutcome) -> String:
	if outcome == null:
		return "none"
	return "%s %d>%d%s" % [
		outcome.unit_id, outcome.hp_before, outcome.hp_after,
		" defeated" if outcome.is_defeated else "",
	]


func _after_text(
		unit_id: String, gone: bool, hp: int, block: int, stance: int, tile: Vector2i
) -> String:
	if gone:
		return "%s defeated hp %d" % [unit_id, hp]
	return "%s hp %d b%d s%d %s" % [unit_id, hp, block, stance, tile]


# The forecast's and the real engine's diagnostics are empty.
func _quiet(
		case_name: String,
		world: ObjectCases.ObjectWorld,
		forecast: CombatForecast.Forecast
) -> void:
	var noise: PackedStringArray = forecast.diagnostics.duplicate()
	noise.append_array(world.engine().diagnostics)
	_ok("%s: no diagnostics" % [case_name], noise.is_empty(), ", ".join(noise))


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
