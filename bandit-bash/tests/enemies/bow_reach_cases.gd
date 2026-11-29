# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     bow_reach_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The Crossbowman's reach for tests/enemies/roster/run_all.gd, on the real catalog (RF-057): its
## Simple Bow reaches 2, so its danger zone is the tile 2 away and not 3, whether or not the
## player's army owns Bowyer's String (an heirloom reaches only Your Units); a player unit 3 away
## draws no attack, in the intents and in the move preview, and one 2 away does; the preview of
## that step equals the intents after the real move, and the enemy's attack leaves the target at
## its intent's forecast. Reports each case through the check callable it is given.
##
## The Crossbowman e1 stands at (0, 0) with a wall at (1, 0), so it can't move; the player p1
## (a sword, which never counters at range) starts at (4, 0). Every hit lands ([ForecastRolls]).
##
## @tutorial(Enemy roster): docs/design/enemy-roster.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "enemies/roster"

# A preloaded script used as a type (gdscript.md, Naming): the world has no class name.
const AiWorld = preload("res://tests/enemies/ai_world.gd")

const WAIT: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT

const BOARD: Array[String] = ["plain wall plain plain plain"]

const ENEMY_TILE: Vector2i = Vector2i(0, 0)
const START_TILE: Vector2i = Vector2i(4, 0)
const AT_TWO: Vector2i = Vector2i(2, 0)
const AT_THREE: Vector2i = Vector2i(3, 0)

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_danger_zone()
	_test_intents_and_preview()


# Its danger zone is (2, 0) only: (1, 0) is too close, (3, 0) and (4, 0) too far. Bowyer's String,
# owned by the player's army, changes nothing for an enemy.
func _test_danger_zone() -> void:
	for owns_string: bool in [false, true]:
		var label: String = "crossbowman reach %s Bowyer's String" % [
			"with" if owns_string else "without",
		]
		var world: AiWorld = _world()
		if owns_string:
			for instance: EffectInstance in Loadout.heirloom_effects(
					_catalog, "bowyers_string", 0, world.session.ids
			):
				world.engine().register(instance)
		_same("%s: its range" % [label], str(
				ExchangeResolver.weapon_range(
						world.engine(), "e1", world.state().unit("e1").equipped_weapon_id
				)
		), "(2, 2)")
		_same("%s: its danger zone" % [label], str(
				DangerZone.tiles_for(world.engine(), "e1")
		), str([AT_TWO]))


# p1 at 4, then previewed at 3, draws no attack; previewed at 2 it does, and the real move there
# gives the same intents. Then the enemy phase: the attack leaves p1 at the intent's forecast.
func _test_intents_and_preview() -> void:
	var world: AiWorld = _world()
	_open(world)
	var now: EnemyIntent = _intent(world.session.intents)
	_check.call("crossbowman intent: p1 at 4, no attack", (
			now != null and now.kind != EnemyIntent.Kind.ATTACK
	), _text(now))
	var at_three: EnemyIntent = _intent(Intents.preview(world.session, "p1", AT_THREE))
	_check.call("crossbowman preview: p1 moved to 3, no attack", (
			at_three != null and at_three.kind != EnemyIntent.Kind.ATTACK
	), _text(at_three))
	var preview: Intents = Intents.preview(world.session, "p1", AT_TWO)
	var at_two: EnemyIntent = _intent(preview)
	_check.call("crossbowman preview: p1 moved to 2, attacked from where it stands", (
			at_two != null
			and at_two.kind == EnemyIntent.Kind.ATTACK
			and at_two.target_id == "p1"
			and at_two.tile == ENEMY_TILE
	), _text(at_two))
	var path: Array[Vector2i] = [START_TILE, AT_THREE, AT_TWO]
	_send(world, UnitTurnCommand.new(0, "p1", WAIT, "", path))
	var real: EnemyIntent = _intent(world.session.intents)
	_same("crossbowman preview: equals the intents after the real move", _text(real), (
			_text(at_two)
	))
	var foreseen: CombatForecast.UnitOutcome = (
			null if real == null or real.plan == null or real.plan.forecast == null
			else real.plan.forecast.unit("p1")
	)
	if foreseen == null:
		_check.call("crossbowman attack: its intent forecasts p1", false, _text(real))
		return
	_send(world, EndTurnCommand.new(0))
	_same("crossbowman attack: p1's HP is the intent's forecast", str(
			world.state().get_hp("p1")
	), str(foreseen.hp_after))


func _world() -> AiWorld:
	var world: AiWorld = AiWorld.new(_catalog, BOARD, ForecastRolls.new())
	world.add_enemy("e1", "crossbowman", ENEMY_TILE)
	world.add_player("p1", START_TILE)
	_check.call("crossbowman reach: loads", world.problems.is_empty(), str(world.problems))
	return world


func _open(world: AiWorld) -> void:
	EnemyAI.register(world.session, _catalog)
	Intents.register(world.session, _catalog)
	world.session.open_battle()


func _send(world: AiWorld, command: Command) -> void:
	world.session.submit(command)
	var batch: CombatSession.FactBatch = world.session.resolve_next()
	if batch != null and batch.is_rejected():
		_check.call("send: %s accepted" % [batch.label], false, batch.rejected_reason)


# e1's intent in shown; null for none.
func _intent(shown: Intents) -> EnemyIntent:
	return null if shown == null else shown.intent_of("e1")


func _text(intent: EnemyIntent) -> String:
	return "none" if intent == null else intent.describe()


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
