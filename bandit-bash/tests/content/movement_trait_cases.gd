# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     movement_trait_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The traits that read how far a unit moved, over the real [code]res://data/[/code]: the
## Hakkapel's Charge and Charge+ by tiles walked before attacking, in the forecast and the real
## exchange; the Raider's Trample at 3 tiles and not at 2, in the AI's forecast and a real enemy
## phase; the Crossbowman's Steady Aim after standing still, a walk, a shove and a Recall swap.
## Also that a turn's moves count only during the unit's own side's phase: no Charge or Trample on
## a counter in the other side's phase, and Steady Aim on one. Reports each case through the check
## callable it is given.
##
## @tutorial(Unit roster): docs/design/unit-roster.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK
const SHOVE: UnitTurnCommand.Action = UnitTurnCommand.Action.SHOVE
const WAIT: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT
const CombatWorld = preload("res://tests/combat/combat_world.gd")

# The Hakkapel's MOV (unit-roster.md, Mounted 4), so the longest walk Charge sees unaided.
const HAKKAPEL_MOVE: int = 4

# Trample's splash (enemy-roster.md, the Raider).
const TRAMPLE_SPLASH: int = 3

# Steady Aim's Hit (enemy-roster.md, the Crossbowman).
const STEADY_AIM_HIT: int = 10

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_charge(false)
	_test_charge(true)
	_test_charge_off_turn()
	_test_trample()
	_test_trample_off_turn()
	_test_steady_aim_own_turn()
	_test_steady_aim_off_turn()


# The Hakkapel (Charge+ when is_upgraded) walks 0 to 4 tiles along a row of Plain to a Brute and
# attacks: its first hit gains +1 damage per tile (+2 with Charge+), the same in the forecast and
# in the real exchange. Gains are against its standing attack.
func _test_charge(is_upgraded: bool) -> void:
	var name: String = "charge+" if is_upgraded else "charge"
	var forecast_gains: PackedStringArray = []
	var real_gains: PackedStringArray = []
	var expected: PackedStringArray = []
	var forecast_base: int = -1
	var real_base: int = -1
	for steps: int in HAKKAPEL_MOVE + 1:
		var session: CombatSession = _battle(8, 1)
		var start: int = HAKKAPEL_MOVE - steps
		var hakkapel: String = _place(session, "hakkapel", PLAYER, Vector2i(start, 0), is_upgraded)
		var brute: String = _place(session, "brute", ENEMY, Vector2i(HAKKAPEL_MOVE + 1, 0))
		if hakkapel.is_empty() or brute.is_empty():
			return
		session.open_battle()
		var command: UnitTurnCommand = UnitTurnCommand.new(
				0, hakkapel, ATTACK, brute, _row(start, HAKKAPEL_MOVE, 0)
		)
		var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, command
		)
		var real: int = _first_damage(session, command, brute)
		if forecast_base < 0:
			forecast_base = forecast.attacker.damage
			real_base = real
		forecast_gains.append(str(forecast.attacker.damage - forecast_base))
		real_gains.append(str(real - real_base))
		expected.append(str(steps * (2 if is_upgraded else 1)))
	_same("%s: damage gained by tiles moved 0-4, forecast" % [name], " ".join(forecast_gains), (
			" ".join(expected)
	))
	_same("%s: damage gained by tiles moved 0-4, real exchange" % [name], " ".join(real_gains), (
			" ".join(expected)
	))


# After a full 4-tile Charge, the enemy phase (crossed on a sandbox, as the intents cross it)
# reads the Hakkapel as having moved 0 tiles: a Brute's attack meets its counter without Charge,
# while the turn's count itself stays on the unit for the save and the mirror.
func _test_charge_off_turn() -> void:
	var counters: PackedStringArray = []
	var moved: PackedStringArray = []
	for steps: int in [0, HAKKAPEL_MOVE]:
		var session: CombatSession = _battle(8, 1)
		var start: int = HAKKAPEL_MOVE - steps
		var hakkapel: String = _place(session, "hakkapel", PLAYER, Vector2i(start, 0))
		var brute: String = _place(session, "brute", ENEMY, Vector2i(HAKKAPEL_MOVE + 1, 0))
		if hakkapel.is_empty() or brute.is_empty():
			return
		session.open_battle()
		_send(session, UnitTurnCommand.new(
				0, hakkapel, ATTACK, brute, _row(start, HAKKAPEL_MOVE, 0)
		))
		var trial: EffectEngine = session.engine.copy_for_sandbox(ForecastRolls.new())
		if not PhaseRunner.cross_to_enemy_phase(session, trial):
			_ok("charge off turn: the enemy phase starts", false)
			return
		var back: UnitTurnCommand = UnitTurnCommand.new(-1, brute, ATTACK, hakkapel)
		var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(trial, back)
		counters.append(str(forecast.defender.damage))
		var state: CombatState = trial.state
		moved.append("%d/%d/%d" % [
			session.state.tiles_moved(hakkapel),
			state.tiles_moved(hakkapel),
			state.unit(hakkapel).tiles_moved,
		])
	_ok("charge off turn: the counter after charging deals what a standing one does", (
			counters.size() == 2 and counters[0] == counters[1]
	), "counters after 0 and 4 tiles: %s" % [counters])
	_same("charge off turn: 4 tiles in its phase, 0 read in the enemy's, 4 kept", moved[1], (
			"4/0/4"
	))


# A Raider walks 3 tiles (then 2) to a Sellsword with a Fighter beside it and attacks, in the
# enemy phase: Trample splashes the Fighter 3 at 3 tiles and not at 2, in the AI's forecast (a
# sandbox crossed to the enemy phase) and in the real enemy phase.
func _test_trample() -> void:
	var forecast_splash: PackedStringArray = []
	var real_splash: PackedStringArray = []
	for steps: int in [3, 2]:
		var session: CombatSession = _battle(8, 2)
		var target: String = _place(session, "sellsword", PLAYER, Vector2i(5, 1))
		var bystander: String = _place(session, "fighter", PLAYER, Vector2i(5, 0))
		var raider: String = _place(session, "raider", ENEMY, Vector2i(4 - steps, 1))
		if target.is_empty() or bystander.is_empty() or raider.is_empty():
			return
		session.open_battle()
		var command: UnitTurnCommand = UnitTurnCommand.new(
				-1, raider, ATTACK, target, _row(4 - steps, 4, 1)
		)
		var trial: EffectEngine = session.engine.copy_for_sandbox(ForecastRolls.new())
		if not PhaseRunner.cross_to_enemy_phase(session, trial):
			_ok("trample: the enemy phase starts", false)
			return
		var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				trial, command, ForecastRolls.new(), false
		)
		forecast_splash.append(str(_hp_lost(forecast, bystander)))
		var hp: int = session.state.get_hp(bystander)
		_script_enemy_turn(session, [command])
		_send(session, EndTurnCommand.new(0))
		real_splash.append(str(hp - session.state.get_hp(bystander)))
	var expected: String = "%d 0" % [TRAMPLE_SPLASH]
	_same("trample: splash at 3 tiles, none at 2, AI forecast", " ".join(forecast_splash), (
			expected
	))
	_same("trample: splash at 3 tiles, none at 2, real enemy phase", " ".join(real_splash), (
			expected
	))


# After a Raider's 3-tile Trample in the enemy phase, the player phase reads it as having moved 0
# tiles: the Sellsword's attack on it meets a counter with no splash on the Fighter beside it.
func _test_trample_off_turn() -> void:
	var session: CombatSession = _battle(8, 2)
	var target: String = _place(session, "sellsword", PLAYER, Vector2i(5, 1))
	var bystander: String = _place(session, "fighter", PLAYER, Vector2i(5, 0))
	var raider: String = _place(session, "raider", ENEMY, Vector2i(1, 1))
	if target.is_empty() or bystander.is_empty() or raider.is_empty():
		return
	session.open_battle()
	_script_enemy_turn(session, [UnitTurnCommand.new(-1, raider, ATTACK, target, _row(1, 4, 1))])
	_send(session, EndTurnCommand.new(0))
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			session.engine, UnitTurnCommand.new(0, target, ATTACK, raider)
	)
	_ok("trample off turn: the Raider walked 3 in its own phase", (
			session.state.unit(raider).tiles_moved == 3
			and session.state.phase_side == PLAYER
	), str(session.state.unit(raider).tiles_moved))
	_same("trample off turn: its counter in the player phase splashes no one", (
			str(_hp_lost(forecast, bystander))
	), "0")


# A Crossbowman on the player's side, in the player phase: Steady Aim's +10 Hit standing still,
# after being shoved by an ally, and after a Recall swap, none after walking a tile. Being moved
# isn't moving.
func _test_steady_aim_own_turn() -> void:
	var hits: PackedStringArray = []
	var moved: PackedStringArray = []
	# Where the Brute stands in each case: 2 tiles right of where the bow ends up, since a bow
	# reaches exactly 2 and the bow's end tiles share a column, so no one tile is 2 from them all.
	var targets: Dictionary[String, Vector2i] = {
		"still": Vector2i(5, 1),
		"walked": Vector2i(5, 2),
		"shoved": Vector2i(5, 2),
		"recalled": Vector2i(5, 0),
	}
	for how: String in targets:
		# The Brute on Forest keeps the bow's Hit under 100, where both values show.
		var session: CombatSession = _battle(8, 3, [targets[how]])
		var bow: String = _place(session, "crossbowman", PLAYER, Vector2i(3, 1))
		var ally: String = _place(session, "fighter", PLAYER, Vector2i(3, 0))
		var brute: String = _place(session, "brute", ENEMY, targets[how])
		if bow.is_empty() or ally.is_empty() or brute.is_empty():
			return
		CombatWorld.give_rune(session.engine, 0, "rune:recall", "recall")
		session.open_battle()
		var walk: Array[Vector2i] = []
		match how:
			"walked":
				walk = [Vector2i(3, 1), Vector2i(3, 2)]
			"shoved":
				_send(session, UnitTurnCommand.new(0, ally, SHOVE, bow))
			"recalled":
				_send(session, CastRuneCommand.new(0, "rune:recall", bow, ally))
		var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, UnitTurnCommand.new(0, bow, ATTACK, brute, walk)
		)
		hits.append(str(forecast.attacker.hit))
		moved.append("%s %s" % [how, session.state.tile_of(bow)])
	var still: int = int(hits[0])
	var expected: PackedStringArray = [
		str(still), str(still - STEADY_AIM_HIT), str(still), str(still),
	]
	_same("steady aim: Hit still, walked, shoved, recalled", " ".join(hits), " ".join(expected))
	_same("steady aim: the shove and the swap moved it", ", ".join(moved), (
			"still (3, 1), walked (3, 1), shoved (3, 2), recalled (3, 0)"
	))


# An enemy Crossbowman walks a tile in the enemy phase; in the next player phase an Archer's attack
# meets its counter with Steady Aim, as before it moved: this phase it hasn't.
func _test_steady_aim_off_turn() -> void:
	# The Archer stands on Forest, so the counter's Hit stays under 100 where both values show.
	var session: CombatSession = _battle(8, 1, [Vector2i(2, 0), Vector2i(3, 0)])
	var archer: String = _place(session, "archer", PLAYER, Vector2i(2, 0))
	var bow: String = _place(session, "crossbowman", ENEMY, Vector2i(4, 0))
	if archer.is_empty() or bow.is_empty():
		return
	session.open_battle()
	var before: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			session.engine, UnitTurnCommand.new(0, archer, ATTACK, bow)
	)
	var step: Array[Vector2i] = [Vector2i(4, 0), Vector2i(5, 0)]
	_script_enemy_turn(session, [UnitTurnCommand.new(-1, bow, WAIT, "", step)])
	_send(session, EndTurnCommand.new(0))
	var walk: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0)]
	var after: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			session.engine, UnitTurnCommand.new(0, archer, ATTACK, bow, walk)
	)
	_ok("steady aim off turn: it walked a tile in its own phase", (
			session.state.tile_of(bow) == Vector2i(5, 0)
			and session.state.unit(bow).tiles_moved == 1
	), str(session.state.tile_of(bow)))
	_same("steady aim off turn: its counter's Hit, before and after it walked", "%d %d" % [
		before.defender.hit, after.defender.hit,
	], "%d %d" % [before.defender.hit, before.defender.hit])


# Resolves command on session and returns the first damage its target took; -1 when none.
func _first_damage(session: CombatSession, command: UnitTurnCommand, target_id: String) -> int:
	var start: int = session.engine.fact_log.size()
	_send(session, command)
	for i: int in range(start, session.engine.fact_log.size()):
		var fact: CombatFact = session.engine.fact_log[i]
		if fact.kind == CombatFact.Kind.DAMAGE_TAKEN and fact.actor_id == target_id:
			return fact.amount
	return -1


# The HP forecast takes from unit_id; 0 when the forecast leaves it unchanged.
func _hp_lost(forecast: CombatForecast.ExchangeForecast, unit_id: String) -> int:
	for outcome: CombatForecast.UnitOutcome in forecast.units:
		if outcome.unit_id == unit_id:
			return outcome.hp_before - outcome.hp_after
	return 0


# Registers ENEMY_COMMANDS on session to send commands in order, one per call, then none.
func _script_enemy_turn(session: CombatSession, commands: Array[UnitTurnCommand]) -> void:
	var queue: Array[UnitTurnCommand] = commands.duplicate()
	session.hooks.add(CombatHooks.Hook.ENEMY_COMMANDS, func(_on: CombatSession) -> Command:
		return null if queue.is_empty() else queue.pop_front()
	)


# The tiles from (from_x, y) to (to_x, y), both included.
func _row(from_x: int, to_x: int, y: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for x: int in range(from_x, to_x + 1):
		tiles.append(Vector2i(x, y))
	return tiles


func _send(session: CombatSession, command: Command) -> void:
	session.submit(command)
	var batch: CombatSession.FactBatch = session.resolve_next()
	if batch == null or batch.is_rejected():
		_ok("send: %s accepted" % [command.get_label()], false, (
				"no batch" if batch == null else batch.rejected_reason
		))


# A width by height map of Plain, with Forest on forest_tiles.
func _battle(width: int, height: int, forest_tiles: Array[Vector2i] = []) -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "movement_traits"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	var forest: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("forest")
	)
	for y: int in height:
		for x: int in width:
			var tile: Vector2i = Vector2i(x, y)
			layout.set_terrain(tile, forest if forest_tiles.has(tile) else plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForecastRolls.new(),
			InstanceIdAllocator.new()
	)


# Loads and places a level 1 unit of type_id with its starting weapon, upgraded when is_upgraded;
# its id, or empty when it didn't load cleanly or wasn't placed.
func _place(
		session: CombatSession,
		type_id: String,
		side: CombatFact.CombatSide,
		tile: Vector2i,
		is_upgraded: bool = false
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = (
			ids.next_enemy_id(type_id) if side == ENEMY else ids.next_unit_id(type_id)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	unit.is_upgraded = is_upgraded
	var items: Dictionary[String, ItemInstance] = {}
	var definition: UnitTypeDefinition = unit.definition(_catalog)
	if definition != null and not definition.starting_weapon_id.is_empty():
		var weapon: ItemInstance = ItemInstance.new(
				ids.next_item_id(definition.starting_weapon_id), definition.starting_weapon_id
		)
		items[weapon.instance_id] = weapon
		unit.weapon_id = weapon.instance_id
	var seat: int = 0 if side == PLAYER else -1
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_ok("%s: loads for the battle" % [type_id], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	return loaded.state.id if session.add_unit(loaded.state, loaded.bases) else ""


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
