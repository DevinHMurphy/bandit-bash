# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     terrain_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Terrain under the combat rework (profiles-and-defense.md, Terrain), for the combat suite: no
## tile heals at any Phase Start, either side's, on the host or on a mirror following its facts,
## on the four tiles that used to heal (Camp, Fort, Castle Gate, Throne); and a Camp tile's DEF
## and RES bonus, from its real data, adding to the defender's armor in an exchange and in the
## forecast of that exchange, for Physical and Magic attacks. Every case asserts no diagnostics.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "combat"

# A preloaded script used as a type (gdscript.md, Naming): the test map has no class name.
const CombatWorld = preload("res://tests/combat/combat_world.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

# The tiles that healed before the rework, each loaded from data/terrain/.
const FORMER_HEALERS: Array[String] = ["camp", "fort", "castle_gate", "throne"]

# The seed of the no-heal session's stream; nothing in it rolls.
const SEED: int = 20261201

# The HP every unit starts the no-heal case with, of its 20 max.
const HURT_HP: int = 10

# The defender's base stats in the Camp cases: DEF 4 and RES 1 keep the two armor totals apart.
const DEFENDER_BASES: Dictionary = {
	CombatValue.Key.MGT: 3.0,
	CombatValue.Key.SPD: 5.0,
	CombatValue.Key.DEF: 4.0,
	CombatValue.Key.RES: 1.0,
	CombatValue.Key.CON: 20.0,
}

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_no_tile_heals()
	_test_camp_armor("bow", 5, 4)
	_test_camp_armor("fire", 2, 6)


# Hurt units of both sides on the four former healing tiles through a whole turn: the player
# Phase Start, the enemy Phase Start and the next player Phase Start. Nothing heals, no HEALED fact
# is recorded, and a mirror copied before the battle and following the facts agrees.
func _test_no_tile_heals() -> void:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "terrain_cases"
	var units: PackedStringArray = []
	for x: int in FORMER_HEALERS.size():
		var definition: TerrainDefinition = MapLoader.load_terrain(FORMER_HEALERS[x])
		if definition == null:
			_ok("no heals: %s loads" % [FORMER_HEALERS[x]], false)
			return
		var terrain: MapLayout.Terrain = MapLayout.Terrain.from_definition(definition)
		layout.set_terrain(Vector2i(x, 0), terrain)
		layout.set_terrain(Vector2i(x, 2), terrain)
		layout.set_terrain(Vector2i(x, 1), MapLayout.Terrain.from_definition(
				MapLoader.load_terrain("plain")
		))
	var rolls: LiveRolls = LiveRolls.new(RngStream.new(SEED))
	var session: CombatSession = CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), rolls, InstanceIdAllocator.new()
	)
	session.engine.verify = true
	for x: int in FORMER_HEALERS.size():
		units.append(_place(session, "p%d" % [x + 1], PLAYER, 0, Vector2i(x, 0)))
		units.append(_place(session, "e%d" % [x + 1], ENEMY, -1, Vector2i(x, 2)))
	var mirror_engine: EffectEngine = session.engine.copy_for_sandbox(ForcedRolls.new())
	var mirror: CombatState = mirror_engine.state as CombatState

	session.open_battle()
	session.submit(EndTurnCommand.new(0))
	session.resolve_next()

	var healed: PackedStringArray = []
	var facts: Array[CombatFact] = []
	for fact: CombatFact in session.engine.fact_log:
		facts.append(fact)
		if fact.kind == CombatFact.Kind.HEALED:
			healed.append(fact.to_log_line())
	if mirror != null:
		mirror.follow(mirror_engine, facts)
	var host_hp: PackedStringArray = []
	var mirror_hp: PackedStringArray = []
	for unit_id: String in units:
		host_hp.append("%s %d" % [unit_id, session.state.get_hp(unit_id)])
		mirror_hp.append("%s %d" % [unit_id, -1 if mirror == null else mirror.get_hp(unit_id)])
	var expected: PackedStringArray = []
	for unit_id: String in units:
		expected.append("%s %d" % [unit_id, HURT_HP])
	_ok("no heals: a whole turn ran", session.state.turn == 2, "turn %d" % [session.state.turn])
	_ok("no heals: the mirror followed it", mirror != null and mirror.turn == 2)
	_ok("no heals: no HEALED fact", healed.is_empty(), " | ".join(healed))
	_ok("no heals: the host's units keep their HP", host_hp == expected, ", ".join(host_hp))
	_ok("no heals: the mirror's units keep their HP", mirror_hp == expected, ", ".join(mirror_hp))
	_ok("diagnostics: none", session.engine.diagnostics.is_empty(), str(
			session.engine.diagnostics
	))


# p1 attacks e1 (DEF 4, RES 1) on a Camp tile from 2 tiles away with preset, which e1 can't
# counter. e1's armor is its stat plus the Camp's bonus, expected_armor in all; the hit's 9 or 8
# Attack less that armor reaches HP (expected_hp_lost). The forecast shows the same armor and HP.
func _test_camp_armor(preset: String, expected_armor: int, expected_hp_lost: int) -> void:
	var case: String = "camp armor (%s)" % [preset]
	var world: CombatWorld = CombatWorld.new(ForcedRolls.new(PackedInt32Array()))
	world.add_unit("p1", PLAYER, 0, Vector2i(1, 1), {
		CombatValue.Key.MGT: 3.0,
		CombatValue.Key.SPD: 5.0,
		CombatValue.Key.CON: 20.0,
	})
	world.add_unit("e1", ENEMY, -1, Vector2i(3, 1), DEFENDER_BASES)
	world.add_weapon("w:p1", preset)
	world.add_weapon("w:e1", "sword")
	world.arm("p1", "w:p1")
	world.arm("e1", "w:e1")
	world.state.weapon("w:p1").hit = 100
	world.state.load_bases(world.engine, "p1")
	var on_plain: int = _armor_of(world)
	var camp: TerrainDefinition = MapLoader.load_terrain("camp")
	if camp == null:
		_ok("%s: the Camp loads" % [case], false)
		return
	world.grid.set_bonus(Vector2i(3, 1), MapLayout.Terrain.from_definition(camp).bonus)
	_ok("%s: the Camp adds its bonus" % [case], (
			_armor_of(world) == expected_armor and on_plain == expected_armor - 1
	), "%d on the Camp, %d off it" % [_armor_of(world), on_plain])

	var outcomes: PackedInt32Array = PackedInt32Array([1])
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine, UnitTurnCommand.new(0, "p1", ATTACK, "e1"), ForcedRolls.new(outcomes)
	)
	world.engine.rolls = ForcedRolls.new(outcomes)
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	world.engine.begin_step()
	ExchangeResolver.resolve(world.engine, world.state, "p1", "e1")
	var resolved_armor: int = -1 if tracker.is_empty() else tracker[0].armor_at_start.get("e1", -1)
	var outcome: CombatForecast.UnitOutcome = forecast.unit("e1")
	var hp: int = world.state.get_hp("e1")
	_ok("%s: the exchange's armor" % [case], resolved_armor == expected_armor, str(resolved_armor))
	_ok("%s: the forecast's armor" % [case], (
			forecast.defender != null and forecast.defender.armor == expected_armor
	))
	_ok("%s: armor absorbed, the rest to HP" % [case], hp == 20 - expected_hp_lost, str(hp))
	_ok("%s: the forecast's HP" % [case], outcome != null and outcome.hp_after == hp)
	_ok("diagnostics: none", world.engine.diagnostics.is_empty(), str(world.engine.diagnostics))


# Places unit_id at tile on session at HURT_HP of 20 max HP, Stance 2, no weapon. Returns its id.
static func _place(
		session: CombatSession,
		unit_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i
) -> String:
	var unit: CombatUnitState = CombatUnitState.new()
	unit.id = unit_id
	unit.side = side
	unit.seat = seat
	unit.tile = tile
	unit.hp = 20
	session.add_unit(unit, {
		CombatValue.Key.HP: 20.0,
		CombatValue.Key.STANCE_MAX: 2.0,
		CombatValue.Key.MOVEMENT: 5.0,
		CombatValue.Key.CON: 20.0,
	})
	session.state.set_hp(unit_id, HURT_HP)
	return unit_id


# e1's armor in an exchange p1 starts against it.
static func _armor_of(world: CombatWorld) -> int:
	return ExchangeResolver.armor_of(world.engine, world.state, "e1", "p1", "p1").get_int()


# A one-item list filled with the tracker of the next exchange world resolves, once it starts. The
# engine comes from the attack's context, never a capture, so the observer holds no cycle.
static func _keep_tracker(world: CombatWorld) -> Array[ExchangeTracker]:
	var kept: Array[ExchangeTracker] = []
	world.engine.add_context_observer(func(fact: CombatFact, ctx: EffectContext) -> void:
		if fact.kind != CombatFact.Kind.ATTACK_MADE or not kept.is_empty():
			return
		if ctx != null and ctx.engine != null and ctx.engine.exchange != null:
			kept.append(ctx.engine.exchange)
	)
	return kept


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
