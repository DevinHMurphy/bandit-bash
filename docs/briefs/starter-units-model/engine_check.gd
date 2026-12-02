# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     engine_check.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends SceneTree
## Scratch check for P21 (not part of the project): runs a few exchanges through the real
## ExchangeResolver many times with seeded live rolls and prints the means, to compare with the
## exact numbers of the scratch Python calculator.

const CombatWorld = preload("res://tests/combat/combat_world.gd")

const TRIALS: int = 2000

# Each case: name, attacker [hp, mgt, spd, def, res, con, stance, weapon], defender [...], weapon
# fields to change after the preset [preset, damage, atk_x, profile, hit, weight], and the
# defender's starting Block.
const CASES: Array[Dictionary] = [
	{
		"name": "Hound MGT7 on armor-5 Stance-2 axe user (AS 1)",
		"a": [20, 7, 6, 1, 0, 10, 1], "aw": ["gauntlets", 0, 2, 3, 90, 0],
		"d": [40, 7, 4, 5, 5, 12, 2], "dw": ["axe", 10, 1, 2, 65, 15], "block": 0,
	},
	{
		"name": "Hound MGT5 on armor-5 Stance-2 axe user (wt 12, AS 4)",
		"a": [20, 5, 6, 1, 0, 10, 1], "aw": ["gauntlets", 0, 2, 3, 90, 0],
		"d": [40, 7, 4, 5, 5, 12, 2], "dw": ["axe", 10, 1, 2, 70, 12], "block": 0,
	},
	{
		"name": "Axe MGT5 on armor 3, Stance 2, Block 3 (no counter)",
		"a": [30, 5, 4, 0, 0, 10, 2], "aw": ["axe", 10, 1, 2, 65, 15],
		"d": [99, 0, 4, 3, 3, 10, 2], "dw": ["bow", 0, 1, 0, 0, 0], "block": 3,
	},
	{
		"name": "Gauntlets MGT5 SPD8 on armor 3 Stance 2 (no counter)",
		"a": [30, 5, 8, 0, 0, 10, 2], "aw": ["gauntlets", 2, 2, 0, 100, 1],
		"d": [99, 0, 4, 3, 3, 10, 2], "dw": ["bow", 0, 1, 0, 0, 0], "block": 0,
	},
	{
		"name": "Gauntlets MGT6 on a Steadfast lance user (armor 3, Stance 2)",
		"a": [25, 6, 4, 1, 3, 7, 2], "aw": ["gauntlets", 2, 2, 0, 100, 1],
		"d": [19, 3, 6, 3, 2, 8, 2], "dw": ["lance", 7, 1, 1, 80, 12], "block": 0,
	},
]


func _initialize() -> void:
	for case: Dictionary in CASES:
		_run_case(case)
	quit(0)


func _run_case(case: Dictionary) -> void:
	var a_lost: int = 0
	var d_lost: int = 0
	var d_exposed: int = 0
	var d_dead: int = 0
	for trial: int in TRIALS:
		var world: CombatWorld = CombatWorld.new(LiveRolls.new(RngStream.new(1000 + trial)))
		world.engine.verify = false
		var a_stats: Array = case["a"]
		var a_weapon: Array = case["aw"]
		var d_stats: Array = case["d"]
		var d_weapon: Array = case["dw"]
		_place(world, "a", CombatFact.CombatSide.PLAYER, 0, Vector2i(1, 1), a_stats, a_weapon)
		_place(world, "d", CombatFact.CombatSide.ENEMY, 1, Vector2i(2, 1), d_stats, d_weapon)
		world.state.set_block("d", case["block"] as int)
		var a_hp: int = world.state.get_hp("a")
		var d_hp: int = world.state.get_hp("d")
		var result: ExchangeResolver.Result = ExchangeResolver.resolve(
				world.engine, world.state, "a", "d"
		)
		if not result.is_legal:
			push_error("engine_check: illegal - %s" % [result.reason])
			return
		a_lost += a_hp - (world.state.get_hp("a") if world.state.has_unit("a") else 0)
		if world.state.has_unit("d"):
			d_lost += d_hp - world.state.get_hp("d")
			if world.state.get_stance("d") == 0:
				d_exposed += 1
		else:
			d_lost += d_hp
			d_dead += 1
	print("%s (%d ms): D lost %.2f, A lost %.2f, D Exposed %.3f, D dead %.3f" % [
		case["name"],
		Time.get_ticks_msec(),
		float(d_lost) / TRIALS,
		float(a_lost) / TRIALS,
		float(d_exposed) / TRIALS,
		float(d_dead) / TRIALS,
	])


func _place(
		world: CombatWorld,
		id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i,
		stats: Array,
		weapon: Array,
) -> void:
	var bases: Dictionary = {
		CombatValue.Key.HP: stats[0],
		CombatValue.Key.MGT: stats[1],
		CombatValue.Key.SPD: stats[2],
		CombatValue.Key.DEF: stats[3],
		CombatValue.Key.RES: stats[4],
		CombatValue.Key.CON: stats[5],
		CombatValue.Key.STANCE_MAX: stats[6],
	}
	world.add_unit(id, side, seat, tile, bases)
	var record: CombatState.WeaponStats = world.add_weapon(id + "_w", weapon[0] as String)
	record.damage = weapon[1]
	record.atk_x = weapon[2]
	record.profile = weapon[3]
	record.hit = weapon[4]
	record.weight = weapon[5]
	if weapon[0] == "bow":
		record.range_min = 5
		record.range_max = 5
	world.arm(id, id + "_w")
