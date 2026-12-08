# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_view_model.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchViewModel
extends RefCounted
## What the Pouch panels show for one unit at the tile it acts from (CPouchUse6, CPouchPassive6,
## CPouchSwap6), as plain data: the item, its text and uses, which panel it takes ([enum Kind]),
## the Use or Swap action with the game's refusal when there is none, each taker's HP and growth
## change, and a swap's compare and Attack Speed. Holds no rule: the slot is
## [ItemSlotViewModel]'s, the actions [method TurnInputModel.actions_at]'s, the refusals
## [method Command.validate]'s, and a taker's change is read off a sandbox copy that walks the path
## and uses the item ([method ItemUseResolver.resolve]); the session is never changed.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## Which Pouch panel the item takes.
enum Kind {
	## Nothing in the Pouch: the menu's Item wedge is greyed and no panel opens.
	EMPTY = 0,
	## A consumable with use effects: Use, then the target pick (CPouchUse6).
	USE = 1,
	## A trinket, or a key or lockpick: no action from the Pouch (CPouchPassive6).
	PASSIVE = 2,
	## A stowed weapon: the swap (CPouchSwap6).
	SWAP = 3,
}

# ASSUMPTION: (P24 425) the board's wordings for the Pouch lines the game doesn't word.
## The line under Use: [code]%s[/code] the unit's name.
const USE_ENDS_TURN: String = "Using it ends %s's turn."

## The line under Swap: [code]%s[/code] the unit's name.
const SWAP_ENDS_TURN: String = "Swapping ends %s's turn."

## A trinket's note (CPouchPassive6).
const TRINKET_NOTE: String = "No action: its effect counts while carried."

## The uses chip: [code]%d[/code] the uses left, "use" or "uses", then the lane.
const USES_FORMAT: String = "%d %s left · %s"

## The lane of uses that refill each battle.
const LANE_BATTLE: String = "this battle"

## The lane of uses spent for good.
const LANE_RUN: String = "this run"

## A growth change: [code]%+d[/code] points, then the stat's name, as "+5% HP growth".
const GROWTH_FORMAT: String = "%+d%% %s growth"

## A growth change from a known growth: the stat, then before and after, as "HP growth 85% → 90%".
const GROWTH_FROM_FORMAT: String = "%s growth %d%% → %d%%"

## The HP change: before, after and the maximum, as "HP 17 → 22 / 22".
const HP_FORMAT: String = "HP %d → %d / %d"

## The swap's Attack Speed line, now and after (P24 369), as "Attack Speed 7 → 7".
const ATTACK_SPEED_FORMAT: String = "Attack Speed %d → %d"

## The swap panel's note for a unit with Sidearm (CPouchSwap6Refused).
const SIDEARM_NOTE: String = "Sidearm's free swap is in the attack forecast."

# The refusal WeaponSwap gives a unit without Sidearm, which the note is shown for none of.
const _NO_SIDEARM: String = "no Sidearm"

## Which panel the item takes.
var kind: Kind = Kind.EMPTY
## The unit whose Pouch it is, and its name.
var unit_id: String = ""
var unit_name: String = ""
## The item's instance id and name; empty for none.
var item_id: String = ""
var item_name: String = ""
## The item's icon; null draws the RewardIcon's "?" (P24 333).
var icon: Texture2D = null
## The item's text, keywords marked, as the detail's gear row gives it.
var text: String = ""
## Uses left of an item with limited uses; -1 for unlimited or none.
var uses_left: int = -1
## Whether its uses refill each battle (a combat-lane item); false for one spent for good.
var is_per_battle: bool = false
## A per-battle item with no use left this battle: the spent state. A per-run item leaves the
## Pouch when spent, so it never shows spent.
var is_spent: bool = false
## A passive item's note: the trinket's, or the game's refusal for a key or lockpick.
var note: String = ""
## The Use action, with its takers' commands; null when none can take it now.
var use_option: TurnInputModel.ActionOption = null
## Why Use is refused, as a sentence; empty when it can be used.
var use_reason: String = ""
## The Swap action; null when the game refuses it.
var swap_option: TurnInputModel.ActionOption = null
## Why Swap is refused, as a sentence; empty when it can be made.
var swap_reason: String = ""
## Each taker of the Use, in the target order of [member use_option].
var takers: Array[Taker] = []
## A swap only: the held weapon's name and the stowed one's, and the compare's rows
## ([method WeaponCompareModel.rows]) from the held weapon to the stowed one.
var held_name: String = ""
var stowed_name: String = ""
var compare_rows: Array[WeaponCompareModel.Row] = []
## A swap only: Attack Speed now and once swapped, from the game's own stats on a sandbox swap; -1
## when the swap is refused.
var attack_speed_before: int = -1
var attack_speed_after: int = -1
## A swap only: the Sidearm note, for a unit with Sidearm; empty otherwise.
var sidearm_note: String = ""


## The uses chip, as "1 use left · this run"; empty for an item with unlimited uses.
func uses_text() -> String:
	if uses_left < 0:
		return ""
	return USES_FORMAT % [
		uses_left, "use" if uses_left == 1 else "uses", LANE_BATTLE if is_per_battle else LANE_RUN,
	]


## The swap's Attack Speed line; empty when the swap is refused.
func attack_speed_text() -> String:
	if attack_speed_after < 0:
		return ""
	return ATTACK_SPEED_FORMAT % [attack_speed_before, attack_speed_after]


## The line saying the action ends the unit's turn.
func ends_turn_text() -> String:
	return (SWAP_ENDS_TURN if kind == Kind.SWAP else USE_ENDS_TURN) % [unit_name]


## The taker for [param target_id]; null when it isn't one.
func taker_of(target_id: String) -> Taker:
	for taker: Taker in takers:
		if taker.target_id == target_id:
			return taker
	return null


## [param unit_id]'s Pouch on [param session] after walking [param path], with [param options]
## from [method TurnInputModel.actions_at] for that walk. [param run_units]: the run's records,
## for a taker's growth before the change; empty shows the change alone.
static func build(
		session: CombatSession,
		unit_id: String,
		path: Array[Vector2i],
		options: Array[TurnInputModel.ActionOption],
		run_units: Dictionary[String, UnitInstance] = {}
) -> PouchViewModel:
	var view: PouchViewModel = PouchViewModel.new()
	view.unit_id = unit_id
	if session == null or not session.state.has_unit(unit_id):
		return view
	view.unit_name = BattleText.name_of(session, unit_id)
	var slots: Array[ItemSlotViewModel] = ItemSlotViewModel.read_unit(session, unit_id)
	if slots.size() <= ItemSlotViewModel.Slot.POUCH:
		return view
	var pouch: ItemSlotViewModel = slots[ItemSlotViewModel.Slot.POUCH]
	if pouch.is_empty():
		return view
	view.item_id = pouch.item_id
	view.item_name = pouch.name
	view.icon = pouch.icon
	view.text = pouch.tip_body(session)
	view.uses_left = pouch.uses_left
	view.is_per_battle = pouch.has_uses() and not pouch.is_lost_when_spent
	for option: TurnInputModel.ActionOption in options:
		if option.kind == TurnInputModel.ActionKind.ITEM:
			view.use_option = option
		elif option.kind == TurnInputModel.ActionKind.SWAP:
			view.swap_option = option
	var unit: CombatUnitState = session.state.unit(unit_id)
	if pouch.item_id == unit.stowed_weapon_id:
		view.kind = Kind.SWAP
		if view.swap_option == null:
			view.swap_reason = _refusal(
					session, unit_id, UnitTurnCommand.Action.SWAP_WEAPON, unit_id, path
			)
		_read_swap(session, view, path)
		return view
	var self_reason: String = _refusal(
			session, unit_id, UnitTurnCommand.Action.ITEM, unit_id, path, pouch.item_id
	)
	if ItemUseResolver.use_effects(session.engine, pouch.item_id).is_empty():
		view.kind = Kind.PASSIVE
		view.note = TRINKET_NOTE
		return view
	if _opens_locks(session, pouch.item_id):
		view.kind = Kind.PASSIVE
		view.note = self_reason
		return view
	view.kind = Kind.USE
	view.is_spent = view.is_per_battle and view.uses_left == 0
	if view.use_option == null:
		view.use_reason = self_reason
		return view
	for target: TurnInputModel.TargetOption in view.use_option.targets:
		view.takers.append(_taker(session, target, run_units))
	return view


# The swap's compare, from the catalog's weapon definitions, and its Attack Speed: the game's own
# stat before and after a sandbox walk and swap.
# ASSUMPTION: (P24 426) the compare reads the weapons' definitions; a weapon's own prefix changes
# aren't in combat's item records, so they don't show.
static func _read_swap(session: CombatSession, view: PouchViewModel, path: Array[Vector2i]) -> void:
	var unit: CombatUnitState = session.state.unit(view.unit_id)
	view.held_name = BattleText.name_of(session, unit.equipped_weapon_id)
	view.stowed_name = BattleText.name_of(session, unit.stowed_weapon_id)
	var held: WeaponDefinition = _weapon_named(view.held_name)
	var stowed: WeaponDefinition = _weapon_named(view.stowed_name)
	view.compare_rows = WeaponCompareModel.rows(held, null, stowed, null)
	var engine: EffectEngine = session.engine
	if WeaponSwap.check(engine, session.state, view.unit_id, true) != _NO_SIDEARM:
		view.sidearm_note = SIDEARM_NOTE
	if view.swap_option == null:
		return
	var trial: EffectEngine = engine.copy_for_sandbox(ForcedRolls.new())
	var trial_state: CombatState = trial.state
	if not UnitTurnCommand.walk_path(trial, trial_state, view.unit_id, path).is_legal:
		return
	view.attack_speed_before = ExchangeResolver.attack_speed(trial, view.unit_id, null).get_int()
	if not WeaponSwap.resolve(trial, trial_state, view.unit_id, false).is_empty():
		return
	view.attack_speed_after = ExchangeResolver.attack_speed(trial, view.unit_id, null).get_int()


# The catalog weapon whose display name is weapon_name, as BattleText finds an item's icon; null
# for none.
static func _weapon_named(weapon_name: String) -> WeaponDefinition:
	for resource: Resource in EffectCatalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		if weapon != null and weapon.display_name == weapon_name:
			return weapon
	return null


# Whether item_id is a key or a lockpick: used on a lock, never from the Pouch.
static func _opens_locks(session: CombatSession, item_id: String) -> bool:
	for instance: EffectInstance in ItemUseResolver.use_effects(session.engine, item_id):
		var effect_id: String = instance.definition.id
		if effect_id == MapObjects.KEY_EFFECT_ID or effect_id == MapObjects.LOCKPICK_EFFECT_ID:
			return true
	return false


# The game's refusal of action by unit_id, as a sentence; empty when it would be accepted.
static func _refusal(
		session: CombatSession,
		unit_id: String,
		action: UnitTurnCommand.Action,
		target_id: String,
		path: Array[Vector2i],
		item_id: String = ""
) -> String:
	var command: UnitTurnCommand = UnitTurnCommand.new(
			session.state.seat_of(unit_id), unit_id, action, target_id, path
	)
	command.item_id = item_id
	return TurnInputModel.as_sentence(command.validate(session))


# What target's command does to its unit, read off a sandbox copy: the walk, then the use.
static func _taker(
		session: CombatSession,
		target: TurnInputModel.TargetOption,
		run_units: Dictionary[String, UnitInstance]
) -> Taker:
	var taker: Taker = Taker.new()
	taker.option = target
	taker.target_id = target.target_id
	taker.name = target.label
	var state: CombatState = session.state
	taker.hp_before = state.get_hp(target.target_id)
	taker.hp_after = taker.hp_before
	taker.hp_max = session.stats(target.target_id).get_int(CombatValue.Key.HP)
	taker.hp_max_after = taker.hp_max
	var command: UnitTurnCommand = target.command as UnitTurnCommand
	if command == null:
		return taker
	var trial: EffectEngine = session.engine.copy_for_sandbox(ForcedRolls.new())
	var trial_state: CombatState = trial.state
	var check: CombatGrid.PathCheck = UnitTurnCommand.walk_path(
			trial, trial_state, command.actor_id, command.path
	)
	if not check.is_legal:
		return taker
	var result: ItemUseResolver.Result = ItemUseResolver.resolve(
			trial, trial_state, command.actor_id, command.target_id, command.item_id
	)
	if not result.is_legal:
		return taker
	taker.hp_after = trial_state.get_hp(target.target_id)
	taker.hp_max_after = trial.stats(target.target_id).get_int(CombatValue.Key.HP)
	var before: Dictionary[int, int] = state.unit(target.target_id).growth_changes
	var after: Dictionary[int, int] = trial_state.unit(target.target_id).growth_changes
	var record: UnitInstance = run_units.get(target.target_id, null) as UnitInstance
	var catalog: EffectCatalog.Index = EffectCatalog.index() if record != null else null
	for stat: int in after:
		var change: int = after[stat] - before.get(stat, 0)
		if change == 0:
			continue
		var stat_name: String = CombatValue.Stat.find_key(stat) as String
		if record == null:
			taker.growth_lines.append(GROWTH_FORMAT % [change, stat_name])
		else:
			var growth: int = record.growth(catalog, stat) + before.get(stat, 0)
			taker.growth_lines.append(GROWTH_FROM_FORMAT % [stat_name, growth, growth + change])
	return taker


## One unit that can take the Pouch item, and what it does to it.
class Taker:
	extends RefCounted

	## The target, with the command that gives it the item.
	var option: TurnInputModel.TargetOption = null
	## Its instance id and name.
	var target_id: String = ""
	var name: String = ""
	## Its HP now and after the use, and its maximum now and after.
	var hp_before: int = 0
	var hp_after: int = 0
	var hp_max: int = 0
	var hp_max_after: int = 0
	## Each growth the use changes, as "+5% HP growth", or "HP growth 85% → 90%" from its run
	## record.
	var growth_lines: PackedStringArray = []

	## The HP change, as "HP 17 → 22 / 22".
	func hp_text() -> String:
		return PouchViewModel.HP_FORMAT % [hp_before, hp_after, hp_max_after]
