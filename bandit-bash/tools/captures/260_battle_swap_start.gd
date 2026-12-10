# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     260_battle_swap_start.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The opening swap with End Turn's button reading Start, the cursor on the map's bottom row; then
## the cursor on a tile under the swap window, which tucks up out of the map. The cursor goes back
## to the bottom row after, the battle still in its swap.[br]
## Needs: the battle screen open, before its start (250_campaign_map); 300_battle_start starts it.


func run() -> bool:
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	var session: CombatSession = view.get_session()
	if controller.swap_window == null or not controller.swap_window.visible:
		note("no opening swap window: no swap shots")
		return true
	settle(view)
	var tiles: Rect2i = session.layout.get_rect()
	var far: Vector2i = Vector2i(tiles.position.x, tiles.end.y - 1)
	controller.move_cursor(far)
	await frames(SETTLE_FRAMES)
	await capture("battle_swap_start")
	var under: Vector2i = _tile_under(view, controller.swap_window.get_home_rect())
	if under == CombatFact.NO_TILE:
		note("no tile under the swap window: no tucked shot")
	else:
		controller.move_cursor(under)
		await frames(SETTLE_FRAMES)
		await capture("battle_swap_tucked")
	controller.move_cursor(far)
	await frames(SETTLE_FRAMES)
	return true


# The map's first tile whose square on screen overlaps rect; NO_TILE for none.
func _tile_under(view: BattleView, rect: Rect2) -> Vector2i:
	var tiles: Rect2i = view.get_session().layout.get_rect()
	var to_screen: Transform2D = view.get_camera_rig().board_to_screen()
	for y: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			var tile: Vector2i = Vector2i(x, y)
			var centre: Vector2 = to_screen * view.to_global(view.tile_to_position(tile))
			var corner: Vector2 = to_screen * view.to_global(
					view.tile_to_position(tile + Vector2i.ONE)
			)
			var size: Vector2 = (corner - centre).abs()
			if Rect2(centre - size * 0.5, size).intersects(rect):
				return tile
	return CombatFact.NO_TILE
