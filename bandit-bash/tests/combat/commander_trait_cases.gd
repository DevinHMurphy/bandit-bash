# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_trait_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The commanders' effects in combat, for tests/combat/run_all.gd, each read from the real
## [code]res://data/[/code] file and run on a test map (commanders plan, CT19 Cases): the Iron
## Viper's Critical Precision (+20 Crit, an Exposed target's armor and Block skipped and an
## unbroken one's not, a crit's +2 before the dagger's ×3, the forecast equal to the result), the
## Skip Block flag on its own (armor and Block skipped, Stance still drops), the Berserker's
## Reckless Abandon (AtkX 2 while Exposed, mid-exchange once a counter breaks its Stance, and its
## own grant to counter while Exposed, which Off-balance skips once denied) and Viper Clan Training
## (+10 Avoid on the owner's unit at full Stance: the foe's Hit attacking and countering, in the
## forecast, the roll, the unit panel and the AI's exchange summary; none one Stance down or on a
## teammate's unit).
##
## Rolls are forced ([ForcedRolls]: 1 lands, 0 misses or fails), so each case picks its hits and
## crits. Every case also asserts that the engine reported no diagnostics.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "combat"

# A preloaded script used as a type (gdscript.md, Naming): the test map has no class name.
const CombatWorld = preload("res://tests/combat/combat_world.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

# The commanders and the heirloom, by content id.
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"
const VIPER_CLAN_TRAINING: String = "viper_clan_training"

# The Iron Viper's stats (unit-roster.md, Commander): MGT 5, SPD 7, DEF 4, CON 11, HP 40.
const VIPER_BASES: Dictionary = {
	CombatValue.Key.HP: 40.0,
	CombatValue.Key.MGT: 5.0,
	CombatValue.Key.SPD: 7.0,
	CombatValue.Key.DEF: 4.0,
	CombatValue.Key.CON: 11.0,
	CombatValue.Key.STANCE_MAX: 2.0,
}

# A target with no weapon (so no counter), HP 40, DEF 2, SPD 0, Stance 2.
const TARGET_BASES: Dictionary = {
	CombatValue.Key.HP: 40.0,
	CombatValue.Key.DEF: 2.0,
	CombatValue.Key.CON: 20.0,
	CombatValue.Key.STANCE_MAX: 2.0,
}

# The Block the target holds in the Block cases.
const TARGET_BLOCK: int = 5

# The Simple Dagger's 2 damage and the dagger type's crit multiplier 3 with the Viper's MGT 5,
# against DEF 2 armor.
const DAGGER_DAMAGE: int = 2
const DAGGER_CRIT_X: int = 3
const VIPER_MGT: int = 5
const TARGET_DEF: int = 2

# Critical Precision's numbers (unit-roster.md): +20 Crit, +2 Attack on a crit.
const PRECISION_CRIT: int = 20
const PRECISION_CRIT_ATTACK: int = 2

# Viper Clan Training: +10 Avoid at full Stance, here 2. The Simple Sword's Hit is 80.
const CLAN_AVOID: int = 10
const CLAN_STANCE: int = 2
const SWORD_HIT: int = 80

# A Berserker-like unit with the given SPD: MGT 7, DEF 5, CON 20 (so the axe doesn't slow it),
# HP 40, Stance 1.
const BERSERKER_STANCE: float = 1.0

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_precision_crit()
	_test_precision_block_skipped_when_exposed()
	_test_precision_block_kept_when_unbroken()
	_test_skip_block_flag_alone()
	_test_precision_crit_attack()
	_test_precision_forecast_equals_result()
	_test_reckless_atk_x()
	_test_reckless_mid_exchange()
	_test_reckless_on_counter()
	_test_clan_hit_attacking()
	_test_clan_hit_countering()
	_test_clan_unbroken_and_teammate()
	_test_clan_forecast()
	_test_clan_unit_panel()
	_test_clan_ai_summary()


# Critical Precision's always-on part: +20 Crit on the sheet, and 25 + 20 rolled on an Exposed foe.
func _test_precision_crit() -> void:
	var world: CombatWorld = _viper_world([1, 0])
	if world == null:
		return
	_same("critical precision: +20 Crit", str(world.engine.stats("v").get_int(
			CombatValue.Key.CRIT_CHANCE
	)), str(PRECISION_CRIT))
	world.state.set_stance("e", 0)
	ExchangeResolver.resolve(world.engine, world.state, "v", "e")
	var rolls: Array[RollRecord] = world.engine.rolls.records
	_same("critical precision: the crit roll on an Exposed foe is 45", (
			"-" if rolls.size() < 2 else str(rolls[1].value)
	), str(ExchangeResolver.CRIT_BASE + PRECISION_CRIT))
	_clean("critical precision crit", world)


# An Exposed target's armor and Block stay; the hit goes to HP whole.
func _test_precision_block_skipped_when_exposed() -> void:
	var world: CombatWorld = _viper_world([1, 0])
	if world == null:
		return
	world.state.set_stance("e", 0)
	world.state.set_block("e", TARGET_BLOCK)
	ExchangeResolver.resolve(world.engine, world.state, "v", "e")
	var damage: int = DAGGER_DAMAGE + VIPER_MGT
	_same("critical precision: an Exposed target's armor and Block are skipped", "%d/%d %s" % [
		world.state.get_hp("e"), world.state.get_block("e"), _first_damage(world, "e"),
	], "%d/%d hp %d block 0" % [40 - damage, TARGET_BLOCK, damage])
	_clean("critical precision exposed", world)


# An unbroken target's armor and Block absorb the hit as usual: 7 less armor 2 into Block.
func _test_precision_block_kept_when_unbroken() -> void:
	var world: CombatWorld = _viper_world([1])
	if world == null:
		return
	world.state.set_block("e", TARGET_BLOCK)
	ExchangeResolver.resolve(world.engine, world.state, "v", "e")
	var damage: int = DAGGER_DAMAGE + VIPER_MGT - TARGET_DEF
	_same("critical precision: an unbroken target's Block absorbs", "%d/%d %s" % [
		world.state.get_hp("e"), world.state.get_block("e"), _first_damage(world, "e"),
	], "40/%d hp 0 block %d" % [TARGET_BLOCK - damage, damage])
	_clean("critical precision unbroken", world)


# The flag on every hit, no condition: armor and Block stay, HP takes it all, and Stance still
# drops.
func _test_skip_block_flag_alone() -> void:
	var world: CombatWorld = CombatWorld.new(ForcedRolls.new(PackedInt32Array([1])))
	world.add_unit("v", PLAYER, 0, Vector2i(0, 0), VIPER_BASES)
	world.add_unit("e", ENEMY, -1, Vector2i(1, 0), TARGET_BASES)
	world.add_weapon("w:v", "dagger")
	world.arm("v", "w:v")
	var skip: ModifyThat = ModifyThat.new()
	skip.what = ModifyThat.What.FLAG
	skip.flag = ModifyThat.Flag.SKIP_BLOCK
	var effect: EffectDefinition = EffectDefinition.new()
	effect.id = "skip_block"
	effect.trigger = EffectTerms.Trigger.HIT_DEALT
	effect.operations = [skip]
	world.add_effect("eff:skip", effect, "v")
	world.state.set_block("e", TARGET_BLOCK)
	ExchangeResolver.resolve(world.engine, world.state, "v", "e")
	var damage: int = DAGGER_DAMAGE + VIPER_MGT
	_same("skip block: HP takes it, armor and Block stay, Stance drops by 1", "%d/%d stance %d" % [
		world.state.get_hp("e"), world.state.get_block("e"), world.state.get_stance("e"),
	], "%d/%d stance 1" % [40 - damage, TARGET_BLOCK])
	_same("skip block: its text", effect.describe(), (
			"Whenever this unit lands a hit, that hit ignores armor and Block."
	))
	_clean("skip block", world)


# A crit on an Exposed foe: (2 + 5 MGT + 2) × 3 = 27, its armor skipped; without the +2 it would
# be 21.
func _test_precision_crit_attack() -> void:
	var world: CombatWorld = _viper_world([1, 1])
	if world == null:
		return
	world.state.set_stance("e", 0)
	ExchangeResolver.resolve(world.engine, world.state, "v", "e")
	var damage: int = (DAGGER_DAMAGE + VIPER_MGT + PRECISION_CRIT_ATTACK) * DAGGER_CRIT_X
	_same("critical precision: a crit's +2 lands before ×3", _first_damage(world, "e"), (
			"hp %d block 0" % [damage]
	))
	_clean("critical precision crit attack", world)


# The same exchange, forecast with the same forced rolls and then resolved: an Exposed target with
# Block, critted. Every hit's damage and the target's HP and Block after are the same.
func _test_precision_forecast_equals_result() -> void:
	var world: CombatWorld = _viper_world([1, 1])
	if world == null:
		return
	world.state.set_stance("e", 0)
	world.state.set_block("e", TARGET_BLOCK)
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine,
			UnitTurnCommand.new(0, "v", ATTACK, "e"),
			ForcedRolls.new(PackedInt32Array([1, 1]))
	)
	var shown: PackedStringArray = []
	for attack: CombatForecast.AttackForecast in forecast.attacks:
		shown.append("%d hp %d block %d" % [attack.damage, attack.hp_damage, attack.block_damage])
	var after: CombatForecast.UnitOutcome = forecast.defender.outcome
	shown.append("after %d/%d" % [
		-1 if after == null else after.hp_after, -1 if after == null else after.block_after,
	])
	ExchangeResolver.resolve(world.engine, world.state, "v", "e")
	var done: PackedStringArray = []
	for fact: CombatFact in world.engine.fact_log:
		if fact.kind == CombatFact.Kind.HIT_DEALT:
			done.append("%d" % [fact.amount])
		elif fact.kind == CombatFact.Kind.DAMAGE_TAKEN and fact.actor_id == "e":
			done[done.size() - 1] += " hp %d block %d" % [fact.hp_amount, fact.block_amount]
	for fact: CombatFact in world.engine.fact_log:
		if fact.kind == CombatFact.Kind.MISSED:
			done.append("0 hp 0 block 0")
	done.append("after %d/%d" % [world.state.get_hp("e"), world.state.get_block("e")])
	_ok("critical precision: the forecast is legal", forecast.is_legal, forecast.reason)
	_same("critical precision: the forecast equals the result", " | ".join(shown), (
			" | ".join(done)
	))
	_same("critical precision: the forecast shows armor and Block skipped", " | ".join(shown), (
			"27 hp 27 block 0 | 0 hp 0 block 0 | after 13/%d" % [TARGET_BLOCK]
	))
	_clean("critical precision forecast", world)


# Reckless Abandon reads Stance live: AtkX 1 at Stance 1, 2 at Stance 0, in and out of a query.
func _test_reckless_atk_x() -> void:
	var world: CombatWorld = _berserker_world([], 10.0, 0.0)
	if world == null:
		return
	var before: int = ExchangeResolver.attacks_per_turn(world.engine, world.state, "b", "e", "b")
	world.state.set_stance("b", 0)
	var after: int = ExchangeResolver.attacks_per_turn(world.engine, world.state, "b", "e", "b")
	_same("reckless abandon: AtkX 1, then 2 while Exposed", "%d %d %d" % [
		before, after, world.engine.stats("b").get_int(CombatValue.Key.ATK_X),
	], "1 2 2")
	_clean("reckless abandon atk_x", world)


# The Berserker attacks first and misses; the foe's counter hits and breaks its Stance; its one
# bonus turn (an Attack Speed gap of 4) then swings twice: three attacks, where it would make two.
func _test_reckless_mid_exchange() -> void:
	var world: CombatWorld = _berserker_world([0, 1, 0, 0], 4.0, 0.0)
	if world == null:
		return
	ExchangeResolver.resolve(world.engine, world.state, "b", "e")
	_same("reckless abandon: a counter breaks its Stance, then its bonus turn swings twice", (
			_attackers(world)
	), "b e b b")
	_clean("reckless abandon mid-exchange", world)


# Exposed before the foe attacks: Reckless Abandon's own grant lets it counter while Exposed, and
# the counter swings twice; with that permission denied, Off-balance skips its counter. Equal
# speed, so no bonus turns.
func _test_reckless_on_counter() -> void:
	var world: CombatWorld = _berserker_world([0, 0, 0], 0.0, 0.0)
	if world == null:
		return
	world.state.set_stance("b", 0)
	_ok("reckless abandon: grants counters while Exposed", world.engine.stats("b").is_allowed(
			CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED
	))
	ExchangeResolver.resolve(world.engine, world.state, "e", "b")
	_same("reckless abandon: an Exposed Berserker counters twice", _attackers(world), "e b b")
	_clean("reckless abandon counter", world)

	var denied: CombatWorld = _berserker_world([0, 0, 0], 0.0, 0.0)
	if denied == null:
		return
	denied.add_effect("eff:no_counters", _counter_while_exposed(false), "b")
	denied.state.set_stance("b", 0)
	ExchangeResolver.resolve(denied.engine, denied.state, "e", "b")
	_same("reckless abandon: Off-balance, no counter with the permission denied", (
			_attackers(denied)
	), "e")
	_clean("reckless abandon off-balance", denied)


# The foe attacks the owner's unit at full Stance: its Hit as read and as rolled is 80 - 10.
func _test_clan_hit_attacking() -> void:
	var world: CombatWorld = _clan_world([0, 0])
	if world == null:
		return
	var ctx: EffectContext = ExchangeResolver.context(world.engine, world.state, "e", "u", "e", 0)
	var read: int = ExchangeResolver.hit_chance(world.engine, world.state, ctx)
	ExchangeResolver.resolve(world.engine, world.state, "e", "u")
	var rolls: Array[RollRecord] = world.engine.rolls.records
	_same("viper clan training: a foe attacking a unit at full Stance, read and rolled", (
			"%d %s" % [read, "-" if rolls.is_empty() else str(rolls[0].value)]
	), "%d %d" % [SWORD_HIT - CLAN_AVOID, SWORD_HIT - CLAN_AVOID])
	_clean("viper clan training attacking", world)


# The owner's unit attacks at full Stance and misses; the foe's counter rolls at 80 - 10.
func _test_clan_hit_countering() -> void:
	var world: CombatWorld = _clan_world([0, 0])
	if world == null:
		return
	ExchangeResolver.resolve(world.engine, world.state, "u", "e")
	var rolls: Array[RollRecord] = world.engine.rolls.records
	_same("viper clan training: the foe's counter on a unit at full Stance", (
			"-" if rolls.size() < 2 else str(rolls[1].value)
	), str(SWORD_HIT - CLAN_AVOID))
	_clean("viper clan training countering", world)


# The foe's Hit on the owner's unit at full Stance, then one Stance down; on a teammate's unit at
# full Stance, on the same map as the owner's (as on a teammate's map, where the owner's heirloom
# follows its units), the foe's Hit is its own.
func _test_clan_unbroken_and_teammate() -> void:
	var world: CombatWorld = _clan_world([])
	if world == null:
		return
	var on_own: EffectContext = ExchangeResolver.context(
			world.engine, world.state, "e", "u", "e", 0
	)
	var full: int = ExchangeResolver.hit_chance(world.engine, world.state, on_own)
	world.state.set_stance("u", CLAN_STANCE - 1)
	var below: int = ExchangeResolver.hit_chance(world.engine, world.state, on_own)
	var on_teammate: EffectContext = ExchangeResolver.context(
			world.engine, world.state, "e", "t", "e", 0
	)
	var teammate: int = ExchangeResolver.hit_chance(world.engine, world.state, on_teammate)
	_same("viper clan training: full Stance, one Stance down, a teammate's unit", (
			"%d %d %d" % [full, below, teammate]
	), "%d %d %d" % [SWORD_HIT - CLAN_AVOID, SWORD_HIT, SWORD_HIT])
	_clean("viper clan training teammate", world)


# The player's forecast of the owner's unit attacking, and of the foe's attack, both show the foe's
# Hit at 80 - 10; on the teammate's unit the foe's Hit is 80.
func _test_clan_forecast() -> void:
	var world: CombatWorld = _clan_world([])
	if world == null:
		return
	var attacking: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine, UnitTurnCommand.new(0, "u", ATTACK, "e")
	)
	var attacked: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine, UnitTurnCommand.new(-1, "e", ATTACK, "u")
	)
	var on_teammate: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine, UnitTurnCommand.new(-1, "e", ATTACK, "t")
	)
	_same("viper clan training: the forecast shows the foe's Hit, countering and attacking", (
			"%d %d %d" % [attacking.defender.hit, attacked.attacker.hit, on_teammate.attacker.hit]
	), "%d %d %d" % [SWORD_HIT - CLAN_AVOID, SWORD_HIT - CLAN_AVOID, SWORD_HIT])
	_clean("viper clan training forecast", world)


# The owner's unit panel shows the +10 Avoid at full Stance, outside any exchange, and none one
# Stance down; the teammate's unit has none.
func _test_clan_unit_panel() -> void:
	var world: CombatWorld = _clan_world([])
	if world == null:
		return
	var outside: EffectContext = EffectContext.new()
	var full: int = world.engine.stats("u").get_int(CombatValue.Key.AVOID, outside)
	var teammate: int = world.engine.stats("t").get_int(CombatValue.Key.AVOID, outside)
	world.state.set_stance("u", CLAN_STANCE - 1)
	var below: int = world.engine.stats("u").get_int(CombatValue.Key.AVOID, outside)
	_same("viper clan training: the unit panel's Avoid, full, one down, a teammate's", (
			"%d %d %d" % [full, below, teammate]
	), "%d 0 0" % [CLAN_AVOID])
	_clean("viper clan training unit panel", world)


# The AI's exact summary of the foe's attack: its expected damage dealt is the 2RN odds of
# 80 - 10 times its one hit on the owner's unit at full Stance, and of 80 on the teammate's.
func _test_clan_ai_summary() -> void:
	var world: CombatWorld = _clan_world([])
	if world == null:
		return
	var on_own: ExchangeOutcome = CombatForecast.outcome(
			world.engine, UnitTurnCommand.new(-1, "e", ATTACK, "u"), 64
	)
	var on_teammate: ExchangeOutcome = CombatForecast.outcome(
			world.engine, UnitTurnCommand.new(-1, "e", ATTACK, "t"), 64
	)
	var hit: float = RollSource.hit_2rn_probability(SWORD_HIT - CLAN_AVOID)
	var full: float = RollSource.hit_2rn_probability(SWORD_HIT)
	# The foe's sword (5) and MGT 5 against DEF 2 armor: one hit of 8.
	var one_hit: float = 8.0
	_ok("viper clan training: the AI's summary weighs the reduced Hit", (
			on_own.complete
			and on_teammate.complete
			and is_equal_approx(on_own.expected_dealt_hp, hit * one_hit)
			and is_equal_approx(on_teammate.expected_dealt_hp, full * one_hit)
	), "%s | %s" % [on_own.to_text(), on_teammate.to_text()])
	_clean("viper clan training summary", world)


# The Iron Viper ("v", seat 0, the Simple Dagger, its three Critical Precision effects from the
# data) at (0, 0) and an unarmed enemy target ("e") beside it; null, reported, without the data.
func _viper_world(outcomes: Array[int]) -> CombatWorld:
	var viper: UnitTypeDefinition = _catalog.commander(IRON_VIPER)
	if viper == null:
		_ok("critical precision: the Iron Viper is in the catalog", false)
		return null
	var world: CombatWorld = CombatWorld.new(ForcedRolls.new(PackedInt32Array(outcomes)))
	world.add_unit("v", PLAYER, 0, Vector2i(0, 0), VIPER_BASES)
	world.add_unit("e", ENEMY, -1, Vector2i(1, 0), TARGET_BASES)
	world.add_weapon("w:v", "dagger").weapon_type = ContentIds.WEAPON_DAGGER
	world.arm("v", "w:v")
	for index: int in viper.effects.size():
		world.add_effect("eff:precision:%d" % [index], viper.effects[index], "v")
	return world


# Always on: the holder may ([param allow]) or may not counter while Exposed
# (CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED); a denial beats any grant.
func _counter_while_exposed(allow: bool) -> EffectDefinition:
	var permission: SetPermission = SetPermission.new()
	permission.permission = CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED
	permission.allow = allow
	var effect: EffectDefinition = EffectDefinition.new()
	effect.id = "counter_while_exposed"
	effect.operations = [permission]
	return effect


# A Berserker-like unit ("b", seat 0, the Simple Axe, Reckless Abandon from the data, SPD
# berserker_speed) beside an enemy ("e", the Simple Sword, MGT 10, SPD foe_speed, HP 40).
func _berserker_world(
		outcomes: Array[int], berserker_speed: float, foe_speed: float
) -> CombatWorld:
	var berserker: UnitTypeDefinition = _catalog.commander(BERSERKER)
	if berserker == null:
		_ok("reckless abandon: the Berserker is in the catalog", false)
		return null
	var world: CombatWorld = CombatWorld.new(ForcedRolls.new(PackedInt32Array(outcomes)))
	world.add_unit("b", PLAYER, 0, Vector2i(0, 0), {
		CombatValue.Key.HP: 40.0,
		CombatValue.Key.MGT: 7.0,
		CombatValue.Key.SPD: berserker_speed,
		CombatValue.Key.DEF: 5.0,
		CombatValue.Key.CON: 20.0,
		CombatValue.Key.STANCE_MAX: BERSERKER_STANCE,
	})
	world.add_unit("e", ENEMY, -1, Vector2i(1, 0), {
		CombatValue.Key.HP: 40.0,
		CombatValue.Key.MGT: 10.0,
		CombatValue.Key.SPD: foe_speed,
		CombatValue.Key.CON: 20.0,
	})
	world.add_weapon("w:b", "axe")
	world.add_weapon("w:e", "sword")
	world.arm("b", "w:b")
	world.arm("e", "w:e")
	for index: int in berserker.effects.size():
		world.add_effect("eff:reckless:%d" % [index], berserker.effects[index], "b")
	return world


# Viper Clan Training owned by seat 0's army; seat 0's unit "u" at (0, 0), an enemy "e" at (1, 0)
# and seat 1's unit "t" at (2, 0), all with the Simple Sword (Hit 80), MGT 5, DEF 2, SPD 5 and
# Stance 2, at full Stance.
func _clan_world(outcomes: Array[int]) -> CombatWorld:
	var heirloom: HeirloomDefinition = _catalog.heirloom(VIPER_CLAN_TRAINING)
	if heirloom == null:
		_ok("viper clan training: in the catalog", false)
		return null
	var world: CombatWorld = CombatWorld.new(ForcedRolls.new(PackedInt32Array(outcomes)))
	var bases: Dictionary = {
		CombatValue.Key.MGT: 5.0,
		CombatValue.Key.SPD: 5.0,
		CombatValue.Key.DEF: 2.0,
		CombatValue.Key.CON: 20.0,
		CombatValue.Key.STANCE_MAX: float(CLAN_STANCE),
	}
	world.add_unit("u", PLAYER, 0, Vector2i(0, 0), bases)
	world.add_unit("e", ENEMY, -1, Vector2i(1, 0), bases)
	world.add_unit("t", PLAYER, 1, Vector2i(2, 0), bases)
	for unit_id: String in ["u", "e", "t"]:
		world.add_weapon("w:%s" % [unit_id], "sword")
		world.arm(unit_id, "w:%s" % [unit_id])
	for index: int in heirloom.effects.size():
		world.engine.register(EffectInstance.new(
				"eff:clan:%d" % [index],
				heirloom.effects[index],
				EffectOwner.for_army("seat:0", 0),
				Modifier.SourceKind.HEIRLOOM,
				heirloom.display_name
		))
	return world


# The first hit on unit_id as "hp <n> block <n>"; "none" when it took none.
func _first_damage(world: CombatWorld, unit_id: String) -> String:
	for fact: CombatFact in world.engine.fact_log:
		if fact.kind == CombatFact.Kind.DAMAGE_TAKEN and fact.actor_id == unit_id:
			return "hp %d block %d" % [fact.hp_amount, fact.block_amount]
	return "none"


# The unit making each attack, in order, joined by spaces.
func _attackers(world: CombatWorld) -> String:
	var who: PackedStringArray = []
	for fact: CombatFact in world.engine.fact_log:
		if fact.kind == CombatFact.Kind.ATTACK_MADE:
			who.append(fact.actor_id)
	return " ".join(who)


func _clean(what: String, world: CombatWorld) -> void:
	_ok("%s: no diagnostics" % [what], world.engine.diagnostics.is_empty(), (
			" | ".join(world.engine.diagnostics)
	))


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
