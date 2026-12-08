# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     refusal_reason_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The radial menu's greyed-wedge reasons for the ui/input suite
## ([method TurnInputModel.refusals_at]), each the game's own refusal as a sentence, on
## [code]object_cases.gd[/code]'s small sessions: Shove on a foe that isn't Exposed, on a unit
## already shoved this phase, on an Unshovable one; a heal staff with no uses left beside a hurt
## ally; Use on a chest with a lockpick held by a unit that can't pick locks, and with nothing to
## open it. Out of reach, every wedge falls back to its draft reason; a unit that can't act, or is
## on its second move, has none.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const ObjectCases = preload("res://tests/map/object_cases.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const SHOVE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.SHOVE
const STAFF: TurnInputModel.ActionKind = TurnInputModel.ActionKind.STAFF
const USE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.USE
const ATTACK: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ATTACK
const DEMOLISH: TurnInputModel.ActionKind = TurnInputModel.ActionKind.DEMOLISH
const ITEM: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ITEM
const RUNE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.RUNE

# The heal staff the staff case holds: heals 5 at range 1.
const STAFF_ID: String = "w:heal:p1"
const STAFF_AMOUNT: int = 5

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: unused; kept for the case files' shared constructor.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_test_shove()
	_test_staff()
	_test_locks()
	_test_drafts()


# A foe with Stance left, one already shoved, one Unshovable: each Shove reason is the game's.
func _test_shove() -> void:
	var said: PackedStringArray = []
	for setup: String in ["stance", "shoved", "unshovable"]:
		var world: ObjectCases.ObjectWorld = _world([])
		world.add_unit("p1", PLAYER, Vector2i(1, 1), "sword")
		world.add_unit("e1", ENEMY, Vector2i(2, 1), "sword")
		world.open()
		if setup != "stance":
			world.state().set_stance("e1", 0)
		if setup == "shoved":
			world.state().unit("e1").has_been_shoved = true
		if setup == "unshovable":
			_deny_shoves(world, "e1")
		var reason: String = _refusals(world, "p1").get(SHOVE, "")
		said.append(reason)
	var expected: PackedStringArray = [
		TurnInputModel.as_sentence("a foe must be Exposed"),
		TurnInputModel.as_sentence("already shoved this phase"),
		TurnInputModel.as_sentence("can't be shoved"),
	]
	_check.call("refusal reasons: Shove says the foe isn't Exposed, was shoved, can't be shoved", (
			said == expected and expected[0] == "A foe must be Exposed."
	), "said %s" % [said])


# A heal staff with no uses left beside a hurt ally: Staff, in Attack's slot, says so.
func _test_staff() -> void:
	var world: ObjectCases.ObjectWorld = _world([])
	world.add_unit("p1", PLAYER, Vector2i(1, 1))
	world.add_unit("p2", PLAYER, Vector2i(2, 1))
	_give_spent_staff(world, "p1")
	world.open()
	world.state().set_hp("p2", 5)
	var refusals: Dictionary[TurnInputModel.ActionKind, String] = _refusals(world, "p1")
	_check.call("refusal reasons: a staff with no uses left says so, on Staff, not Attack", (
			refusals.get(STAFF, "") == "No uses left." and not refusals.has(ATTACK)
	), str(refusals))


# p1 on a chest (opened by standing on it): a lockpick held by a unit that can't pick locks, then
# nothing in the Pouch.
func _test_locks() -> void:
	var world: ObjectCases.ObjectWorld = _world([[Vector2i(1, 0), ObjectCases.CHEST]])
	world.state().map.contents[0] = {"kind": "item", "rarity": "common"}
	world.add_unit("p1", PLAYER, Vector2i(1, 0))
	world.give_item("p1", MapObjects.LOCKPICK_EFFECT_ID, 1)
	world.open()
	var with_pick: String = _refusals(world, "p1").get(USE, "")
	world.state().unit("p1").pouch_item_id = ""
	var bare: String = _refusals(world, "p1").get(USE, "")
	_check.call("refusal reasons: Use says who can't pick locks, and that a lock needs a key", (
			with_pick == "Can't pick locks." and bare == "Needs a key or a lockpick."
	), "with the lockpick '%s', with nothing '%s'" % [with_pick, bare])


# Nothing in reach: Attack, Shove, Demolish and Use fall back to their drafts, Item to the empty
# Pouch's, Rune to having none; a unit that has acted, or on its second move, has none at all.
func _test_drafts() -> void:
	var world: ObjectCases.ObjectWorld = _world([])
	world.add_unit("p1", PLAYER, Vector2i(0, 0), "sword")
	world.add_unit("e1", ENEMY, Vector2i(5, 3), "sword")
	world.open()
	var refusals: Dictionary[TurnInputModel.ActionKind, String] = _refusals(world, "p1")
	var expected: Dictionary[TurnInputModel.ActionKind, String] = {
		ATTACK: TurnInputModel.NO_ENEMY_REASON,
		DEMOLISH: TurnInputModel.NO_BREAKABLE_REASON,
		ITEM: TurnInputModel.EMPTY_POUCH_REASON,
		SHOVE: TurnInputModel.NO_SHOVE_REASON,
		USE: TurnInputModel.NO_USE_REASON,
		RUNE: TurnInputModel.NO_RUNE_REASON,
	}
	var wrong: PackedStringArray = []
	for kind: TurnInputModel.ActionKind in expected:
		if refusals.get(kind, "") != expected[kind]:
			wrong.append("%s '%s'" % [TurnInputModel.ACTION_LABELS[kind], refusals.get(kind, "")])
	_check.call("refusal reasons: out of reach, each wedge gives its draft", wrong.is_empty(), (
			"; ".join(wrong)
	))
	world.state().unit("p1").has_acted = true
	_check.call("refusal reasons: a unit that can't act has none", (
			_refusals(world, "p1").is_empty()
	))


# --- Fixtures --------------------------------------------------------------------------------


func _world(spots: Array) -> ObjectCases.ObjectWorld:
	return ObjectCases.ObjectWorld.new(ObjectCases.PLAIN_ROWS, spots)


# unit_id's refusals standing where it is, against its own legal actions there.
func _refusals(
		world: ObjectCases.ObjectWorld, unit_id: String
) -> Dictionary[TurnInputModel.ActionKind, String]:
	var stay: Array[Vector2i] = []
	var options: Array[TurnInputModel.ActionOption] = TurnInputModel.actions_at(
			world.session, unit_id, stay
	)
	return TurnInputModel.refusals_at(world.session, unit_id, stay, options)


# The Unshovable trait's denial of CAN_BE_SHOVED, registered on unit_id.
func _deny_shoves(world: ObjectCases.ObjectWorld, unit_id: String) -> void:
	var deny: SetPermission = SetPermission.new()
	deny.permission = CombatValue.Permission.CAN_BE_SHOVED
	deny.allow = false
	var definition: EffectDefinition = EffectDefinition.new()
	definition.id = "test_unshovable"
	definition.operations.assign([deny])
	world.session.engine.register(EffectInstance.new(
			"eff:test_unshovable:%s" % [unit_id], definition,
			EffectOwner.for_unit(unit_id, -1, ENEMY), Modifier.SourceKind.UNIT_TRAIT
	))


# A heal staff (STAFF_AMOUNT at range 1) in unit_id's hands, its one combat-lane use spent.
func _give_spent_staff(world: ObjectCases.ObjectWorld, unit_id: String) -> void:
	var stats: CombatState.WeaponStats = CombatState.WeaponStats.new()
	stats.id = STAFF_ID
	stats.label = "Minor Heal"
	stats.range_min = 1
	stats.range_max = 1
	stats.staff = CombatState.WeaponStats.Staff.HEAL
	stats.staff_amount = STAFF_AMOUNT
	world.state().add_weapon(stats)
	world.state().unit(unit_id).equipped_weapon_id = STAFF_ID
	world.state().load_bases(world.session.engine, unit_id)
	var uses: EffectDefinition = EffectDefinition.new()
	uses.id = "test_staff_uses"
	uses.charges = 1
	uses.charge_lane = EffectTerms.Lane.COMBAT
	var instance: EffectInstance = EffectInstance.new(
			"eff:test_staff_uses", uses,
			EffectOwner.for_item(STAFF_ID, unit_id, 0, PLAYER), Modifier.SourceKind.WEAPON
	)
	world.session.engine.register(instance)
	instance.charges_left = 0
