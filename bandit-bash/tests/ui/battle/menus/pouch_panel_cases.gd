# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_panel_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The Pouch's panels for the ui/input suite (CPouchUse6, CPouchSwap6, CPouchPassive6), on
## [code]hint_bar_cases.gd[/code]'s M1 rig with a Potion on the hurt Archer, a trinket on the
## Battle Medic and a stowed catalog weapon on the Hakkapel, each opened by the radial menu's I:
## Use with its uses, "Using it ends ‹unit›'s turn." and the user's HP on the shared bar; its
## target pick listing the user and orthogonally adjacent allies, under the reticle, sending on
## accept; the trinket's note with no action; Swap with the compact compare, the game's Attack
## Speed and the Sidearm note, and its Refused state; the Spent state; and the RewardIcon's "?"
## for an item with no art.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const HintBarCases = preload("res://tests/ui/battle/hud/hint_bar_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const USE_SCENE: PackedScene = preload("res://ui/battle/menus/pouch_use_panel.tscn")

const POUCHES: Dictionary[String, String] = {"archer": "potion", "battle_medic": "family_ring"}
const HURT_HP: int = 5
const STOWED_ID: String = "test:stowed_catalog_weapon"
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ITEM: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ITEM

var _check: Callable
var _root: Node = null
var _walk: HintBarCases = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the rig is added and input is pushed.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_walk = HintBarCases.new(check, root)


## Runs every case.
func run() -> void:
	_test_use_and_pick()
	_test_passive()
	_test_swap()
	_test_spent_and_placeholder()


# The Archer's Potion: the Use panel, then its target pick, sent on accept.
func _test_use_and_pick() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var archer: String = _unit_of_type(h.session, "Archer")
	h.session.state.set_hp(archer, HURT_HP)
	var panel: PouchUsePanel = _open_pouch(h, archer) as PouchUsePanel
	if panel == null:
		_check.call("pouch use: I opens the Use panel", false, str(h.controller.get_stage()))
		rig.close()
		return
	var view: PouchViewModel = panel.get_view()
	var name: String = BattleText.name_of(h.session, archer)
	var bar: HpBar = panel.get_user_row().get_bar()
	_check.call("pouch use: the item, its uses, the turn line, Use live, the user's HP bar", (
			view.kind == PouchViewModel.Kind.USE
			and not panel.get_header().get_uses_text().is_empty()
			and view.ends_turn_text() == "Using it ends %s's turn." % [name]
			and not panel.get_use_button().disabled
			and bar != null and bar.is_visible_in_tree()
			and view.taker_of(archer) != null and view.taker_of(archer).hp_before == HURT_HP
	), "uses '%s', turn '%s', use disabled %s, bar %s" % [
		panel.get_header().get_uses_text(), view.ends_turn_text(),
		panel.get_use_button().disabled, bar,
	])

	panel.get_use_button().pressed.emit()
	var picker: ItemTargetPicker = h.host.top() as ItemTargetPicker
	var wrong: PackedStringArray = []
	var user_tile: Vector2i = h.session.state.tile_of(archer)
	for taker: PouchViewModel.Taker in view.takers:
		var distance: int = h.session.state.grid.distance(
				user_tile, h.session.state.tile_of(taker.target_id)
		)
		if taker.target_id != archer and (
				distance != 1 or h.session.state.side_of(taker.target_id) != PLAYER
		):
			wrong.append("%s at %d" % [taker.target_id, distance])
	var cursor: TileCursor = h.view.get_cursor()
	_check.call("pouch target: the user and adjacent allies, a row each, under the reticle", (
			picker != null and wrong.is_empty()
			and h.controller.get_hint_context() == &"POUCH_TARGET"
			and picker.get_rows().size() == view.takers.size()
			and cursor.is_reticle and cursor.is_selected_shown()
	), "picker %s, wrong %s, context %s, reticle %s" % [
		picker, wrong, h.controller.get_hint_context(), cursor.is_reticle,
	])

	var list: TargetList = h.controller.get_target_list()
	for _i: int in list.targets().size():
		if list.current().target_id == archer:
			break
		h.controller.cycle_target(true)
	var before: int = h.batches.size()
	_press(&"ui_accept")
	BattleViewCases.settle(h.view)
	_check.call("pouch target: accept uses it on the taker picked, with no confirm", (
			h.batches.size() == before + 1 and not h.batches[before].is_rejected()
			and h.session.state.get_hp(archer) > HURT_HP
	), str(h.batch_labels()))
	rig.close()


# The Battle Medic's trinket: its note, Back alone, no action.
func _test_passive() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var medic: String = _unit_of_type(h.session, "Battle Medic")
	var panel: PouchPassivePanel = _open_pouch(h, medic) as PouchPassivePanel
	var buttons: int = 0
	if panel != null:
		buttons = panel.find_children("*", "Button", true, false).size()
	_check.call("pouch passive: a trinket's note, and Back its only button", (
			panel != null
			and panel.get_note() == PouchViewModel.TRINKET_NOTE
			and buttons == 1 and panel.get_back_button().has_focus()
	), "panel %s, note '%s', buttons %d" % [
		panel, "" if panel == null else panel.get_note(), buttons,
	])
	rig.close()


# The Hakkapel's stowed weapon: the compact compare, Attack Speed, the turn line, Swap live; with
# Sidearm its note; having acted, the Refused state; Swap sends the swap.
func _test_swap() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var hakkapel: String = _unit_of_type(h.session, "Hakkapel")
	_stow_catalog_weapon(h.session, hakkapel)
	var panel: PouchSwapPanel = _open_pouch(h, hakkapel) as PouchSwapPanel
	if panel == null:
		_check.call("pouch swap: I opens the Swap panel", false, str(h.controller.get_stage()))
		rig.close()
		return
	var view: PouchViewModel = panel.get_view()
	var name: String = BattleText.name_of(h.session, hakkapel)
	var speed: int = ExchangeResolver.attack_speed(h.session.engine, hakkapel, null).get_int()
	_check.call("pouch swap: compact compare, Attack Speed, the turn line, Swap live", (
			panel.get_compare().compact and not view.compare_rows.is_empty()
			and panel.get_attack_speed().begins_with("Attack Speed %d → " % [speed])
			and view.attack_speed_before > 0
			and view.ends_turn_text() == "Swapping ends %s's turn." % [name]
			and not panel.get_swap_button().disabled
			and view.sidearm_note.is_empty()
	), "rows %d, '%s', '%s', disabled %s, sidearm '%s'" % [
		view.compare_rows.size(), panel.get_attack_speed(), view.ends_turn_text(),
		panel.get_swap_button().disabled, view.sidearm_note,
	])
	_grant_sidearm(h.session, hakkapel)
	var stay: Array[Vector2i] = []
	var options: Array[TurnInputModel.ActionOption] = TurnInputModel.actions_at(
			h.session, hakkapel, stay
	)
	var with_sidearm: PouchViewModel = PouchViewModel.build(h.session, hakkapel, stay, options)
	_check.call("pouch swap: with Sidearm, its note", (
			with_sidearm.sidearm_note == PouchViewModel.SIDEARM_NOTE
	), with_sidearm.sidearm_note)

	var before: int = h.batches.size()
	panel.get_swap_button().pressed.emit()
	BattleViewCases.settle(h.view)
	_check.call("pouch swap: Swap sends the swap", (
			h.batches.size() == before + 1 and not h.batches[before].is_rejected()
			and h.session.state.unit(hakkapel).equipped_weapon_id == STOWED_ID
	), str(h.batch_labels()))

	var refused: PouchViewModel = PouchViewModel.build(h.session, hakkapel, stay, [])
	var shown: PouchSwapPanel = h.controller.pouch_swap_scene.instantiate()
	h.hud.add_child(shown)
	shown.open_with(refused)
	_check.call("pouch swap: refused, Swap is off and the game's reason shows", (
			shown.get_swap_button().disabled and not refused.swap_reason.is_empty()
			and shown.get_reason() == refused.swap_reason
	), "reason '%s'" % [refused.swap_reason])
	shown.free()
	rig.close()


# A per-battle item with no uses left: Spent (0 uses this battle), Use off with the reason; an
# item with no art shows the RewardIcon's "?".
func _test_spent_and_placeholder() -> void:
	var view: PouchViewModel = PouchViewModel.new()
	view.kind = PouchViewModel.Kind.USE
	view.item_name = "Test Tonic"
	view.unit_name = "Archer"
	view.uses_left = 0
	view.is_per_battle = true
	view.is_spent = true
	view.use_reason = TurnInputModel.as_sentence("no uses left")
	var panel: PouchUsePanel = USE_SCENE.instantiate()
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	layer.add_child(panel)
	panel.open_with(view)
	_check.call("pouch use: Spent shows 0 uses this battle, Use off, and why", (
			panel.get_header().get_uses_text() == "0 uses left · this battle"
			and panel.get_use_button().disabled
			and panel.get_reason() == "No uses left."
	), "'%s', disabled %s, '%s'" % [
		panel.get_header().get_uses_text(), panel.get_use_button().disabled, panel.get_reason(),
	])
	_check.call("pouch: an item with no art shows the placeholder icon", (
			panel.get_header().is_placeholder()
	))
	layer.free()


# --- Helpers ---------------------------------------------------------------------------------


func _started_rig() -> HintBarCases.Rig:
	var rig: HintBarCases.Rig = _walk.rig(POUCHES)
	if rig == null:
		return null
	rig.h.controller.request_start()
	BattleViewCases.settle(rig.h.view)
	return rig


# Selects unit_id, opens its menu on its own tile, presses I; the Pouch panel opened, or null.
func _open_pouch(h: TurnInputCases.Harness, unit_id: String) -> BattlePanel:
	var tile: Vector2i = h.session.state.tile_of(unit_id)
	h.controller.move_cursor(tile)
	h.controller.confirm_tile(tile)
	h.controller.confirm_tile(tile)
	if not h.host.top() is ActionMenu:
		return null
	_press(&"menu_item")
	if h.controller.get_stage() != BattleController.Stage.POUCH:
		return null
	return h.host.top()


# A catalog weapon other than the one held, as unit_id's stowed weapon, named as the catalog
# names it so the compare finds its definition.
func _stow_catalog_weapon(session: CombatSession, unit_id: String) -> void:
	var held: String = BattleText.name_of(session, session.state.unit(unit_id).equipped_weapon_id)
	var chosen: WeaponDefinition = null
	for resource: Resource in EffectCatalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		if weapon != null and weapon.display_name != held and not weapon is StaffDefinition:
			chosen = weapon
			break
	var stats: CombatState.WeaponStats = CombatState.WeaponStats.new()
	stats.id = STOWED_ID
	stats.label = chosen.display_name
	stats.weapon_type = "sword"
	stats.damage = 5
	stats.atk_x = 1
	stats.profile = WeaponProfile.Profile.NIMBLE
	stats.range_min = 1
	stats.range_max = 1
	stats.hit = 80
	stats.weight = 8
	session.state.add_weapon(stats)
	session.state.unit(unit_id).stowed_weapon_id = STOWED_ID
	session.state.load_bases(session.engine, unit_id)


# Free weapon swaps for unit_id, as Sidearm grants them.
func _grant_sidearm(session: CombatSession, unit_id: String) -> void:
	var grant: SetPermission = SetPermission.new()
	grant.permission = CombatValue.Permission.FREE_WEAPON_SWAP
	grant.allow = true
	var definition: EffectDefinition = EffectDefinition.new()
	definition.id = "test_sidearm"
	definition.operations.append(grant)
	var state: CombatState = session.state
	session.engine.register(EffectInstance.new(
			"test:sidearm", definition,
			EffectOwner.for_unit(unit_id, state.seat_of(unit_id), state.side_of(unit_id)),
			Modifier.SourceKind.UNIT_TRAIT, "test:sidearm"
	))


static func _unit_of_type(session: CombatSession, label: String) -> String:
	for unit_id: String in session.state.units_of(PLAYER):
		if session.describe(unit_id).contains("(%s)" % [label]):
			return unit_id
	return ""


func _press(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = is_down
		_root.get_viewport().push_input(event, true)
