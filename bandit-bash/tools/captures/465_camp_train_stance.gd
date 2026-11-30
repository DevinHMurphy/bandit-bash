# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     465_camp_train_stance.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## From the map: a Camp with its Train card saying what an upgrade gives (the "+" trait, the stat
## gains and +1 Stance), focused. Nothing is chosen: the run's place on the map is put back and
## the map reopened, so 470 starts as 460 left it.[br]
## Needs: the map, as the treasure and camp shots leave it (460_treasure_and_camp).

# SceneRouter.Screen.CAMP (the script can't name the autoload; see the base).
const SCREEN_CAMP: int = 15


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the camp Train shot needs the map (screen %d)" % [router_screen()])
		return true
	var run: CampaignRunState = campaign().run
	var visited: PackedInt32Array = run.visited.duplicate()
	var floor_number: int = run.floor_number
	var at_node: int = run.node
	var stage: RunFlow.Stage = run.flow.stage
	if _stage_camp():
		node(^"SceneRouter").call(&"goto_screen", SCREEN_CAMP)
		await frames(SETTLE_FRAMES)
		var train: Button = scene().call(&"get_train_card")
		if train.disabled:
			note("the Train card is greyed out, so it is shot unfocused")
		else:
			train.grab_focus()
			await frames(SETTLE_FRAMES)
		await capture("camp_train_stance")
	run.visited = visited
	run.floor_number = floor_number
	run.node = at_node
	run.flow.stage = stage
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# Puts the run inside the first Camp reached from its map's floor 1, one node per floor, as
# choosing each would (the screens route by the run's stage). Returns false, with a NOTE and
# nothing changed, for a map with none.
func _stage_camp() -> bool:
	var run: CampaignRunState = campaign().run
	var routes: Array[PackedInt32Array] = []
	for start: int in run.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run.graph.type_of(last) == CampaignGraph.NodeType.CAMP:
			run.visited = route
			run.floor_number = route.size()
			run.node = last
			run.flow.stage = RunFlow.Stage.NODE
			return true
		for child: int in run.graph.children_of(last):
			var longer: PackedInt32Array = route.duplicate()
			longer.append(child)
			routes.append(longer)
	note("the map has no CAMP node to stage")
	return false
