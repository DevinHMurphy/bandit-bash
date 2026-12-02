# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     profile_rules_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The profiles-and-defense rules' cases for tests/combat/run_all.gd: Smash's rounding and spend
## and Bulwark's refusal; Slip once per exchange and never on a miss; Steadfast's cap through
## multi-hit attacks, bonus turns and extra loss; Stance kept when armor or Block absorbs a hit;
## extra loss on absorbed hits; Off-balance skipping the counter and the bonus turns, a Counter
## cancelled fact per skipped turn, and the Berserker's permission; 3004 reserved (a granted crit
## still meets Mitigation); armor per damage type, Split's rounding, the tile bonus and leftover
## armor lost; the crit order and the type's multiplier; Before Combat Block as armor and refused
## for a third unit; SKIP_BLOCK past armor and Block; the refresh hooks; and, for each rule, the
## forecast equal to the exchange it previews. Rolls are forced ([ForcedRolls]), the same list for
## a forecast and its exchange. Every scenario asserts no engine diagnostics.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "combat"

# A preloaded script used as a type (gdscript.md, Naming): the test map has no class name.
const CombatWorld = preload("res://tests/combat/combat_world.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

# Base stats of every unit: exchange_cases.gd's UNIT_BASES (Might 3, Speed 5, Defense 2,
# Resistance 1, Constitution 20).
const UNIT_BASES: Dictionary = {
	CombatValue.Key.MGT: 3.0,
	CombatValue.Key.SPD: 5.0,
	CombatValue.Key.DEF: 2.0,
	CombatValue.Key.RES: 1.0,
	CombatValue.Key.CON: 20.0,
}

var _check: Callable


func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_smash_absorb()
	_test_smash_in_an_exchange()
	_test_bulwark_refuses_smash()
	_test_slip_once_per_exchange()
	_test_slip_never_on_a_miss()
	_test_steadfast_cap()
	_test_stance_kept_when_absorbed()
	_test_extra_loss_on_absorbed_hits()
	_test_off_balance()
	_test_berserker_counters_exposed()
	_test_counter_cancelled_fact()
	_test_skip_mitigation_on_crit_reserved()
	_test_armor_per_damage_type()
	_test_leftover_armor_lost()
	_test_crit_order()
	_test_before_combat_block_is_armor()
	_test_skip_block_skips_armor()
	_test_refresh_hooks()


# Smash: a layer absorbs at most half its value, rounded down, and spends 2 per point absorbed
# (profiles-and-defense.md: 7 Block against a Power hit of 13 absorbs 3, loses 6, 10 to HP).
func _test_smash_absorb() -> void:
	var rows: PackedStringArray = []
	for case: Array in [[7, 13, true], [4, 13, true], [5, 1, true], [1, 9, true], [7, 13, false]]:
		var value: int = case[0]
		var damage: int = case[1]
		var smashed: bool = case[2]
		var layer: Vector2i = DamagePipeline.absorb(value, damage, smashed)
		rows.append("%d/%d" % [layer.x, layer.y])
	_same("smash: absorbed/spent", ", ".join(rows), "3/6, 2/4, 1/2, 0/0, 7/7")


# An axe (Power, 10 + 3 Might = 13) on a unit with no counter: with 7 Block and no armor it is the
# design's example; with DEF 5 armor absorbs 2 and spends 4 before the Block.
func _test_smash_in_an_exchange() -> void:
	var world: CombatWorld = _duel("axe", "bow", {}, {CombatValue.Key.DEF: 0.0})
	_sure_hit(world, "p1")
	world.engine.gain_block("e1", 7.0)
	var report: String = _mirrors(world, [1])
	_ok("smash: Block 1 left, 10 to HP", _hp_block_stance(world, "e1") == "10/1/1", (
			_hp_block_stance(world, "e1")
	))
	_ok("smash: Block lost names the attacker", _has_line(
			world, "BLOCK_LOST e1 -> p1 amount 3"
	), "\n".join(world.log_lines()))
	_ok("smash: the forecast is the exchange", report.is_empty(), report)

	var armored: CombatWorld = _duel("axe", "bow", {}, {CombatValue.Key.DEF: 5.0})
	_sure_hit(armored, "p1")
	armored.engine.gain_block("e1", 7.0)
	var tracker: Array[ExchangeTracker] = _keep_tracker(armored)
	report = _mirrors(armored, [1])
	var hit: ExchangeTracker.Hit = tracker[0].hits.get(0, null) if not tracker.is_empty() else null
	_ok(
			"smash: armor 5 absorbs 2 and spends 4, Block 7 absorbs 3, 8 to HP",
			hit != null and hit.is_smash and hit.armor_absorbed == 2 and hit.armor_spent == 4
			and hit.block_absorbed == 3 and hit.block_spent == 6 and hit.hp_damage == 8
	)
	_ok("smash: armor left 1", not tracker.is_empty() and tracker[0].armor_of("e1") == 1)
	_ok("smash: with armor, the forecast is the exchange", report.is_empty(), report)


# Bulwark's permission: a unit denied CAN_BE_SMASHED meets Smash with whole armor and Block.
func _test_bulwark_refuses_smash() -> void:
	var world: CombatWorld = _duel("axe", "bow", {}, {CombatValue.Key.DEF: 5.0})
	_sure_hit(world, "p1")
	world.add_effect(
			"effect:bulwark", _permission(CombatValue.Permission.CAN_BE_SMASHED, false), "e1"
	)
	world.engine.gain_block("e1", 7.0)
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1])
	var hit: ExchangeTracker.Hit = tracker[0].hits.get(0, null) if not tracker.is_empty() else null
	_ok(
			"bulwark: armor 5 and Block 7 absorb whole, 1 to HP",
			hit != null and not hit.is_smash and hit.armor_absorbed == 5
			and hit.block_absorbed == 7 and hit.hp_damage == 1
	)
	_ok("bulwark: no Block lost past what it absorbed", not _has_line(world, "BLOCK_LOST"))
	_ok("bulwark: the forecast is the exchange", report.is_empty(), report)


# A dagger (Nimble, 2 + 3 = 5) with two bonus turns against DEF 20 armor that absorbs every hit:
# Slip costs 1 Stance on the first hit only; the next exchange may Slip again.
func _test_slip_once_per_exchange() -> void:
	var world: CombatWorld = _duel(
			"dagger", "bow", {CombatValue.Key.SPD: 15.0},
			{CombatValue.Key.DEF: 20.0, CombatValue.Key.STANCE_MAX: 3.0}
	)
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1, 1, 1])
	var slips: PackedStringArray = []
	if not tracker.is_empty():
		for index: int in tracker[0].hits:
			slips.append("yes" if tracker[0].hits[index].is_slip else "no")
	_same("slip: three hits, Slip on the first only", ", ".join(slips), "yes, no, no")
	_ok("slip: Stance 3 to 2, no HP lost", _hp_block_stance(world, "e1") == "20/0/2")
	_ok("slip: the forecast is the exchange", report.is_empty(), report)
	_rolls(world, [1, 1, 1])
	world.engine.begin_step()
	ExchangeResolver.resolve(world.engine, world.state, "p1", "e1")
	_ok("slip: once per exchange, not per combat", world.state.get_stance("e1") == 1)
	_quiet(world)


func _test_slip_never_on_a_miss() -> void:
	var world: CombatWorld = _duel(
			"dagger", "bow", {}, {CombatValue.Key.DEF: 20.0, CombatValue.Key.STANCE_MAX: 3.0}
	)
	world.state.weapon("w:p1").hit = 0
	world.state.load_bases(world.engine, "p1")
	var report: String = _mirrors(world, [0])
	_ok("slip: a miss costs no Stance", world.state.get_stance("e1") == 3)
	_ok("slip: on a miss, the forecast is the exchange", report.is_empty(), report)


# A lance (Balance: Steadfast) taking six hits that reach HP, from gauntlets (AtkX 2) with two
# bonus turns, loses 1 Stance in the exchange; +1 to its cap lets it lose 2; Breaker's extra loss
# is capped with the rest.
func _test_steadfast_cap() -> void:
	var held: Dictionary = {
		CombatValue.Key.DEF: 0.0, CombatValue.Key.STANCE_MAX: 3.0, CombatValue.Key.HP: 40.0,
	}
	var world: CombatWorld = _duel("gauntlets", "lance", {CombatValue.Key.SPD: 15.0}, held)
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1, 1, 1, 1, 1, 1, 1])
	var marks: PackedStringArray = []
	if not tracker.is_empty():
		for index: int in tracker[0].hits:
			var hit: ExchangeTracker.Hit = tracker[0].hits[index]
			if hit.defender_id == "e1":
				marks.append("S" if hit.is_steadfast else "-")
	_same("steadfast: the cap stops every loss after the first", "".join(marks), "-SSSSS")
	_ok("steadfast: Stance 3 to 2 through six hits", world.state.get_stance("e1") == 2)
	_ok("steadfast: the forecast is the exchange", report.is_empty(), report)

	var wider: CombatWorld = _duel("gauntlets", "lance", {CombatValue.Key.SPD: 15.0}, held)
	wider.add_effect("effect:steady", _always(CombatValue.Key.STANCE_LOSS_CAP, 1.0), "e1")
	report = _mirrors(wider, [1, 1, 1, 1, 1, 1, 1])
	_ok("steadfast: +1 to the cap lets it lose 2", wider.state.get_stance("e1") == 1)
	_ok("steadfast: a wider cap, the forecast is the exchange", report.is_empty(), report)

	var broken: CombatWorld = _duel("gauntlets", "lance", {}, held)
	broken.add_effect("effect:breaker", _breaker(), "p1")
	report = _mirrors(broken, [1, 1, 1])
	_ok("steadfast: Breaker's extra loss is capped too", broken.state.get_stance("e1") == 2)
	_ok("steadfast: with Breaker, the forecast is the exchange", report.is_empty(), report)


# A bow (no profile, 6 + 3 = 9) at range 2, where a sword can't counter: armor 9 absorbs it all,
# then Block 9, then armor 4 and Block 5 together; none reaches HP, so Stance holds.
func _test_stance_kept_when_absorbed() -> void:
	var rows: PackedStringArray = []
	for layers: Array in [[9.0, 0.0], [0.0, 9.0], [4.0, 5.0]]:
		var armor: float = layers[0]
		var block: float = layers[1]
		var world: CombatWorld = _duel("bow", "sword", {}, {CombatValue.Key.DEF: armor}, 2)
		if block > 0.0:
			world.engine.gain_block("e1", block)
		var report: String = _mirrors(world, [1])
		var shown: String = "same" if report.is_empty() else report
		rows.append("%s %s" % [_hp_block_stance(world, "e1"), shown])
	_same(
			"absorbed: armor, Block, both: HP, Block and Stance kept, forecast the same",
			"; ".join(rows),
			"20/0/2 same; 20/0/2 same; 20/0/2 same"
	)


# Breaker's extra loss applies whether or not the hit reached HP: armor 9 absorbs the bow's 9,
# and the target still loses 1.
func _test_extra_loss_on_absorbed_hits() -> void:
	var world: CombatWorld = _duel("bow", "sword", {}, {CombatValue.Key.DEF: 9.0}, 2)
	world.add_effect("effect:breaker", _breaker(), "p1")
	var report: String = _mirrors(world, [1])
	_ok("extra loss: Stance 2 to 1 on an absorbed hit", _hp_block_stance(world, "e1") == "20/0/1")
	_ok("extra loss: no Damage taken recorded", not _has_line(world, "DAMAGE_TAKEN"))
	_ok("extra loss: the forecast is the exchange", report.is_empty(), report)


# A faster sword (counters, two bonus turns) at Stance 1 is Exposed by the gauntlets' first hit:
# its counter and both bonus turns are skipped, though the turn order lists them.
func _test_off_balance() -> void:
	var world: CombatWorld = _duel(
			"gauntlets", "sword", {}, {
				CombatValue.Key.SPD: 15.0, CombatValue.Key.STANCE_MAX: 1.0,
				CombatValue.Key.DEF: 0.0,
			}
	)
	_never_crits(world, "p1")
	_same("off-balance: the order lists its turns", ",".join(_order(world)), "p1,e1,e1,e1")
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1, 1, 0])
	var turns: PackedStringArray = []
	if not tracker.is_empty():
		for turn: int in tracker[0].cancelled_turns:
			turns.append(str(turn))
	var cancelled: String = ",".join(turns)
	_same("off-balance: the counter and both bonus turns skipped", cancelled, "1,2,3")
	_ok("off-balance: it never attacks", not _has_line(world, "ATTACK_MADE e1"))
	_ok("off-balance: the forecast is the exchange", report.is_empty(), report)
	var forecast_world: CombatWorld = _duel(
			"gauntlets", "sword", {}, {
				CombatValue.Key.SPD: 15.0, CombatValue.Key.STANCE_MAX: 1.0,
				CombatValue.Key.DEF: 0.0,
			}
	)
	_never_crits(forecast_world, "p1")
	var forecast: CombatForecast.ExchangeForecast = _forecast(forecast_world, [1, 1, 0])
	_ok(
			"off-balance: the forecast marks the defender's three turns cancelled",
			forecast.defender.cancelled_turns == 3 and forecast.defender.turns == 3
			and forecast.can_counter
	)
	_quiet(forecast_world)

	var exposed: CombatWorld = _duel("gauntlets", "sword", {}, {CombatValue.Key.DEF: 0.0})
	exposed.state.set_stance("e1", 0)
	_never_crits(exposed, "p1")
	report = _mirrors(exposed, [1, 0, 1, 0])
	_ok("off-balance: Exposed from the start, no counter", not _has_line(exposed, "ATTACK_MADE e1"))
	_ok("off-balance: from the start, the forecast is the exchange", report.is_empty(), report)


# The Berserker's permission: allowed CAN_COUNTER_WHILE_EXPOSED, the Exposed sword counters on
# all three of its turns.
func _test_berserker_counters_exposed() -> void:
	var world: CombatWorld = _duel(
			"gauntlets", "sword", {CombatValue.Key.HP: 60.0}, {
				CombatValue.Key.SPD: 15.0, CombatValue.Key.STANCE_MAX: 1.0,
				CombatValue.Key.DEF: 0.0,
			}
	)
	world.state.set_hp("p1", 60)
	world.add_effect(
			"effect:reckless",
			_permission(CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED, true),
			"e1"
	)
	_never_crits(world, "p1")
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1, 1, 0, 1, 1, 1, 0])
	_ok(
			"berserker: no turn cancelled",
			not tracker.is_empty() and tracker[0].cancelled_turns.is_empty()
	)
	_ok("berserker: three counter turns", _count_lines(world, "ATTACK_MADE e1") == 3)
	_ok("berserker: the forecast is the exchange", report.is_empty(), report)


# Counter cancelled: one fact per turn Off-balance skips, the defender its actor, the attacker its
# target and the turn's index its key; none when the Berserker's permission lets the turns go
# ahead, and none when nothing is cancelled. A mirror following one changes nothing.
func _test_counter_cancelled_fact() -> void:
	var skipped: CombatWorld = _duel(
			"gauntlets", "sword", {}, {
				CombatValue.Key.SPD: 15.0, CombatValue.Key.STANCE_MAX: 1.0,
				CombatValue.Key.DEF: 0.0,
			}
	)
	_never_crits(skipped, "p1")
	_rolls(skipped, [1, 1, 0])
	_exchange(skipped)
	_same("cancelled: one fact per skipped turn, in order", "\n".join(_lines_of(
			skipped, "COUNTER_CANCELLED"
	)), "\n".join([
		"s0#15 COUNTER_CANCELLED e1 -> p1 turn 1",
		"s0#16 COUNTER_CANCELLED e1 -> p1 turn 2",
		"s0#17 COUNTER_CANCELLED e1 -> p1 turn 3",
	]))
	_quiet(skipped)

	var berserker: CombatWorld = _duel(
			"gauntlets", "sword", {CombatValue.Key.HP: 60.0}, {
				CombatValue.Key.SPD: 15.0, CombatValue.Key.STANCE_MAX: 1.0,
				CombatValue.Key.DEF: 0.0,
			}
	)
	berserker.state.set_hp("p1", 60)
	berserker.add_effect(
			"effect:reckless",
			_permission(CombatValue.Permission.CAN_COUNTER_WHILE_EXPOSED, true),
			"e1"
	)
	_never_crits(berserker, "p1")
	_rolls(berserker, [1, 1, 0, 1, 1, 1, 0])
	_exchange(berserker)
	_ok("cancelled: none when the Berserker counters while Exposed", (
			_count_lines(berserker, "COUNTER_CANCELLED") == 0
			and _count_lines(berserker, "ATTACK_MADE e1") == 3
	), "\n".join(berserker.log_lines()))

	var steady: CombatWorld = _duel("sword", "sword")
	_rolls(steady, [1, 1])
	_exchange(steady)
	_ok("cancelled: none when the defender keeps its Stance and counters", (
			_count_lines(steady, "COUNTER_CANCELLED") == 0
			and _count_lines(steady, "ATTACK_MADE e1") == 1
	), "\n".join(steady.log_lines()))

	var mirror: CombatWorld = _duel("sword", "sword")
	var before: String = JSON.stringify(mirror.state.capture(), "", true)
	var fact: CombatFact = CombatFact.new(CombatFact.Kind.COUNTER_CANCELLED, "e1", "p1")
	fact.key = 1
	fact.seq = 1
	var followed: Array[CombatFact] = [fact]
	mirror.state.follow(mirror.engine, followed)
	_ok("cancelled: a mirror following it changes no state", (
			JSON.stringify(mirror.state.capture(), "", true) == before
			and mirror.engine.fact_log.size() == 1
	))
	_quiet(mirror)


# SKIP_MITIGATION_ON_CRIT (3004) is reserved: granted, a crit still meets Mitigation; only Pure
# damage and the SKIP_MITIGATION flag skip it.
func _test_skip_mitigation_on_crit_reserved() -> void:
	var world: CombatWorld = _duel("dagger", "sword")
	world.add_effect(
			"effect:old_kukri",
			_permission(CombatValue.Permission.SKIP_MITIGATION_ON_CRIT, true),
			"p1"
	)
	var ctx: EffectContext = ExchangeResolver.context(
			world.engine, world.state, "p1", "e1", "p1", 0
	)
	ctx.is_crit = true
	var physical: bool = DamagePipeline.skips_mitigation(
			world.engine, ctx, CombatFact.DamageType.PHYSICAL
	)
	var pure: bool = DamagePipeline.skips_mitigation(world.engine, ctx, CombatFact.DamageType.PURE)
	_ok("reserved 3004: a granted crit still meets Mitigation; Pure skips it", (
			not physical and pure
	))
	_quiet(world)


# Armor against each damage type from DEF 2 and RES 1: Physical 2, Magic 1, Split 1.5 rounded half
# up to 2, Pure 0; on a forest (DEF +1, RES +2), 3, 3, 3 and 0. A fire attack meets RES.
func _test_armor_per_damage_type() -> void:
	var world: CombatWorld = _duel("fire", "bow")
	var rows: PackedStringArray = []
	var types: Array[CombatFact.DamageType] = [
		CombatFact.DamageType.PHYSICAL, CombatFact.DamageType.MAGIC,
		CombatFact.DamageType.SPLIT, CombatFact.DamageType.PURE,
	]
	for damage_type: CombatFact.DamageType in types:
		rows.append(str(_armor(world, damage_type)))
	var forest: CombatGrid.TileBonus = CombatGrid.TileBonus.new()
	forest.defense = 1
	forest.resistance = 2
	world.grid.set_bonus(Vector2i(2, 1), forest)
	for damage_type: CombatFact.DamageType in types:
		rows.append(str(_armor(world, damage_type)))
	_same("armor: by damage type, then on a forest", ", ".join(rows), "2, 1, 2, 0, 3, 3, 3, 0")
	var report: String = _mirrors(world, [1])
	_ok("armor: fire's 8 meets RES 1 and the forest's 2: 5 to HP", world.state.get_hp("e1") == 15)
	_ok("armor: magic, the forecast is the exchange", report.is_empty(), report)


# Armor lasts one exchange: gauntlets' two hits of 5 meet DEF 2 armor only on the first (3, then
# 5); the next exchange has fresh armor and banks none of the last one's.
func _test_leftover_armor_lost() -> void:
	var world: CombatWorld = _duel("gauntlets", "bow")
	var report: String = _mirrors(world, [1, 1])
	_ok("armor: 3, then 5 through spent armor", world.state.get_hp("e1") == 12)
	_ok("armor: gone once the exchange ends", world.engine.exchange == null)
	_ok("armor: the forecast is the exchange", report.is_empty(), report)
	_rolls(world, [1, 1])
	world.engine.begin_step()
	ExchangeResolver.resolve(world.engine, world.state, "p1", "e1")
	_ok("armor: fresh in the next exchange", world.state.get_hp("e1") == 4)

	var thick: CombatWorld = _duel("gauntlets", "bow", {}, {CombatValue.Key.DEF: 15.0})
	var first: Array[ExchangeTracker] = _keep_tracker(thick)
	_rolls(thick, [1, 1])
	_exchange(thick)
	var left: int = -1 if first.is_empty() else first[0].armor_of("e1")
	var second: Array[ExchangeTracker] = _keep_tracker(thick)
	_rolls(thick, [1, 1])
	_exchange(thick)
	var start: int = -1
	if not second.is_empty():
		start = second[0].armor_at_start.get("e1", -1)
	_ok("armor: 5 left over is lost, not banked: 15 again", left == 5 and start == 15)
	_quiet(world)
	_quiet(thick)


# A crit multiplies the attack, then armor absorbs: a dagger's 5 × 3 = 15 less armor 2 is 13; a
# sword's 8 × 2 = 16 less 2 is 14; the type sets the multiplier; an effect may replace it.
func _test_crit_order() -> void:
	var rows: PackedStringArray = []
	var reports: PackedStringArray = []
	for case: Array in [["dagger", ContentIds.WEAPON_DAGGER], ["sword", ContentIds.WEAPON_SWORD]]:
		var preset: String = case[0]
		var world: CombatWorld = _duel(preset, "bow")
		var weapon: CombatState.WeaponStats = world.state.weapon("w:p1")
		weapon.weapon_type = case[1]
		weapon.crit = 75
		weapon.hit = 100
		world.state.load_bases(world.engine, "p1")
		world.state.set_stance("e1", 0)
		var report: String = _mirrors(world, [1, 1])
		rows.append(str(20 - world.state.get_hp("e1")))
		if not report.is_empty():
			reports.append(report)
	_same("crit: attack × the type's multiplier, then armor", ", ".join(rows), "13, 14")
	_ok("crit: the forecast is the exchange", reports.is_empty(), "\n".join(reports))

	var replaced: CombatWorld = _duel("dagger", "bow")
	var held: CombatState.WeaponStats = replaced.state.weapon("w:p1")
	held.weapon_type = ContentIds.WEAPON_DAGGER
	held.crit = 75
	replaced.state.load_bases(replaced.engine, "p1")
	replaced.state.set_stance("e1", 0)
	var die: ModifyValue = ModifyValue.new()
	die.key = CombatValue.Key.CRIT_X
	die.mode = Modifier.Mode.REPLACE_BASE
	die.value = 1.5
	replaced.add_effect("effect:die", _definition(EffectTerms.Trigger.ALWAYS, [], [die]), "p1")
	_rolls(replaced, [1, 1])
	_exchange(replaced)
	_ok("crit: an effect replaces it, 5 × 1.5 = 7.5, 8 less 2", replaced.state.get_hp("e1") == 14)
	_quiet(replaced)


# "Before Combat: gain 3 Block" becomes 3 armor for the exchange: the gauntlets' first 5 meets
# armor 5, the second goes to HP, and no Block is ever gained. A third unit's Before Combat gain
# is refused; a gain at After Combat is Block as ever.
func _test_before_combat_block_is_armor() -> void:
	var world: CombatWorld = _duel("gauntlets", "bow")
	world.add_effect("effect:shield", _gain_block(EffectTerms.Trigger.BEFORE_COMBAT, 3.0), "e1")
	world.add_unit("e2", ENEMY, -1, Vector2i(2, 2), UNIT_BASES)
	var beside: EffectDefinition = _gain_block(EffectTerms.Trigger.BEFORE_COMBAT, 2.0)
	beside.scope = EffectTerms.Scope.ANY_ALLY_UNIT
	world.add_effect("effect:rally", beside, "e2")
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1, 1])
	var from_block: int = -1
	var at_start: int = -1
	if not tracker.is_empty():
		from_block = tracker[0].armor_from_block.get("e1", 0)
		at_start = tracker[0].armor_at_start.get("e1", 0)
	_ok("before combat: Block 3 became armor 5 with DEF 2", from_block == 3 and at_start == 5)
	_ok("before combat: one hit absorbed, one to HP", _hp_block_stance(world, "e1") == "15/0/1")
	_ok("before combat: no Block gained", not _has_line(world, "BLOCK_GAINED"))
	_ok("before combat: a third unit's gain refused", world.state.get_block("e2") == 0)
	_ok("before combat: the forecast is the exchange", report.is_empty(), report)

	var after: CombatWorld = _duel("gauntlets", "bow")
	after.add_effect("effect:late", _gain_block(EffectTerms.Trigger.AFTER_COMBAT, 3.0), "e1")
	_rolls(after, [1, 1])
	_exchange(after)
	_ok("after combat: Block as ever", after.state.get_block("e1") == 3)
	_quiet(after)


# "That hit ignores armor and Block" (the Iron Viper on Exposed foes): both hits of 5 reach HP,
# and the Block and the armor stay.
func _test_skip_block_skips_armor() -> void:
	var world: CombatWorld = _duel("gauntlets", "bow", {}, {CombatValue.Key.DEF: 4.0})
	var skip: ModifyThat = ModifyThat.new()
	skip.what = ModifyThat.What.FLAG
	skip.flag = ModifyThat.Flag.SKIP_BLOCK
	var precision: EffectDefinition = _definition(EffectTerms.Trigger.HIT_DEALT, [], [skip])
	world.add_effect("effect:precision", precision, "p1")
	world.engine.gain_block("e1", 3.0)
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var report: String = _mirrors(world, [1, 1])
	_ok("skip: both hits to HP, Block kept", _hp_block_stance(world, "e1") == "10/3/0")
	_ok("skip: armor untouched", not tracker.is_empty() and tracker[0].armor_of("e1") == 4)
	_ok("skip: the forecast is the exchange", report.is_empty(), report)


# The refresh's hooks: by default Block clears and Stance returns to its maximum; the Stance a
# refresh restores never falls below 1; kept Block keeps up to that much.
func _test_refresh_hooks() -> void:
	var world: CombatWorld = _duel("sword", "sword")
	world.engine.gain_block("e1", 5.0)
	world.state.set_stance("e1", 0)
	_same(
			"refresh: Block 0, Stance 2 by default",
			str(PhaseRunner.refreshed(world.engine, world.state, "e1")),
			"(0, 2)"
	)
	world.add_effect("effect:shaken", _always(CombatValue.Key.REFRESH_STANCE, -5.0), "e1")
	world.add_effect("effect:garrison", _always(CombatValue.Key.REFRESH_KEPT_BLOCK, 3.0), "e1")
	_same(
			"refresh: at least 1 Stance, 3 of 5 Block kept",
			str(PhaseRunner.refreshed(world.engine, world.state, "e1")),
			"(3, 1)"
	)
	_quiet(world)


# A duel on an open map, as exchange_cases.gd's: p1 at (1, 1), e1 distance tiles to its right.
func _duel(
		own: String,
		theirs: String,
		own_bases: Dictionary = {},
		their_bases: Dictionary = {},
		distance: int = 1
) -> CombatWorld:
	var world: CombatWorld = CombatWorld.new(ForcedRolls.new(PackedInt32Array()))
	var p1_bases: Dictionary = UNIT_BASES.duplicate()
	p1_bases.merge(own_bases, true)
	var e1_bases: Dictionary = UNIT_BASES.duplicate()
	e1_bases.merge(their_bases, true)
	world.add_unit("p1", PLAYER, 0, Vector2i(1, 1), p1_bases)
	world.add_unit("e1", ENEMY, -1, Vector2i(1 + distance, 1), e1_bases)
	world.add_weapon("w:p1", own)
	world.add_weapon("w:e1", theirs)
	world.arm("p1", "w:p1")
	world.arm("e1", "w:e1")
	return world


func _exchange(world: CombatWorld) -> ExchangeResolver.Result:
	world.engine.begin_step()
	return ExchangeResolver.resolve(world.engine, world.state, "p1", "e1")


# Sets the world's rolls to outcomes, forced in order (1 lands or passes, 0 misses or fails; any
# roll past them fails).
static func _rolls(world: CombatWorld, outcomes: Array) -> void:
	world.engine.rolls = ForcedRolls.new(PackedInt32Array(outcomes))


# p1's forecast of its attack on e1 from where it stands, its rolls forced to outcomes. A sandbox
# refuses live rolls, so a forecast and the exchange it previews share forced ones.
func _forecast(world: CombatWorld, outcomes: Array) -> CombatForecast.ExchangeForecast:
	return CombatForecast.exchange(
			world.engine,
			UnitTurnCommand.new(0, "p1", ATTACK, "e1"),
			ForcedRolls.new(PackedInt32Array(outcomes))
	)


# Forecasts p1's attack on e1 and resolves it, both with outcomes as their rolls, and compares:
# the facts, each unit after, each hit's stages 6 to 9 and rules, the armor and the cancelled
# turns. Returns what differs; empty when the forecast is the exchange.
func _mirrors(world: CombatWorld, outcomes: Array) -> String:
	var forecast: CombatForecast.ExchangeForecast = _forecast(world, outcomes)
	_rolls(world, outcomes)
	var tracker: Array[ExchangeTracker] = _keep_tracker(world)
	var start: int = world.engine.fact_log.size()
	_exchange(world)
	var problems: PackedStringArray = []
	var forecast_lines: PackedStringArray = []
	for fact: CombatFact in forecast.facts:
		forecast_lines.append(fact.to_log_line())
	var executed: PackedStringArray = PackedStringArray(world.log_lines(start))
	if forecast_lines != executed:
		problems.append("facts differ: %s / forecast %s" % [
			" | ".join(executed), " | ".join(forecast_lines),
		])
	for unit_id: String in ["p1", "e1"]:
		var outcome: CombatForecast.UnitOutcome = forecast.unit(unit_id)
		var after: String = "%d/%d/%d" % [
			world.state.get_hp(unit_id), world.state.get_block(unit_id),
			world.state.get_stance(unit_id),
		]
		var foreseen: String = "-" if outcome == null else "%d/%d/%d" % [
			outcome.hp_after, outcome.block_after, outcome.stance_after,
		]
		if foreseen != after:
			problems.append("%s %s, forecast %s" % [unit_id, after, foreseen])
	if tracker.is_empty():
		problems.append("no exchange resolved")
		return "; ".join(problems)
	var kept: ExchangeTracker = tracker[0]
	for attack: CombatForecast.AttackForecast in forecast.attacks:
		var hit: ExchangeTracker.Hit = kept.hits.get(attack.index, null)
		if hit == null:
			continue
		var resolved: String = _hit_text(
				hit.armor_absorbed, hit.block_absorbed, hit.hp_damage, hit.stance_after,
				hit.is_smash, hit.is_slip, hit.is_steadfast
		)
		var shown: String = _hit_text(
				attack.armor_damage, attack.block_damage, attack.hp_damage, attack.stance_after,
				attack.is_smash, attack.is_slip, attack.is_steadfast
		)
		if shown != resolved:
			problems.append("attack %d %s, forecast %s" % [attack.index, resolved, shown])
	if forecast.cancelled_turns != kept.cancelled_turns:
		problems.append("cancelled turns differ")
	var own_armor: int = kept.armor_at_start.get("p1", 0)
	var their_armor: int = kept.armor_at_start.get("e1", 0)
	if forecast.attacker.armor != own_armor or forecast.defender.armor != their_armor:
		problems.append("armor differs")
	if not world.engine.diagnostics.is_empty():
		problems.append(str(world.engine.diagnostics))
	return "; ".join(problems)


# A one-item list filled with the tracker of the next exchange world resolves, once it starts.
# The engine comes from the attack's context, never a capture: the engine holds this observer, so
# a captured engine would be a reference cycle and leak.
func _keep_tracker(world: CombatWorld) -> Array[ExchangeTracker]:
	var kept: Array[ExchangeTracker] = []
	world.engine.add_context_observer(func(fact: CombatFact, ctx: EffectContext) -> void:
		if fact.kind != CombatFact.Kind.ATTACK_MADE or not kept.is_empty():
			return
		if ctx != null and ctx.engine != null and ctx.engine.exchange != null:
			kept.append(ctx.engine.exchange)
	)
	return kept


static func _hit_text(
		armor: int, block: int, hp: int, stance: int, smash: bool, slip: bool, steadfast: bool
) -> String:
	return "%d/%d/%d stance %d%s%s%s" % [
		armor, block, hp, stance,
		" smash" if smash else "", " slip" if slip else "", " steadfast" if steadfast else "",
	]


# unit_id's HP, Block and Stance as "HP/Block/Stance".
static func _hp_block_stance(world: CombatWorld, unit_id: String) -> String:
	return "%d/%d/%d" % [
		world.state.get_hp(unit_id), world.state.get_block(unit_id),
		world.state.get_stance(unit_id),
	]


# e1's armor against damage_type, read as a hit from p1 would read it.
static func _armor(world: CombatWorld, damage_type: CombatFact.DamageType) -> int:
	var ctx: EffectContext = ExchangeResolver.context(
			world.engine, world.state, "p1", "e1", "p1", -1
	)
	return DamagePipeline.armor(world.engine, world.state, "e1", damage_type, ctx).get_int()


static func _order(world: CombatWorld) -> PackedStringArray:
	return ExchangeResolver.turn_order(world.engine, world.state, "p1", "e1")


# Whether any logged fact's line contains text.
static func _has_line(world: CombatWorld, text: String) -> bool:
	return _count_lines(world, text) > 0


# Every logged fact's line that contains text, in order.
static func _lines_of(world: CombatWorld, text: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for line: String in world.log_lines():
		if line.contains(text):
			found.append(line)
	return found


static func _count_lines(world: CombatWorld, text: String) -> int:
	var found: int = 0
	for line: String in world.log_lines():
		if line.contains(text):
			found += 1
	return found


static func _sure_hit(world: CombatWorld, unit_id: String) -> void:
	world.state.weapon("w:%s" % [unit_id]).hit = 100
	world.state.load_bases(world.engine, unit_id)


# unit_id's crit chance to 0, so a hit on an Exposed defender never crits.
static func _never_crits(world: CombatWorld, unit_id: String) -> void:
	world.state.weapon("w:%s" % [unit_id]).crit = -ExchangeResolver.CRIT_BASE
	world.state.load_bases(world.engine, unit_id)


static func _always(key: int, value: float) -> EffectDefinition:
	var modify: ModifyValue = ModifyValue.new()
	modify.key = key
	modify.mode = Modifier.Mode.ADD
	modify.value = value
	return _definition(EffectTerms.Trigger.ALWAYS, [], [modify])


static func _permission(permission: int, allow: bool) -> EffectDefinition:
	var set: SetPermission = SetPermission.new()
	set.permission = permission
	set.allow = allow
	return _definition(EffectTerms.Trigger.ALWAYS, [], [set])


static func _gain_block(trigger: EffectTerms.Trigger, amount: float) -> EffectDefinition:
	var value: Constant = Constant.new()
	value.value = amount
	var gain: GainResource = GainResource.new()
	gain.pool = GainResource.Pool.BLOCK
	gain.amount = value
	return _definition(trigger, [], [gain])


# Breaker (Brawler): the first Hit dealt each combat: the target loses 1 extra Stance.
static func _breaker() -> EffectDefinition:
	var first: CounterCondition = CounterCondition.new()
	first.mode = CounterCondition.Mode.FIRST
	var extra: ModifyThat = ModifyThat.new()
	extra.what = ModifyThat.What.EXTRA_STANCE_LOSS
	extra.value = 1.0
	return _definition(EffectTerms.Trigger.HIT_DEALT, [first], [extra])


static func _definition(
		trigger: EffectTerms.Trigger, conditions: Array, operations: Array
) -> EffectDefinition:
	var definition: EffectDefinition = EffectDefinition.new()
	definition.trigger = trigger
	definition.conditions.assign(conditions)
	definition.operations.assign(operations)
	return definition


func _quiet(world: CombatWorld) -> void:
	var engine: EffectEngine = world.engine
	_ok("diagnostics: none", engine.diagnostics.is_empty(), str(engine.diagnostics))


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
