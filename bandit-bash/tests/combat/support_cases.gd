# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     support_cases.gd
# Author:
# Created:  October 27, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Support action cases for tests/combat/run_all.gd: golden fact logs for each staff kind, the area
## staves (Sanctuary, Everwall), each Pouch item kind (an eaten ingredient too), a Sidearm swap,
## the unit runes and Recall and Wait, their legality, a rune discarded, and per-map uses refilling
## between two
## battles while total uses don't. Spark's log is the map suite's (it needs a keg).
##
## Item effects are fixtures built from the effect blocks, with the values of items.md and
## weapons.md; runes are the catalog's, from [code]data/runes/[/code]. Every scenario also asserts
## that the engine reported no diagnostics.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "combat"

# A preloaded script used as a type (gdscript.md, Naming): the test map has no class name.
const CombatWorld = preload("res://tests/combat/combat_world.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const POUCH: Modifier.SourceKind = Modifier.SourceKind.POUCH_ITEM
const WEAPON: Modifier.SourceKind = Modifier.SourceKind.WEAPON
const COMBAT_LANE: EffectTerms.Lane = EffectTerms.Lane.COMBAT
const CAMPAIGN_LANE: EffectTerms.Lane = EffectTerms.Lane.CAMPAIGN

# The seed of every scenario's stream.
const SEED: int = 20261027

# p1 and p2 (seat 0) side by side, e1 next to p2; Might 3 and Constitution 20 for everyone.
const BASES: Dictionary = {
	CombatValue.Key.MGT: 3.0,
	CombatValue.Key.SPD: 5.0,
	CombatValue.Key.DEF: 2.0,
	CombatValue.Key.CON: 20.0,
}

# Reviewed golden fact logs, one CombatFact.to_log_line() per fact, by fixture name.
const GOLDEN: Dictionary[String, Array] = {
	"block staff": [
		"s0#1 BLOCK_GAINED p1 <- p2 amount 6 (hp 0, block 6)",
		"s0#2 USED_STAFF_ON_ALLY p2 -> p1",
	],
	"sanctuary": [
		"s0#1 BLOCK_GAINED p1 <- p2 amount 6 (hp 0, block 6)",
		"s0#2 BLOCK_GAINED p2 amount 6 (hp 0, block 6)",
		"s0#3 BLOCK_GAINED p3 <- p2 amount 6 (hp 0, block 6)",
		"s0#4 EFFECT_ACTIVATED p2 effect effect:sanctuary_uses",
		"s0#5 USED_STAFF_ON_ALLY p2 -> p1",
	],
	"everwall": [
		"s0#1 BLOCK_GAINED p1 <- p2 amount 8 (hp 0, block 8)",
		"s0#2 BLOCK_GAINED p2 amount 8 (hp 0, block 8)",
		"s0#3 BLOCK_GAINED p3 <- p2 amount 8 (hp 0, block 8)",
		"s0#4 BLOCK_GAINED p4 <- p2 amount 8 (hp 0, block 8)",
		"s0#5 EFFECT_ACTIVATED p2 effect effect:everwall_uses",
		"s0#6 USED_STAFF_ON_ALLY p2 -> p2",
	],
	"heal staff": [
		"s0#1 HEALED_AN_ALLY p2 -> p1 amount 8 (hp 5, block 0)",
		"s0#2 HEALED p1 <- p2 amount 8 (hp 5, block 0)",
		"s0#3 EFFECT_ACTIVATED p2 effect effect:heal_uses",
		"s0#4 USED_STAFF_ON_ALLY p2 -> p1",
	],
	"attack staff": [
		"s0#1 EFFECT_ACTIVATED p2 effect effect:harm_uses",
		"s0#2 BEFORE_COMBAT p2 -> e1",
		"s0#3 BEFORE_COMBAT e1 -> p2",
		"s0#4 ATTACK_MADE p2 -> e1",
		"s0#5 HIT_DEALT p2 -> e1 amount 18 type magic",
		"s0#6 HIT_TAKEN e1 <- p2 amount 18 type magic",
		"s0#7 DAMAGE_DEALT p2 -> e1 amount 18 (hp 18, block 0) source attack type magic",
		"s0#8 DAMAGE_TAKEN e1 <- p2 amount 18 (hp 18, block 0) source attack type magic",
		"s0#9 STANCE_CHANGED e1 -> p2 amount -1",
		"s0#10 AFTER_COMBAT p2 -> e1",
		"s0#11 AFTER_COMBAT e1 -> p2",
	],
	"potion": [
		"s0#1 EFFECT_ACTIVATED p1 effect effect:item:potion",
		"s0#2 ITEM_USED p1 -> p1 item item:potion",
		"s0#3 HEALED p1 amount 8 (hp 8, block 0) source effect effect effect:item:potion",
	],
	"guard tonic": [
		"s0#1 EFFECT_ACTIVATED p1 effect effect:item:tonic",
		"s0#2 ITEM_USED p1 -> p2 item item:tonic",
		(
			"s0#3 BLOCK_GAINED p2 <- p1 amount 6 (hp 0, block 6) source effect"
			+ " effect effect:item:tonic"
		),
	],
	"elixir": [
		"s0#1 EFFECT_ACTIVATED p1 effect effect:item:elixir",
		"s0#2 ITEM_USED p1 -> p2 item item:elixir",
		(
			"s0#3 HEALED_AN_ALLY p1 -> p2 amount 20 (hp 19, block 0) source effect"
			+ " effect effect:item:elixir"
		),
		"s0#4 HEALED p2 <- p1 amount 20 (hp 19, block 0) source effect effect effect:item:elixir",
	],
	"stat booster": [
		"s0#1 EFFECT_ACTIVATED p1 effect effect:item:draught",
		"s0#2 ITEM_USED p1 -> p1 item item:draught",
		"s0#3 STAT_CHANGED p1 stat 1 amount 1 source effect effect effect:item:draught",
	],
	"ingredient": [
		"s0#1 EFFECT_ACTIVATED p1 effect effect:item:carrot",
		"s0#2 ITEM_USED p1 -> p2 item item:carrot",
		"s0#3 HEALED_AN_ALLY p1 -> p2 amount 5 (hp 5, block 0) source effect"
				+ " effect effect:item:carrot",
		"s0#4 HEALED p2 <- p1 amount 5 (hp 5, block 0) source effect effect effect:item:carrot",
		"s0#5 GROWTH_CHANGED p2 stat 4 amount 5 source effect effect effect:item:carrot",
	],
	"sidearm swap": [
		"s0#1 WEAPON_SWAPPED p2 item w:axe",
		"s0#2 BEFORE_COMBAT p2 -> e1",
		"s0#3 BEFORE_COMBAT e1 -> p2",
		"s0#4 ATTACK_MADE p2 -> e1",
		"s0#5 HIT_DEALT p2 -> e1 amount 13 type physical",
		"s0#6 HIT_TAKEN e1 <- p2 amount 13 type physical",
		"s0#7 DAMAGE_DEALT p2 -> e1 amount 12 (hp 12, block 0) source attack type physical",
		"s0#8 DAMAGE_TAKEN e1 <- p2 amount 12 (hp 12, block 0) source attack type physical",
		"s0#9 STANCE_CHANGED e1 -> p2 amount -1",
		"s0#10 AFTER_COMBAT p2 -> e1",
		"s0#11 AFTER_COMBAT e1 -> p2",
	],
	"weapon swap as the action": [
		"s0#1 WEAPON_SWAPPED p1 item w:bow",
	],
	"mend": [
		"s0#1 EFFECT_ACTIVATED effect eff:rune:mend",
		"s0#2 RUNE_USED -> p2 item rune:mend tile (2, 1)",
		"s0#3 HEALED p2 amount 10 (hp 10, block 0) source effect effect eff:rune:mend",
	],
	"aegis": [
		"s0#1 EFFECT_ACTIVATED effect eff:rune:aegis",
		"s0#2 RUNE_USED -> p1 item rune:aegis tile (1, 1)",
		"s0#3 BLOCK_GAINED p1 amount 6 (hp 0, block 6) source effect effect eff:rune:aegis",
	],
	"shatter": [
		"s0#1 EFFECT_ACTIVATED effect eff:rune:shatter",
		"s0#2 RUNE_USED -> e1 item rune:shatter tile (3, 1)",
		"s0#3 STANCE_CHANGED e1 amount -2 source effect effect eff:rune:shatter",
		"s0#4 EXPOSED e1 effect eff:rune:shatter",
	],
	"clarity": [
		"s0#1 EFFECT_ACTIVATED effect eff:rune:clarity",
		"s0#2 RUNE_USED -> p1 item rune:clarity tile (2, 1)",
		"s0#3 MODIFIER_GAINED p1 effect eff:rune:clarity",
		"s0#4 MODIFIER_GAINED p1 effect eff:rune:clarity",
	],
	"haste": [
		"s0#1 EFFECT_ACTIVATED effect eff:rune:haste",
		"s0#2 RUNE_USED -> p1 item rune:haste tile (1, 1)",
		"s0#3 MODIFIER_GAINED p1 effect eff:rune:haste",
	],
	"recall": [
		"s0#1 UNIT_MOVED p1 tile (2, 1)",
		"s0#2 UNIT_MOVED p2 tile (1, 1)",
		"s0#3 RUNE_USED -> p1 item rune:recall tile (2, 1)",
	],
	"wait": [
		"s0#1 UNIT_WAITED p1",
	],
}

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_block_staff()
	_test_heal_staff()
	_test_sanctuary()
	_test_everwall()
	_test_attack_staff()
	_test_potion()
	_test_guard_tonic()
	_test_elixir()
	_test_stat_booster()
	_test_ingredient()
	_test_item_legality()
	_test_sidearm_swap()
	_test_swap_as_action()
	_test_mend()
	_test_discard()
	_test_aegis()
	_test_shatter()
	_test_clarity()
	_test_haste()
	_test_rune_kinds()
	_test_recall()
	_test_wait()
	_test_uses_between_battles()


func _test_block_staff() -> void:
	var world: CombatWorld = _team()
	world.arm("p2", world.add_weapon("w:shelter", "shelter").id)
	_same("block staff: legal", _staff_reason(world, "p2", "p1"), "")
	var result: StaffResolver.Result = _staff(world, "p2", "p1")
	_ok("block staff: 3 + Might 3", result.amount == 6 and world.state.get_block("p1") == 6)
	_ok("block staff: the user acted", world.state.unit("p2").has_acted)
	_same("block staff: unlimited uses", _staff_reason(world, "p2", "p1"), "")
	_same("block staff: not on a foe", _staff_reason(world, "p2", "e1"), "not an ally")
	_golden("block staff", world)


func _test_heal_staff() -> void:
	var world: CombatWorld = _team()
	world.arm("p2", world.add_weapon("w:heal", "minor_heal").id)
	world.add_effect("effect:heal_uses", _uses(3, COMBAT_LANE), "p2", WEAPON, "w:heal")
	_same("heal staff: not on a full ally", _staff_reason(world, "p2", "p1"), "not damaged")
	world.state.set_hp("p1", 15)
	var result: StaffResolver.Result = _staff(world, "p2", "p1")
	_ok("heal staff: 5 + Might 3, capped at maximum HP", result.amount == 5)
	_ok("heal staff: back to full", world.state.get_hp("p1") == 20)
	_golden("heal staff", world)
	for i: int in 2:
		world.state.set_hp("p1", 10)
		_staff(world, "p2", "p1")
	world.state.set_hp("p1", 10)
	_same("heal staff: 3 per map", _staff_reason(world, "p2", "p1"), "no uses left")
	_quiet(world)


# Sanctuary (weapons.md): the target ally and every ally adjacent to it gain 3 + Might Block, 2
# uses per map, range 1-2. p3 stands next to p1; p4 is too far.
func _test_sanctuary() -> void:
	var world: CombatWorld = _team()
	world.add_unit("p3", PLAYER, 0, Vector2i(1, 2), BASES)
	world.add_unit("p4", PLAYER, 0, Vector2i(6, 6), BASES)
	var staff: CombatState.WeaponStats = _area_staff(
			world, "w:sanctuary", "Sanctuary", 3, 2,
			_area(Area.Center.COMMAND_TARGET, 1, true)
	)
	world.arm("p2", staff.id)
	world.add_effect("effect:sanctuary_uses", _uses(2, COMBAT_LANE), "p2", WEAPON, staff.id)
	_same(
			"sanctuary: text", staff.area.describe(), "the target and adjacent allies of the target"
	)
	var result: StaffResolver.Result = _staff(world, "p2", "p1")
	_ok("sanctuary: 3 + Might 3 to each of three", result.amount == 18)
	var blocks: Array[int] = []
	for id: String in ["p1", "p2", "p3", "p4", "e1"]:
		blocks.append(world.state.get_block(id))
	_same("sanctuary: target, user and p3; not p4 or the foe", str(blocks), "[6, 6, 6, 0, 0]")
	_golden("sanctuary", world)
	_staff(world, "p2", "p3")
	_ok("sanctuary: centered on its target", world.state.get_block("p2") == 6)
	_same("sanctuary: 2 per map", _staff_reason(world, "p2", "p1"), "no uses left")
	_quiet(world)


# Everwall (weapons.md): every ally within 3 tiles of the user, the user included, gains 5 + Might
# Block, 1 use per map; grid distance. Range 0: its only target is its user, which the unit-turn
# command fills in (P02 question 14; turn_cases.gd sends it with no target). p4 is 3 tiles from
# p2, p5 4 tiles.
func _test_everwall() -> void:
	var world: CombatWorld = _team()
	world.add_unit("p3", PLAYER, 0, Vector2i(1, 2), BASES)
	world.add_unit("p4", PLAYER, 0, Vector2i(5, 1), BASES)
	world.add_unit("p5", PLAYER, 0, Vector2i(5, 2), BASES)
	var staff: CombatState.WeaponStats = _area_staff(
			world, "w:everwall", "Everwall", 5, 0, _area(Area.Center.OWNER, 3, true)
	)
	staff.range_min = 0
	world.arm("p2", staff.id)
	world.add_effect("effect:everwall_uses", _uses(1, COMBAT_LANE), "p2", WEAPON, staff.id)
	_same("everwall: text", staff.area.describe(), "this unit and allies within 3 tiles")
	_same("everwall: range 0 reaches no ally", _staff_reason(world, "p2", "p1"), "out of range")
	var result: StaffResolver.Result = _staff(world, "p2", "p2")
	_ok("everwall: 5 + Might 3 to each of four", result.amount == 32)
	var blocks: Array[int] = []
	for id: String in ["p1", "p2", "p3", "p4", "p5", "e1"]:
		blocks.append(world.state.get_block(id))
	_same("everwall: within 3 of the user", str(blocks), "[8, 8, 8, 8, 0, 0]")
	_golden("everwall", world)
	_same("everwall: 1 per map", _staff_reason(world, "p2", "p2"), "no uses left")
	_quiet(world)


func _test_attack_staff() -> void:
	var world: CombatWorld = _team()
	world.arm("p2", world.add_weapon("w:harm", "harm").id)
	world.add_effect("effect:harm_uses", _uses(2, COMBAT_LANE), "p2", WEAPON, "w:harm")
	world.state.set_hp("e1", 60)
	world.engine.set_base("e1", CombatValue.Key.HP, 60.0)
	var result: ExchangeResolver.Result = _attack(world, "p2", "e1")
	_ok("attack staff: an ordinary attack", result.is_legal and not result.can_counter)
	_ok("attack staff: 15 + Might 3, Magic against RES 0", world.state.get_hp("e1") == 42)
	_golden("attack staff", world)
	_attack(world, "p2", "e1")
	_same(
			"attack staff: 2 per map",
			ExchangeResolver.check(world.engine, world.state, "p2", "e1"),
			"no uses left"
	)
	_quiet(world)


func _test_potion() -> void:
	var world: CombatWorld = _team()
	_give(world, "p1", "item:potion", _heal_item(8.0, 1, COMBAT_LANE))
	world.state.set_hp("p1", 5)
	var result: ItemUseResolver.Result = _use(world, "p1", "p1", "item:potion")
	_ok("potion: heals 8 on itself", result.is_legal and world.state.get_hp("p1") == 13)
	_ok("potion: stays in the Pouch", not result.is_consumed)
	_golden("potion", world)
	world.state.unit("p1").has_acted = false
	_same("potion: 1 per map", _use_reason(world, "p1", "p1", "item:potion"), "no uses left")


func _test_guard_tonic() -> void:
	var world: CombatWorld = _team()
	_give(world, "p1", "item:tonic", _block_item(6.0, 1, COMBAT_LANE))
	_use(world, "p1", "p2", "item:tonic")
	_ok("guard tonic: an adjacent ally gains 6 Block", world.state.get_block("p2") == 6)
	_golden("guard tonic", world)


func _test_elixir() -> void:
	var world: CombatWorld = _team()
	var full: StatOf = StatOf.new()
	full.key = CombatValue.Key.HP
	full.subject = CommandTarget.new()
	var heal: GainResource = GainResource.new()
	heal.pool = GainResource.Pool.HP
	heal.target = CommandTarget.new()
	heal.amount = full
	_give(world, "p1", "item:elixir", _item([heal], 1, CAMPAIGN_LANE))
	world.state.set_hp("p2", 1)
	var result: ItemUseResolver.Result = _use(world, "p1", "p2", "item:elixir")
	_ok("elixir: heals to full", world.state.get_hp("p2") == 20)
	_ok("elixir: used up", result.is_consumed and world.state.unit("p1").pouch_item_id.is_empty())
	_golden("elixir", world)


func _test_stat_booster() -> void:
	var world: CombatWorld = _team()
	var boost: ChangeBaseStat = ChangeBaseStat.new()
	boost.target = CommandTarget.new()
	boost.key = CombatValue.Key.MGT
	boost.value = 1.0
	_give(world, "p1", "item:draught", _item([boost], 1, CAMPAIGN_LANE))
	_use(world, "p1", "p1", "item:draught")
	_ok("booster: +1 Might for good", world.engine.stats("p1").get_int(CombatValue.Key.MGT) == 4)
	_ok(
			"booster: a sourced delta for the bridge",
			world.engine.get_deltas("p1", CombatValue.Key.MGT).size() == 1
	)
	_golden("stat booster", world)


# Cave Carrot (items.md, Ingredients): eaten by p1 for an adjacent ally, heal 5 and +5% RES growth,
# one total use.
func _test_ingredient() -> void:
	var world: CombatWorld = _team()
	var growth: ChangeBaseStat = ChangeBaseStat.new()
	growth.target = CommandTarget.new()
	growth.key = CombatValue.Key.RES
	growth.mode = ChangeBaseStat.Mode.GROWTH
	growth.value = 5.0
	var carrot: EffectDefinition = _item(
			[_gain_to_target(GainResource.Pool.HP, 5.0), growth], 1, CAMPAIGN_LANE
	)
	_give(world, "p1", "item:carrot", carrot)
	world.state.set_hp("p2", 12)
	var result: ItemUseResolver.Result = _use(world, "p1", "p2", "item:carrot")
	_ok("ingredient: heal 5", world.state.get_hp("p2") == 17)
	_same(
			"ingredient: +5% RES growth kept for the bridge",
			str(world.state.unit("p2").growth_changes),
			str({CombatValue.Stat.RES: 5})
	)
	_ok(
			"ingredient: RES itself unchanged",
			world.engine.stats("p2").get_int(CombatValue.Key.RES) == 0
	)
	_ok("ingredient: eaten", result.is_consumed and world.state.unit("p1").pouch_item_id.is_empty())
	_golden("ingredient", world)


func _test_item_legality() -> void:
	var world: CombatWorld = _team()
	_give(world, "p1", "item:potion", _heal_item(8.0, 1, COMBAT_LANE))
	_same(
			"item: not in its Pouch",
			_use_reason(world, "p2", "p2", "item:potion"),
			"not in its Pouch"
	)
	world.state.move_unit("p2", Vector2i(5, 5))
	_same("item: an ally too far", _use_reason(world, "p1", "p2", "item:potion"), "not adjacent")
	world.state.move_unit("e1", Vector2i(1, 2))
	_same("item: never on a foe", _use_reason(world, "p1", "e1", "item:potion"), "not an ally")
	var trinket: CombatWorld = _team()
	_give(trinket, "p1", "item:ring", _always_item(CombatValue.Key.HIT, 5.0))
	_same(
			"item: a trinket has nothing to use",
			_use_reason(trinket, "p1", "p1", "item:ring"),
			"nothing to use"
	)
	_ok("item: refusals record nothing", world.engine.fact_log.is_empty())
	_quiet(world)
	_quiet(trinket)


func _test_sidearm_swap() -> void:
	var world: CombatWorld = _team()
	world.add_weapon("w:sword", "sword")
	world.add_weapon("w:axe", "axe")
	world.arm("p2", "w:sword", "w:axe")
	world.add_effect("effect:sidearm", _sidearm(), "p2")
	var sword_hit: int = world.engine.stats("p2").get_int(CombatValue.Key.HIT)
	_ok("sidearm: Hit 80 with the sword", sword_hit == 80)
	_same("sidearm: a free swap", _swap(world, "p2", true), "")
	_ok("sidearm: holds the axe", world.state.equipped_weapon_id("p2") == "w:axe")
	_ok("sidearm: Hit 65 with the axe", world.engine.stats("p2").get_int(CombatValue.Key.HIT) == 65)
	_ok("sidearm: hasn't acted", not world.state.unit("p2").has_acted)
	_same("sidearm: once per turn", _swap(world, "p2", true), "Sidearm already used this turn")
	# A sure hit, so the attack shows the axe's damage.
	world.add_effect("effect:sure", _always_item(CombatValue.Key.HIT, 35.0), "p2")
	_attack(world, "p2", "e1")
	# The hit before armor: axe 10 and Might 3; DEF 2 is armor, absorbed after.
	_ok("sidearm: then attacks with the axe", _last_attack_amount(world) == 10 + 3)
	_golden("sidearm swap", world)


func _test_swap_as_action() -> void:
	var world: CombatWorld = _team()
	world.add_weapon("w:sword", "sword")
	world.add_weapon("w:bow", "bow")
	world.arm("p1", "w:sword", "w:bow")
	_same("swap: no free swap without Sidearm", _swap(world, "p1", true), "no Sidearm")
	_same("swap: as the action", _swap(world, "p1", false), "")
	_ok("swap: ends the turn", world.state.unit("p1").has_acted)
	_ok(
			"swap: the bow's range now",
			world.engine.stats("p1").get_int(CombatValue.Key.RANGE_MAX) == 3
	)
	_same("swap: not twice", _swap(world, "p1", false), "already acted")
	var bare: CombatWorld = _team()
	_same("swap: nothing stowed", _swap(bare, "p1", false), "no stowed weapon")
	_golden("weapon swap as the action", world)


func _test_mend() -> void:
	var world: CombatWorld = _team()
	var mend: EffectInstance = world.add_rune(0, "rune:mend", "mend")
	world.state.set_hp("p2", 5)
	_same("mend: cast", _cast(world, mend, "p2"), "")
	_ok("mend: heals 10", world.state.get_hp("p2") == 15)
	_ok("mend: leaves its slot", world.state.rune_slots[0].is_empty())
	_ok("mend: outside the action economy", not world.state.unit("p2").has_acted)
	_same("mend: single use", _cast(world, mend, "p2"), "not in the seat's rune slots")
	_golden("mend", world)
	var other: EffectInstance = world.add_rune(0, "rune:mend2", "mend")
	var start: int = world.engine.fact_log.size()
	_same("mend: not on an enemy", _cast(world, other, "e1"), "e1 isn't on the player side")
	_same("mend: not on nothing", _cast(world, other, "p9"), "no target on the map")
	_ok("mend: a refusal records nothing", world.engine.fact_log.size() == start)
	_ok("mend: and keeps the rune", world.state.rune_slots[0].has("rune:mend2"))


# A discard takes the rune out of its slot unused: Rune discarded with the seat, no effect, no
# unit changed; a rune not held is refused and records nothing. A mirror following the facts loses
# the rune too.
func _test_discard() -> void:
	var world: CombatWorld = _team()
	world.add_rune(0, "rune:mend", "mend")
	world.add_rune(0, "rune:aegis", "aegis")
	world.state.set_hp("p2", 5)
	# A copy taken before the discard stands for a client's mirror.
	var mirror_engine: EffectEngine = world.engine.copy_for_sandbox(ForcedRolls.new())
	var mirror: CombatState = mirror_engine.state as CombatState
	var start: int = world.engine.fact_log.size()
	_same("discard: a rune not held is refused", RuneResolver.discard(
			world.engine, world.state, 0, "rune:none"
	), "not in the seat's rune slots")
	_ok("discard: a refusal records nothing", world.engine.fact_log.size() == start)
	_same("discard: discarded", RuneResolver.discard(
			world.engine, world.state, 0, "rune:mend"
	), "")
	var facts: Array[CombatFact] = world.engine.fact_log.slice(start)
	var fact: CombatFact = facts[0] if facts.size() == 1 else null
	_ok("discard: one Rune discarded fact, the rune and the seat, no target or tile", (
			fact != null and fact.kind == CombatFact.Kind.RUNE_DISCARDED
			and fact.item_id == "rune:mend" and fact.amount == 0 and fact.actor_id.is_empty()
			and fact.target_id.is_empty() and fact.tile == CombatFact.NO_TILE
	))
	_ok("discard: leaves its slot, the other rune kept, nothing healed", (
			world.state.rune_slots[0] == PackedStringArray(["rune:aegis"])
			and world.state.get_hp("p2") == 5
	))
	if mirror != null:
		mirror.follow(mirror_engine, facts)
	_ok("discard: a mirror following the fact loses the rune", (
			mirror != null and mirror.rune_slots[0] == PackedStringArray(["rune:aegis"])
	))


func _test_aegis() -> void:
	var world: CombatWorld = _team()
	var aegis: EffectInstance = world.add_rune(0, "rune:aegis", "aegis")
	_same("aegis: cast", _cast(world, aegis, "p1"), "")
	_ok("aegis: gives 6 Block", world.state.get_block("p1") == 6)
	_golden("aegis", world)


func _test_shatter() -> void:
	var world: CombatWorld = _team()
	var shatter: EffectInstance = world.add_rune(0, "rune:shatter", "shatter")
	_same("shatter: not on an ally", _cast(world, shatter, "p1"), "p1 isn't on the enemy side")
	_same("shatter: cast", _cast(world, shatter, "e1"), "")
	_ok("shatter: Stance 2 to 0, Exposed", world.state.get_stance("e1") == 0)
	_golden("shatter", world)


# Clarity's +20 Hit and +2 damage last for p1's next attack only: e1 is hit for sword 5 + Might 3
# + 2 = 10 before its armor, and the Hit is back to the sword's after it.
func _test_clarity() -> void:
	var world: CombatWorld = _team()
	world.arm("p1", world.add_weapon("w:sword", "sword").id)
	world.state.swap_units("p1", "p2")
	var clarity: EffectInstance = world.add_rune(0, "rune:clarity", "clarity")
	var hit: int = world.engine.stats("p1").get_int(CombatValue.Key.HIT)
	_same("clarity: cast", _cast(world, clarity, "p1"), "")
	_ok(
			"clarity: +20 Hit",
			world.engine.stats("p1").get_int(CombatValue.Key.HIT) == hit + 20
	)
	_golden("clarity", world)
	# A sure hit, so the attack shows the damage.
	world.add_effect("effect:sure", _always_item(CombatValue.Key.HIT, 100.0), "p1")
	_attack(world, "p1", "e1")
	_ok("clarity: +2 damage on that attack", _last_attack_amount(world) == 5 + 3 + 2)
	_ok(
			"clarity: spent by it",
			world.engine.stats("p1").get_int(CombatValue.Key.HIT) == hit + 100
	)
	_quiet(world)


func _test_haste() -> void:
	var world: CombatWorld = _team()
	var haste: EffectInstance = world.add_rune(0, "rune:haste", "haste")
	var movement: int = world.engine.stats("p1").get_int(CombatValue.Key.MOVEMENT)
	world.state.unit("p2").has_acted = true
	_same("haste: not on a unit that acted", _cast(world, haste, "p2"), "p2 has acted")
	world.state.unit("p1").tiles_moved = 2
	_same("haste: on a unit that only moved", _cast(world, haste, "p1"), "")
	_ok(
			"haste: +2 Movement",
			world.engine.stats("p1").get_int(CombatValue.Key.MOVEMENT) == movement + 2
	)
	_golden("haste", world)


func _test_rune_kinds() -> void:
	var world: CombatWorld = _team()
	var mend: EffectInstance = world.add_rune(0, "rune:mend", "mend")
	var recall: EffectInstance = world.add_rune(0, "rune:recall", "recall")
	var spark: EffectInstance = world.add_rune(0, "rune:spark", "spark")
	_same(
			"kinds: Recall isn't cast on one unit",
			_cast(world, recall, "p1"),
			"recall is cast on two of your units"
	)
	_same("kinds: nor is Spark", _cast(world, spark, "p1"), "spark is cast on a map object")
	_same(
			"kinds: Mend isn't a pair rune",
			RuneResolver.recall(world.engine, world.state, 0, "rune:mend", "p1", "p2"),
			"mend is cast on one unit"
	)
	_same(
			"kinds: Mend isn't an object rune",
			RuneResolver.cast_on_object(
					world.engine, world.state, 0, "rune:mend", Vector2i(1, 1), Callable()
			),
			"mend is cast on one unit"
	)
	_ok("kinds: nothing recorded", world.engine.fact_log.is_empty())
	_ok("kinds: every rune kept", world.state.rune_slots[0].size() == 3 and mend != null)


func _test_recall() -> void:
	var world: CombatWorld = _team()
	world.add_rune(0, "rune:recall", "recall")
	world.add_rune(0, "rune:recall2", "recall")
	_same(
			"recall: swaps two of the seat's units",
			RuneResolver.recall(world.engine, world.state, 0, "rune:recall", "p1", "p2"),
			""
	)
	_ok(
			"recall: tiles swapped",
			world.state.tile_of("p1") == Vector2i(2, 1)
			and world.state.tile_of("p2") == Vector2i(1, 1)
	)
	_ok("recall: neither unit's move", world.state.tiles_moved("p1") == 0)
	_golden("recall", world)

	# p2, a flier, now stands on water p1 can't stand on.
	world.grid.forbid(Vector2i(1, 1), CombatGrid.MovementType.DEFAULT)
	world.state.unit("p2").movement_type = CombatGrid.MovementType.FLIER
	var start: int = world.engine.fact_log.size()
	_same(
			"recall: refused when a unit can't stand on the other's tile",
			RuneResolver.recall(world.engine, world.state, 0, "rune:recall2", "p1", "p2"),
			"a unit can't stand on the other's tile"
	)
	_ok("recall: a refusal records nothing", world.engine.fact_log.size() == start)
	_same(
			"recall: not an enemy",
			RuneResolver.recall(world.engine, world.state, 0, "rune:recall2", "p1", "e1"),
			"not two of the seat's units"
	)
	_quiet(world)


func _test_wait() -> void:
	var world: CombatWorld = _team()
	_ok("wait: ends the turn", world.state.wait(world.engine, "p1"))
	_ok("wait: acted", world.state.unit("p1").has_acted)
	_ok("wait: not twice", not world.state.wait(world.engine, "p1"))
	_golden("wait", world)


func _test_uses_between_battles() -> void:
	var staff_uses: EffectInstance = null
	var potion_uses: EffectInstance = null
	var elixir_uses: EffectInstance = null
	for battle: int in 2:
		var world: CombatWorld = _team()
		world.arm("p2", world.add_weapon("w:heal", "minor_heal").id)
		if staff_uses == null:
			staff_uses = world.add_effect(
					"effect:heal_uses", _uses(3, COMBAT_LANE), "p2", WEAPON, "w:heal"
			)
			potion_uses = _give(world, "p1", "item:potion", _heal_item(8.0, 1, COMBAT_LANE))
			elixir_uses = _give(world, "p1", "item:elixir", _heal_item(20.0, 1, CAMPAIGN_LANE))
			world.state.unit("p1").pouch_item_id = "item:potion"
		else:
			# The same instances move into the next battle with their items.
			world.engine.register(staff_uses)
			world.engine.register(potion_uses)
			world.engine.register(elixir_uses)
			world.state.unit("p1").pouch_item_id = "item:potion"
		_ok(
				"uses: battle %d starts with 3 staff uses" % [battle + 1],
				staff_uses.charges_left == 3
		)
		_ok(
				"uses: battle %d starts with its potion use" % [battle + 1],
				potion_uses.charges_left == 1
		)
		if battle == 0:
			for i: int in 3:
				world.state.set_hp("p1", 10)
				world.state.unit("p2").has_acted = false
				_staff(world, "p2", "p1")
			world.state.set_hp("p1", 10)
			_use(world, "p1", "p1", "item:potion")
			world.state.unit("p1").pouch_item_id = "item:elixir"
			world.state.unit("p1").has_acted = false
			_use(world, "p1", "p1", "item:elixir")
			_ok("uses: battle 1 spends them all", not staff_uses.has_charge())
		else:
			_ok("uses: the Elixir stays spent", elixir_uses.charges_left == 0)
		_quiet(world)


# p1 at (1, 1) and p2 at (2, 1) on seat 0, e1 at (3, 1); 20 HP and Stance 2 each. Rolls come from
# a seeded stream; a case that attacks makes its hits sure.
func _team() -> CombatWorld:
	var world: CombatWorld = CombatWorld.new(LiveRolls.new(RngStream.new(SEED)))
	world.add_unit("p1", PLAYER, 0, Vector2i(1, 1), BASES)
	world.add_unit("p2", PLAYER, 0, Vector2i(2, 1), BASES)
	world.add_unit("e1", ENEMY, -1, Vector2i(3, 1), BASES)
	return world


func _staff(world: CombatWorld, user: String, target: String) -> StaffResolver.Result:
	world.engine.begin_step()
	return StaffResolver.resolve(world.engine, world.state, user, target)


func _staff_reason(world: CombatWorld, user: String, target: String) -> String:
	return StaffResolver.check(world.engine, world.state, user, target)


func _attack(world: CombatWorld, attacker: String, defender: String) -> ExchangeResolver.Result:
	world.engine.begin_step()
	return ExchangeResolver.resolve(world.engine, world.state, attacker, defender)


func _use(
		world: CombatWorld, user: String, target: String, item: String
) -> ItemUseResolver.Result:
	world.engine.begin_step()
	return ItemUseResolver.resolve(world.engine, world.state, user, target, item)


func _use_reason(world: CombatWorld, user: String, target: String, item: String) -> String:
	return ItemUseResolver.check(world.engine, world.state, user, target, item)


func _swap(world: CombatWorld, unit_id: String, is_free: bool) -> String:
	world.engine.begin_step()
	return WeaponSwap.resolve(world.engine, world.state, unit_id, is_free)


# Puts item_id in unit_id's Pouch with definition as its use effect; returns the instance.
func _give(
		world: CombatWorld, unit_id: String, item_id: String, definition: EffectDefinition
) -> EffectInstance:
	world.state.unit(unit_id).pouch_item_id = item_id
	return world.add_effect("effect:" + item_id, definition, unit_id, POUCH, item_id)


# Casts seat 0's unit rune (its effect instance) on target_id in a step of its own, as a command.
func _cast(world: CombatWorld, rune: EffectInstance, target_id: String) -> String:
	world.engine.begin_step()
	return RuneResolver.cast(world.engine, world.state, 0, rune, target_id)


# A Block staff with range 1 to range_max, amount before Might, and area as its shape.
func _area_staff(
		world: CombatWorld,
		weapon_id: String,
		label: String,
		amount: int,
		range_max: int,
		area: Area
) -> CombatState.WeaponStats:
	var staff: CombatState.WeaponStats = world.add_weapon(weapon_id, "shelter")
	staff.label = label
	staff.staff_amount = amount
	staff.range_max = range_max
	staff.area = area
	return staff


# Allies around center, in grid distance.
func _area(center: Area.Center, radius: int, include_center: bool) -> Area:
	var area: Area = Area.new()
	area.center = center
	area.shape = TargetShape.new()
	area.shape.kind = ContentIds.SHAPE_RADIUS
	area.shape.size = radius
	area.shape.includes_center = include_center
	area.side = EffectTerms.UnitSide.ALLY
	return area


# A use-only effect: its charges count a staff's uses.
func _uses(charges: int, lane: EffectTerms.Lane) -> EffectDefinition:
	return _item([], charges, lane)


func _heal_item(amount: float, charges: int, lane: EffectTerms.Lane) -> EffectDefinition:
	return _item([_gain_to_target(GainResource.Pool.HP, amount)], charges, lane)


func _block_item(amount: float, charges: int, lane: EffectTerms.Lane) -> EffectDefinition:
	return _item([_gain_to_target(GainResource.Pool.BLOCK, amount)], charges, lane)


func _gain_to_target(pool: GainResource.Pool, amount: float) -> GainResource:
	var constant: Constant = Constant.new()
	constant.value = amount
	var gain: GainResource = GainResource.new()
	gain.pool = pool
	gain.target = CommandTarget.new()
	gain.amount = constant
	return gain


func _item(operations: Array, charges: int, lane: EffectTerms.Lane) -> EffectDefinition:
	var definition: EffectDefinition = EffectDefinition.new()
	definition.operations.assign(operations)
	definition.charges = charges
	definition.charge_lane = lane
	return definition


func _always_item(key: int, value: float) -> EffectDefinition:
	var modify: ModifyValue = ModifyValue.new()
	modify.key = key
	modify.mode = Modifier.Mode.ADD
	modify.value = value
	return _item([modify], 0, COMBAT_LANE)


# Sidearm: always allowed a free weapon swap.
func _sidearm() -> EffectDefinition:
	var grant: SetPermission = SetPermission.new()
	grant.permission = CombatValue.Permission.FREE_WEAPON_SWAP
	grant.allow = true
	return _item([grant], 0, COMBAT_LANE)


func _last_attack_amount(world: CombatWorld) -> int:
	var engine: EffectEngine = world.engine
	for fact: CombatFact in engine.fact_log:
		if fact.kind == CombatFact.Kind.HIT_DEALT:
			return fact.amount
	return -1


# Compares the log from start on with GOLDEN[name]; on a mismatch prints the actual log as a
# GDScript array for review. Also checks the engine reported no diagnostics.
func _golden(name: String, world: CombatWorld, start: int = 0) -> void:
	var lines: Array[String] = world.log_lines(start)
	var expected: Array = GOLDEN.get(name, [])
	var same: bool = lines.size() == expected.size()
	for i: int in mini(lines.size(), expected.size()):
		same = same and lines[i] == expected[i]
	if not same:
		var listing: PackedStringArray = []
		for line: String in lines:
			listing.append("\t\t\"%s\"," % [line])
		print("GOLDEN \"%s\": [\n%s\n\t]," % [name, "\n".join(listing)])
	_ok("golden: %s" % [name], same)
	_quiet(world)


func _quiet(world: CombatWorld) -> void:
	var engine: EffectEngine = world.engine
	_ok("diagnostics: none", engine.diagnostics.is_empty(), str(engine.diagnostics))


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
