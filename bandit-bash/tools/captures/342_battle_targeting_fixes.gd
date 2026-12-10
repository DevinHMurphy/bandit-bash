# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     342_battle_targeting_fixes.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The December 10 playtest's targeting on the board: a move hovered where the re-planned intents
## hit, their damage pulsing on the HP bars; the crosshair on a target pick with two or more
## targets, docked, the map its one size; and an Attack with one target, opened straight to its
## forecast. A shot whose board has no such move or attack is noted and skipped. Every panel is
## backed out of after, the battle idle in the player phase.[br]
## Needs: the battle started and idle (340_battle_attack, which leaves it so).

# Frames the move preview's worker may take to answer a hover.
const PREVIEW_FRAMES: int = 240


func run() -> bool:
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	var session: CombatSession = view.get_session()
	await _hover_damage(view, controller, session)
	await _crosshair(view, controller, session)
	await _one_target(view, controller, session)
	return true


# A unit selected and a tile hovered whose re-planned intents take HP: the bars' pulse.
func _hover_damage(
		view: BattleView, controller: BattleController, session: CombatSession
) -> void:
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
			var preview: MovePreview = MovePreview.compute(session, unit_id, tile)
			if preview == null or preview.intent_damage.is_empty():
				continue
			controller.confirm_tile(session.state.tile_of(unit_id))
			controller.move_cursor(tile)
			for _frame: int in PREVIEW_FRAMES:
				var shown: MovePreview = view.get_preview_damage()
				if shown != null and shown.tile == tile:
					break
				await tree.process_frame
			await frames(SETTLE_FRAMES)
			await capture("battle_move_hover_damage")
			await _back_out(view, controller)
			return
	note("no move whose re-planned intents hit a unit: no hover damage shot")


# The target pick of an action with two or more targets: the crosshair on the current one.
func _crosshair(view: BattleView, controller: BattleController, session: CombatSession) -> void:
	var pick: Array = _find(session, 2)
	if pick.is_empty():
		note("no action with two targets: no crosshair shot")
		return
	if await _open(view, controller, session, pick):
		await capture("battle_crosshair_pick")
	await _back_out(view, controller)


# An Attack with one target: its forecast, opened from the menu with no pick.
func _one_target(view: BattleView, controller: BattleController, session: CombatSession) -> void:
	var pick: Array = _find(session, 1, TurnInputModel.ActionKind.ATTACK)
	if pick.is_empty():
		note("no Attack with one target: no one-target forecast shot")
		return
	if await _open(view, controller, session, pick):
		await capture("battle_one_target_forecast")
	await _back_out(view, controller)


# Walks pick's unit to its tile and chooses its action from the menu; whether it opened.
func _open(
		view: BattleView, controller: BattleController, session: CombatSession, pick: Array
) -> bool:
	var unit_id: String = pick[0]
	var end: Vector2i = pick[1]
	var option: TurnInputModel.ActionOption = pick[2]
	controller.confirm_tile(session.state.tile_of(unit_id))
	controller.confirm_tile(end)
	for _step: int in 600:
		if not view.is_staged_walking():
			break
		view.advance(1.0 / 60.0)
	settle(view)
	var host: PanelHost = scene().get_node(^"%PanelHost")
	var menu: ActionMenu = host.top() as ActionMenu
	if menu == null:
		return false
	var options: Array[TurnInputModel.ActionOption] = menu.get_options()
	for i: int in options.size():
		if options[i].kind == option.kind:
			menu.get_rows()[i].pressed.emit()
			await frames(SETTLE_FRAMES)
			return true
	return false


# Steps back to IDLE and lets the board settle.
func _back_out(view: BattleView, controller: BattleController) -> void:
	while controller.step_back():
		await tree.process_frame
	settle(view)
	await frames(SETTLE_FRAMES)


# An acting unit, the tile it ends on, and an action there with exactly targets targets (two or
# more when targets is 2) of kind (any targeted kind when -1); empty for none.
func _find(session: CombatSession, targets: int, kind: int = -1) -> Array:
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
			var path: Array[Vector2i] = TurnInputModel.path_to(session, unit_id, tile)
			for option: TurnInputModel.ActionOption in TurnInputModel.actions_at(
					session, unit_id, path
			):
				if kind >= 0 and option.kind != kind:
					continue
				var count: int = option.targets.size()
				if (targets == 1 and count == 1) or (targets >= 2 and count >= targets):
					return [unit_id, tile, option]
	return []
