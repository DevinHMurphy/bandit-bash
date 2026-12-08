# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_motion.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The run's motion (motion.md, Screen by screen), each shot once its sequence has settled, with
## Motion's instant off for the group and back on after: the map opened again, settled after its
## pull out to the current stop; a stop's press held at 1.08 with the route dash drawn to it from
## the current stop; and the route draw's frame landed on the drawn stop after the winner's pulse,
## played on two stops of the next floor from a fixed seed (nothing is chosen or sent). The
## map is opened again at the end, so the group ends on it as found. Runs after
## 499_zzzzzzzzzz_armory_guildhall by name.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

# The route draw's seed: any fixed number, so every size draws the same steps.
const DRAW_SEED: int = 7

# Frames a sequence may take before the shot goes ahead regardless: 4 s at 60 fps, past the
# longest sequence here (the route draw's 1.6 s).
const MOTION_FRAMES: int = 240


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the motion shots need the map (screen %d)" % [router_screen()])
		return true
	var motion: Node = node(^"Motion")
	motion.set(&"instant", false)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await _settle()
	await capture("motion_map_pulled_out")
	var view: Control = scene().call(&"get_map_view")
	var reachable: PackedInt32Array = view.call(&"get_reachable")
	if reachable.is_empty():
		note("the motion shots of a choice need a stop to choose; skipped")
	else:
		view.call(&"play_choice", campaign().run.node, reachable[0])
		await _settle()
		await capture("motion_route_dash")
		var voted: PackedInt32Array = _voted(reachable[0])
		if voted.size() < 2:
			note("the route draw's shot needs two stops on a floor; skipped")
		else:
			view.call(&"play_draw", voted, voted[1], DRAW_SEED)
			await _settle()
			await capture("motion_route_draw_landed")
	motion.set(&"instant", true)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# The stops the staged draw steps through: stop and the first other stop on its floor, so a
# floor with only one is drawn alone. Nothing is voted or sent.
func _voted(stop: int) -> PackedInt32Array:
	var voted: PackedInt32Array = PackedInt32Array([stop])
	var graph: CampaignGraph = campaign().run.graph
	for other: int in graph.nodes_on_floor(graph.floor_of(stop)):
		if other != stop:
			voted.append(other)
			break
	return voted


# Waits until the map's sequences have ended (MOTION_FRAMES at most), then for layout and the
# screen swap's fade.
func _settle() -> void:
	for _frame: int in MOTION_FRAMES:
		var shown: Node = scene()
		if shown == null or not shown.has_method(&"is_motion_playing"):
			break
		if not (shown.call(&"is_motion_playing") as bool):
			break
		await frames(1)
	await frames(SETTLE_FRAMES)
	await tree.create_timer(FADE_WAIT).timeout
